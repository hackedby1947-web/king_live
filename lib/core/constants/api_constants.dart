class ApiConstants {
  ApiConstants._(); //How to obtain GameConfig for your service, calling this api to obtain game config, 

  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://luxliveapi.nebulaqueststudios.com/api/v1',
  );

  static const String wsUrl = String.fromEnvironment(
    'WS_URL',
    defaultValue: 'wss://luxliveapi.nebulaqueststudios.com/ws',
  );

  static const String agoraAppId = String.fromEnvironment(
    'AGORA_APP_ID',
    defaultValue: '619bc8a499a649de8148024c228b1db0',
  );

  static const String cdnUrl = String.fromEnvironment(
    'CDN_URL',
    defaultValue: 'https://d2kcubbsllg59u.cloudfront.net',
  );

  // ── Helpers ───────────────────────────────────────────────────────────────

  /// Prepend CDN base to a relative path if it doesn't already have a host.
  static String cdnPath(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path; // already absolute
    }
    return '${cdnUrl.trimRight()}/${path.trimLeft()}';
  }
}
