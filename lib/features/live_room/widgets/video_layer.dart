import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/services/agora_service.dart';

/// Must be StatefulWidget — AgoraVideoView requires a stable widget tree.
class VideoLayer extends StatefulWidget {
  final bool         isHost;
  final bool         isCameraOff;
  final bool         remoteHostCameraOff;
  final bool         agoraJoined;
  final int?         remoteHostUid;
  final String?      channelId;
  final AgoraService agora;
  final String?      hostAvatarUrl;
  final String?      hostDisplayName;

  const VideoLayer({
    super.key,
    required this.isHost,
    required this.isCameraOff,
    required this.remoteHostCameraOff,
    required this.agoraJoined,
    required this.remoteHostUid,
    required this.channelId,
    required this.agora,
    this.hostAvatarUrl,
    this.hostDisplayName,
  });

  @override
  State<VideoLayer> createState() => _VideoLayerState();
}

class _VideoLayerState extends State<VideoLayer> {
  @override
  Widget build(BuildContext context) {
    final hostCameraOff = widget.isHost
        ? widget.isCameraOff
        : widget.remoteHostCameraOff;

    return Stack(
      fit: StackFit.expand,
      children: [
        const _DarkBg(),

        if (widget.agoraJoined) ...[
          if (widget.isHost)
            widget.agora.localVideoView(),

          if (!widget.isHost &&
              widget.remoteHostUid != null &&
              widget.channelId != null)
            widget.agora.remoteVideoView(
              widget.remoteHostUid!,
              widget.channelId!,
            ),
        ],

        if (!widget.agoraJoined)
          const _ConnectingOverlay(),

        // Blur + thumbnail only when camera is explicitly muted
        if (widget.agoraJoined && hostCameraOff)
          _CameraOffOverlay(
            isHost:      widget.isHost,
            avatarUrl:   widget.hostAvatarUrl,
            displayName: widget.hostDisplayName,
          ),
      ],
    );
  }
}

class _DarkBg extends StatelessWidget {
  const _DarkBg();
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin:  Alignment.topLeft,
            end:    Alignment.bottomRight,
            colors: [Color(0xFF1A0A2E), Color(0xFF0D0521)],
          ),
        ),
      );
}

class _ConnectingOverlay extends StatelessWidget {
  const _ConnectingOverlay();
  @override
  Widget build(BuildContext context) => Container(
        color: Colors.black87,
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(
                color: Color(0xFFFFD700), strokeWidth: 2),
              SizedBox(height: 14),
              Text('Connecting to stream…',
                  style: TextStyle(color: Colors.white60, fontSize: 13)),
            ],
          ),
        ),
      );
}

class _CameraOffOverlay extends StatelessWidget {
  final bool    isHost;
  final String? avatarUrl;
  final String? displayName;

  const _CameraOffOverlay({
    required this.isHost,
    this.avatarUrl,
    this.displayName,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Blur the last video frame
        BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(color: Colors.black.withOpacity(0.55)),
        ),

        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Avatar thumbnail
              Container(
                width:  96,
                height: 96,
                decoration: BoxDecoration(
                  shape:  BoxShape.circle,
                  border: Border.all(
                      color: Colors.white.withOpacity(0.3), width: 2),
                  boxShadow: [
                    BoxShadow(
                        color:      Colors.black.withOpacity(0.4),
                        blurRadius: 16),
                  ],
                ),
                child: ClipOval(
                  child: avatarUrl != null
                      ? CachedNetworkImage(
                          imageUrl:    avatarUrl!,
                          fit:         BoxFit.cover,
                          placeholder: (_, __) =>
                              _DefaultAvatar(name: displayName),
                          errorWidget: (_, __, ___) =>
                              _DefaultAvatar(name: displayName),
                        )
                      : _DefaultAvatar(name: displayName),
                ),
              ),

              const SizedBox(height: 12),

              if (displayName != null && displayName!.isNotEmpty)
                Text(
                  displayName!,
                  style: const TextStyle(
                    color:      Colors.white,
                    fontSize:   15,
                    fontWeight: FontWeight.bold,
                    shadows:    [Shadow(color: Colors.black, blurRadius: 4)],
                  ),
                ),

              const SizedBox(height: 6),

              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color:        Colors.black.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.videocam_off,
                        color: Colors.white54, size: 14),
                    const SizedBox(width: 5),
                    Text(
                      isHost ? 'Your camera is off' : 'Camera is off',
                      style: const TextStyle(
                          color: Colors.white60, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DefaultAvatar extends StatelessWidget {
  final String? name;
  const _DefaultAvatar({this.name});

  @override
  Widget build(BuildContext context) => Container(
        color: const Color(0xFF2D1B4E),
        child: Center(
          child: Text(
            name != null && name!.isNotEmpty
                ? name![0].toUpperCase()
                : '?',
            style: const TextStyle(
                color:      Colors.white,
                fontSize:   36,
                fontWeight: FontWeight.bold),
          ),
        ),
      );
}
