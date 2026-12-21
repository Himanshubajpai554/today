use std::collections::HashSet;

use axum::{
    Json,
    extract::{Path, State},
    http::StatusCode,
};
use chrono::Utc;
use uuid::Uuid;

use crate::{
    auth::{AdminUser, AuthUser},
    error::AppError,
    models::{
        AssignTasksRequest, AssignTasksResponse, CacheMetadata, CachedMyTasks, CreateTaskRequest,
        Role, TaskDto, UpdateTaskRequest, UserPublic, UserRow, ViewMyTasksItem,
        ViewMyTasksResponse, ViewMyTasksSummary,
    },
    state::AppState,
};

const TASK_SELECT: &str = "
    SELECT
        t.id,
        t.title,
        t.description,
        t.status,
        t.priority,
        t.created_by_id,
        t.assigned_to_id,
        u.email AS assigned_to,
        t.created_at,
        t.updated_at
    FROM tasks t
    LEFT JOIN users u ON t.assigned_to_id = u.id
";

pub async fn list_users(
    AdminUser(_admin): AdminUser,
    State(state): State<AppState>,
) -> Result<Json<Vec<UserPublic>>, AppError> {
    let rows = sqlx::query_as::<_, UserRow>(
        "SELECT id, full_name, email, hashed_password, role, created_at, updated_at
         FROM users ORDER BY role ASC, full_name ASC",
    )
    .fetch_all(&state.db)
    .await?;

    Ok(Json(rows.into_iter().map(UserPublic::from).collect()))
}

pub async fn list_all_tasks(
    AdminUser(_admin): AdminUser,
    State(state): State<AppState>,
) -> Result<Json<Vec<TaskDto>>, AppError> {
    let query = format!("{TASK_SELECT} ORDER BY t.created_at ASC");
    let tasks = sqlx::query_as::<_, TaskDto>(&query)
        .fetch_all(&state.db)
        .await?;
    Ok(Json(tasks))
}

pub async fn create_task(
    AdminUser(admin): AdminUser,
    State(state): State<AppState>,
    Json(req): Json<CreateTaskRequest>,
) -> Result<(StatusCode, Json<TaskDto>), AppError> {
    let title = req.title.trim().to_string();
    if title.is_empty() {
        return Err(AppError::BadRequest("Task title cannot be empty".to_string()));
    }

    let description = req.description.trim().to_string();

    if let Some(ref assignee_id) = req.assigned_to_id {
        let exists = sqlx::query_scalar::<_, String>("SELECT id FROM users WHERE id = ?")
            .bind(assignee_id)
            .fetch_optional(&state.db)
            .await?;
        if exists.is_none() {
            return Err(AppError::NotFound(format!(
                "Assigned user '{assignee_id}' not found"
            )));
        }
    }

    let task_id = Uuid::new_v4().to_string();
    let now = Utc::now().to_rfc3339();

    sqlx::query(
        "INSERT INTO tasks (id, title, description, status, priority, created_by_id, assigned_to_id, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
    )
    .bind(&task_id)
    .bind(&title)
    .bind(&description)
    .bind(req.status.as_str())
    .bind(req.priority.as_str())
    .bind(&admin.id)
    .bind(&req.assigned_to_id)
    .bind(&now)
    .bind(&now)
    .execute(&state.db)
    .await?;

    if let Some(ref assignee_id) = req.assigned_to_id {
        state.cache.invalidate(assignee_id).await;
    }

    let task = fetch_task_by_id(&state, &task_id).await?;
    Ok((StatusCode::CREATED, Json(task)))
}

pub async fn assign_tasks(
    AdminUser(_admin): AdminUser,
    State(state): State<AppState>,
    Json(req): Json<AssignTasksRequest>,
) -> Result<Json<AssignTasksResponse>, AppError> {
    if req.task_ids.is_empty() {
        return Err(AppError::BadRequest(
            "task_ids must contain at least one task ID".to_string(),
        ));
    }

    let target_user = resolve_target_user(&state, &req).await?;

    let mut affected_user_ids = HashSet::new();
    affected_user_ids.insert(target_user.id.clone());

    let mut tx = state.db.begin().await?;
    let now = Utc::now().to_rfc3339();

    for task_id in &req.task_ids {
        let prev_assignee: Option<Option<String>> =
            sqlx::query_scalar("SELECT assigned_to_id FROM tasks WHERE id = ?")
                .bind(task_id)
                .fetch_optional(&mut *tx)
                .await?;

        let prev_assignee = prev_assignee
            .ok_or_else(|| AppError::NotFound(format!("Task '{task_id}' not found")))?;

        if let Some(old_uid) = prev_assignee {
            affected_user_ids.insert(old_uid);
        }

        sqlx::query("UPDATE tasks SET assigned_to_id = ?, updated_at = ? WHERE id = ?")
            .bind(&target_user.id)
            .bind(&now)
            .bind(task_id)
            .execute(&mut *tx)
            .await?;
    }

    tx.commit().await?;

    for uid in affected_user_ids {
        state.cache.invalidate(&uid).await;
    }

    let mut updated_tasks = Vec::with_capacity(req.task_ids.len());
    for task_id in &req.task_ids {
        updated_tasks.push(fetch_task_by_id(&state, task_id).await?);
    }

    Ok(Json(AssignTasksResponse {
        message: format!(
            "Assigned {} task(s) to {}",
            updated_tasks.len(),
            target_user.email
        ),
        assigned_to: target_user.into(),
        tasks: updated_tasks,
    }))
}

pub async fn update_task(
    user: AuthUser,
    State(state): State<AppState>,
    Path(task_id): Path<String>,
    Json(req): Json<UpdateTaskRequest>,
) -> Result<Json<TaskDto>, AppError> {
    let existing = fetch_task_by_id(&state, &task_id).await?;

    if user.role != Role::Admin {
        if existing.assigned_to_id.as_deref() != Some(&user.id) {
            return Err(AppError::Forbidden(
                "Forbidden: staff can only update tasks assigned to them".to_string(),
            ));
        }
        if req.title.is_some()
            || req.description.is_some()
            || req.priority.is_some()
            || req.assigned_to_id.is_some()
        {
            return Err(AppError::Forbidden(
                "Forbidden: staff can only update task status".to_string(),
            ));
        }
    }

    let new_title = match req.title {
        Some(t) => {
            let trimmed = t.trim().to_string();
            if trimmed.is_empty() {
                return Err(AppError::BadRequest("Task title cannot be empty".to_string()));
            }
            trimmed
        }
        None => existing.title.clone(),
    };
    let new_description = req
        .description
        .map(|d| d.trim().to_string())
        .unwrap_or_else(|| existing.description.clone());
    let new_status = req
        .status
        .map(|s| s.as_str().to_string())
        .unwrap_or_else(|| existing.status.clone());
    let new_priority = req
        .priority
        .map(|p| p.as_str().to_string())
        .unwrap_or_else(|| existing.priority.clone());

    let new_assigned_to_id = match req.assigned_to_id {
        Some(Some(ref uid)) => {
            let exists = sqlx::query_scalar::<_, String>("SELECT id FROM users WHERE id = ?")
                .bind(uid)
                .fetch_optional(&state.db)
                .await?;
            if exists.is_none() {
                return Err(AppError::NotFound(format!("User '{uid}' not found")));
            }
            Some(uid.clone())
        }
        Some(None) => None,
        None => existing.assigned_to_id.clone(),
    };

    let now = Utc::now().to_rfc3339();
    sqlx::query(
        "UPDATE tasks
         SET title = ?, description = ?, status = ?, priority = ?, assigned_to_id = ?, updated_at = ?
         WHERE id = ?",
    )
    .bind(&new_title)
    .bind(&new_description)
    .bind(&new_status)
    .bind(&new_priority)
    .bind(&new_assigned_to_id)
    .bind(&now)
    .bind(&task_id)
    .execute(&state.db)
    .await?;

    if let Some(ref old_uid) = existing.assigned_to_id {
        state.cache.invalidate(old_uid).await;
    }
    if let Some(ref new_uid) = new_assigned_to_id {
        state.cache.invalidate(new_uid).await;
    }

    let updated = fetch_task_by_id(&state, &task_id).await?;
    Ok(Json(updated))
}

pub async fn view_my_tasks(
    user: AuthUser,
    State(state): State<AppState>,
) -> Result<Json<ViewMyTasksResponse>, AppError> {
    let backend = state.cache.backend_name().to_string();

    if let Some(cached) = state.cache.get(&user.id).await {
        return Ok(Json(ViewMyTasksResponse {
            user: cached.user,
            tasks: cached.tasks,
            summary: cached.summary,
            cache: CacheMetadata { hit: true, backend },
        }));
    }

    let query = format!("{TASK_SELECT} WHERE t.assigned_to_id = ? ORDER BY t.created_at ASC");
    let rows = sqlx::query_as::<_, TaskDto>(&query)
        .bind(&user.id)
        .fetch_all(&state.db)
        .await?;

    let items: Vec<ViewMyTasksItem> = rows
        .into_iter()
        .map(|t| ViewMyTasksItem {
            id: t.id,
            title: t.title,
            description: t.description,
            status: t.status,
            priority: t.priority,
            assigned_to: t.assigned_to.unwrap_or_else(|| user.email.clone()),
        })
        .collect();

    let cached_payload = CachedMyTasks {
        user: crate::models::ViewMyTasksUser {
            email: user.email.clone(),
            role: user.role.as_str().to_string(),
        },
        summary: ViewMyTasksSummary {
            total_assigned_tasks: items.len(),
        },
        tasks: items,
    };

    state.cache.set(&user.id, &cached_payload).await;

    Ok(Json(ViewMyTasksResponse {
        user: cached_payload.user,
        tasks: cached_payload.tasks,
        summary: cached_payload.summary,
        cache: CacheMetadata {
            hit: false,
            backend,
        },
    }))
}

async fn resolve_target_user(
    state: &AppState,
    req: &AssignTasksRequest,
) -> Result<UserRow, AppError> {
    if let Some(ref uid) = req.assigned_to_id {
        return sqlx::query_as::<_, UserRow>(
            "SELECT id, full_name, email, hashed_password, role, created_at, updated_at
             FROM users WHERE id = ?",
        )
        .bind(uid)
        .fetch_optional(&state.db)
        .await?
        .ok_or_else(|| AppError::NotFound(format!("Target user '{uid}' not found")));
    }

    if let Some(ref email) = req.assigned_to_email {
        let normalized = email.trim().to_lowercase();
        return sqlx::query_as::<_, UserRow>(
            "SELECT id, full_name, email, hashed_password, role, created_at, updated_at
             FROM users WHERE lower(email) = ?",
        )
        .bind(&normalized)
        .fetch_optional(&state.db)
        .await?
        .ok_or_else(|| AppError::NotFound(format!("Target user '{normalized}' not found")));
    }

    Err(AppError::BadRequest(
        "Either assigned_to_id or assigned_to_email must be provided".to_string(),
    ))
}

async fn fetch_task_by_id(state: &AppState, task_id: &str) -> Result<TaskDto, AppError> {
    let query = format!("{TASK_SELECT} WHERE t.id = ?");
    sqlx::query_as::<_, TaskDto>(&query)
        .bind(task_id)
        .fetch_optional(&state.db)
        .await?
        .ok_or_else(|| AppError::NotFound(format!("Task '{task_id}' not found")))
}
