import 'package:flutter/material.dart';

import '../../../core/services/agora_service.dart';

/// Must be StatefulWidget — AgoraVideoView requires a stable widget tree.
/// Only renders Agora views after [agoraJoined] is true.
class VideoLayer extends StatefulWidget {
  final bool         isHost;
  final bool         isCameraOff;
  final bool         agoraJoined;    // from bloc state — wait for this
  final int?         remoteHostUid;
  final String?      channelId;
  final AgoraService agora;

  const VideoLayer({
    super.key,
    required this.isHost,
    required this.isCameraOff,
    required this.agoraJoined,
    required this.remoteHostUid,
    required this.channelId,
    required this.agora,
  });

  @override
  State<VideoLayer> createState() => _VideoLayerState();
}

class _VideoLayerState extends State<VideoLayer> {
  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Always show background
        const _DarkBg(),

        // Only render video after Agora engine has joined
        if (widget.agoraJoined) ...[
          // HOST — show local camera preview
          if (widget.isHost && !widget.isCameraOff)
            widget.agora.localVideoView(),

          // VIEWER — show remote host video
          if (!widget.isHost &&
              widget.remoteHostUid != null &&
              widget.channelId != null)
            widget.agora.remoteVideoView(
              widget.remoteHostUid!,
              widget.channelId!,
            ),
        ],

        // Loading indicator while Agora is connecting
        if (!widget.agoraJoined)
          const _ConnectingOverlay(),

        // Camera off overlay
        if (widget.agoraJoined &&
            (widget.isCameraOff ||
                (!widget.isHost && widget.remoteHostUid == null)))
          _CameraOffOverlay(isHost: widget.isHost),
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
                color:       Color(0xFFFFD700),
                strokeWidth: 2,
              ),
              SizedBox(height: 14),
              Text(
                'Connecting to stream…',
                style: TextStyle(color: Colors.white60, fontSize: 13),
              ),
            ],
          ),
        ),
      );
}

class _CameraOffOverlay extends StatelessWidget {
  final bool isHost;
  const _CameraOffOverlay({required this.isHost});

  @override
  Widget build(BuildContext context) => Container(
        color: Colors.black.withOpacity(0.75),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width:  72,
                height: 72,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFF2D1B4E),
                ),
                child: const Icon(Icons.videocam_off,
                    color: Colors.white38, size: 32),
              ),
              const SizedBox(height: 10),
              Text(
                isHost ? 'Your camera is off' : 'Host camera is off',
                style: const TextStyle(color: Colors.white60, fontSize: 13),
              ),
            ],
          ),
        ),
      );
}
