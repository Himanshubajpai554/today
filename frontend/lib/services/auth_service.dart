import '../models/auth_models.dart';
import '../models/user.dart';
import 'api_client.dart';

class AuthService {
  final ApiClient client;

  const AuthService(this.client);

  Future<List<AppUser>> seedUsers() async {
    final data = await client.post('/seed/users') as Map<String, dynamic>;
    final users = (data['users'] as List<dynamic>? ?? [])
        .map((e) => AppUser.fromJson(e as Map<String, dynamic>))
        .toList();
    return users;
  }

  Future<LoginChallenge> login({
    required String email,
    required String password,
  }) async {
    final data = await client.post(
      '/auth/login',
      body: {
        'email': email.trim(),
        'password': password,
      },
    ) as Map<String, dynamic>;
    return LoginChallenge.fromJson(data);
  }

  Future<DevEmailLog> fetchLatestDevEmail({String? email}) async {
    final data = await client.get(
      '/dev/email-logs/latest',
      queryParams: email != null && email.trim().isNotEmpty
          ? {'email': email.trim()}
          : null,
    ) as Map<String, dynamic>;
    return DevEmailLog.fromJson(data);
  }

  Future<AuthSession> verifyTwoFactor({
    required String challengeId,
    required String code,
  }) async {
    final data = await client.post(
      '/auth/verify-2fa',
      body: {
        'login_challenge_id': challengeId,
        'code': code.trim(),
      },
    ) as Map<String, dynamic>;
    return AuthSession.fromJson(data);
  }
}
