use chrono::Utc;
use serde::Serialize;
use sqlx::SqlitePool;
use tokio::sync::RwLock;
use uuid::Uuid;

use crate::error::AppError;

#[derive(Debug, Clone, Serialize)]
pub struct DevEmailRecord {
    pub id: String,
    pub recipient_email: String,
    pub subject: String,
    pub verification_code: String,
    pub challenge_id: String,
    pub sent_at: String,
}

/// Holds recent dev email verification events in memory only (never persisted to disk in plaintext).
#[derive(Default)]
pub struct DevEmailOutbox {
    records: RwLock<Vec<DevEmailRecord>>,
}

impl DevEmailOutbox {
    pub fn new() -> Self {
        Self::default()
    }

    pub async fn push(&self, record: DevEmailRecord) {
        let mut guard = self.records.write().await;
        guard.push(record);
        if guard.len() > 100 {
            let drain_count = guard.len() - 100;
            guard.drain(0..drain_count);
        }
    }

    pub async fn latest(&self, email_filter: Option<&str>) -> Option<DevEmailRecord> {
        let guard = self.records.read().await;
        match email_filter {
            Some(email) => {
                let target = email.trim().to_lowercase();
                guard
                    .iter()
                    .rev()
                    .find(|r| r.recipient_email.to_lowercase() == target)
                    .cloned()
            }
            None => guard.last().cloned(),
        }
    }
}

/// Records an audit row in `email_logs` (with the OTP redacted) and dispatches the dev email event.
pub async fn send_two_factor_email(
    pool: &SqlitePool,
    outbox: &DevEmailOutbox,
    dev_mode: bool,
    recipient_email: &str,
    challenge_id: &str,
    code: &str,
) -> Result<(), AppError> {
    let email_id = Uuid::new_v4().to_string();
    let subject = "Your Task Manager Two-Factor Verification Code".to_string();
    let sent_at = Utc::now().to_rfc3339();
    // Never store plaintext verification codes in the persisted database table.
    let redacted_preview = format!(
        "Two-factor verification code dispatched for challenge {challenge_id} (code redacted at rest)."
    );

    sqlx::query(
        "INSERT INTO email_logs (id, recipient_email, subject, body_preview, challenge_id, created_at)
         VALUES (?, ?, ?, ?, ?, ?)",
    )
    .bind(&email_id)
    .bind(recipient_email)
    .bind(&subject)
    .bind(&redacted_preview)
    .bind(challenge_id)
    .bind(&sent_at)
    .execute(pool)
    .await?;

    if dev_mode {
        tracing::info!(
            recipient = %recipient_email,
            challenge_id = %challenge_id,
            verification_code = %code,
            "[DEV EMAIL] Two-factor verification code generated"
        );
        outbox
            .push(DevEmailRecord {
                id: email_id,
                recipient_email: recipient_email.to_string(),
                subject,
                verification_code: code.to_string(),
                challenge_id: challenge_id.to_string(),
                sent_at,
            })
            .await;
    } else {
        tracing::info!(
            recipient = %recipient_email,
            challenge_id = %challenge_id,
            "Two-factor verification email dispatched"
        );
    }

    Ok(())
}
