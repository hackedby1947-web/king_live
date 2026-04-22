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

  Future<GameConfig> getConfig({ //game list? //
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

//Send this data over
    return GameConfig.fromJson(data['data'] as Map<String, dynamic>);
  }  // this function calls the api and gets the game list from the server. get it?

  // ── 2. Exchange code for ss_token via our server ──────────────────────────

  Future<SsTokenData> getSsToken({required String? code}) async {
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
  String? appChannel;//Off work, two hours later, lunch time?
  String? appId;
  String? userId;
  String? code;
  String? roomId;
  int? gameMode;
  int? language;
  int? gsp;
  final GameConfigConfig? gameConfig;
  final List<GameItem> games;
  //int code;

  GameConfig({
     this.appChannel,
    this.appId,
    this.userId,
    this.code,
    this.roomId,
    this.gameMode,
    this.language,
    this.gsp,
    this.gameConfig,
    required this.games,
    //this.code
  });

  factory GameConfig.fromJson(Map<String, dynamic> source) {
    return GameConfig(
      appChannel: source['appChannel'] as String,
      appId: source['appId']?.toString(),
      userId: source['userId'] as String,
      code: source['code'] as String,
      roomId: source['roomId']?.toString(),
      gameMode: source['gameMode'] as int,
      language: source['language'] as int,
      gsp: source['gsp'] as int,
      gameConfig: GameConfigConfig.fromJson(source['gameConfig']),
      games: ((source['lists'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .where((g) => (g['status'] as int? ?? 0) == 1)
        .map(GameItem.fromJson)
        .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'appChannel': appChannel,
        'appId': appId,
        'userId': userId,
        'code': code,
        'roomId': roomId,
        'gameMode': gameMode,
        'language': language,
        'gsp': gsp,
        'gameConfig': gameConfig!.toJson(),
      };
}

class  GameConfigConfig {
   int? sceneMode;
  String? currencyIcon;

  GameConfigConfig({
    this.sceneMode,
    this.currencyIcon,
  });

  factory GameConfigConfig.fromJson(Map<String, dynamic> source) {
    return GameConfigConfig(
      sceneMode: source['sceneMode'] as int,
      currencyIcon: source['currencyIcon'] as String,
    );
  }

  Map<String, dynamic> toJson() => {
        'sceneMode': sceneMode,
        'currencyIcon': currencyIcon,
      };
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
