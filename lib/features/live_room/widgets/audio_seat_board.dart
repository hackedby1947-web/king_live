import 'dart:math' as math;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../core/widgets/framed_avatar.dart';
import 'package:marquee/marquee.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/models/room_seat.dart';
import '../bloc/live_room_bloc.dart';

// ── Emoji panel options ───────────────────────────────────────────────────────

// Emoji list — index is sent over WS, emoji rendered locally from this array
// Both sender and receiver must have same list (enforced via force update)
const List<String> kSeatEmojis = [
  '❤️','😂','😍','🔥','👏','🎉','😮','🤩',
  '💯','🥰','😎','👋','🙌','💪','✨','😭',
];

class AudioSeatBoard extends StatelessWidget {
  final List<RoomSeat>        seats;
  final String                currentUserId;
  final bool                  isHost;
  final Map<String, dynamic>? host;
  final ValueChanged<int>     onSeatTap;
  final bool                  isHostSpeaking;
  final Map<int, String>      seatEmojis;

  const AudioSeatBoard({
    super.key,
    required this.seats,
    required this.currentUserId,
    required this.isHost,
    required this.onSeatTap,
    required this.isHostSpeaking,
    required this.seatEmojis,
    this.host,
  });

  // Check if current user is on any seat (or is host)
  bool get _iAmOnSeat {
    if (isHost) return true;
    return seats.any((s) => s.userId == currentUserId);
  }

  @override
  Widget build(BuildContext context) {
    const cols = 4;
    final rows = (seats.length / cols).ceil();

    final hostAvatar = host?['avatar_url']   as String?;
    final hostFrame  = host?['frame_url']    as String?;
    final hostName   = host?['display_name'] as String?
                    ?? host?['username']     as String? ?? 'Host';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          // ── Host position ─────────────────────────────────────────────
          _HostTile(
            avatarUrl:   hostAvatar,
            frameUrl:    hostFrame,
            displayName: hostName,
            isSpeaking:  isHostSpeaking,
            emoji:       seatEmojis[-1], // -1 = host slot
          ),
          const SizedBox(height: 16),

          // ── Seat grid ─────────────────────────────────────────────────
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
                        emoji:         seatEmojis[r * cols + c],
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

  void _onHostAction(BuildContext context, _HostAction action, RoomSeat seat) {
    final bloc = context.read<LiveRoomBloc>();
    switch (action) {
      case _HostAction.lock:    bloc.add(LockSeatEvent(seat.index, true));
      case _HostAction.unlock:  bloc.add(LockSeatEvent(seat.index, false));
      case _HostAction.deboard: bloc.add(DeboardSeatEvent(seat.index));
      case _HostAction.kick:
        if (seat.userId != null) bloc.add(KickFromRoomEvent(seat.userId!));
      case _HostAction.ban:
        if (seat.userId != null) bloc.add(BanFromRoomEvent(seat.userId!));
    }
  }
}

enum _HostAction { lock, unlock, deboard, kick, ban }

// ── Emoji send button + panel ─────────────────────────────────────────────────

class _EmojiButton extends StatefulWidget {
  final ValueChanged<int> onEmojiSelected; // sends index into kSeatEmojis
  const _EmojiButton({required this.onEmojiSelected});

  @override
  State<_EmojiButton> createState() => _EmojiButtonState();
}

class _EmojiButtonState extends State<_EmojiButton>
    with SingleTickerProviderStateMixin {
  bool _open = false;
  late AnimationController _ctrl;
  late Animation<double>   _scale;
  late Animation<double>   _fade;

  @override
  void initState() {
    super.initState();
    _ctrl  = AnimationController(vsync: this, duration: const Duration(milliseconds: 200));
    _scale = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _fade  = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  void _toggle() {
    setState(() => _open = !_open);
    if (_open) _ctrl.forward(); else _ctrl.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // ── Emoji panel ────────────────────────────────────────────────
        AnimatedBuilder(
          animation: _ctrl,
          builder: (_, child) => FadeTransition(
            opacity: _fade,
            child:   ScaleTransition(scale: _scale, child: child),
          ),
          child: _open
              ? Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color:        const Color(0xFF1A0A2E),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFF9B59B6).withOpacity(0.4)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.4),
                        blurRadius: 16, spreadRadius: 0,
                      ),
                    ],
                  ),
                  child: Wrap(
                    spacing: 6, runSpacing: 6,
                    children: List.generate(kSeatEmojis.length, (idx) {
                      final e = kSeatEmojis[idx];
                      return GestureDetector(
                      onTap: () {
                        widget.onEmojiSelected(idx); // send index not string
                        _toggle();
                      },
                      child: Container(
                        width: 42, height: 42,
                        decoration: BoxDecoration(
                          color: const Color(0xFF2D1B4E),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
                          child: Text(e, style: const TextStyle(fontSize: 22)),
                        ),
                      ),
                    ); }).toList(),
                  ),
                )
              : const SizedBox.shrink(),
        ),

        // ── Trigger button ─────────────────────────────────────────────
        GestureDetector(
          onTap: _toggle,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            decoration: BoxDecoration(
              color:        _open
                  ? const Color(0xFF9B59B6)
                  : const Color(0xFF2D1B4E),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: const Color(0xFF9B59B6).withOpacity(0.6),
              ),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(_open ? '✕' : '😊',
                  style: const TextStyle(fontSize: 18)),
              const SizedBox(width: 6),
              Text(
                _open ? 'Close' : 'Emoji',
                style: TextStyle(
                  color: _open ? Colors.white : Colors.white70,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ]),
          ),
        ),
      ],
    );
  }
}

// ── Host tile ─────────────────────────────────────────────────────────────────

class _HostTile extends StatelessWidget {
  final String? avatarUrl;
  final String? frameUrl;
  final String  displayName;
  final bool    isSpeaking;
  final String? emoji;

  const _HostTile({
    required this.avatarUrl,
    this.frameUrl,
    required this.displayName,
    required this.isSpeaking,
    this.emoji,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            // Glow ring
            Container(
              width: 80, height: 80,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  Color(0x44FFD700),
                  Colors.transparent,
                ]),
              ),
            ),
            // Speaking pulse ring
            if (isSpeaking)
              Positioned.fill(child: _SpeakingRing(color: const Color(0xFFFFD700))),

            FramedAvatar(
              avatarUrl: avatarUrl,
              frameUrl:  frameUrl,
              size:      72,
            ),

            // Crown badge
            const Positioned(
              top: 0, right: 0,
              child: Text('👑', style: TextStyle(fontSize: 16)),
            ),

            // Speaking equalizer bars above avatar
            if (isSpeaking)
              const Positioned(
                top: -18, left: 0, right: 0,
                child: Center(child: _EqualizerBars()),
              ),

            // Floating emoji
            if (emoji != null)
              Positioned.fill(
                child: OverflowBox(
                  maxHeight: 200,
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 80),
                    child: _FloatingEmoji(emoji: emoji!),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        _MarqueeName(
          text:       displayName,
          color:      isSpeaking
              ? const Color(0xFF27AE60)
              : const Color(0xFFFFD700),
          fontSize:   12,
          fontWeight: FontWeight.bold,
          width:      64,
        ),
        const Text('Host', style: TextStyle(color: Colors.white38, fontSize: 9)),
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
  final String?               emoji;
  final ValueChanged<_HostAction>? onHostAction;

  const _SeatTile({
    required this.seat,
    required this.currentUserId,
    required this.isHost,
    required this.onTap,
    this.emoji,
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
              // Speaking pulse ring
              if (isOccupied && seat.isSpeaking && !seat.isMuted)
                Positioned.fill(child: _PulseRing()),

              // Avatar with frame
              if (isOccupied)
                FramedAvatar(
                  avatarUrl: seat.avatarUrl,
                  frameUrl:  seat.frameUrl,
                  size:      56,
                )
              else
                Container(
                  width: 56, height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF2D1B4E).withOpacity(0.6),
                    border: Border.all(
                      color: seat.isLocked
                          ? Colors.white24
                          : const Color(0xFF6C3483).withOpacity(0.5),
                      width: 1,
                    ),
                  ),
                  child: Icon(
                    seat.isLocked ? Icons.lock : Icons.add,
                    color: seat.isLocked ? Colors.white24 : const Color(0xFF9B59B6),
                    size: 22),
                ),

              // Mic muted
              if (isOccupied && seat.isMuted)
                Positioned(
                  bottom: 0, right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                        color: Color(0xFFE74C3C), shape: BoxShape.circle),
                    child: const Icon(Icons.mic_off, size: 10, color: Colors.white),
                  ),
                ),

              // Equalizer above avatar
              if (isOccupied && seat.isSpeaking && !seat.isMuted)
                const Positioned(
                  top: -18, left: 0, right: 0,
                  child: Center(child: _EqualizerBars()),
                ),

              // Floating emoji — rendered outside clipping bounds
              if (emoji != null)
                Positioned.fill(
                  child: OverflowBox(
                    maxHeight: 200,
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 80),
                      child: _FloatingEmoji(emoji: emoji!),
                    ),
                  ),
                ),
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
              margin:  const EdgeInsets.only(top: 2),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color:        Colors.black.withOpacity(0.4),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Text('🪙', style: TextStyle(fontSize: 9)),
                const SizedBox(width: 2),
                Text('${seat.giftCoins}',
                    style: const TextStyle(fontSize: 9, color: Color(0xFFFFD700))),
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
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 40, height: 4,
            margin: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
                color: Colors.white24, borderRadius: BorderRadius.circular(2)),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              isOccupied ? 'Seat ${seat.index + 1} — ${seat.username ?? ''}' : 'Seat ${seat.index + 1}',
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
          ),
          if (!isOccupied && !seat.isLocked)
            _MenuItem(icon: Icons.lock_outline, color: Colors.orange,
                label: 'Lock seat', onTap: () { Navigator.pop(context); onHostAction?.call(_HostAction.lock); }),
          if (!isOccupied && seat.isLocked)
            _MenuItem(icon: Icons.lock_open, color: Colors.green,
                label: 'Unlock seat', onTap: () { Navigator.pop(context); onHostAction?.call(_HostAction.unlock); }),
          if (isOccupied) ...[
            _MenuItem(icon: Icons.logout, color: Colors.orange,
                label: 'Remove from seat', onTap: () { Navigator.pop(context); onHostAction?.call(_HostAction.deboard); }),
            _MenuItem(icon: Icons.close, color: const Color(0xFFE74C3C),
                label: 'Kick from room', onTap: () { Navigator.pop(context); onHostAction?.call(_HostAction.kick); }),
            _MenuItem(icon: Icons.block, color: Colors.red.shade900,
                label: 'Ban from room', onTap: () { Navigator.pop(context); onHostAction?.call(_HostAction.ban); }),
          ],
          const SizedBox(height: 8),
        ]),
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  final IconData icon; final Color color; final String label; final VoidCallback onTap;
  const _MenuItem({required this.icon, required this.color, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon, color: color, size: 22),
    title:   Text(label, style: TextStyle(color: color, fontSize: 14)),
    onTap:   onTap,
  );
}

// ── Floating emoji animation ─────────────────────────────────────────────────

class _FloatingEmoji extends StatefulWidget {
  final String emoji;
  const _FloatingEmoji({required this.emoji});
  @override
  State<_FloatingEmoji> createState() => _FloatingEmojiState();
}

class _FloatingEmojiState extends State<_FloatingEmoji>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync:    this,
      duration: const Duration(milliseconds: 2000),
    )..forward();
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final t       = _ctrl.value;
    final offsetY = -50.0 * t;
    final opacity = t < 0.7 ? 1.0 : (1.0 - (t - 0.7) / 0.3);
    final scale   = t < 0.15 ? (t / 0.15) * 1.2 : (t < 0.25 ? 1.2 - (t - 0.15) / 0.1 * 0.2 : 1.0);

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) => Transform.translate(
        offset: Offset(0, -50.0 * _ctrl.value),
        child:  Opacity(
          opacity: (_ctrl.value < 0.7
              ? 1.0
              : (1.0 - (_ctrl.value - 0.7) / 0.3)).clamp(0.0, 1.0),
          child: Transform.scale(
            scale: (_ctrl.value < 0.15
                ? (_ctrl.value / 0.15) * 1.2
                : _ctrl.value < 0.25
                    ? 1.2 - (_ctrl.value - 0.15) / 0.1 * 0.2
                    : 1.0).clamp(0.0, 2.0),
            child: Text(
              widget.emoji,
              style: const TextStyle(fontSize: 28),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Speaking ring (host) ──────────────────────────────────────────────────────

class _SpeakingRing extends StatefulWidget {
  final Color color;
  const _SpeakingRing({required this.color});
  @override
  State<_SpeakingRing> createState() => _SpeakingRingState();
}

class _SpeakingRingState extends State<_SpeakingRing>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double>   _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 700))
      ..repeat(reverse: true);
    _scale = Tween<double>(begin: 1.0, end: 1.15)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _scale,
    builder: (_, __) => Transform.scale(
      scale: _scale.value,
      child: Container(
        decoration: BoxDecoration(
          shape:  BoxShape.circle,
          border: Border.all(color: widget.color.withOpacity(0.7), width: 2.5),
        ),
      ),
    ),
  );
}

// ── Pulse ring (seat) ─────────────────────────────────────────────────────────

class _PulseRing extends StatefulWidget {
  @override State<_PulseRing> createState() => _PulseRingState();
}

class _PulseRingState extends State<_PulseRing>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double>   _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))
      ..repeat(reverse: true);
    _scale = Tween<double>(begin: 1.0, end: 1.12)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _scale,
    builder: (_, __) => Transform.scale(
      scale: _scale.value,
      child: Container(
        decoration: BoxDecoration(
          shape:  BoxShape.circle,
          border: Border.all(color: const Color(0xFF27AE60).withOpacity(0.7), width: 2.5),
        ),
      ),
    ),
  );
}

// ── Equalizer bars ────────────────────────────────────────────────────────────

class _EqualizerBars extends StatefulWidget {
  const _EqualizerBars();
  @override State<_EqualizerBars> createState() => _EqualizerBarsState();
}

class _EqualizerBarsState extends State<_EqualizerBars>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  static const _speeds  = [0.6, 1.0, 0.75, 0.9, 0.65];
  static const _offsets = [0.0, 0.3, 0.6, 0.15, 0.45];

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 600))
      ..repeat();
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _ctrl,
    builder: (_, __) => SizedBox(
      width: 28, height: 14,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(5, (i) {
          final phase  = (_ctrl.value * _speeds[i] + _offsets[i]) % 1.0;
          final x      = phase * 2 - 1;
          final height = 4.0 + 10.0 * (0.5 + 0.5 * (x * (1.0 - x * x / 3.0)));
          return Container(
            width: 3, height: height,
            decoration: BoxDecoration(
              color:        const Color(0xFF27AE60),
              borderRadius: BorderRadius.circular(2),
            ),
          );
        }),
      ),
    ),
  );
}

// ── Marquee name widget ───────────────────────────────────────────────────────
// Shows scrolling text if name is too long, static if it fits

class _MarqueeName extends StatelessWidget {
  final String     text;
  final Color      color;
  final double     fontSize;
  final FontWeight fontWeight;
  final double     width;

  const _MarqueeName({
    required this.text,
    required this.color,
    required this.fontSize,
    required this.fontWeight,
    required this.width,
  });

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      color:      color,
      fontSize:   fontSize,
      fontWeight: fontWeight,
    );

    // Measure if text overflows the given width
    final tp = TextPainter(
      text:            TextSpan(text: text, style: style),
      maxLines:        1,
      textDirection:   TextDirection.ltr,
    )..layout(maxWidth: double.infinity);

    final overflows = tp.width > width;

    return SizedBox(
      width:  width,
      height: fontSize + 4,
      child: overflows
          ? Marquee(
              text:                  text,
              style:                 style,
              scrollAxis:            Axis.horizontal,
              crossAxisAlignment:    CrossAxisAlignment.center,
              blankSpace:            20,
              velocity:              25,
              pauseAfterRound:       const Duration(seconds: 1),
              startPadding:          0,
              accelerationDuration:  const Duration(milliseconds: 500),
              decelerationDuration:  const Duration(milliseconds: 300),
            )
          : Text(
              text,
              style:     style,
              textAlign: TextAlign.center,
              maxLines:  1,
            ),
    );
  }
}
