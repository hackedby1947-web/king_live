import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';

import 'api_client.dart';
import '../di/injection.dart';

/// BaishunGame integration.
/// Flutter calls OUR Laravel server for everything.
/// Our server handles BaishunGame communication.
///
/// Sign for getConfig: md5(APP_CHANNEL_KEY + uid + timestamp)
class GameApi {
  static const _appChannelKey = 'TGjOiwnwVn51NEKpckNnzm6HIDvwh7Rc';
  static const appIdStatic    = '9287143082';

  ApiClient get _client => getIt<ApiClient>();

  // ── Sign for our server (getConfig) ──────────────────────────────────────
  // md5(APP_CHANNEL_KEY + uid + timestamp)

  String _sign(String uid, String timestamp) =>
      md5.convert(utf8.encode('$_appChannelKey$uid$timestamp')).toString();

  // ── 1. Get config + game list from our server ─────────────────────────────

  Future<GameConfig> getConfig({
    required String userId,
    String? roomId,
  }) async {
    final timestamp = (DateTime.now().millisecondsSinceEpoch ~/ 1000).toString();
    final sign      = _sign(userId, timestamp);

    final res = await _client.get('/game/config', params: {
      'uid':       userId,
      'timestamp': timestamp,
      'sign':      sign,
      if (roomId != null) 'room_id': roomId,
    });

    final data = res as Map<String, dynamic>;
    if ((data['code'] as int? ?? -1) != 200) {
      throw Exception(data['msg'] ?? 'getConfig failed');
    }

    return GameConfig.fromJson(data['data'] as Map<String, dynamic>);
  }

  // ── 2. Exchange code for ss_token via our server ──────────────────────────

  Future<SsTokenData> getSsToken({required String code}) async {
    final res = await _client.get('/game/sstoken', params: {'code': code});
    return SsTokenData.fromJson(res as Map<String, dynamic>);
  }

  // ── 3. Update ss_token via our server ────────────────────────────────────

  Future<SsTokenData> updateSsToken(String ssToken) async {
    final res = await _client.post('/game/update-sstoken',
        data: {'ss_token': ssToken});
    return SsTokenData.fromJson(res as Map<String, dynamic>);
  }
}

// ── Models ────────────────────────────────────────────────────────────────────

class GameConfig {
  final String       appChannel;
  final String       appId;
  final String       userId;
  final String       code;
  final int?         roomId;
  final int          gameMode;
  final String?      currencyIcon;
  final List<GameItem> games;

  const GameConfig({
    required this.appChannel,
    required this.appId,
    required this.userId,
    required this.code,
    this.roomId,
    required this.gameMode,
    this.currencyIcon,
    required this.games,
  });

  factory GameConfig.fromJson(Map<String, dynamic> j) => GameConfig(
    appChannel:  j['appChannel']  as String? ?? '',
    appId:       j['appId']       as String? ?? '',
    userId:      j['userId']      as String? ?? '',
    code:        j['code']        as String? ?? '',
    roomId:      j['roomId']      as int?,
    gameMode:    j['gameMode']    as int? ?? 2,
    currencyIcon: (j['gameConfig'] as Map<String, dynamic>?)?['currencyIcon'] as String?,
    games: ((j['lists'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .where((g) => (g['status'] as int? ?? 0) == 1)
        .map(GameItem.fromJson)
        .toList(),
  );
}

class GameItem {
  final int    id;
  final String name;
  final String iconUrl;
  final String gameUrl;
  final int    status;

  const GameItem({
    required this.id,
    required this.name,
    required this.iconUrl,
    required this.gameUrl,
    required this.status,
  });

  factory GameItem.fromJson(Map<String, dynamic> j) => GameItem(
    id:      j['id']     as int,
    name:    j['name']   as String? ?? '',
    iconUrl: j['icon']   as String? ?? '',
    gameUrl: j['url']    as String? ?? '',
    status:  j['status'] as int? ?? 1,
  );
}

class SsTokenData {
  final String ssToken;
  final int    expireDate;

  const SsTokenData({required this.ssToken, required this.expireDate});

  factory SsTokenData.fromJson(Map<String, dynamic> j) => SsTokenData(
    ssToken:    j['ss_token']    as String? ?? '',
    expireDate: j['expire_date'] as int?    ?? 0,
  );

  bool get isExpired =>
      expireDate > 0 &&
      DateTime.now().millisecondsSinceEpoch > expireDate;
}
