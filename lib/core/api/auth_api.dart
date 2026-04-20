import '../models/app_user.dart';
import 'api_client.dart';

class AuthResult {
  final AppUser user;
  final String  token;
  const AuthResult({required this.user, required this.token});
}

class AuthApi {
  final ApiClient _client;
  AuthApi({required ApiClient client}) : _client = client;

  // ── Auth ──────────────────────────────────────────────────────────────────

  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final res = await _client.post(
      '/auth/login',
      data: {'email': email, 'password': password},
    ) as Map<String, dynamic>;
    return AuthResult(
      user:  AppUser.fromJson(res['user'] as Map<String, dynamic>),
      token: res['token'] as String,
    );
  }

  Future<AuthResult> register({
    required String username,
    required String email,
    required String password,
  }) async {
    final res = await _client.post(
      '/auth/register',
      data: {'username': username, 'email': email, 'password': password},
    ) as Map<String, dynamic>;
    return AuthResult(
      user:  AppUser.fromJson(res['user'] as Map<String, dynamic>),
      token: res['token'] as String,
    );
  }

  /// Returns raw maps so caller gets is_following field
  Future<List<Map<String, dynamic>>> getFollowers(String userId) async {
    final res = await _client.get('/users/$userId/followers');
    final list = res is List ? res : (res as Map)['data'] as List? ?? [];
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<List<Map<String, dynamic>>> getFollowing(String userId) async {
    final res = await _client.get('/users/$userId/following');
    final list = res is List ? res : (res as Map)['data'] as List? ?? [];
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> sendOtp(String phone) async {
    await _client.post('/auth/otp/send', data: {'phone': phone});
  }

  Future<AuthResult> verifyOtp({
    required String phone,
    required String code,
  }) async {
    final res = await _client.post(
      '/auth/otp/verify',
      data: {'phone': phone, 'code': code},
    ) as Map<String, dynamic>;
    return AuthResult(
      user:  AppUser.fromJson(res['user'] as Map<String, dynamic>),
      token: res['token'] as String,
    );
  }

  Future<AppUser> me() async {
    final res = await _client.get('/auth/me') as Map<String, dynamic>;
    return AppUser.fromJson(res);
  }

  Future<AuthResult> googleLogin({
    required String idToken,
    required String googleId,
    String? email,
    String? displayName,
    String? avatarUrl,
  }) async {
    final res = await _client.post('/auth/google', data: {
      'id_token':     idToken,
      'google_id':    googleId,
      'email':        email,
      'display_name': displayName,
      'avatar_url':   avatarUrl,
    }) as Map<String, dynamic>;

    final token = res['token'] as String;
    final user  = AppUser.fromJson(res['user'] as Map<String, dynamic>);
    return AuthResult(token: token, user: user);
  }

  Future<void> logout() => _client.post('/auth/logout');

  // ── Profile ───────────────────────────────────────────────────────────────

  Future<AppUser> getUser(String userId) async {
    final res = await _client.get('/users/$userId') as Map<String, dynamic>;
    return AppUser.fromJson(res);
  }

  Future<AppUser> updateProfile(Map<String, dynamic> data) async {
    final res = await _client.put('/auth/profile', data: data)
        as Map<String, dynamic>;
    return AppUser.fromJson(res);
  }

  Future<void> updateDeviceToken(String token) async {
    await _client.post('/auth/device-token', data: {'device_token': token});
  }

  Future<List<dynamic>> getMyBannedUsers() async {
    final res = await _client.get('/users/my-bans');
    return res is List ? res : [];
  }

  Future<void> unbanUser(String userId) async {
    await _client.delete('/users/$userId/unban');
  }

  Future<List<dynamic>> getUserRooms(String userId) async {
    final res = await _client.get('/users/$userId/rooms');
    return res is List ? res : (res as Map)['data'] as List? ?? [];
  }

  Future<void> followUser(String userId) async {
    await _client.post('/users/$userId/follow');
  }

  Future<void> unfollowUser(String userId) async {
    await _client.delete('/users/$userId/follow');
  }

}
