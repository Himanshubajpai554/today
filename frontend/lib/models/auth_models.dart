import 'user.dart';

class LoginChallenge {
  final String loginChallengeId;
  final String message;
  final int expiresInSeconds;

  const LoginChallenge({
    required this.loginChallengeId,
    required this.message,
    required this.expiresInSeconds,
  });

  factory LoginChallenge.fromJson(Map<String, dynamic> json) {
    return LoginChallenge(
      loginChallengeId: json['login_challenge_id'] as String,
      message: json['message'] as String? ?? 'Verification code sent',
      expiresInSeconds: json['expires_in_seconds'] as int? ?? 300,
    );
  }
}

class AuthSession {
  final String accessToken;
  final AppUser user;

  const AuthSession({
    required this.accessToken,
    required this.user,
  });

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    return AuthSession(
      accessToken: json['access_token'] as String,
      user: AppUser.fromJson(json['user'] as Map<String, dynamic>),
    );
  }
}

class DevEmailLog {
  final String id;
  final String recipientEmail;
  final String subject;
  final String verificationCode;
  final String challengeId;
  final String sentAt;

  const DevEmailLog({
    required this.id,
    required this.recipientEmail,
    required this.subject,
    required this.verificationCode,
    required this.challengeId,
    required this.sentAt,
  });

  factory DevEmailLog.fromJson(Map<String, dynamic> json) {
    return DevEmailLog(
      id: json['id'] as String,
      recipientEmail: json['recipient_email'] as String,
      subject: json['subject'] as String,
      verificationCode: json['verification_code'] as String,
      challengeId: json['challenge_id'] as String,
      sentAt: json['sent_at'] as String,
    );
  }
}
