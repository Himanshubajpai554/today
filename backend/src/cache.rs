use std::{
    collections::HashMap,
    sync::Arc,
    time::{Duration, Instant},
};

use async_trait::async_trait;
use redis::AsyncCommands;
use tokio::sync::RwLock;

use crate::models::CachedMyTasks;

#[async_trait]
pub trait TaskCache: Send + Sync {
    fn backend_name(&self) -> &'static str;
    async fn get(&self, user_id: &str) -> Option<CachedMyTasks>;
    async fn set(&self, user_id: &str, payload: &CachedMyTasks);
    async fn invalidate(&self, user_id: &str);
}

struct InMemoryEntry {
    value: CachedMyTasks,
    expires_at: Instant,
}

/// Per-process in-memory cache with TTL and explicit invalidation.
/// Limitation: does not share state across multiple backend instances or persist across restarts.
pub struct InMemoryTaskCache {
    ttl: Duration,
    entries: RwLock<HashMap<String, InMemoryEntry>>,
}

impl InMemoryTaskCache {
    pub fn new(ttl_seconds: u64) -> Self {
        Self {
            ttl: Duration::from_secs(ttl_seconds),
            entries: RwLock::new(HashMap::new()),
        }
    }
}

#[async_trait]
impl TaskCache for InMemoryTaskCache {
    fn backend_name(&self) -> &'static str {
        "in_memory"
    }

    async fn get(&self, user_id: &str) -> Option<CachedMyTasks> {
        let now = Instant::now();
        {
            let guard = self.entries.read().await;
            if let Some(entry) = guard.get(user_id) {
                if entry.expires_at > now {
                    return Some(entry.value.clone());
                }
            } else {
                return None;
            }
        }
        let mut guard = self.entries.write().await;
        if let Some(entry) = guard.get(user_id)
            && entry.expires_at <= now
        {
            guard.remove(user_id);
        }
        None
    }

    async fn set(&self, user_id: &str, payload: &CachedMyTasks) {
        let mut guard = self.entries.write().await;
        guard.insert(
            user_id.to_string(),
            InMemoryEntry {
                value: payload.clone(),
                expires_at: Instant::now() + self.ttl,
            },
        );
    }

    async fn invalidate(&self, user_id: &str) {
        let mut guard = self.entries.write().await;
        guard.remove(user_id);
    }
}

pub struct RedisTaskCache {
    conn: redis::aio::ConnectionManager,
    ttl_seconds: u64,
}

impl RedisTaskCache {
    pub async fn connect(redis_url: &str, ttl_seconds: u64) -> Result<Self, redis::RedisError> {
        let client = redis::Client::open(redis_url)?;
        let conn = redis::aio::ConnectionManager::new(client).await?;
        Ok(Self { conn, ttl_seconds })
    }

    fn key(user_id: &str) -> String {
        format!("tasks:view_my_tasks:{user_id}")
    }
}

#[async_trait]
impl TaskCache for RedisTaskCache {
    fn backend_name(&self) -> &'static str {
        "redis"
    }

    async fn get(&self, user_id: &str) -> Option<CachedMyTasks> {
        let mut conn = self.conn.clone();
        let raw: Option<String> = match conn.get(Self::key(user_id)).await {
            Ok(v) => v,
            Err(err) => {
                tracing::warn!(error = %err, "Redis GET failed; falling back to DB");
                return None;
            }
        };
        raw.and_then(|json| serde_json::from_str::<CachedMyTasks>(&json).ok())
    }

    async fn set(&self, user_id: &str, payload: &CachedMyTasks) {
        let Ok(serialized) = serde_json::to_string(payload) else {
            return;
        };
        let mut conn = self.conn.clone();
        let res: Result<(), redis::RedisError> =
            conn.set_ex(Self::key(user_id), serialized, self.ttl_seconds).await;
        if let Err(err) = res {
            tracing::warn!(error = %err, "Redis SET_EX failed");
        }
    }

    async fn invalidate(&self, user_id: &str) {
        let mut conn = self.conn.clone();
        let res: Result<(), redis::RedisError> = conn.del(Self::key(user_id)).await;
        if let Err(err) = res {
            tracing::warn!(error = %err, "Redis DEL failed");
        }
    }
}

pub async fn build_cache(redis_url: Option<&str>, ttl_seconds: u64) -> Arc<dyn TaskCache> {
    if let Some(url) = redis_url {
        match RedisTaskCache::connect(url, ttl_seconds).await {
            Ok(cache) => {
                tracing::info!("Connected to Redis task cache");
                return Arc::new(cache);
            }
            Err(err) => {
                tracing::warn!(
                    error = %err,
                    "Could not connect to Redis; falling back to in-memory task cache"
                );
            }
        }
    } else {
        tracing::info!("REDIS_URL not set; using in-memory per-user task cache");
    }

    Arc::new(InMemoryTaskCache::new(ttl_seconds))
}
