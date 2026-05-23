import 'package:flutter/material.dart';

class LiveControls extends StatefulWidget {
  final bool          isHost;
  final bool          isMuted;
  final bool          isCameraOff;
  final bool          isVideoRoom;
  final bool          beautyEnabled;
  final VoidCallback  onChat;
  final VoidCallback? onGift;
  final VoidCallback? onMusic;
  final VoidCallback? onBackground;
  final VoidCallback  onShare;
  final VoidCallback  onToggleMute;
  final VoidCallback  onToggleCamera;
  final VoidCallback  onSwitchCamera;
  final VoidCallback? onBeauty;
  final VoidCallback? onVoiceChanger;
  final VoidCallback? onEnd;
  final VoidCallback? onPk;
  final VoidCallback? onFollow;
  final bool          isFollowingHost;
  final VoidCallback? onJoinCall;
  final VoidCallback? onLeaveCall;
  final bool          joinCallPending;
  final VoidCallback? onGames;
  final VoidCallback? onToggleChat;
  final bool          chatVisible;
  final VoidCallback? onScreenShare;
  final bool          isScreenSharing;
  final VoidCallback? onRandomPkToggle;
  final bool          isRandomPkEnabled;
  final VoidCallback? onEmoji;
  final bool          iAmOnSeat;

  const LiveControls({
    super.key,
    required this.isHost,
    required this.isMuted,
    required this.isCameraOff,
    required this.isVideoRoom,
    required this.beautyEnabled,
    required this.onChat,
    this.onGift,
    this.onMusic,
    this.onBackground,
    required this.onShare,
    required this.onToggleMute,
    required this.onToggleCamera,
    required this.onSwitchCamera,
    this.onBeauty,
    this.onVoiceChanger,
    this.onEnd,
    this.onPk,
    this.onFollow,
    this.isFollowingHost = false,
    this.onJoinCall,
    this.onLeaveCall,
    this.joinCallPending = false,
    this.onGames,
    this.onToggleChat,
    this.chatVisible = true,
    this.onScreenShare,
    this.isScreenSharing = false,
    this.onRandomPkToggle,
    this.isRandomPkEnabled = false,
    this.onEmoji,
    this.iAmOnSeat = false,
  });

  @override
  State<LiveControls> createState() => _LiveControlsState();
}

class _LiveControlsState extends State<LiveControls>
    with SingleTickerProviderStateMixin {
  bool _expanded = false;
  late AnimationController _animCtrl;
  late Animation<double>   _fadeAnim;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync:    this,
      duration: const Duration(milliseconds: 200),
    );
    _fadeAnim = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() => _expanded = !_expanded);
    if (_expanded) {
      _animCtrl.forward();
    } else {
      _animCtrl.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        14, 10, 14,
        MediaQuery.of(context).padding.bottom + 12,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin:  Alignment.bottomCenter,
          end:    Alignment.topCenter,
          colors: [Colors.black.withOpacity(0.75), Colors.transparent],
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Expanded tray above main row
          if (_expanded)
            FadeTransition(
              opacity: _fadeAnim,
              child: _ExpandedTray(
                ctrl:    widget,
                onClose: _toggle,
              ),
            ),

          const SizedBox(height: 8),

          // Main bottom row — always visible
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Mute — always visible
              _Btn(
                icon:   widget.isMuted ? Icons.mic_off : Icons.mic_none,
                label:  widget.isMuted ? 'Unmute' : 'Mute',
                onTap:  widget.onToggleMute,
                color:  widget.isMuted ? const Color(0xFFE74C3C) : null,
                filled: widget.isMuted,
              ),
              const SizedBox(width: 10),

              // Chat button — restored original style
              _Btn(
                icon:  Icons.chat_bubble_outline,
                label: 'Chat',
                onTap: widget.onChat,
              ),
              const SizedBox(width: 10),

              // Gift — always visible for viewers
              if (widget.onGift != null) ...[
                _Btn(
                  icon:  Icons.card_giftcard,
                  label: 'Gift',
                  onTap: widget.onGift!,
                  color: const Color(0xFFFFD700),
                ),
                const SizedBox(width: 10),
              ],

              // Games — always visible
              _Btn(
                icon:  Icons.games_outlined,
                label: 'Games',
                onTap: widget.onGames ?? () {},
                color: const Color(0xFF9B59B6),
              ),

              const Spacer(),

              // End (host) — always visible
              if (widget.isHost && widget.onEnd != null) ...[
                _Btn(
                  icon:   Icons.stop_circle_outlined,
                  label:  'End',
                  onTap:  widget.onEnd!,
                  color:  const Color(0xFFE74C3C),
                  filled: true,
                ),
                const SizedBox(width: 10),
              ],

              // Leave call (viewer in call) — always visible
              if (!widget.isHost && widget.onLeaveCall != null) ...[
                _Btn(
                  icon:   Icons.call_end,
                  label:  'Leave',
                  onTap:  widget.onLeaveCall!,
                  color:  const Color(0xFFE74C3C),
                  filled: true,
                ),
                const SizedBox(width: 10),
              ],

              // More / Less toggle
              _Btn(
                icon:   _expanded ? Icons.close : Icons.add,
                label:  _expanded ? 'Less' : 'More',
                onTap:  _toggle,
                color:  _expanded ? Colors.white54 : const Color(0xFF6C3483),
                filled: _expanded,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Expanded tray ─────────────────────────────────────────────────────────────

class _ExpandedTray extends StatelessWidget {
  final LiveControls ctrl;
  final VoidCallback onClose;

  const _ExpandedTray({required this.ctrl, required this.onClose});

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];

    void add(Widget w) {
      items.add(w);
      items.add(const SizedBox(width: 10));
    }

    // YouTube video (audio board host only)
    if (ctrl.onScreenShare != null) {
      add(_Btn(
        icon:   ctrl.isScreenSharing ? Icons.stop_circle_outlined : Icons.play_circle_outline,
        label:  ctrl.isScreenSharing ? 'Stop Video' : 'Play Video',
        onTap:  () { onClose(); ctrl.onScreenShare!(); },
        color:  ctrl.isScreenSharing ? const Color(0xFFE74C3C) : const Color(0xFF9B59B6),
        filled: ctrl.isScreenSharing,
      ));
    }

    // Hide / Show chat
    add(_Btn(
      icon:  ctrl.chatVisible ? Icons.chat_bubble : Icons.chat_bubble_outline,
      label: ctrl.chatVisible ? 'Hide Chat' : 'Show Chat',
      onTap: () { onClose(); ctrl.onToggleChat?.call(); },
      color: ctrl.chatVisible ? Colors.white : Colors.white38,
    ));

    // Emoji (seat participants + host in audio board)
    if (ctrl.onEmoji != null && ctrl.iAmOnSeat) {
      add(_Btn(
        icon:  Icons.emoji_emotions_outlined,
        label: 'Emoji',
        onTap: () { onClose(); ctrl.onEmoji!(); },
        color: const Color(0xFFFFD700),
      ));
    }

    // Random PK toggle (host only)
    if (ctrl.onRandomPkToggle != null) {
      add(_Btn(
        icon:   ctrl.isRandomPkEnabled
            ? Icons.sports_kabaddi
            : Icons.sports_kabaddi_outlined,
        label:  ctrl.isRandomPkEnabled ? 'Stop Search' : 'Random PK',
        onTap:  () { onClose(); ctrl.onRandomPkToggle!(); },
        color:  ctrl.isRandomPkEnabled
            ? const Color(0xFFE74C3C)
            : const Color(0xFF9B59B6),
        filled: ctrl.isRandomPkEnabled,
      ));
    }

    // Share
    add(_Btn(
      icon:  Icons.share_outlined,
      label: 'Share',
      onTap: () { onClose(); ctrl.onShare(); },
    ));

    // Follow (viewer)
    if (!ctrl.isHost && ctrl.onFollow != null) {
      add(_Btn(
        icon:  ctrl.isFollowingHost ? Icons.favorite : Icons.favorite_border,
        label: ctrl.isFollowingHost ? 'Following' : 'Follow',
        onTap: () { onClose(); ctrl.onFollow!(); },
        color: ctrl.isFollowingHost ? const Color(0xFFE74C3C) : null,
      ));
    }

    // Join Call (viewer)
    if (!ctrl.isHost && (ctrl.onJoinCall != null || ctrl.joinCallPending)) {
      add(_Btn(
        icon:   ctrl.joinCallPending ? Icons.hourglass_top : Icons.video_call,
        label:  ctrl.joinCallPending ? 'Pending…' : 'Join Call',
        onTap:  ctrl.joinCallPending
            ? () {}
            : () { onClose(); ctrl.onJoinCall?.call(); },
        color:  ctrl.joinCallPending
            ? const Color(0xFFFFD700)
            : const Color(0xFF27AE60),
        filled: ctrl.joinCallPending,
      ));
    }

    // Voice FX — visible to anyone who can speak (host, seated, call participant)
    if (ctrl.onVoiceChanger != null) {
      add(_Btn(
        icon:  Icons.mic_external_on_rounded,
        label: 'Voice FX',
        onTap: () { onClose(); ctrl.onVoiceChanger!(); },
        color: const Color(0xFF9B59B6),
      ));
    }

    if (ctrl.isHost) {
      // PK
      if (ctrl.onPk != null) {
        add(_Btn(
          icon:  Icons.sports_kabaddi,
          label: 'PK',
          onTap: () { onClose(); ctrl.onPk!(); },
          color: const Color(0xFFE74C3C),
        ));
      }

      // Music
      if (ctrl.onMusic != null) {
        add(_Btn(
          icon:  Icons.music_note,
          label: 'Music',
          onTap: () { onClose(); ctrl.onMusic!(); },
          color: const Color(0xFF9B59B6),
        ));
      }

      // Background
      if (ctrl.onBackground != null) {
        add(_Btn(
          icon:  Icons.wallpaper,
          label: 'BG',
          onTap: () { onClose(); ctrl.onBackground!(); },
          color: const Color(0xFF3498DB),
        ));
      }

      if (ctrl.isVideoRoom && ctrl.onBeauty != null) {
        add(_Btn(
          icon:   Icons.auto_fix_high,
          label:  'Beauty',
          onTap:  () { onClose(); ctrl.onBeauty!(); },
          color:  ctrl.beautyEnabled ? const Color(0xFFFF6EC7) : null,
          filled: ctrl.beautyEnabled,
        ));
      }

      // Camera + Flip (video host)
      if (ctrl.isVideoRoom) {
        add(_Btn(
          icon:   ctrl.isCameraOff ? Icons.videocam_off : Icons.videocam_outlined,
          label:  'Camera',
          onTap:  () { onClose(); ctrl.onToggleCamera(); },
          color:  ctrl.isCameraOff ? const Color(0xFFE74C3C) : null,
          filled: ctrl.isCameraOff,
        ));
        add(_Btn(
          icon:  Icons.flip_camera_android_outlined,
          label: 'Flip',
          onTap: () { onClose(); ctrl.onSwitchCamera(); },
        ));
      }
    }

    // Remove trailing spacer
    if (items.isNotEmpty && items.last is SizedBox) items.removeLast();

    return Container(
      margin:  const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color:        Colors.black.withOpacity(0.6),
        borderRadius: BorderRadius.circular(16),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize:     MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: items,
        ),
      ),
    );
  }
}

// ── Button ────────────────────────────────────────────────────────────────────

class _Btn extends StatelessWidget {
  final IconData     icon;
  final String       label;
  final VoidCallback onTap;
  final Color?       color;
  final bool         filled;

  const _Btn({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? Colors.white;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width:  44,
            height: 44,
            decoration: BoxDecoration(
              color:  filled
                  ? c.withOpacity(0.2)
                  : Colors.black.withOpacity(0.4),
              shape:  BoxShape.circle,
              border: Border.all(
                color: filled ? c.withOpacity(0.6) : Colors.white24,
              ),
            ),
            child: Icon(icon, color: c, size: 20),
          ),
          const SizedBox(height: 3),
          Text(label,
              style: TextStyle(
                color:    c.withOpacity(0.8),
                fontSize: 9,
              )),
        ],
      ),
    );
  }
}