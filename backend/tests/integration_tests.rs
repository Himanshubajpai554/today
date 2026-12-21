use axum::{
    Router,
    body::Body,
    http::{Method, Request, StatusCode},
};
use backend::{build_app, config::Config, create_pool_and_migrate};
use chrono::{Duration, Utc};
use http_body_util::BodyExt;
use serde_json::{Value, json};
use sqlx::SqlitePool;
use tower::ServiceExt;

async fn setup_test_app() -> (Router, SqlitePool, Config) {
    let config = Config::for_test();
    let pool = create_pool_and_migrate(&config.database_url)
        .await
        .expect("Failed to create in-memory SQLite test DB");
    let app = build_app(pool.clone(), config.clone()).await;
    (app, pool, config)
}

async fn send_json(
    app: &Router,
    method: Method,
    uri: &str,
    token: Option<&str>,
    body: Option<Value>,
) -> (StatusCode, Value) {
    let mut builder = Request::builder().method(method).uri(uri);
    if let Some(t) = token {
        builder = builder.header("Authorization", format!("Bearer {t}"));
    }
    let req = if let Some(json_body) = body {
        builder
            .header("Content-Type", "application/json")
            .body(Body::from(json_body.to_string()))
            .unwrap()
    } else {
        builder.body(Body::empty()).unwrap()
    };

    let response = app.clone().oneshot(req).await.unwrap();
    let status = response.status();
    let bytes = response.into_body().collect().await.unwrap().to_bytes();
    let parsed: Value = if bytes.is_empty() {
        Value::Null
    } else {
        serde_json::from_slice(&bytes).unwrap_or(Value::String(String::from_utf8_lossy(&bytes).to_string()))
    };
    (status, parsed)
}

async fn login_with_2fa(app: &Router, email: &str, password: &str) -> String {
    let (status, login_res) = send_json(
        app,
        Method::POST,
        "/auth/login",
        None,
        Some(json!({ "email": email, "password": password })),
    )
    .await;
    assert_eq!(status, StatusCode::OK, "login failed: {login_res}");
    assert!(login_res.get("access_token").is_none(), "login must not return JWT immediately");
    let challenge_id = login_res["login_challenge_id"].as_str().unwrap().to_string();

    let (email_status, email_res) = send_json(
        app,
        Method::GET,
        &format!("/dev/email-logs/latest?email={email}"),
        None,
        None,
    )
    .await;
    assert_eq!(email_status, StatusCode::OK);
    let code = email_res["verification_code"].as_str().unwrap().to_string();

    let (verify_status, verify_res) = send_json(
        app,
        Method::POST,
        "/auth/verify-2fa",
        None,
        Some(json!({ "login_challenge_id": challenge_id, "code": code })),
    )
    .await;
    assert_eq!(verify_status, StatusCode::OK, "verify-2fa failed: {verify_res}");
    verify_res["access_token"].as_str().unwrap().to_string()
}

#[tokio::test]
async fn full_assignment_workflow_and_cache_invalidation() {
    let (app, pool, config) = setup_test_app().await;

    // 1. Seed Admin and James Bond (and confirm idempotency)
    let (status, seed_res) = send_json(&app, Method::POST, "/seed/users", None, None).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(seed_res["users"].as_array().unwrap().len(), 2);

    let (status_again, _) = send_json(&app, Method::POST, "/seed/users", None, None).await;
    assert_eq!(status_again, StatusCode::OK);

    // 2. Admin login -> challenge -> email log -> verify 2FA
    let (login_status, login_body) = send_json(
        &app,
        Method::POST,
        "/auth/login",
        None,
        Some(json!({
            "email": config.seed_admin_email,
            "password": config.seed_admin_password
        })),
    )
    .await;
    assert_eq!(login_status, StatusCode::OK);
    assert!(login_body.get("access_token").is_none());
    let admin_challenge_id = login_body["login_challenge_id"].as_str().unwrap().to_string();

    let (email_status, email_body) = send_json(
        &app,
        Method::GET,
        &format!("/dev/email-logs/latest?email={}", config.seed_admin_email),
        None,
        None,
    )
    .await;
    assert_eq!(email_status, StatusCode::OK);
    let admin_code = email_body["verification_code"].as_str().unwrap().to_string();

    // Ensure plaintext code is never persisted in DB tables
    let stored_hash: String =
        sqlx::query_scalar("SELECT code_hash FROM login_challenges WHERE id = ?")
            .bind(&admin_challenge_id)
            .fetch_one(&pool)
            .await
            .unwrap();
    assert_ne!(stored_hash, admin_code);

    let stored_preview: String =
        sqlx::query_scalar("SELECT body_preview FROM email_logs WHERE challenge_id = ?")
            .bind(&admin_challenge_id)
            .fetch_one(&pool)
            .await
            .unwrap();
    assert!(!stored_preview.contains(&admin_code));

    // Verify Admin 2FA
    let (verify_status, verify_body) = send_json(
        &app,
        Method::POST,
        "/auth/verify-2fa",
        None,
        Some(json!({ "login_challenge_id": admin_challenge_id, "code": admin_code })),
    )
    .await;
    assert_eq!(verify_status, StatusCode::OK);
    let admin_token = verify_body["access_token"].as_str().unwrap().to_string();

    // 3. Admin creates exactly 5 tasks
    let mut task_ids = Vec::new();
    let task_specs = [
        ("Inspect HQ Perimeter", "Check all entry points", "high"),
        ("Review Mission Briefing", "Read intelligence dossier", "medium"),
        ("Update Field Equipment", "Calibrate comms gear", "low"),
        ("Audit Access Logs", "Internal security review", "high"),
        ("Prepare Quarterly Report", "Admin-only summary", "medium"),
    ];

    for (title, desc, priority) in task_specs {
        let (create_status, created) = send_json(
            &app,
            Method::POST,
            "/tasks",
            Some(&admin_token),
            Some(json!({
                "title": title,
                "description": desc,
                "status": "todo",
                "priority": priority
            })),
        )
        .await;
        assert_eq!(create_status, StatusCode::CREATED);
        task_ids.push(created["id"].as_str().unwrap().to_string());
    }
    assert_eq!(task_ids.len(), 5);

    // 4. Admin assigns exactly 3 tasks to James Bond
    let (assign_status, assign_res) = send_json(
        &app,
        Method::POST,
        "/tasks/assign",
        Some(&admin_token),
        Some(json!({
            "task_ids": [&task_ids[0], &task_ids[1], &task_ids[2]],
            "assigned_to_email": config.seed_staff_email
        })),
    )
    .await;
    assert_eq!(assign_status, StatusCode::OK, "assign failed: {assign_res}");
    assert_eq!(assign_res["tasks"].as_array().unwrap().len(), 3);

    // 5. James Bond logs in via 2FA
    let bond_token =
        login_with_2fa(&app, &config.seed_staff_email, &config.seed_staff_password).await;

    // 6. James Bond attempts to create a task -> must return 403 Forbidden
    let (forbidden_status, _) = send_json(
        &app,
        Method::POST,
        "/tasks",
        Some(&bond_token),
        Some(json!({
            "title": "Unauthorized Task",
            "description": "Should be blocked",
            "status": "todo",
            "priority": "high"
        })),
    )
    .await;
    assert_eq!(forbidden_status, StatusCode::FORBIDDEN);

    // 7. James Bond views his tasks -> 3 tasks, cache.hit = false
    let (view1_status, view1) =
        send_json(&app, Method::GET, "/tasks/view-my-tasks", Some(&bond_token), None).await;
    assert_eq!(view1_status, StatusCode::OK);
    assert_eq!(view1["user"]["email"], "jamesbond@example.com");
    assert_eq!(view1["user"]["role"], "staff");
    assert_eq!(view1["tasks"].as_array().unwrap().len(), 3);
    assert_eq!(view1["summary"]["total_assigned_tasks"], 3);
    assert_eq!(view1["cache"]["hit"], false);

    // 8. Second call to view-my-tasks -> cache.hit = true
    let (view2_status, view2) =
        send_json(&app, Method::GET, "/tasks/view-my-tasks", Some(&bond_token), None).await;
    assert_eq!(view2_status, StatusCode::OK);
    assert_eq!(view2["summary"]["total_assigned_tasks"], 3);
    assert_eq!(view2["cache"]["hit"], true);

    // 9. Updating a task invalidates James Bond's cache
    let (patch_status, _) = send_json(
        &app,
        Method::PATCH,
        &format!("/tasks/{}", task_ids[0]),
        Some(&admin_token),
        Some(json!({ "status": "in_progress" })),
    )
    .await;
    assert_eq!(patch_status, StatusCode::OK);

    let (view3_status, view3) =
        send_json(&app, Method::GET, "/tasks/view-my-tasks", Some(&bond_token), None).await;
    assert_eq!(view3_status, StatusCode::OK);
    assert_eq!(view3["cache"]["hit"], false);
    assert_eq!(view3["tasks"][0]["status"], "in_progress");

    let (view4_status, view4) =
        send_json(&app, Method::GET, "/tasks/view-my-tasks", Some(&bond_token), None).await;
    assert_eq!(view4_status, StatusCode::OK);
    assert_eq!(view4["cache"]["hit"], true);
}

#[tokio::test]
async fn rejects_invalid_reused_and_expired_two_factor_codes() {
    let (app, pool, config) = setup_test_app().await;
    let (seed_status, _) = send_json(&app, Method::POST, "/seed/users", None, None).await;
    assert_eq!(seed_status, StatusCode::OK);

    // Request challenge
    let (_, login_res) = send_json(
        &app,
        Method::POST,
        "/auth/login",
        None,
        Some(json!({
            "email": config.seed_staff_email,
            "password": config.seed_staff_password
        })),
    )
    .await;
    let challenge_id = login_res["login_challenge_id"].as_str().unwrap().to_string();

    let (_, email_res) = send_json(
        &app,
        Method::GET,
        &format!("/dev/email-logs/latest?email={}", config.seed_staff_email),
        None,
        None,
    )
    .await;
    let valid_code = email_res["verification_code"].as_str().unwrap().to_string();

    // Wrong code -> 401
    let wrong_code = if valid_code == "000000" { "111111" } else { "000000" };
    let (wrong_status, _) = send_json(
        &app,
        Method::POST,
        "/auth/verify-2fa",
        None,
        Some(json!({ "login_challenge_id": challenge_id, "code": wrong_code })),
    )
    .await;
    assert_eq!(wrong_status, StatusCode::UNAUTHORIZED);

    // Valid code -> 200
    let (ok_status, _) = send_json(
        &app,
        Method::POST,
        "/auth/verify-2fa",
        None,
        Some(json!({ "login_challenge_id": challenge_id, "code": valid_code })),
    )
    .await;
    assert_eq!(ok_status, StatusCode::OK);

    // Reused code -> 401
    let (reuse_status, _) = send_json(
        &app,
        Method::POST,
        "/auth/verify-2fa",
        None,
        Some(json!({ "login_challenge_id": challenge_id, "code": valid_code })),
    )
    .await;
    assert_eq!(reuse_status, StatusCode::UNAUTHORIZED);

    // Expired challenge -> 401
    let (_, login2) = send_json(
        &app,
        Method::POST,
        "/auth/login",
        None,
        Some(json!({
            "email": config.seed_staff_email,
            "password": config.seed_staff_password
        })),
    )
    .await;
    let expired_challenge_id = login2["login_challenge_id"].as_str().unwrap().to_string();
    let (_, email2) = send_json(
        &app,
        Method::GET,
        &format!("/dev/email-logs/latest?email={}", config.seed_staff_email),
        None,
        None,
    )
    .await;
    let code2 = email2["verification_code"].as_str().unwrap().to_string();

    let past = (Utc::now() - Duration::minutes(10)).to_rfc3339();
    sqlx::query("UPDATE login_challenges SET expires_at = ? WHERE id = ?")
        .bind(&past)
        .bind(&expired_challenge_id)
        .execute(&pool)
        .await
        .unwrap();

    let (expired_status, _) = send_json(
        &app,
        Method::POST,
        "/auth/verify-2fa",
        None,
        Some(json!({ "login_challenge_id": expired_challenge_id, "code": code2 })),
    )
    .await;
    assert_eq!(expired_status, StatusCode::UNAUTHORIZED);
}
