import 'package:flutter/foundation.dart';
import '../api/api_client.dart';
import '../constants/api_constants.dart';

/// Fetches live app config from the server on startup.
/// Access via AppConfigService.instance after init.
/// Stores Agora App ID so it can be switched from the admin panel
/// without a new app build.
class AppConfigService {
  static AppConfigService? instance;

  final ApiClient _client;

  AppConfigService({required ApiClient client}) : _client = client;

  String _agoraAppId = ApiConstants.agoraAppId; // fallback to compile-time value

  String get agoraAppId => _agoraAppId;

  static Future<void> init(ApiClient client) async {
    instance = AppConfigService(client: client);
    await instance!.fetch();
  }

  Future<void> fetch() async {
    try {
      final res = await _client.get('/app/config');
      final data = res as Map<String, dynamic>;
      final id = data['agora_app_id'] as String?;
      if (id != null && id.isNotEmpty) {
        _agoraAppId = id;
        debugPrint('[AppConfig] ✅ Agora App ID from SERVER: $id');
      }
    } catch (e) {
      debugPrint('[AppConfig] ❌ Failed to fetch config, using FALLBACK: ${ApiConstants.agoraAppId} — error: $e');
    }
  }
}