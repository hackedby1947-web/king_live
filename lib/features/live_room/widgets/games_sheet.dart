import 'dart:convert';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../../../core/api/game_api.dart';

class GamesSheet extends StatefulWidget { //run game. ? should i take build?
  final String  userId;
  final String? roomId;

  const GamesSheet({super.key, required this.userId, this.roomId});

  static void show(BuildContext context, {
    required String userId,
    String? roomId,
  }) {
    showModalBottomSheet(
      context:            context,
      isScrollControlled: true,
      backgroundColor:    Colors.transparent,
      builder: (_) => GamesSheet(userId: userId, roomId: roomId),
    );
  }

  @override
  State<GamesSheet> createState() => _GamesSheetState();
}

class _GamesSheetState extends State<GamesSheet> {
  final _api      = GameApi();
  GameConfig?     _config;
  SsTokenData?    _ssToken;
  bool            _loading = true;
  String?         _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      // getConfig returns both game list AND code in one call
      final config = await _api.getConfig(
        userId: widget.userId,
        roomId: widget.roomId,
      );

      // Exchange code for ss_token immediately
      SsTokenData? token;
      try {
        token = await _api.getSsToken(code: config.code);
      } catch (e) {
        print('[Games] ss_token fetch failed: $e');
      }

      setState(() {
        _config  = config;
        _ssToken = token;
        _loading = false;
      });
    } catch (e) {
      setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<SsTokenData> _getValidSsToken() async {
    // If we already have a valid token, use it directly
    if (_ssToken != null && !_ssToken!.isExpired) return _ssToken!;

    // Use the existing code from config — don't re-call getConfig
    // (re-calling getConfig generates a new code, invalidating the old one)
    if (_config?.code != null) {
      try {
        final token = await _api.getSsToken(code: _config!.code);
        setState(() => _ssToken = token);
        return token;
      } catch (_) {}
    }

    // Only as last resort — re-fetch config entirely
    final config = await _api.getConfig(
      userId: widget.userId,
      roomId: widget.roomId,
    );
    final token = await _api.getSsToken(code: config.code);
    setState(() { _config = config; _ssToken = token; });
    return token;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.55,
      decoration: const BoxDecoration(
        color:        Color(0xFF1A0A2E),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(children: [
        Container(
          width: 40, height: 4,
          margin: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
              color: Colors.white24, borderRadius: BorderRadius.circular(2)),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Text('🎮', style: TextStyle(fontSize: 20)),
            SizedBox(width: 8),
            Text('Games', style: TextStyle(
                color: Colors.white, fontSize: 18,
                fontWeight: FontWeight.bold)),
          ]),
        ),
        const SizedBox(height: 8),
        const Divider(color: Colors.white12),
        Expanded(child: _buildBody()),
      ]),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
          child: CircularProgressIndicator(color: Color(0xFFFFD700)));
    }
    if (_error != null) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.error_outline, color: Colors.white38, size: 40),
        const SizedBox(height: 8),
        const Text('Could not load games',
            style: TextStyle(color: Colors.white54, fontSize: 14)),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(_error!,
              style: const TextStyle(color: Colors.white24, fontSize: 10),
              textAlign: TextAlign.center, maxLines: 3,
              overflow: TextOverflow.ellipsis),
        ),
        const SizedBox(height: 12),
        ElevatedButton(onPressed: _load, child: const Text('Retry')),
      ]));
    }

    final games = _config?.games ?? [];
    if (games.isEmpty) {
      return const Center(child: Text('No games available',
          style: TextStyle(color: Colors.white38, fontSize: 14)));
    }

    return GridView.builder(
      padding:     const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount:   3,
        crossAxisSpacing: 12,
        mainAxisSpacing:  12,
        childAspectRatio: 0.82,
      ),
      itemCount:   games.length,
      itemBuilder: (_, i) => _GameTile(
        game:  games[i],
        onTap: () {
          Navigator.pop(context);
          _openGame(context, games[i],_config);
        },
      ),
    );
  }

  void _openGame(BuildContext context, GameItem game, GameConfig? config) {
    showModalBottomSheet(
      context:            context,
      isScrollControlled: true,
      backgroundColor:    Colors.transparent,
      enableDrag:         true,
      builder: (_) => GameWebViewSheet(
        game:   game,
        userId: widget.userId,
        roomId: widget.roomId,
        appId:  GameApi.appIdStatic, 
        gameConfig: config, //config, that is why it asking to initialize while calling the constructor, pass the config here
      ),
    );
  }
}

// ── Game Tile ─────────────────────────────────────────────────────────────────

class _GameTile extends StatelessWidget {
  final GameItem     game;
  final VoidCallback onTap;
  const _GameTile({required this.game, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Column(children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: const Color(0xFF2D1B4E),
                boxShadow: [BoxShadow(
                  color:      const Color(0xFF6C3483).withOpacity(0.3),
                  blurRadius: 8, offset: const Offset(0, 2),
                )],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: game.iconUrl.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl:    game.iconUrl,
                        fit:         BoxFit.cover,
                        errorWidget: (_, __, ___) => const Icon(
                            Icons.games, color: Color(0xFF9B59B6), size: 40),
                      )
                    : const Icon(
                        Icons.games, color: Color(0xFF9B59B6), size: 40),
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(game.name,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
              textAlign: TextAlign.center,
              maxLines: 1, overflow: TextOverflow.ellipsis),
        ]),
      );
}

// ── Game WebView ──────────────────────────────────────────────────────────────

class GameWebViewSheet extends StatefulWidget {
  final GameItem game;
  final String   userId;
  final String?  roomId;
  final String   appId;
  final GameConfig? gameConfig; //api?

  const GameWebViewSheet({
    super.key,
    required this.game,
    required this.userId,
    required this.appId,
    required this.gameConfig, //you passed gameconfig paramenter here // broken // game loaded , but error code 1018
    this.roomId, //copy send sootalk, 
  });

  @override
  State<GameWebViewSheet> createState() => _GameWebViewSheetState();
}

class _GameWebViewSheetState extends State<GameWebViewSheet> {
  late final WebViewController _ctrl;
  bool _loading = true;

  @override
  void initState() {
    super.initState();

    final base = Uri.parse(widget.game.gameUrl);
    final uri  = base.replace(queryParameters: {
      ...base.queryParameters,
      'app_id':  widget.appId,
      'user_id': widget.userId,
      if (widget.roomId != null) 'room_id': widget.roomId!,
    });
    print(uri.toString());
    _ctrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0F0A1A))
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted:  (_) => setState(() => _loading = true),
        onPageFinished: (_) => setState(() => _loading = false),
      ))
      ..loadRequest(uri);

      EventChannel eventChannelPlugin = const EventChannel('baishunChannel');
      eventChannelPlugin.receiveBroadcastStream().listen((event) {
        final obj = json.decode(event);
        String jsFunName = obj['jsCallback'];

        if (jsFunName.contains('getConfig')) {
          print("BSGAME 游戏调⽤getConfig main.dart");

          if (widget.gameConfig != null) {
            final jsonData = jsonEncode(widget.gameConfig!.toJson());
            final jsUrl = "$jsFunName($jsonData)";

            print("JS CALL => $jsUrl"); // debug
            _ctrl.runJavaScript(jsUrl);
          } else {
            print("⚠️ gameConfig is null");
          }
        }
      });
  }

  @override
  Widget build(BuildContext context) {
    final sheetH = MediaQuery.of(context).size.height * 0.62;

    return Container(
      height: sheetH,
      decoration: const BoxDecoration(
        color:        Color(0xFF0F0A1A),
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: Column(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(children: [
            Container(width: 40, height: 4,
                decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2))),
            const Spacer(),
            Text(widget.game.name,
                style: const TextStyle(color: Colors.white, fontSize: 14,
                    fontWeight: FontWeight.bold)),
            const Spacer(),
            Row(children: [
              IconButton(
                icon: const Icon(Icons.refresh, color: Colors.white54, size: 18),
                onPressed: () => _ctrl.reload(),
                padding: EdgeInsets.zero, constraints: const BoxConstraints()),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.white54, size: 18),
                onPressed: () => Navigator.pop(context),
                padding: EdgeInsets.zero, constraints: const BoxConstraints()),
            ]),
          ]),
        ),
        const Divider(color: Colors.white12, height: 1),
        Expanded(child: Stack(children: [
          WebViewWidget(controller: _ctrl),
          if (_loading)
            Container(
              color: const Color(0xFF0F0A1A),
              child: const Center(child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('🎮', style: TextStyle(fontSize: 40)),
                  SizedBox(height: 12),
                  CircularProgressIndicator(color: Color(0xFFFFD700)),
                  SizedBox(height: 10),
                  Text('Loading game…',
                      style: TextStyle(color: Colors.white54, fontSize: 13)),
                ],
              )),
            ),
        ])),
      ]),
    );
  }
}