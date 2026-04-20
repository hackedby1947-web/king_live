import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';

/// BaishunGame third-party game provider integration.
/// Docs: https://mesh-channels-test.jieyou.shop/login
class GameApi {
  static const _baseUrl    = 'https://game-cn-test.jieyou.shop';
  static const _appChannel = 'kinglive';
  static const _appName    = 'kinglive_app';
  static const _appId      = '9287143082';
  static const _appKey     = 'TGjOiwnwVn51NEKpckNnzm6HIDvwh7Rc';

  final _dio = Dio(BaseOptions(
    baseUrl:          _baseUrl,
    connectTimeout:   const Duration(seconds: 10),
    receiveTimeout:   const Duration(seconds: 10),
    validateStatus:   (status) => true, // don't throw on any status code
  ))..interceptors.add(LogInterceptor(
    requestBody:  true,
    responseBody: true,
    logPrint:     (o) => print('[GameAPI] $o'),
  ));

  /// MD5 sign: md5(privateKey + uid + timestamp)
  String _sign(String uid, String timestamp) {
    final raw    = '$_appKey$uid$timestamp';
    final digest = md5.convert(utf8.encode(raw));
    return digest.toString();
  }

  /// Fetch game list + config for a user.
  /// [roomId] is optional — pass the current live room ID.
  Future<GameConfig> getConfig({
    required String userId,
    String? roomId,
  }) async {
    final timestamp = (DateTime.now().millisecondsSinceEpoch ~/ 1000).toString();
    final sign      = _sign(userId, timestamp);

    final formData = FormData.fromMap({
      'uid':         userId,
      'timestamp':   timestamp,
      'sign':        sign,
      'app_channel': _appChannel,
      'app_id':      _appId,
      'app_name':    _appName,
      if (roomId != null) 'room_id': roomId,
    });

    final res = await _dio.post(
      '/api/game/getConfig',
      data: formData,
      options: Options(
        headers: {
          'app-channel': _appChannel,
          'app-id':      _appId,
          'app-name':    _appName,
        },
      ),
    );

    if (res.data['code'] != 200) {
      throw Exception(res.data['msg'] ?? 'Game API error');
    }

    return GameConfig.fromJson(res.data['data'] as Map<String, dynamic>);
  }
}

// ── Models ────────────────────────────────────────────────────────────────────

class GameConfig {
  final String      appChannel;
  final String      appId;
  final String      userId;
  final String      code;
  final int?        roomId;
  final int         gameMode;
  final String?     currencyIcon;
  final List<Game>  games;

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
    appChannel:   j['appChannel']  as String? ?? '',
    appId:        j['appId']       as String? ?? '',
    userId:       j['userId']      as String? ?? '',
    code:         j['code']        as String? ?? '',
    roomId:       j['roomId']      as int?,
    gameMode:     j['gameMode']    as int? ?? 0,
    currencyIcon: (j['gameConfig'] as Map<String, dynamic>?)?['currencyIcon'] as String?,
    games: ((j['lists'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .where((g) => (g['status'] as int? ?? 0) == 1)
        .map(Game.fromJson)
        .toList(),
  );
}

class Game {
  final int     id;
  final String  name;
  final String  iconUrl;
  final String  gameUrl;
  final int     status;

  const Game({
    required this.id,
    required this.name,
    required this.iconUrl,
    required this.gameUrl,
    required this.status,
  });

  factory Game.fromJson(Map<String, dynamic> j) => Game(
    id:      j['id']     as int,
    name:    j['name']   as String? ?? '',
    iconUrl: j['icon']   as String? ?? '',
    gameUrl: j['url']    as String? ?? '',
    status:  j['status'] as int? ?? 1,
  );
}