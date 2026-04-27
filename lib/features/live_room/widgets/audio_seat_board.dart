import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/models/room_seat.dart';
import '../bloc/live_room_bloc.dart';

class AudioSeatBoard extends StatelessWidget {
  final List<RoomSeat>        seats;
  final String                currentUserId;
  final bool                  isHost;
  final Map<String, dynamic>? host;
  final ValueChanged<int>     onSeatTap;

  const AudioSeatBoard({
    super.key,
    required this.seats,
    required this.currentUserId,
    required this.isHost,
    required this.onSeatTap,
    this.host,
  });

  @override
  Widget build(BuildContext context) {
    const cols = 4;
    final rows = (seats.length / cols).ceil();

    final hostAvatar  = host?['avatar_url']   as String?;
    final hostName    = host?['display_name'] as String?
                     ?? host?['username']    as String? ?? 'Host';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          // ── Host position — top center ─────────────────────────────
          _HostTile(avatarUrl: hostAvatar, displayName: hostName),
          const SizedBox(height: 16),

          // ── Audience seats grid ────────────────────────────────────
          for (int r = 0; r < rows; r++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (int c = 0; c < cols; c++)
                    if (r * cols + c < seats.length)
                      _SeatTile(
                        seat:          seats[r * cols + c],
                        currentUserId: currentUserId,
                        isHost:        isHost,
                        onTap:         () => onSeatTap(r * cols + c),
                        onHostAction:  isHost
                            ? (action) => _onHostAction(
                                context, action, seats[r * cols + c])
                            : null,
                      )
                    else
                      const SizedBox(width: 64),
                ],
              ),
            ),
        ],
      ),
    );
  }

  void _onHostAction(
      BuildContext context, _HostAction action, RoomSeat seat) {
    final bloc = context.read<LiveRoomBloc>();
    switch (action) {
      case _HostAction.lock:
        bloc.add(LockSeatEvent(seat.index, true));
      case _HostAction.unlock:
        bloc.add(LockSeatEvent(seat.index, false));
      case _HostAction.deboard:
        bloc.add(DeboardSeatEvent(seat.index));
      case _HostAction.kick:
        if (seat.userId != null) bloc.add(KickFromRoomEvent(seat.userId!));
      case _HostAction.ban:
        if (seat.userId != null) bloc.add(BanFromRoomEvent(seat.userId!));
    }
  }
}

enum _HostAction { lock, unlock, deboard, kick, ban }

// ── Host tile ─────────────────────────────────────────────────────────────────

class _HostTile extends StatelessWidget {
  final String? avatarUrl;
  final String  displayName;
  const _HostTile({required this.avatarUrl, required this.displayName});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            // Glow ring
            Container(
              width:  80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const RadialGradient(colors: [
                  Color(0x44FFD700),
                  Colors.transparent,
                ]),
              ),
            ),
            Container(
              width:  72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFFFD700), width: 2.5),
              ),
              child: ClipOval(
                child: avatarUrl != null
                    ? CachedNetworkImage(
                        imageUrl: avatarUrl!, fit: BoxFit.cover)
                    : Container(
                        color: const Color(0xFF2D1B4E),
                        child: const Icon(Icons.person,
                            color: Colors.white54, size: 32)),
              ),
            ),
            // Crown badge
            const Positioned(
              top: 0, right: 0,
              child: Text('👑', style: TextStyle(fontSize: 16)),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          displayName,
          style: const TextStyle(
            color:      Color(0xFFFFD700),
            fontSize:   12,
            fontWeight: FontWeight.bold,
          ),
          overflow: TextOverflow.ellipsis,
        ),
        const Text('Host',
            style: TextStyle(color: Colors.white38, fontSize: 9)),
      ],
    );
  }
}

// ── Seat tile ─────────────────────────────────────────────────────────────────

class _SeatTile extends StatelessWidget {
  final RoomSeat              seat;
  final String                currentUserId;
  final bool                  isHost;
  final VoidCallback          onTap;
  final ValueChanged<_HostAction>? onHostAction;

  const _SeatTile({
    required this.seat,
    required this.currentUserId,
    required this.isHost,
    required this.onTap,
    this.onHostAction,
  });

  @override
  Widget build(BuildContext context) {
    final isMe       = seat.userId == currentUserId;
    final isOccupied = seat.userId != null;

    return GestureDetector(
      onTap: () {
        if (isHost && onHostAction != null) {
          _showHostMenu(context);
        } else {
          onTap();
        }
      },
      child: Column(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              // Avatar container
              Container(
                width:  56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isOccupied
                      ? null
                      : const Color(0xFF2D1B4E).withOpacity(0.6),
                  image: isOccupied && seat.avatarUrl != null
                      ? DecorationImage(
                          image: NetworkImage(seat.avatarUrl!),
                          fit:   BoxFit.cover)
                      : null,
                  border: Border.all(
                    color: isMe
                        ? const Color(0xFFFFD700)
                        : seat.isLocked
                            ? Colors.white24
                            : const Color(0xFF6C3483).withOpacity(0.5),
                    width: isMe ? 2 : 1,
                  ),
                ),
                child: !isOccupied
                    ? Icon(
                        seat.isLocked ? Icons.lock : Icons.add,
                        color: seat.isLocked
                            ? Colors.white24
                            : const Color(0xFF9B59B6),
                        size: 22)
                    : null,
              ),

              // Mic muted icon
              if (isOccupied && seat.isMuted)
                Positioned(
                  bottom: 0, right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      color: Color(0xFFE74C3C), shape: BoxShape.circle),
                    child: const Icon(Icons.mic_off,
                        size: 10, color: Colors.white),
                  ),
                ),

              // Equalizer speaking indicator
              if (isOccupied && seat.isSpeaking && !seat.isMuted)
                Positioned(
                  top: -18,
                  left: 0, right: 0,
                  child: Center(child: _EqualizerBars()),
                ),
              // Pulse ring
              if (isOccupied && seat.isSpeaking && !seat.isMuted)
                Positioned.fill(child: _PulseRing()),
            ],
          ),

          const SizedBox(height: 4),

          SizedBox(
            width: 56,
            child: Text(
              seat.username ?? (seat.isLocked ? 'Locked' : 'Seat ${seat.index + 1}'),
              textAlign: TextAlign.center,
              overflow:  TextOverflow.ellipsis,
              style: TextStyle(
                color: isMe ? const Color(0xFFFFD700) : Colors.white70,
                fontSize:   10,
                fontWeight: isMe ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),

          if (isOccupied && seat.giftCoins > 0)
            Container(
              margin: const EdgeInsets.only(top: 2),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color:        Colors.black.withOpacity(0.4),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Text('🪙', style: TextStyle(fontSize: 9)),
                const SizedBox(width: 2),
                Text('${seat.giftCoins}',
                    style: const TextStyle(
                        fontSize: 9, color: Color(0xFFFFD700))),
              ]),
            ),
        ],
      ),
    );
  }

  void _showHostMenu(BuildContext context) {
    final isOccupied = seat.userId != null;

    showModalBottomSheet(
      context:         context,
      backgroundColor: const Color(0xFF1A0A2E),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle
            Container(
              width: 40, height: 4,
              margin: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                  color: Colors.white24, borderRadius: BorderRadius.circular(2)),
            ),

            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                isOccupied
                    ? 'Seat ${seat.index + 1} — ${seat.username ?? ''}'
                    : 'Seat ${seat.index + 1}',
                style: const TextStyle(
                    color: Colors.white54, fontSize: 12),
              ),
            ),

            if (!isOccupied && !seat.isLocked)
              _MenuItem(
                icon:  Icons.lock_outline,
                color: Colors.orange,
                label: 'Lock seat',
                onTap: () {
                  Navigator.pop(context);
                  onHostAction?.call(_HostAction.lock);
                },
              ),

            if (!isOccupied && seat.isLocked)
              _MenuItem(
                icon:  Icons.lock_open,
                color: Colors.green,
                label: 'Unlock seat',
                onTap: () {
                  Navigator.pop(context);
                  onHostAction?.call(_HostAction.unlock);
                },
              ),

            if (isOccupied) ...[
              _MenuItem(
                icon:  Icons.logout,
                color: Colors.orange,
                label: 'Remove from seat',
                onTap: () {
                  Navigator.pop(context);
                  onHostAction?.call(_HostAction.deboard);
                },
              ),
              _MenuItem(
                icon:  Icons.close,
                color: const Color(0xFFE74C3C),
                label: 'Kick from room',
                onTap: () {
                  Navigator.pop(context);
                  onHostAction?.call(_HostAction.kick);
                },
              ),
              _MenuItem(
                icon:  Icons.block,
                color: Colors.red.shade900,
                label: 'Ban from room',
                onTap: () {
                  Navigator.pop(context);
                  onHostAction?.call(_HostAction.ban);
                },
              ),
            ],

            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  final IconData icon;
  final Color    color;
  final String   label;
  final VoidCallback onTap;
  const _MenuItem({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => ListTile(
        leading: Icon(icon, color: color, size: 22),
        title:   Text(label, style: TextStyle(color: color, fontSize: 14)),
        onTap:   onTap,
      );
}

// ── Pulse ring ────────────────────────────────────────────────────────────────

class _PulseRing extends StatefulWidget {
  @override
  State<_PulseRing> createState() => _PulseRingState();
}

class _PulseRingState extends State<_PulseRing>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double>   _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 800))
      ..repeat(reverse: true);
    _scale = Tween<double>(begin: 1.0, end: 1.12)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _scale,
        builder:   (_, __) => Transform.scale(
          scale: _scale.value,
          child: Container(
            decoration: BoxDecoration(
              shape:  BoxShape.circle,
              border: Border.all(
                  color: const Color(0xFF27AE60).withOpacity(0.7), width: 2.5),
            ),
          ),
        ),
      );
}

// ── Equalizer bars ────────────────────────────────────────────────────────────

class _EqualizerBars extends StatefulWidget {
  @override
  State<_EqualizerBars> createState() => _EqualizerBarsState();
}

class _EqualizerBarsState extends State<_EqualizerBars>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  // Different speeds per bar for natural look
  static const _speeds  = [0.6, 1.0, 0.75, 0.9, 0.65];
  static const _offsets = [0.0, 0.3, 0.6, 0.15, 0.45];

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600))
      ..repeat();
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _ctrl,
    builder: (_, __) {
      return SizedBox(
        width: 28,
        height: 14,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: List.generate(5, (i) {
            final phase  = (_ctrl.value * _speeds[i] + _offsets[i]) % 1.0;
            final height = 4.0 + 10.0 * (0.5 + 0.5 * _sineApprox(phase));
            return Container(
              width:  3,
              height: height,
              decoration: BoxDecoration(
                color: const Color(0xFF27AE60),
                borderRadius: BorderRadius.circular(2),
              ),
            );
          }),
        ),
      );
    },
  );

  // Simple sine approximation without dart:math
  double _sineApprox(double t) {
    // t in 0..1 representing full cycle
    final x = t * 2 - 1; // -1 to 1
    return x * (1.0 - x * x / 3.0); // cubic approximation of sin
  }
}