import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/models/pk_session.dart';
import '../../../core/services/agora_service.dart';

/// PK battle split screen.
/// Both halves are boxed with padding from top (top bar) and bottom (controls).
/// Left = challenger (room A), Right = target (room B).
class PkVideoLayer extends StatefulWidget {
  final PkSession    session;
  final AgoraService agora;
  final String       channelId;          // current room's channel (own stream)
  final String?      opponentChannelId;  // opponent's room channel
  final String?      opponentToken;      // token to subscribe to opponent
  final bool         isHost;
  final int          localUid;           // current user's Agora UID
  final int          opponentUid;        // opponent host's Agora UID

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
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  String _fmt(int s) =>
      '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final session    = widget.session;
    final isEnded    = session.winnerRoomId != null;
    final total      = session.scoreA + session.scoreB;
    final aRatio     = total == 0 ? 0.5 : (session.scoreA / total).clamp(0.0, 1.0);
    final topPad     = MediaQuery.of(context).padding.top + 56.0;
    final bottomPad  = 130.0;

    return Container(
      color: const Color(0xFF0A0515),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // ── Two video boxes — full width, no gaps, equal height ─────────
          Positioned(
            top:    topPad,
            bottom: bottomPad,
            left:   0,
            right:  0,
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
                // Thin divider only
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

          // ── Center timer + score bar ──────────────────────────────────────
          Positioned(
            top:  topPad + 18,
            left: 0, right: 0,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 5),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [Color(0xFFE74C3C), Color(0xFF9B59B6)]),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                            color:      Colors.black.withOpacity(0.5),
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
          if (isEnded) _WinnerOverlay(session: session),
        ],
      ),
    );
  }

  /// Left side (my room host): use main channel
  /// Right side (opponent): use opponent's channel
  Widget? _videoForUid(int agoraUid, {bool isOpponent = false}) {
    if (!widget.agora.isInitialized) return null;
    if (agoraUid == widget.localUid) return widget.agora.localVideoView();

    // Opponent stream — use second Agora engine (only if ready)
    if (isOpponent) {
      if (!widget.agora.pkEngineActive) {
        // Engine not ready yet — show loading placeholder
        return Container(
          color: Colors.black,
          child: const Center(
            child: CircularProgressIndicator(
              color: Color(0xFF9B59B6), strokeWidth: 2),
          ),
        );
      }
      return widget.agora.pkRemoteVideoView(agoraUid);
    }

    // Own room remote stream (e.g. host seen from viewer side)
    if (widget.channelId.isNotEmpty) {
      return widget.agora.remoteVideoView(agoraUid, widget.channelId);
    }
    return null;
  }
}

// ── Video box ─────────────────────────────────────────────────────────────────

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
      decoration: BoxDecoration(
        color:        const Color(0xFF1A0A2E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isWinner ? color : isLoser ? Colors.white12 : Colors.white24,
          width: isWinner ? 2.0 : 1.0,
        ),
        boxShadow: isWinner
            ? [BoxShadow(color: color.withOpacity(0.3), blurRadius: 12)]
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Video or fallback avatar
          video ?? _AvatarFallback(label: label, avatar: avatar),

          // Loser dim
          if (isLoser) Container(color: Colors.black.withOpacity(0.5)),

          // Bottom label + score
          Positioned(
            bottom: 0, left: 0, right: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 8, vertical: 8),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin:  Alignment.topCenter,
                  end:    Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withOpacity(0.85),
                  ],
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label,
                      style: const TextStyle(
                        color:      Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize:   12,
                        shadows: [Shadow(color: Colors.black, blurRadius: 3)],
                      ),
                      textAlign: TextAlign.center,
                      overflow:  TextOverflow.ellipsis),
                  const SizedBox(height: 3),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color:        color.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                      border:       Border.all(color: color.withOpacity(0.5)),
                    ),
                    child: Text('🪙 $score',
                        style: TextStyle(
                            color:      color,
                            fontWeight: FontWeight.bold,
                            fontSize:   11)),
                  ),
                ],
              ),
            ),
          ),

          // Winner crown
          if (isWinner)
            const Positioned(
              top: 8, left: 0, right: 0,
              child: Center(
                child: Text('🏆', style: TextStyle(fontSize: 22)),
              ),
            ),
        ],
      ),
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
            radius:          32,
            backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
            backgroundColor: const Color(0xFF2D1B4E),
            child: avatar.isEmpty
                ? Text(
                    label.isNotEmpty ? label[0].toUpperCase() : '?',
                    style: const TextStyle(color: Colors.white, fontSize: 22),
                  )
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
    final winnerName =
        isRoomAWinner ? session.roomAName : session.roomBName;

    return Container(
      color: Colors.black.withOpacity(0.75),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🏆', style: TextStyle(fontSize: 64)),
            const SizedBox(height: 10),
            const Text('WINNER',
                style: TextStyle(
                  color:         Color(0xFFFFD700),
                  fontSize:      30,
                  fontWeight:    FontWeight.w400,
                  letterSpacing: 4,
                )),
            const SizedBox(height: 8),
            Text(winnerName,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _ScorePill(
                    name: session.roomAName,
                    score: session.scoreA,
                    color: const Color(0xFFFFD700),
                    isWinner: isRoomAWinner),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child:   Text('VS',
                      style: TextStyle(color: Colors.white38, fontSize: 14)),
                ),
                _ScorePill(
                    name: session.roomBName,
                    score: session.scoreB,
                    color: const Color(0xFF3498DB),
                    isWinner: !isRoomAWinner),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ScorePill extends StatelessWidget {
  final String name;
  final int    score;
  final Color  color;
  final bool   isWinner;
  const _ScorePill({
    required this.name,
    required this.score,
    required this.color,
    required this.isWinner,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color:        color.withOpacity(0.15),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: isWinner ? color : Colors.white24,
              width: isWinner ? 2.0 : 1.0),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(name,
                style: TextStyle(
                    color:      isWinner ? color : Colors.white54,
                    fontWeight: FontWeight.bold,
                    fontSize:   12)),
            const SizedBox(height: 2),
            Text('🪙 $score',
                style: TextStyle(
                    color:      isWinner ? color : Colors.white38,
                    fontSize:   14,
                    fontWeight: FontWeight.bold)),
          ],
        ),
      );
}