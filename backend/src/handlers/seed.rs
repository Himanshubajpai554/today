use axum::{Json, extract::State};
use chrono::Utc;
use uuid::Uuid;

use crate::{
    auth::hash_password,
    error::AppError,
    models::{Role, SeedUsersResponse, UserPublic, UserRow},
    state::AppState,
};

pub async fn seed_users(State(state): State<AppState>) -> Result<Json<SeedUsersResponse>, AppError> {
    let admin = ensure_user(
        &state,
        "Admin",
        &state.config.seed_admin_email,
        &state.config.seed_admin_password,
        Role::Admin,
    )
    .await?;

    let james_bond = ensure_user(
        &state,
        "James Bond",
        &state.config.seed_staff_email,
        &state.config.seed_staff_password,
        Role::Staff,
    )
    .await?;

    Ok(Json(SeedUsersResponse {
        message: "Seeded Admin and James Bond users".to_string(),
        users: vec![admin, james_bond],
    }))
}

async fn ensure_user(
    state: &AppState,
    full_name: &str,
    email: &str,
    password: &str,
    role: Role,
) -> Result<UserPublic, AppError> {
    let normalized_email = email.trim().to_lowercase();
    let existing = sqlx::query_as::<_, UserRow>(
        "SELECT id, full_name, email, hashed_password, role, created_at, updated_at
         FROM users WHERE lower(email) = ?",
    )
    .bind(&normalized_email)
    .fetch_optional(&state.db)
    .await?;

    if let Some(user) = existing {
        return Ok(user.into());
    }

    let id = Uuid::new_v4().to_string();
    let hashed = hash_password(password.to_string()).await?;
    let now = Utc::now().to_rfc3339();

    sqlx::query(
        "INSERT INTO users (id, full_name, email, hashed_password, role, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, ?, ?)",
    )
    .bind(&id)
    .bind(full_name)
    .bind(&normalized_email)
    .bind(&hashed)
    .bind(role.as_str())
    .bind(&now)
    .bind(&now)
    .execute(&state.db)
    .await?;

    Ok(UserPublic {
        id,
        full_name: full_name.to_string(),
        email: normalized_email,
        role: role.as_str().to_string(),
        created_at: now.clone(),
        updated_at: now,
    })
}
