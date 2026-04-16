import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/models/pk_session.dart';

class PkBattleBar extends StatefulWidget {
  final PkSession session;
  const PkBattleBar({super.key, required this.session});

  @override
  State<PkBattleBar> createState() => _PkBattleBarState();
}

class _PkBattleBarState extends State<PkBattleBar> {
  late Timer _timer;
  late int   _remaining;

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
  void didUpdateWidget(PkBattleBar old) {
    super.didUpdateWidget(old);
    // Sync with server-updated remaining time if it changes significantly
    if ((widget.session.remainingSeconds - _remaining).abs() > 5) {
      setState(() => _remaining = widget.session.remainingSeconds);
    }
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final total   = session.scoreA + session.scoreB;
    final aRatio  = total == 0 ? 0.5 : session.scoreA / total;
    final aPct    = (aRatio * 100).round().clamp(0, 100);

    return Container(
      margin:  const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color:        Colors.black.withOpacity(0.7),
        borderRadius: BorderRadius.circular(12),
        border:       Border.all(color: Colors.white12),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: _RoomInfo(
                name:   session.roomAName,
                avatar: session.roomAAvatar,
                score:  session.scoreA,
                color:  const Color(0xFFFFD700),
                isLeft: true,
              )),
              _VsBadge(remaining: _remaining),
              Expanded(child: _RoomInfo(
                name:   session.roomBName,
                avatar: session.roomBAvatar,
                score:  session.scoreB,
                color:  const Color(0xFF3498DB),
                isLeft: false,
              )),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Row(
              children: [
                Expanded(
                  flex: aPct.clamp(1, 99),
                  child: Container(
                    height: 6,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFFFFD700), Color(0xFFE74C3C)],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: (100 - aPct).clamp(1, 99),
                  child: Container(
                    height: 6,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFF3498DB), Color(0xFF9B59B6)],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoomInfo extends StatelessWidget {
  final String name;
  final String avatar;
  final int    score;
  final Color  color;
  final bool   isLeft;

  const _RoomInfo({
    required this.name,
    required this.avatar,
    required this.score,
    required this.color,
    required this.isLeft,
  });

  @override
  Widget build(BuildContext context) {
    final nameWidget = Text(
      name,
      style: const TextStyle(
          color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
      overflow: TextOverflow.ellipsis,
    );
    final scoreWidget = Text(
      score.toString(),
      style: TextStyle(color: color, fontSize: 16, fontWeight: FontWeight.bold),
    );
    final avatarWidget = CircleAvatar(
      radius: 16,
      backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
      backgroundColor: const Color(0xFF2D1B4E),
    );

    return Row(
      mainAxisAlignment:
          isLeft ? MainAxisAlignment.start : MainAxisAlignment.end,
      children: isLeft
          ? [
              avatarWidget,
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [nameWidget, scoreWidget],
                ),
              ),
            ]
          : [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [nameWidget, scoreWidget],
                ),
              ),
              const SizedBox(width: 6),
              avatarWidget,
            ],
    );
  }
}

class _VsBadge extends StatelessWidget {
  final int remaining;
  const _VsBadge({required this.remaining});

  @override
  Widget build(BuildContext context) {
    final m = remaining ~/ 60;
    final s = remaining % 60;
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFE74C3C), Color(0xFF9B59B6)],
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Text('⚔ PK',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600)),
        ),
        const SizedBox(height: 2),
        Text(
          '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}',
          style: TextStyle(
            color:      remaining <= 30
                ? const Color(0xFFE74C3C)
                : Colors.white70,
            fontSize:   11,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
