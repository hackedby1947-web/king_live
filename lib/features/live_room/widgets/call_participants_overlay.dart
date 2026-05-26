import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/services/agora_service.dart';
import '../../../core/widgets/framed_avatar.dart';
import '../bloc/live_room_bloc.dart';

/// Shows thumbnail-sized video boxes for co-broadcasters in the call.
/// Positioned in the top-right corner. Max 3 participants.
class CallParticipantsOverlay extends StatelessWidget {
  final AgoraService agora;

  const CallParticipantsOverlay({super.key, required this.agora});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LiveRoomBloc, LiveRoomState>(
      buildWhen: (p, c) => p.callParticipants != c.callParticipants,
      builder: (ctx, state) {
        if (state.callParticipants.isEmpty) return const SizedBox.shrink();

        return Positioned(
          top:   MediaQuery.of(context).padding.top + 64,
          right: 8,
          child: Column(
            children: state.callParticipants.map((p) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _ParticipantTile(
                  participant: p,
                  agora:       agora,
                  isHost:      state.isHost,
                  channelId:   state.channelId ?? '',
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }
}

// ── Participant tile ──────────────────────────────────────────────────────────

class _ParticipantTile extends StatelessWidget {
  final CallParticipant participant;
  final AgoraService    agora;
  final bool            isHost;
  final String          channelId;

  const _ParticipantTile({
    required this.participant,
    required this.agora,
    required this.isHost,
    required this.channelId,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPress: isHost ? () => _showHostMenu(context) : null,
      child: Container(
        width:  90,
        height: 130,
        decoration: BoxDecoration(
          color:        const Color(0xFF1A0A2E),
          borderRadius: BorderRadius.circular(10),
          border:       Border.all(color: const Color(0xFFFFD700), width: 1.5),
          boxShadow: [
            BoxShadow(
              color:       Colors.black.withOpacity(0.4),
              blurRadius:  8,
              spreadRadius: 1,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: Stack(
            fit: StackFit.expand,
            children: [

              // ── Remote video or avatar fallback ────────────────────────────
              if (!participant.isCameraOff && agora.isInitialized)
                agora.remoteVideoView(participant.uid, channelId)
              else
                _AvatarFallback(
                  username:  participant.username,
                  avatarUrl: participant.avatarUrl,
                  frameUrl:  participant.frameUrl,
                ),

              // ── Camera-off overlay — blur + avatar ─────────────────────────
              if (participant.isCameraOff)
                ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                        child: Container(color: Colors.black.withOpacity(0.6)),
                      ),
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FramedAvatar(
                              avatarUrl: participant.avatarUrl,
                              frameUrl:  participant.frameUrl,
                              size:      44,
                            ),
                            const SizedBox(height: 4),
                            const Icon(Icons.videocam_off,
                                color: Colors.white54, size: 14),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

              // ── Bottom name bar ────────────────────────────────────────────
              Positioned(
                bottom: 0,
                left:   0,
                right:  0,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 6, vertical: 4),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin:  Alignment.topCenter,
                      end:    Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withOpacity(0.8),
                      ],
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          participant.username,
                          style: const TextStyle(
                            color:      Colors.white,
                            fontSize:   9,
                            fontWeight: FontWeight.bold,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (participant.isMuted)
                        const Icon(Icons.mic_off,
                            color: Color(0xFFE74C3C), size: 10),
                    ],
                  ),
                ),
              ),

              // ── Host kick button ───────────────────────────────────────────
              if (isHost)
                Positioned(
                  top:   4,
                  right: 4,
                  child: GestureDetector(
                    onTap: () => context.read<LiveRoomBloc>()
                        .add(KickFromCallEvent(participant.userId)),
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        color: Colors.black54,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close,
                          color: Colors.white70, size: 12),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showHostMenu(BuildContext context) {
    showModalBottomSheet(
      context:         context,
      backgroundColor: const Color(0xFF1A0A2E),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.phone_disabled,
                  color: Color(0xFFE74C3C)),
              title: Text(
                'Remove ${participant.username} from call',
                style: const TextStyle(color: Colors.white),
              ),
              onTap: () {
                Navigator.pop(context);
                context.read<LiveRoomBloc>()
                    .add(KickFromCallEvent(participant.userId));
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ── Avatar fallback ───────────────────────────────────────────────────────────

class _AvatarFallback extends StatelessWidget {
  final String  username;
  final String? avatarUrl;
  final String? frameUrl;

  const _AvatarFallback({
    required this.username,
    this.avatarUrl,
    this.frameUrl,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF2D1B4E),
      child: Center(
        child: FramedAvatar(
          avatarUrl: avatarUrl,
          frameUrl:  frameUrl,
          size:      44,
        ),
      ),
    );
  }
}