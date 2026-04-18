import 'package:flutter/material.dart';

class LiveControls extends StatelessWidget {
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
  final VoidCallback? onBeauty;       // null if not host or not video
  final VoidCallback? onEnd;
  final VoidCallback? onPk;            // host: start PK search
  final VoidCallback? onFollow;        // viewer: follow/unfollow host
  final bool          isFollowingHost;
  final VoidCallback? onJoinCall;     // viewer: request to join call
  final VoidCallback? onLeaveCall;    // viewer in call: leave
  final bool          joinCallPending; // true while waiting for host response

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
    this.onEnd,
    this.onPk,
    this.onFollow,
    this.isFollowingHost = false,
    this.onJoinCall,
    this.onLeaveCall,
    this.joinCallPending = false,
  });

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
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // ── Left: chat + gift + share ─────────────────────────────────
          _Btn(icon: Icons.chat_bubble_outline, label: 'Chat', onTap: onChat),
          const SizedBox(width: 10),
          if (!isHost || onGift != null) ...[
            _Btn(
              icon:  Icons.card_giftcard,
              label: 'Gift',
              onTap: onGift ?? () {},
              color: onGift != null
                  ? const Color(0xFFFFD700)
                  : Colors.white24,
            ),
            const SizedBox(width: 10),
          ],
          _Btn(icon: Icons.share_outlined, label: 'Share', onTap: onShare),
          const SizedBox(width: 10),
          // Follow button — only for viewers
          if (!isHost && onFollow != null)
            _Btn(
              icon:   isFollowingHost ? Icons.favorite : Icons.favorite_border,
              label:  isFollowingHost ? 'Following' : 'Follow',
              onTap:  onFollow!,
              color:  isFollowingHost ? const Color(0xFFE74C3C) : null,
            ),

          const Spacer(),

          // ── Right: controls ───────────────────────────────────────────
          // PK battle (host only — video and audio rooms)
          if (isHost && onPk != null) ...[
            _Btn(
              icon:  Icons.sports_kabaddi,
              label: 'PK',
              onTap: onPk!,
              color: const Color(0xFFE74C3C),
            ),
            const SizedBox(width: 10),
          ],

          // Beauty (host + video only)
          // Music button — host only
          if (isHost && onMusic != null) ...[
            _Btn(
              icon:  Icons.music_note,
              label: 'Music',
              onTap: onMusic!,
              color: const Color(0xFF9B59B6),
            ),
            const SizedBox(width: 10),
          ],
          if (isHost && onBackground != null) ...[
            _Btn(
              icon:  Icons.wallpaper,
              label: 'BG',
              onTap: onBackground!,
              color: const Color(0xFF3498DB),
            ),
            const SizedBox(width: 10),
          ],
          if (isHost && isVideoRoom && onBeauty != null) ...[
            _Btn(
              icon:   Icons.auto_fix_high,
              label:  'Beauty',
              onTap:  onBeauty!,
              color:  beautyEnabled ? const Color(0xFFFF6EC7) : null,
              filled: beautyEnabled,
            ),
            const SizedBox(width: 10),
          ],

          // Mute
          _Btn(
            icon:   isMuted ? Icons.mic_off : Icons.mic_none,
            label:  isMuted ? 'Unmute' : 'Mute',
            onTap:  onToggleMute,
            color:  isMuted ? const Color(0xFFE74C3C) : null,
            filled: isMuted,
          ),
          const SizedBox(width: 10),

          // Camera (video host)
          if (isVideoRoom && isHost) ...[
            _Btn(
              icon:   isCameraOff ? Icons.videocam_off : Icons.videocam_outlined,
              label:  'Camera',
              onTap:  onToggleCamera,
              color:  isCameraOff ? const Color(0xFFE74C3C) : null,
              filled: isCameraOff,
            ),
            const SizedBox(width: 10),
            _Btn(
              icon:  Icons.flip_camera_android_outlined,
              label: 'Flip',
              onTap: onSwitchCamera,
            ),
            const SizedBox(width: 10),
          ],

          // Join call (viewer only, video room)
          if (!isHost && (onJoinCall != null || joinCallPending)) ...[
            _Btn(
              icon:  joinCallPending ? Icons.hourglass_top : Icons.video_call,
              label: joinCallPending ? 'Pending…' : 'Join Call',
              onTap: joinCallPending ? () {} : (onJoinCall ?? () {}),
              color: joinCallPending
                  ? const Color(0xFFFFD700)
                  : const Color(0xFF27AE60),
              filled: joinCallPending,
            ),
            const SizedBox(width: 10),
          ],

          // Leave call (viewer in call)
          if (!isHost && onLeaveCall != null) ...[
            _Btn(
              icon:   Icons.call_end,
              label:  'End Call',
              onTap:  onLeaveCall!,
              color:  const Color(0xFFE74C3C),
              filled: true,
            ),
            const SizedBox(width: 10),
          ],

          // End (host only)
          if (isHost && onEnd != null)
            _Btn(
              icon:   Icons.stop_circle_outlined,
              label:  'End',
              onTap:  onEnd!,
              color:  const Color(0xFFE74C3C),
              filled: true,
            ),
        ],
      ),
    );
  }
}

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
