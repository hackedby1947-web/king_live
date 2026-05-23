import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/models/pk_session.dart';
import '../../../core/services/agora_service.dart';

class PkVideoLayer extends StatefulWidget {
  final PkSession    session;
  final AgoraService agora;
  final String       channelId;
  final String?      opponentChannelId;
  final String?      opponentToken;
  final bool         isHost;
  final int          localUid;
  final int          opponentUid;

  const PkVideoLayer({
    super.key,
    required this.session,
    required this.agora,
    required this.channelId,
    required this.isHost,
    required this.localUid,
    required this.opponentUid,
    this.opponentChannelId,
    this.opponentToken,
  });

  @override
  State<PkVideoLayer> createState() => _PkVideoLayerState();
}

class _PkVideoLayerState extends State<PkVideoLayer> {
  late Timer _timer;
  int _remaining = 0;

  @override
  void initState() {
    super.initState();
    _remaining = widget.session.remainingSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() { if (_remaining > 0) _remaining--; });
    });
  }

  @override
  void didUpdateWidget(PkVideoLayer old) {
    super.didUpdateWidget(old);
    if (widget.session.remainingSeconds != old.session.remainingSeconds &&
        widget.session.remainingSeconds > 0) {
      _remaining = widget.session.remainingSeconds;
    }
  }

  @override
  void dispose() { _timer.cancel(); super.dispose(); }

  String _fmt(int s) =>
      '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final session   = widget.session;
    final isEnded   = session.winnerRoomId != null;
    final total     = session.scoreA + session.scoreB;
    final aRatio    = total == 0 ? 0.5 : (session.scoreA / total).clamp(0.0, 1.0);
    final topPad    = MediaQuery.of(context).padding.top + 56.0;
    final screenH   = MediaQuery.of(context).size.height;

    // Video boxes take top 52% of screen (below top bar)
    final videoH    = (screenH - topPad) * 0.52;
    // Gifter section below videos
    const gifterH   = 72.0;

    return Container(
      color: const Color(0xFF0A0515),
      child: Stack(
        fit: StackFit.expand,
        children: [

          // ── Two video boxes ───────────────────────────────────────────────
          Positioned(
            top:   topPad,
            left:  0,
            right: 0,
            height: videoH,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _VideoBox(
                    label:    session.roomAName,
                    avatar:   session.roomAAvatar,
                    score:    session.scoreA,
                    color:    const Color(0xFFFFD700),
                    isWinner: isEnded && session.winnerRoomId == session.roomAId,
                    isLoser:  isEnded && session.winnerRoomId != session.roomAId,
                    video:    _videoForUid(session.roomAAgoraUid,
                        isOpponent: session.roomAAgoraUid == widget.opponentUid),
                  ),
                ),
                // No gap — thin divider only
                Container(width: 2, color: Colors.black),
                Expanded(
                  child: _VideoBox(
                    label:    session.roomBName,
                    avatar:   session.roomBAvatar,
                    score:    session.scoreB,
                    color:    const Color(0xFF3498DB),
                    isWinner: isEnded && session.winnerRoomId == session.roomBId,
                    isLoser:  isEnded && session.winnerRoomId != session.roomBId,
                    video:    _videoForUid(session.roomBAgoraUid,
                        isOpponent: session.roomBAgoraUid == widget.opponentUid),
                  ),
                ),
              ],
            ),
          ),

          // ── Top 3 gifters row — directly below video boxes ────────────────
          Positioned(
            top:   topPad + videoH,
            left:  0,
            right: 0,
            height: gifterH,
            child: Row(
              children: [
                // Left side gifters
                Expanded(
                  child: _GiftersRow(
                    gifters: session.topGiftersA,
                    color:   const Color(0xFFFFD700),
                  ),
                ),
                Container(width: 2, color: Colors.black),
                // Right side gifters
                Expanded(
                  child: _GiftersRow(
                    gifters: session.topGiftersB,
                    color:   const Color(0xFF3498DB),
                  ),
                ),
              ],
            ),
          ),

          // ── Centre timer + score bar (over the divider) ───────────────────
          Positioned(
            top:  topPad + 12,
            left: 0, right: 0,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [Color(0xFFE74C3C), Color(0xFF9B59B6)]),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withOpacity(0.5),
                            blurRadius: 10),
                      ],
                    ),
                    child: Text(
                      isEnded ? 'FINISHED' : '⚔  ${_fmt(_remaining)}  ⚔',
                      style: const TextStyle(
                        color:         Colors.white,
                        fontWeight:    FontWeight.w400,
                        fontSize:      13,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 60),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: Row(
                        children: [
                          Expanded(
                            flex: (aRatio * 100).round().clamp(1, 99),
                            child: Container(
                              height: 5,
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(colors: [
                                  Color(0xFFFFD700), Color(0xFFE74C3C)]),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: ((1 - aRatio) * 100).round().clamp(1, 99),
                            child: Container(
                              height: 5,
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(colors: [
                                  Color(0xFF3498DB), Color(0xFF9B59B6)]),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Winner overlay ────────────────────────────────────────────────
          if (isEnded)
            Positioned(
              top: topPad, left: 0, right: 0,
              height: videoH + gifterH,
              child: _WinnerOverlay(session: session),
            ),
        ],
      ),
    );
  }

  Widget? _videoForUid(int agoraUid, {bool isOpponent = false}) {
    if (!widget.agora.isInitialized) return null;
    if (agoraUid == widget.localUid && widget.isHost) {
      return widget.agora.localVideoView();
    }
    if (isOpponent) {
      if (!widget.agora.pkEngineActive) {
        return Container(
          color: Colors.black,
          child: const Center(
            child: CircularProgressIndicator(
                color: Color(0xFF9B59B6), strokeWidth: 2)),
        );
      }
      return widget.agora.pkRemoteVideoView(agoraUid);
    }
    if (widget.channelId.isNotEmpty && agoraUid != 0) {
      return widget.agora.remoteVideoView(agoraUid, widget.channelId);
    }
    return null;
  }
}

// ── Gifters Row ───────────────────────────────────────────────────────────────

class _GiftersRow extends StatelessWidget {
  final List<PkGifter> gifters;
  final Color          color;

  const _GiftersRow({required this.gifters, required this.color});

  String _fmtCoins(int n) {
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF0D0620),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: List.generate(3, (i) {
          if (i >= gifters.length) {
            // Empty slot
            return SizedBox(
              width: 50,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 32, height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.05),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Center(
                    child: Text('${i + 1}',
                        style: const TextStyle(
                            color: Colors.white24, fontSize: 11)),
                  ),
                ),
                const SizedBox(height: 3),
                const Text('—',
                    style: TextStyle(color: Colors.white24, fontSize: 9)),
              ]),
            );
          }

          final g = gifters[i];
          final medals = ['🥇', '🥈', '🥉'];

          return SizedBox(
            width: 50,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Stack(clipBehavior: Clip.none, children: [
                Container(
                  width: 32, height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: color.withOpacity(0.6), width: 1.5),
                  ),
                  child: ClipOval(
                    child: g.avatar.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl:    g.avatar,
                            fit:         BoxFit.cover,
                            errorWidget: (_, __, ___) => _placeholder(g),
                          )
                        : _placeholder(g),
                  ),
                ),
                Positioned(
                  bottom: -2, right: -4,
                  child: Text(medals[i],
                      style: const TextStyle(fontSize: 10)),
                ),
              ]),
              const SizedBox(height: 4),
              Text(
                '🪙${_fmtCoins(g.coins)}',
                style: TextStyle(
                    color:      color,
                    fontSize:   8,
                    fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            ]),
          );
        }),
      ),
    );
  }

  Widget _placeholder(PkGifter g) => Container(
    color: const Color(0xFF2D1B4E),
    child: Center(
      child: Text(
        g.username.isNotEmpty ? g.username[0].toUpperCase() : '?',
        style: const TextStyle(color: Colors.white, fontSize: 12),
      ),
    ),
  );
}

// ── Video Box ─────────────────────────────────────────────────────────────────

class _VideoBox extends StatelessWidget {
  final String  label;
  final String  avatar;
  final int     score;
  final Color   color;
  final bool    isWinner;
  final bool    isLoser;
  final Widget? video;

  const _VideoBox({
    required this.label,
    required this.avatar,
    required this.score,
    required this.color,
    required this.isWinner,
    required this.isLoser,
    this.video,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFF1A0A2E),
        border: Border.all(
          color: isWinner ? color : Colors.transparent,
          width: isWinner ? 2 : 0,
        ),
      ),
      child: Stack(fit: StackFit.expand, children: [
        video ?? _AvatarFallback(label: label, avatar: avatar),

        if (isLoser) Container(color: Colors.black.withOpacity(0.4)),

        // Bottom label + score
        Positioned(
          bottom: 0, left: 0, right: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin:  Alignment.topCenter,
                end:    Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.black.withOpacity(0.85)],
              ),
            ),
            child: Row(children: [
              Expanded(
                child: Text(label,
                    style: const TextStyle(color: Colors.white,
                        fontWeight: FontWeight.bold, fontSize: 11,
                        shadows: [Shadow(color: Colors.black, blurRadius: 3)]),
                    overflow: TextOverflow.ellipsis),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color:        color.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                  border:       Border.all(color: color.withOpacity(0.5)),
                ),
                child: Text('🪙 $score',
                    style: TextStyle(color: color,
                        fontWeight: FontWeight.bold, fontSize: 10)),
              ),
            ]),
          ),
        ),

        if (isWinner)
          const Positioned(
            top: 8, left: 0, right: 0,
            child: Center(
              child: Text('🏆', style: TextStyle(fontSize: 20)),
            ),
          ),
      ]),
    );
  }
}

class _AvatarFallback extends StatelessWidget {
  final String label;
  final String avatar;
  const _AvatarFallback({required this.label, required this.avatar});

  @override
  Widget build(BuildContext context) => Container(
    color: const Color(0xFF1A0A2E),
    child: Center(
      child: CircleAvatar(
        radius:          28,
        backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
        backgroundColor: const Color(0xFF2D1B4E),
        child: avatar.isEmpty
            ? Text(label.isNotEmpty ? label[0].toUpperCase() : '?',
                style: const TextStyle(color: Colors.white, fontSize: 20))
            : null,
      ),
    ),
  );
}

// ── Winner overlay ────────────────────────────────────────────────────────────

class _WinnerOverlay extends StatelessWidget {
  final PkSession session;
  const _WinnerOverlay({required this.session});

  @override
  Widget build(BuildContext context) {
    final isRoomAWinner = session.winnerRoomId == session.roomAId;
    final winnerName    = isRoomAWinner ? session.roomAName : session.roomBName;

    return Container(
      color: Colors.black.withOpacity(0.8),
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('🏆', style: TextStyle(fontSize: 56)),
          const SizedBox(height: 8),
          const Text('WINNER', style: TextStyle(
            color: Color(0xFFFFD700), fontSize: 28,
            fontWeight: FontWeight.w400, letterSpacing: 4)),
          const SizedBox(height: 6),
          Text(winnerName, style: const TextStyle(
              color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _ScorePill(name: session.roomAName, score: session.scoreA,
                color: const Color(0xFFFFD700), isWinner: isRoomAWinner),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 14),
                child: Text('VS', style: TextStyle(color: Colors.white38, fontSize: 13))),
            _ScorePill(name: session.roomBName, score: session.scoreB,
                color: const Color(0xFF3498DB), isWinner: !isRoomAWinner),
          ]),
        ]),
      ),
    );
  }
}

class _ScorePill extends StatelessWidget {
  final String name; final int score; final Color color; final bool isWinner;
  const _ScorePill({required this.name, required this.score,
      required this.color, required this.isWinner});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(
      color:        color.withOpacity(0.15),
      borderRadius: BorderRadius.circular(10),
      border:       Border.all(color: isWinner ? color : Colors.white24,
          width: isWinner ? 2 : 1),
    ),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Text(name, style: TextStyle(color: isWinner ? color : Colors.white54,
          fontWeight: FontWeight.bold, fontSize: 11)),
      const SizedBox(height: 2),
      Text('🪙 $score', style: TextStyle(color: isWinner ? color : Colors.white38,
          fontSize: 13, fontWeight: FontWeight.bold)),
    ]),
  );
}