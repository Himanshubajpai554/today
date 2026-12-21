pub mod auth;
pub mod cache;
pub mod config;
pub mod email;
pub mod error;
pub mod handlers;
pub mod models;
pub mod state;

use std::sync::Arc;

use axum::{
    Router,
    routing::{get, patch, post},
};
use sqlx::SqlitePool;
use tower_http::{cors::CorsLayer, trace::TraceLayer};

use crate::{
    cache::{TaskCache, build_cache},
    config::Config,
    email::DevEmailOutbox,
    handlers::{auth as auth_handlers, health, seed, tasks},
    state::AppState,
};

pub async fn create_pool_and_migrate(database_url: &str) -> Result<SqlitePool, sqlx::Error> {
    let pool = SqlitePool::connect(database_url).await?;
    sqlx::query("PRAGMA foreign_keys = ON;").execute(&pool).await?;
    sqlx::migrate!("./migrations").run(&pool).await?;
    Ok(pool)
}

pub async fn build_app(pool: SqlitePool, config: Config) -> Router {
    let cache = build_cache(config.redis_url.as_deref(), config.cache_ttl_seconds).await;
    build_app_with_cache(pool, config, cache).await
}

pub async fn build_app_with_cache(
    pool: SqlitePool,
    config: Config,
    cache: Arc<dyn TaskCache>,
) -> Router {
    let state = AppState {
        db: pool,
        config,
        cache,
        email_outbox: Arc::new(DevEmailOutbox::new()),
    };

    Router::new()
        .route("/health", get(health::health_check))
        .route("/seed/users", post(seed::seed_users))
        .route("/auth/login", post(auth_handlers::login))
        .route("/auth/verify-2fa", post(auth_handlers::verify_two_factor))
        .route("/dev/email-logs/latest", get(auth_handlers::get_latest_dev_email))
        .route("/users", get(tasks::list_users))
        .route("/tasks", get(tasks::list_all_tasks).post(tasks::create_task))
        .route("/tasks/assign", post(tasks::assign_tasks))
        .route("/tasks/view-my-tasks", get(tasks::view_my_tasks))
        .route("/tasks/{id}", patch(tasks::update_task))
        .layer(CorsLayer::permissive())
        .layer(TraceLayer::new_for_http())
        .with_state(state)
}
