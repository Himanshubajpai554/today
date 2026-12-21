use axum::{
    Json,
    extract::{Query, State},
};
use chrono::{DateTime, Duration, Utc};
use serde::Deserialize;
use uuid::Uuid;

use crate::{
    auth::{create_jwt, generate_otp_code, hash_otp_code, verify_password},
    email::{DevEmailRecord, send_two_factor_email},
    error::AppError,
    models::{
        AuthTokenResponse, LoginChallengeResponse, LoginChallengeRow, LoginRequest, UserRow,
        UserSummary, VerifyTwoFactorRequest,
    },
    state::AppState,
};

#[derive(Debug, Deserialize)]
pub struct DevEmailQuery {
    pub email: Option<String>,
}

pub async fn login(
    State(state): State<AppState>,
    Json(req): Json<LoginRequest>,
) -> Result<Json<LoginChallengeResponse>, AppError> {
    let email = req.email.trim().to_lowercase();
    if email.is_empty() || req.password.is_empty() {
        return Err(AppError::BadRequest(
            "Email and password are required".to_string(),
        ));
    }

    let user = sqlx::query_as::<_, UserRow>(
        "SELECT id, full_name, email, hashed_password, role, created_at, updated_at
         FROM users WHERE lower(email) = ?",
    )
    .bind(&email)
    .fetch_optional(&state.db)
    .await?
    .ok_or_else(|| AppError::Unauthorized("Invalid email or password".to_string()))?;

    let valid = verify_password(req.password, user.hashed_password.clone()).await?;
    if !valid {
        return Err(AppError::Unauthorized(
            "Invalid email or password".to_string(),
        ));
    }

    let challenge_id = Uuid::new_v4().to_string();
    let code = generate_otp_code();
    let code_hash = hash_otp_code(&challenge_id, &code);
    let now = Utc::now();
    let expires_at = now + Duration::seconds(state.config.two_factor_ttl_seconds);

    sqlx::query(
        "INSERT INTO login_challenges (id, user_id, code_hash, expires_at, used_at, created_at)
         VALUES (?, ?, ?, ?, NULL, ?)",
    )
    .bind(&challenge_id)
    .bind(&user.id)
    .bind(&code_hash)
    .bind(expires_at.to_rfc3339())
    .bind(now.to_rfc3339())
    .execute(&state.db)
    .await?;

    send_two_factor_email(
        &state.db,
        &state.email_outbox,
        state.config.dev_mode,
        &user.email,
        &challenge_id,
        &code,
    )
    .await?;

    Ok(Json(LoginChallengeResponse {
        login_challenge_id: challenge_id,
        message: "Two-factor verification code sent to your email".to_string(),
        expires_in_seconds: state.config.two_factor_ttl_seconds,
    }))
}

pub async fn verify_two_factor(
    State(state): State<AppState>,
    Json(req): Json<VerifyTwoFactorRequest>,
) -> Result<Json<AuthTokenResponse>, AppError> {
    let challenge_id = req.login_challenge_id.trim();
    let code = req.code.trim();

    if challenge_id.is_empty() || code.is_empty() {
        return Err(AppError::BadRequest(
            "login_challenge_id and code are required".to_string(),
        ));
    }

    let challenge = sqlx::query_as::<_, LoginChallengeRow>(
        "SELECT id, user_id, code_hash, expires_at, used_at, created_at
         FROM login_challenges WHERE id = ?",
    )
    .bind(challenge_id)
    .fetch_optional(&state.db)
    .await?
    .ok_or_else(|| AppError::Unauthorized("Invalid two-factor challenge".to_string()))?;

    if challenge.used_at.is_some() {
        return Err(AppError::Unauthorized(
            "Two-factor verification code has already been used".to_string(),
        ));
    }

    let expires_at = DateTime::parse_from_rfc3339(&challenge.expires_at)
        .map_err(|e| AppError::Internal(format!("Invalid challenge expiry timestamp: {e}")))?
        .with_timezone(&Utc);

    if Utc::now() > expires_at {
        return Err(AppError::Unauthorized(
            "Two-factor verification code has expired".to_string(),
        ));
    }

    let candidate_hash = hash_otp_code(&challenge.id, code);
    if !constant_time_eq(candidate_hash.as_bytes(), challenge.code_hash.as_bytes()) {
        return Err(AppError::Unauthorized(
            "Invalid two-factor verification code".to_string(),
        ));
    }

    let used_at = Utc::now().to_rfc3339();
    let updated = sqlx::query(
        "UPDATE login_challenges SET used_at = ? WHERE id = ? AND used_at IS NULL",
    )
    .bind(&used_at)
    .bind(&challenge.id)
    .execute(&state.db)
    .await?;

    if updated.rows_affected() != 1 {
        return Err(AppError::Unauthorized(
            "Two-factor verification code has already been used".to_string(),
        ));
    }

    let user = sqlx::query_as::<_, UserRow>(
        "SELECT id, full_name, email, hashed_password, role, created_at, updated_at
         FROM users WHERE id = ?",
    )
    .bind(&challenge.user_id)
    .fetch_one(&state.db)
    .await?;

    let token = create_jwt(
        &user.id,
        &user.email,
        &user.full_name,
        &user.role,
        &state.config.jwt_secret,
        state.config.jwt_expiration_seconds,
    )?;

    Ok(Json(AuthTokenResponse {
        access_token: token,
        token_type: "Bearer",
        expires_in: state.config.jwt_expiration_seconds,
        user: UserSummary {
            id: user.id,
            full_name: user.full_name,
            email: user.email,
            role: user.role,
        },
    }))
}

pub async fn get_latest_dev_email(
    State(state): State<AppState>,
    Query(query): Query<DevEmailQuery>,
) -> Result<Json<DevEmailRecord>, AppError> {
    if !state.config.dev_mode {
        return Err(AppError::Forbidden(
            "Development email logs endpoint is disabled when DEV_MODE=false".to_string(),
        ));
    }

    let record = state
        .email_outbox
        .latest(query.email.as_deref())
        .await
        .ok_or_else(|| AppError::NotFound("No development email logs recorded yet".to_string()))?;

    Ok(Json(record))
}

fn constant_time_eq(a: &[u8], b: &[u8]) -> bool {
    if a.len() != b.len() {
        return false;
    }
    let mut diff = 0u8;
    for (x, y) in a.iter().zip(b.iter()) {
        diff |= x ^ y;
    }
    diff == 0
}
