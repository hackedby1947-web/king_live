import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/api/game_api.dart';

// ── Games Sheet ───────────────────────────────────────────────────────────────

class GamesSheet extends StatefulWidget {
  final String userId;
  final String? roomId;

  const GamesSheet({
    super.key,
    required this.userId,
    this.roomId,
  });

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
      final config = await _api.getConfig(
        userId: widget.userId,
        roomId: widget.roomId,
      );
      setState(() { _config = config; _loading = false; });
    } catch (e) {
      setState(() { _error = e.toString(); _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.55,
      decoration: const BoxDecoration(
        color:        Color(0xFF1A0A2E),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          // Handle
          Container(
            width: 40, height: 4,
            margin: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
                color: Colors.white24, borderRadius: BorderRadius.circular(2)),
          ),

          // Title
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text('🎮', style: TextStyle(fontSize: 20)),
                SizedBox(width: 8),
                Text('Games',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Divider(color: Colors.white12),

          // Content
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
          child: CircularProgressIndicator(color: Color(0xFFFFD700)));
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.white38, size: 40),
            const SizedBox(height: 8),
            const Text('Could not load games',
                style: TextStyle(color: Colors.white54, fontSize: 14)),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                _error ?? '',
                style: const TextStyle(color: Colors.white24, fontSize: 10),
                textAlign: TextAlign.center,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      );
    }

    final games = _config?.games ?? [];

    if (games.isEmpty) {
      return const Center(
          child: Text('No games available',
              style: TextStyle(color: Colors.white38, fontSize: 14)));
    }

    return GridView.builder(
      padding:     const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount:   3,
        crossAxisSpacing: 12,
        mainAxisSpacing:  12,
        childAspectRatio: 0.85,
      ),
      itemCount:   games.length,
      itemBuilder: (_, i) => _GameTile(
        game:   games[i],
        onTap:  () {
          Navigator.pop(context);
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => GameWebViewScreen(
                game:   games[i],
                config: _config!,
              ),
            ),
          );
        },
      ),
    );
  }
}

// ── Game Tile ─────────────────────────────────────────────────────────────────

class _GameTile extends StatelessWidget {
  final Game         game;
  final VoidCallback onTap;
  const _GameTile({required this.game, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: const Color(0xFF2D1B4E),
                boxShadow: [
                  BoxShadow(
                    color:         const Color(0xFF6C3483).withOpacity(0.3),
                    blurRadius:    8,
                    offset:        const Offset(0, 2),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: game.iconUrl.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: game.iconUrl,
                        fit:      BoxFit.cover,
                        errorWidget: (_, __, ___) => const Icon(
                            Icons.games, color: Color(0xFF9B59B6), size: 40),
                      )
                    : const Icon(
                        Icons.games, color: Color(0xFF9B59B6), size: 40),
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            game.name,
            style: const TextStyle(
                color: Colors.white70, fontSize: 11),
            textAlign: TextAlign.center,
            maxLines:  1,
            overflow:  TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

// ── Game WebView Screen ───────────────────────────────────────────────────────

class GameWebViewScreen extends StatefulWidget {
  final Game       game;
  final GameConfig config;

  const GameWebViewScreen({
    super.key,
    required this.game,
    required this.config,
  });

  @override
  State<GameWebViewScreen> createState() => _GameWebViewScreenState();
}

class _GameWebViewScreenState extends State<GameWebViewScreen> {
  late final WebViewController _ctrl;
  bool _loading = true;

  @override
  void initState() {
    super.initState();

    // Build game URL with auth params appended
    final uri = Uri.parse(widget.game.gameUrl).replace(
      queryParameters: {
        ...Uri.parse(widget.game.gameUrl).queryParameters,
        'code':       widget.config.code,
        'userId':     widget.config.userId,
        'appId':      widget.config.appId,
        'appChannel': widget.config.appChannel,
        if (widget.config.roomId != null)
          'roomId': widget.config.roomId.toString(),
      },
    );

    _ctrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0F0A1A))
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted:  (_) => setState(() => _loading = true),
        onPageFinished: (_) => setState(() => _loading = false),
        onWebResourceError: (err) {
          setState(() => _loading = false);
        },
      ))
      ..loadRequest(uri);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0A1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A0A2E),
        foregroundColor: Colors.white,
        title: Text(widget.game.name,
            style: const TextStyle(fontSize: 16)),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon:    const Icon(Icons.refresh),
            onPressed: () => _ctrl.reload(),
          ),
        ],
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _ctrl),
          if (_loading)
            Container(
              color: const Color(0xFF0F0A1A),
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('🎮', style: TextStyle(fontSize: 48)),
                    SizedBox(height: 16),
                    CircularProgressIndicator(
                        color: Color(0xFFFFD700)),
                    SizedBox(height: 12),
                    Text('Loading game…',
                        style: TextStyle(
                            color: Colors.white54, fontSize: 14)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}