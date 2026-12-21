use std::env;

#[derive(Debug, Clone)]
pub struct Config {
    pub server_host: String,
    pub server_port: u16,
    pub database_url: String,
    pub jwt_secret: String,
    pub jwt_expiration_seconds: i64,
    pub two_factor_ttl_seconds: i64,
    pub redis_url: Option<String>,
    pub cache_ttl_seconds: u64,
    pub dev_mode: bool,
    pub seed_admin_email: String,
    pub seed_admin_password: String,
    pub seed_staff_email: String,
    pub seed_staff_password: String,
}

impl Config {
    pub fn from_env() -> Self {
        Self {
            server_host: env::var("SERVER_HOST").unwrap_or_else(|_| "127.0.0.1".to_string()),
            server_port: env::var("SERVER_PORT")
                .ok()
                .and_then(|v| v.parse().ok())
                .unwrap_or(8080),
            database_url: env::var("DATABASE_URL")
                .unwrap_or_else(|_| "sqlite://task_manager.db?mode=rwc".to_string()),
            jwt_secret: env::var("JWT_SECRET")
                .unwrap_or_else(|_| "dev-secret-change-in-production-32bytes".to_string()),
            jwt_expiration_seconds: env::var("JWT_EXPIRATION_SECONDS")
                .ok()
                .and_then(|v| v.parse().ok())
                .unwrap_or(3600),
            two_factor_ttl_seconds: env::var("TWO_FACTOR_TTL_SECONDS")
                .ok()
                .and_then(|v| v.parse().ok())
                .unwrap_or(300),
            redis_url: env::var("REDIS_URL")
                .ok()
                .map(|v| v.trim().to_string())
                .filter(|v| !v.is_empty()),
            cache_ttl_seconds: env::var("CACHE_TTL_SECONDS")
                .ok()
                .and_then(|v| v.parse().ok())
                .unwrap_or(300),
            dev_mode: env::var("DEV_MODE")
                .map(|v| matches!(v.to_lowercase().as_str(), "true" | "1" | "yes"))
                .unwrap_or(true),
            seed_admin_email: env::var("SEED_ADMIN_EMAIL")
                .unwrap_or_else(|_| "admin@example.com".to_string()),
            seed_admin_password: env::var("SEED_ADMIN_PASSWORD")
                .unwrap_or_else(|_| "Admin123!".to_string()),
            seed_staff_email: env::var("SEED_STAFF_EMAIL")
                .unwrap_or_else(|_| "jamesbond@example.com".to_string()),
            seed_staff_password: env::var("SEED_STAFF_PASSWORD")
                .unwrap_or_else(|_| "Bond007!".to_string()),
        }
    }

    pub fn for_test() -> Self {
        Self {
            server_host: "127.0.0.1".to_string(),
            server_port: 0,
            database_url: "sqlite::memory:".to_string(),
            jwt_secret: "test-jwt-secret-key-for-integration-tests".to_string(),
            jwt_expiration_seconds: 3600,
            two_factor_ttl_seconds: 300,
            redis_url: None,
            cache_ttl_seconds: 300,
            dev_mode: true,
            seed_admin_email: "admin@example.com".to_string(),
            seed_admin_password: "Admin123!".to_string(),
            seed_staff_email: "jamesbond@example.com".to_string(),
            seed_staff_password: "Bond007!".to_string(),
        }
    }
}
