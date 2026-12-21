use std::sync::Arc;

use sqlx::SqlitePool;

use crate::{cache::TaskCache, config::Config, email::DevEmailOutbox};

#[derive(Clone)]
pub struct AppState {
    pub db: SqlitePool,
    pub config: Config,
    pub cache: Arc<dyn TaskCache>,
    pub email_outbox: Arc<DevEmailOutbox>,
}
