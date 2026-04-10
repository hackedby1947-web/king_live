import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

class GameScreen extends StatefulWidget {
  final String gameId;
  final String roomId;
  final String gameUrl;

  const GameScreen({
    super.key,
    required this.gameId,
    required this.roomId,
    required this.gameUrl,
  });

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late WebViewController _ctrl;
  bool _loading   = true;
  int  _spent     = 0;
  int  _won       = 0;

  @override
  void initState() {
    super.initState();
    _initWebView();
  }

  void _initWebView() {
    _ctrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0F0A1A))
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) => setState(() => _loading = true),
        onPageFinished: (_) => setState(() => _loading = false),
      ))
      ..addJavaScriptChannel('KingLive', onMessageReceived: _onJsMessage)
      ..loadRequest(Uri.parse(widget.gameUrl));
  }

  void _onJsMessage(JavaScriptMessage msg) {
    try {
      final data = jsonDecode(msg.message) as Map<String, dynamic>;
      switch (data['type'] as String?) {
        case 'game.bet':
          _spent += (data['amount'] as num).toInt();
          _sendToGame({'type': 'bet.accepted', 'amount': data['amount']});
        case 'game.win':
          _won += (data['amount'] as num).toInt();
        case 'game.end':
          _finish();
        case 'game.share':
          // Forward to room via RealtimeService if needed
          break;
      }
    } catch (_) {}
  }

  void _sendToGame(Map<String, dynamic> data) {
    _ctrl.runJavaScript(
      'window.dispatchEvent(new CustomEvent("kinglive",{detail:${jsonEncode(data)}}));',
    );
  }

  Future<void> _finish() async {
    if (mounted) {
      Navigator.pop(context, {'coins_spent': _spent, 'coins_won': _won});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0A1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A0A2E),
        title:           const Text('Game'),
        leading: IconButton(
          icon:     const Icon(Icons.close, color: Colors.white),
          onPressed: _finish,
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Row(
              children: [
                const Text('🪙', style: TextStyle(fontSize: 16)),
                const SizedBox(width: 4),
                Text(
                  '${_spent - _won < 0 ? '' : ''}${_won - _spent}',
                  style: const TextStyle(
                    color:      Color(0xFFFFD700),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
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
                child: CircularProgressIndicator(
                    color: Color(0xFFFFD700)),
              ),
            ),
        ],
      ),
    );
  }
}
