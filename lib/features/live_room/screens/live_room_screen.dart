import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dexo_live/core/api/api_client.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:ui' as ui;
import '../../party_video/party_video_picker.dart';
import '../../party_video/party_video_player.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/injection.dart';
import '../../../core/api/auth_api.dart';
import '../../../core/api/room_api.dart';
import '../bloc/live_room_bloc.dart';
import '../../../core/services/agora_service.dart';
import '../widgets/audio_seat_board.dart' show AudioSeatBoard, kSeatEmojis;
import '../widgets/games_sheet.dart';
import '../../profile/widgets/short_profile_sheet.dart';
import '../widgets/chat_overlay.dart';
import '../widgets/gift_animation_layer.dart';
import '../widgets/gift_panel.dart';
import '../widgets/live_controls.dart';
import '../widgets/voice_changer_sheet.dart';
import '../widgets/global_notify_overlay.dart';
import '../widgets/pk_battle_bar.dart';
import '../widgets/pk_video_layer.dart';
import '../widgets/pk_invite_overlay.dart';
import '../widgets/pk_invite_dialog.dart';
import '../widgets/seat_request_dialog.dart';
import '../widgets/beauty_panel.dart';
import '../widgets/music_panel.dart';
import '../widgets/background_picker_panel.dart';
import '../widgets/call_participants_overlay.dart';
import '../widgets/video_layer.dart';
import '../../../core/services/foreground_service.dart';

class LiveRoomScreen extends StatefulWidget {
  final String  roomId;
  final bool    isHost;
  final bool    feedMode; // true = opened from swipe feed
  final String? preloadToken;
  final String? preloadChannelId;
  final String? hostThumbnailUrl; // shown during connecting screen

  const LiveRoomScreen({
    super.key,
    required this.roomId,
    required this.isHost,
    this.feedMode = false,
    this.preloadToken,
    this.preloadChannelId,
    this.hostThumbnailUrl,
  });

  @override
  State<LiveRoomScreen> createState() => _LiveRoomScreenState();
}

class _LiveRoomScreenState extends State<LiveRoomScreen>
    with WidgetsBindingObserver {

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    WidgetsBinding.instance.addObserver(this);

    // Wire global notify callback ONCE here — not in builder
    context.read<LiveRoomBloc>().onGlobalNotify = (data) {
      GlobalNotifyQueue.instance.enqueue(GlobalNotifyData.fromJson(data));
    };

    // Join room — BLoC owns the AgoraService instance
    context.read<LiveRoomBloc>().add(JoinRoomEvent(
          widget.roomId,
          widget.isHost,
          agoraToken: widget.preloadToken,
          channelId:  widget.preloadChannelId,
        ));

    // Attach global notify queue once — not on every rebuild
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        GlobalNotifyQueue.instance.attach(context);
      }
    });

    // Keep app alive in background — prevents OS from killing WS/Agora
    LiveForegroundService.start(
      title: widget.isHost ? '🔴 You are live!' : '📺 Watching live',
      body:  'Tap to return to the stream',
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    GlobalNotifyQueue.instance.detach();
    context.read<LiveRoomBloc>().onGlobalNotify = null;
    LiveForegroundService.stop();
    context.read<LiveRoomBloc>().add(LeaveRoomEvent(widget.roomId));
    // Release idle HTTP connections so next screen gets fresh pool
    getIt<ApiClient>().closeIdleConnections();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final bloc = context.read<LiveRoomBloc>();
    if (state == AppLifecycleState.paused) {
      // Track that the host is in the background so room.ended events caused
      // by the OS suspending the WS socket are suppressed in the bloc.
      if (bloc.state.isHost) {
        bloc.add(SetHostBackgroundEvent(true));
      }
      if (!bloc.state.isCameraOff) {
        bloc.add(ToggleCameraEvent());
      }
    } else if (state == AppLifecycleState.resumed) {
      // Reconnect WS first so room.join is sent to the server.
      bloc.realtime.forceReconnect();
      if (bloc.state.isHost) {
        bloc.add(VerifyRoomStillLiveEvent(widget.roomId));
      } else if (bloc.state.isMeInCall) {
        // Call participant came back from background — restore broadcaster role
        // so their mic/camera publishes again. Without this they go silent.
        Future.delayed(const Duration(milliseconds: 600), () {
          if (!bloc.isClosed) {
            bloc.agora.setClientRole(true, publishCamera: !bloc.state.isCameraOff);
            if (!bloc.state.isMuted) {
              bloc.agora.muteLocalAudio(false);
            }
          }
        });
      }
    } else if (state == AppLifecycleState.detached) {
      // App is being killed — if host, end stream cleanly
      if (bloc.state.isHost) {
        bloc.add(LeaveRoomEvent(widget.roomId));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<LiveRoomBloc, LiveRoomState>(
      listenWhen: (p, c) =>
          p.pendingSeatRequest != c.pendingSeatRequest ||
          p.isBanned           != c.isBanned ||
          p.callParticipants    != c.callParticipants ||
          p.pendingCallRequest  != c.pendingCallRequest ||
          p.callRequestPending  != c.callRequestPending ||
          p.callFeedback        != c.callFeedback ||
          p.giftError           != c.giftError ||
          p.diamondReward       != c.diamondReward ||
          p.streamEnded         != c.streamEnded ||
          p.pendingPkInvite     != c.pendingPkInvite ||
          p.pkBlocked              != c.pkBlocked ||
          p.levelUpEvent            != c.levelUpEvent,
      listener: (ctx, state) {
        //Pk block check
        // if (state.pkBlocked) {

        //     ScaffoldMessenger.of(ctx).showSnackBar(
        //       const SnackBar(
        //         content: Text("PK battle in progress. Please wait."),
        //       ),
        //     );

        //     //context.go('/home');

        //   }


        // Seat request popup for host
        // Level up celebration
        if (state.levelUpEvent != null &&
            state.levelUpEvent!.userId.toString() == context.read<LiveRoomBloc>().state.currentUserId) {
          ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
            content: Row(children: [
              const Text('🎉 ', style: TextStyle(fontSize: 20)),
              Text('Level Up! You are now Level ${state.levelUpEvent!.level}',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ]),
            backgroundColor: const Color(0xFF9B59B6),
            duration: const Duration(seconds: 3),
            behavior: SnackBarBehavior.floating,
          ));
        }

        final seatReq = state.pendingSeatRequest;
        if (seatReq != null && state.isHost) {
          showDialog(
            context:            ctx,
            barrierDismissible: false,
            barrierColor:       Colors.black54,
            builder: (_) => BlocProvider.value(
              value: ctx.read<LiveRoomBloc>(),
              child: Center(
                child: SeatRequestDialog(request: seatReq),
              ),
            ),
          );
        }
        // Banned or kicked
        if (state.isBanned && !state.isHost) {
          final reason = state.banInfo?.reason ?? '';
          final isEnded = reason == 'Stream has ended.';
          if (isEnded) {
            // Show stream ended dialog
            showDialog(
              context: ctx,
              barrierDismissible: false,
              builder: (_) => AlertDialog(
                backgroundColor: const Color(0xFF1A0A2E),
                title: const Text('Stream Ended',
                    style: TextStyle(color: Colors.white)),
                content: const Text('The host has ended the stream.',
                    style: TextStyle(color: Colors.white60)),
                actions: [
                  ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      context.go('/home');
                    },
                    child: const Text('Go Back'),
                  ),
                ],
              ),
            );
          } else {
            // Banned — show message then go home
            showDialog(
              context: ctx,
              barrierDismissible: false,
              builder: (_) => AlertDialog(
                backgroundColor: const Color(0xFF1A0A2E),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: Color(0xFFE74C3C))),
                title: const Row(children: [
                  Icon(Icons.block, color: Color(0xFFE74C3C), size: 20),
                  SizedBox(width: 8),
                  Text('Banned', style: TextStyle(color: Colors.white)),
                ]),
                content: Text(
                  state.banInfo?.reason.isNotEmpty == true
                      ? state.banInfo!.reason
                      : 'You have been banned from this room.',
                  style: const TextStyle(color: Colors.white60),
                ),
                actions: [
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFE74C3C)),
                    onPressed: () {
                      Navigator.pop(ctx);
                      context.go('/home');
                    },
                    child: const Text('Go Back'),
                  ),
                ],
              ),
            );
          }
        }

        // Call rejected / full feedback for viewer
        // Stream ended — show dialog and go home (for everyone)
        if (state.streamEnded) {
          final isAdminOff = state.adminForcedOff;
          showDialog(
            context: ctx,
            barrierDismissible: false,
            builder: (_) => AlertDialog(
              backgroundColor: const Color(0xFF1A0A2E),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                      color: isAdminOff
                          ? const Color(0xFFE74C3C)
                          : const Color(0xFF6C3483))),
              title: Row(children: [
                Text(isAdminOff ? '🚫 ' : '📺 ',
                    style: const TextStyle(fontSize: 20)),
                Text(isAdminOff ? 'Stream Stopped' : 'Stream Ended',
                    style: const TextStyle(color: Colors.white)),
              ]),
              content: Text(
                isAdminOff
                    ? 'This stream has been stopped by an administrator.'
                    : 'The host has ended the stream.',
                style: const TextStyle(color: Colors.white60),
              ),
              actions: [
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      // Explicitly leave the room so Agora leaveChannel() is
                      // awaited in _onLeave before the BlocProvider tears down
                      // the bloc. Without this, close() was called immediately
                      // by the route removal and the unawaited agora.dispose()
                      // left viewers still connected in the Agora channel.
                      context.read<LiveRoomBloc>().add(LeaveRoomEvent(widget.roomId));
                      // Small delay so the bloc can process LeaveRoomEvent
                      // (cancel timers, send WS leave, dispose Agora) before
                      // GoRouter removes the route and calls bloc.close().
                      Future.delayed(const Duration(milliseconds: 400), () {
                        if (context.mounted) context.go('/home');
                      });
                    },
                    child: const Text('Go Back'),
                  ),
                ),
              ],
            ),
          );
        }

        // Diamond reward for 40+ min stream
        if (state.diamondReward > 0) {
          showDialog(
            context: ctx,
            builder: (_) => AlertDialog(
              backgroundColor: const Color(0xFF1A0A2E),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: const BorderSide(color: Color(0xFF6C3483))),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('🎉', style: TextStyle(fontSize: 48)),
                  const SizedBox(height: 12),
                  const Text('Stream Reward!',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(
                    'You streamed 40+ minutes and earned',
                    style: const TextStyle(color: Colors.white60, fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('💎 ', style: TextStyle(fontSize: 24)),
                      Text(
                        '+${state.diamondReward}',
                        style: const TextStyle(
                            color: Color(0xFF3498DB),
                            fontSize: 32,
                            fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text('diamonds',
                      style: TextStyle(color: Colors.white38, fontSize: 12)),
                ],
              ),
              actions: [
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Awesome! 🙌'),
                  ),
                ),
              ],
            ),
          );
        }

        // Gift insufficient balance error
        if (state.giftError != null) {
          ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
            content: Row(children: [
              const Text('🪙 ', style: TextStyle(fontSize: 16)),
              Expanded(child: Text(state.giftError!,
                  style: const TextStyle(color: Colors.white))),
            ]),
            backgroundColor: const Color(0xFFE74C3C),
            duration:        const Duration(seconds: 3),
            behavior:        SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10)),
          ));
        }

        if (state.callFeedback != null) {
          final msg = state.callFeedback == 'rejected'
              ? 'Your call request was declined by the host'
              : 'The call is full — maximum 3 participants';
          ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
            content: Row(
              children: [
                Icon(
                  state.callFeedback == 'rejected'
                      ? Icons.cancel_outlined
                      : Icons.group_off,
                  color: Colors.white,
                  size:  18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(msg,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 13)),
                ),
              ],
            ),
            backgroundColor: const Color(0xFFE74C3C),
            behavior:        SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10)),
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 100),
            duration: const Duration(seconds: 3),
          ));
          // Clear the feedback so it doesn't show again
          ctx.read<LiveRoomBloc>().emit(
              ctx.read<LiveRoomBloc>().state
                  .copyWith(clearCallFeedback: true));
        }

        // PK full feedback
        if (state.callFeedback == null && state.pendingPkInvite == null) {
          // pk.full handled via callFeedback
        }

        // Call request dialog for host
        final callReq = state.pendingCallRequest;
        if (callReq != null && state.isHost &&
            state.roomType == RoomType.video) {
          showDialog(
            context:            ctx,
            barrierDismissible: false,
            barrierColor:       Colors.black54,
            builder: (_) => BlocProvider.value(
              value: ctx.read<LiveRoomBloc>(),
              child: Center(
                child: _CallRequestDialog(request: callReq),
              ),
            ),
          );
        }
      },
      builder: (ctx, state) {
        return PopScope(
          canPop: false,
          onPopInvoked: (didPop) {
            if (!didPop) _showLeaveDialog(ctx, state);
          },
          child: Scaffold(
            backgroundColor: Colors.black,
            // Keep beautiful avatar loading screen until Agora is fully joined
            // This prevents showing half-loaded UI during scroll/connect
            body: (state.isLoading || (!state.isHost && !state.agoraJoined))
                ? _ConnectingScreen(
                    avatarUrl: widget.hostThumbnailUrl
                        ?? state.host?['avatar_url'] as String?,
                  )
                : _buildRoom(ctx, state),
          ),
        );
      },
    );
  }

  Widget _buildRoom(BuildContext ctx, LiveRoomState state) {
    return Stack(
      fit: StackFit.expand,
      children: [

        // ── Video / Audio background ──────────────────────────────────────
        if (state.roomType == RoomType.video && state.pkSession != null)
          // PK split screen replaces normal video
          Builder(builder: (ctx2) {
            final pk       = state.pkSession!;
            final inRoomA  = state.roomId == pk.roomAId;
            final fallback = inRoomA ? pk.roomBAgoraUid : pk.roomAAgoraUid;
            return PkVideoLayer(
              key:               ValueKey('pk_${state.pkEngineReady}'),
              session:           pk,
              agora:             ctx.read<LiveRoomBloc>().agora,
              channelId:         state.channelId ?? '',
              opponentChannelId: state.pkOpponentChannelId,
              opponentToken:     state.pkOpponentToken,
              isHost:            state.isHost,
              localUid:          int.tryParse(state.currentUserId) ?? 0,
              opponentUid:       state.pkOpponentStreamUid
                  ?? state.pkOpponentUid
                  ?? fallback,
            );
          })
        else if (state.roomType == RoomType.video)
          VideoLayer(
            agora:               ctx.read<LiveRoomBloc>().agora,
            isHost:              state.isHost,
            isCameraOff:         state.isCameraOff,
            remoteHostCameraOff: state.remoteHostCameraOff,
            agoraJoined:         state.agoraJoined,
            remoteHostUid:       state.remoteHostUid,
            channelId:           state.channelId,
            // When co-host camera is off, show their own pic not host's
            hostAvatarUrl:       state.isMeInCall && state.isCameraOff
                ? state.currentUserAvatar
                : state.host?['avatar_url'] as String?,
            hostDisplayName:     state.isMeInCall && state.isCameraOff
                ? state.currentUsername
                : (state.host?['display_name'] as String?
                   ?? state.host?['username']  as String?),
          )
        else
          _AudioBg(
            host:      state.host,
            roomType:  state.roomType,
            bgUrl:     state.currentBgUrl,
          ),

        // ── PK battle bar (audio rooms only — video uses split screen) ─────
        if (state.pkSession != null && state.roomType != RoomType.video)
          Positioned(
            top:   MediaQuery.of(ctx).padding.top + 56,
            left:  0,
            right: 0,
            child: PkBattleBar(session: state.pkSession!),
          ),

        // ── Top bar ───────────────────────────────────────────────────────
        Positioned(
          top: 0, left: 0, right: 0,
          child: _TopBar(
            state:   state,
            onClose: () => _showLeaveDialog(ctx, state),
          ),
        ),

        // ── Seat request pending indicator (viewer side) ───────────────────
        if (state.seatRequestPending)
          Positioned(
            top:  MediaQuery.of(ctx).padding.top + 64,
            left: 0, right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color:        Colors.black87,
                  borderRadius: BorderRadius.circular(20),
                  border:       Border.all(color: const Color(0xFF6C3483)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 14, height: 14,
                      child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFFFFD700)),
                    ),
                    SizedBox(width: 10),
                    Text('Waiting for host to accept…',
                        style: TextStyle(
                            color: Colors.white70, fontSize: 13)),
                  ],
                ),
              ),
            ),
          ),

        // ── Live timer (host only) ───────────────────────────────────────────
        if (state.isHost)
          Positioned(
            top:   MediaQuery.of(ctx).padding.top + 72,
            right: 12,
            child: const _LiveTimer(),
          ),

        // ── Music mini-bar (host, when music playing) ─────────────────────────
        if (state.isHost && state.currentMusicTrack != null)
          Positioned(
            bottom: 120,
            left:   12,
            right:  12,
            child: _MusicMiniBar(
              trackName: state.currentMusicTrack!,
              isPlaying: state.isMusicPlaying,
              onPause: () async {
                await ctx.read<LiveRoomBloc>().agora.pauseAudioMix();
                ctx.read<LiveRoomBloc>().setMusicState(
                    state.currentMusicTrack, false);
              },
              onResume: () async {
                await ctx.read<LiveRoomBloc>().agora.resumeAudioMix();
                ctx.read<LiveRoomBloc>().setMusicState(
                    state.currentMusicTrack, true);
              },
              onStop: () async {
                await ctx.read<LiveRoomBloc>().agora.stopAudioMix();
                ctx.read<LiveRoomBloc>().setMusicState(null, false);
              },
            ),
          ),

        // ── Audio party seat board ────────────────────────────────────────
        if (state.roomType == RoomType.audioBoard)
          Positioned(
            top:   MediaQuery.of(ctx).padding.top + 100,
            left:  0,
            right: 0,
            child: AudioSeatBoard(
              seats:          state.seats,
              currentUserId:  state.currentUserId,
              isHost:         state.isHost,
              host:           state.host,
              isHostSpeaking: state.isHostSpeaking,
              seatEmojis:     state.seatEmojis,
              onSeatTap: (i) =>
                  ctx.read<LiveRoomBloc>().add(SeatTapEvent(i)),
            ),
          ),

        // ── Call participants overlay (thumbnail boxes top-right) ─────────
        if (state.roomType == RoomType.video &&
            state.callParticipants.isNotEmpty)
          Positioned(
            top:    MediaQuery.of(ctx).padding.top + 64,
            right:  8,
            bottom: 140, // leave room for controls at bottom
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: state.callParticipants
                  .where((p) => p.userId != (state.host?['id']?.toString() ?? ''))
                  .map((p) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _ParticipantTile(
                    participant:   p,
                    agora:         ctx.read<LiveRoomBloc>().agora,
                    channelId:     state.channelId ?? '',
                    isHost:        state.isHost,
                    bloc:          ctx.read<LiveRoomBloc>(),
                    currentUserId: state.currentUserId,
                  ),
                )).toList(),
              ),
            ),
          ),

        // ── PK invite overlay (floating, top-right) ──────────────────────
        if (state.pendingPkInvite != null)
          PkInviteOverlay(
            pkSessionId:      state.pendingPkInvite!['pk_session_id'] as String? ?? '',
            challengerName:   state.pendingPkInvite!['challenger_name'] as String? ?? '',
            challengerAvatar: state.pendingPkInvite!['challenger_avatar'] as String?,
            challengerRoomId: state.pendingPkInvite!['challenger_room_id'] as String? ?? '',
            onDismiss: () => ctx.read<LiveRoomBloc>()
                .add(DismissPkInviteEvent()),
          ),

        // ── In-call controls bar (viewer who joined call) ─────────────────
        if (state.isMeInCall && !state.isHost)
          Positioned(
            top:   MediaQuery.of(ctx).padding.top + 60,
            left:  0,
            right: 0,
            child: _InCallBar(
              isMuted:     state.isMuted,
              isCameraOff: state.isCameraOff,
              bloc:        ctx.read<LiveRoomBloc>(),
            ),
          ),

        // ── Chat overlay (toggleable) ─────────────────────────────────────
        if (state.chatVisible)
          Positioned(
            bottom: 130,
            left:   12,
            right:  100,
            height: 200,
            child:  ChatOverlay(messages: state.chatMessages),
          ),

        // ── Gift SVGA animation ───────────────────────────────────────────
        if (state.activeGift != null)
          GiftAnimationLayer(
            gift:       state.activeGift!,
            onComplete: () =>
                ctx.read<LiveRoomBloc>().add(GiftAnimationDoneEvent()),
          ),

        // ── Bottom controls ───────────────────────────────────────────────
        Positioned(
          bottom: 0, left: 0, right: 0,
          child: LiveControls(
            isHost:         state.isHost,
            isMuted:        state.isMuted,
            isCameraOff:    state.isCameraOff,
            isVideoRoom:    state.roomType == RoomType.video,
            onChat:         () => _openChat(ctx),
            onGift: (state.pkSession == null || state.roomType == RoomType.audioBoard)
                ? () => _openGifts(ctx, state)
                : null,
            onShare: () {
              final roomId = state.roomId;
              final title  = state.host?['display_name'] as String? ?? 'King Live Pro';
              Share.share(
                '🔴 ${title} is live! Join the stream:\nhttps://luxliveapi.nebulaqueststudios.com/live/${roomId}',
                subject: 'Watch $title on King Live Pro',
              );
            },
            onToggleMute:   () =>
                ctx.read<LiveRoomBloc>().add(ToggleMuteEvent()),
            onToggleCamera: () =>
                ctx.read<LiveRoomBloc>().add(ToggleCameraEvent()),
            onSwitchCamera: () =>
                ctx.read<LiveRoomBloc>().add(SwitchCameraEvent()),
            beautyEnabled:  ctx.read<LiveRoomBloc>().beauty.isEnabled,
            onMusic: state.isHost
                ? () {
                    final agora = ctx.read<LiveRoomBloc>().agora;
                    showModalBottomSheet(
                      context:            ctx,
                      isScrollControlled: true,
                      backgroundColor:    Colors.transparent,
                      builder: (_) => BlocProvider.value(
                        value: ctx.read<LiveRoomBloc>(),
                        child: MusicPanel(
                          isPlaying:        state.isMusicPlaying,
                          currentTrackName: state.currentMusicTrack,
                          onPlay: (path) async {
                            await agora.startAudioMix(path);
                            final name = path.split('/').last;
                            ctx.read<LiveRoomBloc>().setMusicState(name, true);
                          },
                          onPause: () async {
                            await agora.pauseAudioMix();
                            ctx.read<LiveRoomBloc>().setMusicState(
                                state.currentMusicTrack, false);
                          },
                          onResume: () async {
                            await agora.resumeAudioMix();
                            ctx.read<LiveRoomBloc>().setMusicState(
                                state.currentMusicTrack, true);
                          },
                          onStop: () async {
                            await agora.stopAudioMix();
                            ctx.read<LiveRoomBloc>().setMusicState(null, false);
                          },
                        ),
                      ),
                    );
                  }
                : null,
            onScreenShare: (state.isHost && state.roomType == RoomType.audioBoard)
                ? () => PartyVideoPickerModal.show(ctx)
                : null,
            isScreenSharing:  state.isScreenSharing,
            iAmOnSeat: state.isHost ||
                state.seats.any((s) => s.userId == state.currentUserId),
            onEmoji: (state.roomType == RoomType.audioBoard &&
                (state.isHost ||
                    state.seats.any((s) => s.userId == state.currentUserId)))
                ? () => _openEmojiPanel(ctx)
                : null,

            onBackground: (state.isHost && (state.roomType == RoomType.audioBoard || state.roomType == RoomType.audio))
                ? () => showModalBottomSheet(
                    context:            ctx,
                    isScrollControlled: true,
                    backgroundColor:    Colors.transparent,
                    builder: (_) => BlocProvider.value(
                      value: ctx.read<LiveRoomBloc>(),
                      child: BackgroundPickerPanel(roomId: state.roomId),
                    ),
                  )
                : null,
            // Show voice changer for anyone who can speak:
            // host in any audio room, or seated participant in audio board,
            // or call participant in video room
            onVoiceChanger: (state.isHost ||
                state.isMeInCall ||
                state.seats.any((s) =>
                    s.userId != null && s.userId == state.currentUserId))
                ? () => VoiceChangerSheet.show(
                    ctx, ctx.read<LiveRoomBloc>().agora)
                : null,
            onBeauty: ((state.isHost || state.isMeInCall) && state.roomType == RoomType.video)
                ? () => _openBeauty(ctx)
                : null,
            onPk: (state.isHost &&
                    state.callParticipants.isEmpty &&
                    state.pkSession == null &&
                    state.roomType != RoomType.audioBoard)
                ? () => _openPkDialog(ctx, state)
                : null,
            onFollow: !state.isHost
                ? () => ctx.read<LiveRoomBloc>().add(FollowHostEvent())
                : null,
            onToggleChat: () => ctx.read<LiveRoomBloc>().add(ToggleChatVisibilityEvent()),
            chatVisible: state.chatVisible,
            isFollowingHost: state.isFollowingHost,
            onJoinCall: (state.roomType == RoomType.video &&
                    !state.isHost && !state.isMeInCall &&
                    !state.callRequestPending &&
                    state.callParticipants.length < 3)
                ? () => _requestJoinCall(ctx)
                : null,
            joinCallPending: state.callRequestPending,
            onLeaveCall: state.isMeInCall
                ? () => ctx.read<LiveRoomBloc>().add(LeaveCallEvent())
                : null,
            onGames: () => GamesSheet.show(
                ctx,
                userId: state.currentUserId,
                roomId: state.roomId,
              ),
            onEnd: state.isHost ? () => _endStream(ctx) : null,
          ),
        ),

        // ── Party video player — floats over everything ──────────────────────
        if (state.roomType == RoomType.audioBoard &&
            state.isScreenSharing &&
            state.partyVideoUrl != null)
          PartyVideoPlayer(
            key:              ValueKey('pv_\${state.partyVideoUrl}'),
            videoUrl:         state.partyVideoUrl!,
            initialPosition:  state.videoPosition,
            initiallyPlaying: state.videoIsPlaying,
            isHost:           state.isHost,
            offset:           state.videoBoxOffset,
            onDrag:           (o) => ctx.read<LiveRoomBloc>()
                .add(UpdateVideoBoxOffsetEvent(o)),
            onClose:          () {
              if (state.isHost) {
                ctx.read<LiveRoomBloc>().add(StopPartyVideoEvent());
              }
            },
          ),
      ],
    );
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  void _openEmojiPanel(BuildContext ctx) {
    showModalBottomSheet(
      context:         ctx,
      backgroundColor: const Color(0xFF1A0A2E),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 40, height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2)),
            ),
            const Text('Send Emoji',
                style: TextStyle(color: Colors.white, fontSize: 15,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10, runSpacing: 10,
              children: List.generate(kSeatEmojis.length, (idx) {
                return GestureDetector(
                  onTap: () {
                    ctx.read<LiveRoomBloc>().add(SendSeatEmojiEvent(idx));
                    Navigator.pop(ctx);
                  },
                  child: Container(
                    width: 52, height: 52,
                    decoration: BoxDecoration(
                      color: const Color(0xFF2D1B4E),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: const Color(0xFF9B59B6).withOpacity(0.3)),
                    ),
                    child: Center(
                      child: Text(kSeatEmojis[idx],
                          style: const TextStyle(fontSize: 26)),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }

  void _openPkDialog(BuildContext ctx, LiveRoomState state) {
    showModalBottomSheet(
      context:            ctx,
      backgroundColor:    const Color(0xFF1A0A2E),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => BlocProvider.value(
        value: ctx.read<LiveRoomBloc>(),
        child: PkInviteDialog(roomId: state.roomId),
      ),
    );
  }

  void _requestJoinCall(BuildContext ctx) {
    ctx.read<LiveRoomBloc>().add(RequestCallJoinEvent());
    ScaffoldMessenger.of(ctx).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.video_call, color: Colors.white, size: 18),
            SizedBox(width: 10),
            Text(
              'Request sent — waiting for host to accept',
              style: TextStyle(color: Colors.white, fontSize: 13),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF6C3483),
        behavior:        SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 100),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _openBeauty(BuildContext ctx) {
    final bloc = ctx.read<LiveRoomBloc>();
    showModalBottomSheet(
      context:         ctx,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => BeautyPanel(
        agora:  bloc.agora,
        beauty: bloc.beauty,
      ),
    );
  }

  void _openChat(BuildContext ctx) {
    showModalBottomSheet(
      context:            ctx,
      isScrollControlled: true,
      backgroundColor:    Colors.transparent,
      builder: (_) => _ChatInput(
        onSend: (msg) =>
            ctx.read<LiveRoomBloc>().add(SendChatEvent(widget.roomId, msg)),
      ),
    );
  }

  void _openGifts(BuildContext ctx, LiveRoomState state) {
    final hostId = (state.host?['id'] as int?) ?? 0;

    // During PK — show both battlers in gift panel
    final isPk = state.pkSession != null;
    int targetId;

    if (state.roomType == RoomType.audioBoard) {
      targetId = hostId;
    } else if (state.isHost) {
      targetId = state.remoteHostUid ?? 0;
    } else {
      targetId = hostId;
    }
    if (targetId == 0 && !isPk) return;

    showModalBottomSheet(
      context:            ctx,
      backgroundColor:    const Color(0xFF1A0A2E),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => BlocProvider.value(
        value: ctx.read<LiveRoomBloc>(),
        child: GiftPanel(
          roomId:       widget.roomId,
          hostUserId:   targetId,
          pkSession:    isPk ? state.pkSession : null,
          currentRoomId: widget.roomId,
        ),
      ),
    );
  }

  void _endStream(BuildContext ctx) {
    showDialog(
      context: ctx,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A0A2E),
        title:   const Text('End Stream?',
            style: TextStyle(color: Colors.white)),
        content: const Text('Are you sure you want to end the stream?',
            style: TextStyle(color: Colors.white60)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child:     const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              ctx.read<LiveRoomBloc>().add(LeaveRoomEvent(widget.roomId));
              context.go('/home');
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE74C3C)),
            child: const Text('End'),
          ),
        ],
      ),
    );
  }

  void _showRandomPkInviteDialog(BuildContext ctx, Map<String, dynamic> invite) {
    final pkSessionId    = invite['pk_session_id']     as String? ?? '';
    final challengerName = invite['challenger_name']   as String? ?? 'Unknown';
    final challengerRoom = invite['challenger_room_id'] as String? ?? '';
    final avatar         = invite['challenger_avatar'] as String? ?? '';

    showDialog(
      context:            ctx,
      barrierDismissible: false,
      builder: (_) {
        int _secs = 10;
        return StatefulBuilder(
          builder: (ctx2, setState) {
            // countdown
            Future.delayed(const Duration(seconds: 1), () {
              if (ctx2.mounted && _secs > 0) setState(() => _secs--);
              if (_secs == 0 && ctx2.mounted) {
                Navigator.pop(ctx2);
                ctx.read<LiveRoomBloc>().add(StopRandomPkSearchEvent());
              }
            });
            return AlertDialog(
              backgroundColor: const Color(0xFF1A0A2E),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              title: const Text('⚔️ PK Battle Invite',
                  style: TextStyle(color: Colors.white, fontSize: 16)),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                CircleAvatar(
                  radius: 32,
                  backgroundImage: avatar.isNotEmpty
                      ? NetworkImage(avatar) : null,
                  child: avatar.isEmpty
                      ? const Icon(Icons.person, color: Colors.white)
                      : null,
                ),
                const SizedBox(height: 12),
                Text(challengerName,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text('wants to PK battle with you!',
                    style: const TextStyle(
                        color: Colors.white54, fontSize: 13)),
                const SizedBox(height: 16),
                // Countdown ring
                Container(
                  width: 48, height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _secs <= 2
                          ? const Color(0xFFE74C3C)
                          : const Color(0xFF9B59B6),
                      width: 3,
                    ),
                  ),
                  child: Center(
                    child: Text('$_secs',
                        style: TextStyle(
                          color: _secs <= 2
                              ? const Color(0xFFE74C3C)
                              : Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        )),
                  ),
                ),
                const SizedBox(height: 4),
                const Text('Auto-reject when timer ends',
                    style: TextStyle(color: Colors.white24, fontSize: 10)),
              ]),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(ctx2);
                    ctx.read<LiveRoomBloc>().add(RespondPkInviteEvent(
                        pkSessionId: pkSessionId, accepted: false));
                    ctx.read<LiveRoomBloc>().add(StopRandomPkSearchEvent());
                  },
                  child: const Text('Decline',
                      style: TextStyle(color: Colors.white38)),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(ctx2);
                    // Respond via WS — reuse existing pk.response
                    ctx.read<LiveRoomBloc>().add(RespondPkInviteEvent(
                        pkSessionId: pkSessionId, accepted: true));
                    ctx.read<LiveRoomBloc>().add(StopRandomPkSearchEvent());
                  },
                  style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF9B59B6)),
                  child: const Text('Accept ⚔️',
                      style: TextStyle(color: Colors.white)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _openYoutubeDialog(BuildContext ctx, LiveRoomState state) {
    final ctrl = TextEditingController(text: state.partyVideoUrl ?? '');
    showDialog(
      context:            ctx,
      barrierDismissible: true,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A0A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(children: const [
          Text('▶️ ', style: TextStyle(fontSize: 16)),
          Text('Play Video for Everyone',
              style: TextStyle(color: Colors.white, fontSize: 15)),
        ]),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller:  ctrl,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: InputDecoration(
              hintText:        'Paste YouTube URL...',
              hintStyle:       const TextStyle(color: Colors.white38),
              filled:          true,
              fillColor:       const Color(0xFF2D1B4E),
              border:          OutlineInputBorder(borderRadius: BorderRadius.circular(8),
                               borderSide: BorderSide.none),
              prefixIcon: const Icon(Icons.link, color: Colors.white38, size: 18),
            ),
          ),
        ]),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.white38)),
          ),
          if (state.isScreenSharing)
            TextButton(
              onPressed: () {
                ctx.read<LiveRoomBloc>().add(ToggleScreenShareEvent());
                Navigator.pop(ctx);
              },
              child: const Text('Stop', style: TextStyle(color: Color(0xFFE74C3C))),
            ),
          ElevatedButton(
            onPressed: () {
              final url = ctrl.text.trim();
              if (url.isEmpty) return;
              ctx.read<LiveRoomBloc>().add(SetYoutubeUrlEvent(url));
              if (!state.isScreenSharing) {
                ctx.read<LiveRoomBloc>().add(ToggleScreenShareEvent());
              }
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF9B59B6)),
            child: Text(state.isScreenSharing ? 'Update' : 'Play',
                style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showLeaveDialog(BuildContext ctx, LiveRoomState state) {
    if (state.isHost) {
      _endStream(ctx);
    } else {
      ctx.read<LiveRoomBloc>().add(LeaveRoomEvent(widget.roomId));
      context.go('/home');
    }
  }
}

// ── Sub-widgets ───────────────────────────────────────────────────────────────

// ── Draggable Video Box ──────────────────────────────────────────────────────

class _DraggableVideoBox extends StatelessWidget {
  final Offset         offset;
  final ValueChanged<Offset> onDrag;
  final VoidCallback?  onClose;
  final Widget         child;

  const _DraggableVideoBox({
    super.key,
    required this.offset,
    required this.onDrag,
    required this.child,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: offset.dx,
      top:  offset.dy,
      child: GestureDetector(
        onPanUpdate: (d) => onDrag(Offset(
          (offset.dx + d.delta.dx).clamp(0, MediaQuery.of(context).size.width  - 200),
          (offset.dy + d.delta.dy).clamp(0, MediaQuery.of(context).size.height - 150),
        )),
        child: Container(
          width:  220,
          height: 140,
          decoration: BoxDecoration(
            color:        Colors.black,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF9B59B6), width: 1.5),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 12),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: Stack(
              children: [
                child,
                // Drag handle bar
                Positioned(
                  top: 0, left: 0, right: 0,
                  child: Container(
                    height: 24,
                    color:  Colors.black.withOpacity(0.6),
                    child: Row(children: [
                      const SizedBox(width: 8),
                      const Icon(Icons.drag_indicator, color: Colors.white38, size: 14),
                      const Spacer(),
                      if (onClose != null)
                        GestureDetector(
                          onTap: onClose,
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(Icons.close, color: Colors.white70, size: 14),
                          ),
                        ),
                      const SizedBox(width: 4),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── YouTube WebView ───────────────────────────────────────────────────────────

class _YoutubeWebView extends StatefulWidget {
  final String url;
  const _YoutubeWebView({required this.url});
  @override
  State<_YoutubeWebView> createState() => _YoutubeWebViewState();
}

class _YoutubeWebViewState extends State<_YoutubeWebView> {
  late final WebViewController _ctrl;

  String _toEmbedUrl(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null) return raw;
    String? id;
    if (uri.host.contains('youtu.be')) {
      id = uri.pathSegments.firstOrNull;
    } else if (uri.queryParameters.containsKey('v')) {
      id = uri.queryParameters['v'];
    }
    if (id != null && id.isNotEmpty) {
      // Use youtube-nocookie for better WebView compatibility
      // origin param helps with embed restrictions
      return 'https://www.youtube-nocookie.com/embed/$id'
          '?autoplay=1&playsinline=1&controls=1&rel=0&modestbranding=1';
    }
    return raw;
  }

  @override
  void initState() {
    super.initState();
    _ctrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(
        // Desktop user agent — YouTube embed works better with it
        'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) '
        'AppleWebKit/537.36 (KHTML, like Gecko) '
        'Chrome/120.0.0.0 Safari/537.36',
      )
      ..setBackgroundColor(Colors.black)
      ..loadRequest(Uri.parse(_toEmbedUrl(widget.url)));
  }

  @override
  void didUpdateWidget(_YoutubeWebView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _ctrl.loadRequest(Uri.parse(_toEmbedUrl(widget.url)));
    }
  }

  @override
  Widget build(BuildContext context) => WebViewWidget(controller: _ctrl);
}

// ── Connecting Screen ────────────────────────────────────────────────────────

class _ConnectingScreen extends StatefulWidget {
  final String? avatarUrl;
  const _ConnectingScreen({this.avatarUrl});

  @override
  State<_ConnectingScreen> createState() => _ConnectingScreenState();
}

class _ConnectingScreenState extends State<_ConnectingScreen>
    with TickerProviderStateMixin {
  late AnimationController _pulseCtrl;
  late AnimationController _rotateCtrl;
  late Animation<double>   _pulse1;
  late Animation<double>   _pulse2;
  late Animation<double>   _pulse3;

  @override
  void initState() {
    super.initState();

    _pulseCtrl = AnimationController(
      vsync:    this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();

    _rotateCtrl = AnimationController(
      vsync:    this,
      duration: const Duration(seconds: 8),
    )..repeat();

    // Staggered pulse rings
    _pulse1 = Tween<double>(begin: 0.85, end: 1.4).animate(
      CurvedAnimation(
        parent: _pulseCtrl,
        curve:  const Interval(0.0, 0.6, curve: Curves.easeOut),
      ),
    );
    _pulse2 = Tween<double>(begin: 0.85, end: 1.6).animate(
      CurvedAnimation(
        parent: _pulseCtrl,
        curve:  const Interval(0.15, 0.75, curve: Curves.easeOut),
      ),
    );
    _pulse3 = Tween<double>(begin: 0.85, end: 1.9).animate(
      CurvedAnimation(
        parent: _pulseCtrl,
        curve:  const Interval(0.3, 0.9, curve: Curves.easeOut),
      ),
    );
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _rotateCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size   = MediaQuery.of(context).size;
    final avatar = widget.avatarUrl;

    return Stack(
      fit: StackFit.expand,
      children: [
        // ── Blurred background ──────────────────────────────────────────────
        if (avatar != null)
          Image.network(
            avatar,
            fit:         BoxFit.cover,
            width:       size.width,
            height:      size.height,
            errorBuilder: (_, __, ___) => Container(color: const Color(0xFF0F0A1A)),
          )
        else
          Container(color: const Color(0xFF0F0A1A)),

        // Dark overlay
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin:  Alignment.topCenter,
              end:    Alignment.bottomCenter,
              colors: [
                Colors.black.withOpacity(0.5),
                Colors.black.withOpacity(0.75),
                Colors.black.withOpacity(0.9),
              ],
            ),
          ),
        ),

        // ── Blur effect ─────────────────────────────────────────────────────
        if (avatar != null)
          Positioned.fill(
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 25, sigmaY: 25),
              child:  Container(color: Colors.black.withOpacity(0.3)),
            ),
          ),

        // ── Pulsing rings + center avatar ───────────────────────────────────
        Center(
          child: AnimatedBuilder(
            animation: _pulseCtrl,
            builder:   (_, __) {
              const baseSize = 110.0;
              return SizedBox(
                width:  baseSize * 2.2,
                height: baseSize * 2.2,
                child:  Stack(
                  alignment: Alignment.center,
                  children: [
                    // Outer ring 3
                    _PulseRing(
                      scale:   _pulse3.value,
                      opacity: (1 - _pulse3.value / 1.9).clamp(0.0, 0.5),
                      size:    baseSize,
                      color:   const Color(0xFF9B59B6),
                    ),
                    // Outer ring 2
                    _PulseRing(
                      scale:   _pulse2.value,
                      opacity: (1 - _pulse2.value / 1.6).clamp(0.0, 0.6),
                      size:    baseSize,
                      color:   const Color(0xFFFFD700),
                    ),
                    // Inner ring 1
                    _PulseRing(
                      scale:   _pulse1.value,
                      opacity: (1 - _pulse1.value / 1.4).clamp(0.0, 0.7),
                      size:    baseSize,
                      color:   Colors.white,
                    ),

                    // ── Rotating gradient border ───────────────────────────
                    AnimatedBuilder(
                      animation: _rotateCtrl,
                      builder:   (_, child) => Transform.rotate(
                        angle: _rotateCtrl.value * 2 * 3.14159,
                        child: child,
                      ),
                      child: Container(
                        width:     baseSize + 8,
                        height:    baseSize + 8,
                        decoration: BoxDecoration(
                          shape:    BoxShape.circle,
                          gradient: const SweepGradient(
                            colors: [
                              Color(0xFF9B59B6),
                              Color(0xFFFFD700),
                              Color(0xFFE74C3C),
                              Color(0xFF9B59B6),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // ── Center avatar ──────────────────────────────────────
                    Container(
                      width:      baseSize,
                      height:     baseSize,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF2D1B4E),
                        boxShadow: [
                          BoxShadow(
                            color:      const Color(0xFF9B59B6).withOpacity(0.6),
                            blurRadius: 24,
                            spreadRadius: 4,
                          ),
                        ],
                      ),
                      child: ClipOval(
                        child: avatar != null
                            ? Image.network(
                                avatar,
                                fit:          BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    const Icon(Icons.person,
                                        color: Colors.white54, size: 48),
                              )
                            : const Icon(Icons.person,
                                color: Colors.white54, size: 48),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _PulseRing extends StatelessWidget {
  final double scale;
  final double opacity;
  final double size;
  final Color  color;

  const _PulseRing({
    required this.scale,
    required this.opacity,
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Transform.scale(
        scale: scale,
        child: Container(
          width:  size,
          height: size,
          decoration: BoxDecoration(
            shape:  BoxShape.circle,
            border: Border.all(
              color: color.withOpacity(opacity),
              width: 2.5,
            ),
          ),
        ),
      );
}

class _AudioBg extends StatelessWidget {
  final Map<String, dynamic>? host;
  final RoomType              roomType;
  final String?               bgUrl;
  const _AudioBg({
    required this.host,
    required this.roomType,
    this.bgUrl,
  });

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          gradient: bgUrl == null
              ? const RadialGradient(
                  center: Alignment(0, -0.3),
                  radius: 1.2,
                  colors: [Color(0xFF2D1B4E), Color(0xFF0F0A1A)],
                )
              : null,
          image: bgUrl != null
              ? DecorationImage(
                  image: CachedNetworkImageProvider(bgUrl!),
                  fit:   BoxFit.cover,
                )
              : null,
        ),
        child: roomType == RoomType.audio
            ? _AudioHostBanner(host: host)
            : null,
      );
}

class _AudioHostBanner extends StatelessWidget {
  final Map<String, dynamic>? host;
  const _AudioHostBanner({required this.host});

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width:  100,
              height: 100,
              decoration: BoxDecoration(
                shape:  BoxShape.circle,
                color:  const Color(0xFF2D1B4E),
                border: Border.all(
                    color: const Color(0xFFFFD700), width: 3),
                image: host?['avatar_url'] != null
                    ? DecorationImage(
                        image: NetworkImage(host!['avatar_url'] as String),
                        fit:   BoxFit.cover,
                      )
                    : null,
              ),
              child: host?['avatar_url'] == null
                  ? const Icon(Icons.mic,
                      color: Color(0xFFFFD700), size: 44)
                  : null,
            ),
            const SizedBox(height: 14),
            Text(
              host?['username'] as String? ?? 'Host',
              style: const TextStyle(
                color:      Colors.white,
                fontSize:   18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.mic, color: Color(0xFF27AE60), size: 14),
                SizedBox(width: 4),
                Text('Audio Live',
                    style: TextStyle(color: Colors.white54, fontSize: 12)),
              ],
            ),
          ],
        ),
      );
}

String _fmtCount(int n) {
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
  if (n >= 1000)    return '${(n / 1000).toStringAsFixed(1)}K';
  return '$n';
}

class _TopBar extends StatelessWidget {
  final LiveRoomState state;
  final VoidCallback  onClose;
  const _TopBar({required this.state, required this.onClose});

  void _showViewers(BuildContext context, LiveRoomState state) {
    showModalBottomSheet(
      context:            context,
      isScrollControlled: true,
      backgroundColor:    Colors.transparent,
      useSafeArea:        true,
      builder: (_) => BlocProvider.value(
        value: context.read<LiveRoomBloc>(),
        child: _ViewersSheet(
          currentUserId: state.currentUserId,
          roomId:        state.roomId,
          isHost:        state.isHost,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
          12, MediaQuery.of(context).padding.top + 8, 12, 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin:  Alignment.topCenter,
          end:    Alignment.bottomCenter,
          colors: [Colors.black.withOpacity(0.7), Colors.transparent],
        ),
      ),
      child: Row(
        children: [
          // Host avatar + name
          CircleAvatar(
            radius: 16,
            backgroundImage: state.host?['avatar_url'] != null
                ? NetworkImage(state.host!['avatar_url'] as String)
                : null,
            backgroundColor: const Color(0xFF2D1B4E),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  state.host?['username'] as String? ?? '',
                  style: const TextStyle(
                    color:      Colors.white,
                    fontSize:   13,
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Row(
                  children: [
                    Container(
                      width:  6,
                      height: 6,
                      margin: const EdgeInsets.only(right: 4),
                      decoration: const BoxDecoration(
                        color:  Color(0xFFE74C3C),
                        shape:  BoxShape.circle,
                      ),
                    ),
                    const Text('LIVE',
                        style: TextStyle(
                          color:      Color(0xFFE74C3C),
                          fontSize:   10,
                          fontWeight: FontWeight.bold,
                        )),
                  ],
                ),
              ],
            ),
          ),
          // Viewer count — tappable to see who's watching
          GestureDetector(
            onTap: () => _showViewers(context, state),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color:        Colors.black54,
                borderRadius: BorderRadius.circular(14),
                border:       Border.all(color: Colors.white12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.remove_red_eye_outlined,
                      color: Color(0xFFFFD700), size: 13),
                  const SizedBox(width: 4),
                  Text(
                    _fmtCount(state.viewerCount),
                    style: const TextStyle(
                      color:      Colors.white,
                      fontSize:   12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          // Host's diamond balance (visible to all)
          _Pill(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('💎', style: TextStyle(fontSize: 11)),
                const SizedBox(width: 3),
                Text('${state.hostDiamondBalance}',
                    style: const TextStyle(
                      color:      Color(0xFF3498DB),
                      fontSize:   11,
                    )),
              ],
            ),
          ),

          const SizedBox(width: 6),
          // Close
          GestureDetector(
            onTap: onClose,
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color:  Colors.black45,
                shape:  BoxShape.circle,
              ),
              child: const Icon(Icons.close, color: Colors.white, size: 16),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final Widget child;
  const _Pill({required this.child});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color:        Colors.black45,
          borderRadius: BorderRadius.circular(12),
        ),
        child: child,
      );
}

class _ChatInput extends StatefulWidget {
  final ValueChanged<String> onSend;
  const _ChatInput({required this.onSend});
  @override
  State<_ChatInput> createState() => _ChatInputState();
}

class _ChatInputState extends State<_ChatInput> {
  final _ctrl = TextEditingController();
  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        color:   const Color(0xFF1A0A2E),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _ctrl,
                autofocus:  true,
                style:      const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText:  'Say something…',
                  hintStyle: const TextStyle(color: Colors.white38),
                  filled:    true,
                  fillColor: Colors.white10,
                  border:    OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide:   BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 10),
                ),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () {
                if (_ctrl.text.trim().isNotEmpty) {
                  widget.onSend(_ctrl.text.trim());
                  Navigator.pop(context);
                }
              },
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFFFFD700),
                ),
                child: const Icon(Icons.send,
                    color: Colors.black, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Call participant thumbnail tile ──────────────────────────────────────────

class _ParticipantTile extends StatelessWidget {
  final CallParticipant participant;
  final AgoraService    agora;
  final String          channelId;
  final bool            isHost;
  final LiveRoomBloc    bloc;
  final String          currentUserId;

  const _ParticipantTile({
    required this.participant,
    required this.agora,
    required this.channelId,
    required this.isHost,
    required this.bloc,
    required this.currentUserId,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width:  90,
      height: 130,
      decoration: BoxDecoration(
        color:        const Color(0xFF1A0A2E),
        borderRadius: BorderRadius.circular(10),
        border:       Border.all(color: const Color(0xFFFFD700), width: 1.5),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.4), blurRadius: 8),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Remote video or avatar fallback
            if (!participant.isCameraOff && agora.isInitialized)
              // Show local preview for self, remote view for others
              participant.userId == currentUserId
                  ? agora.localVideoView()
                  : agora.remoteVideoView(participant.uid, channelId)
            else
              Container(
                color: const Color(0xFF2D1B4E),
                child: Center(
                  child: CircleAvatar(
                    radius: 22,
                    backgroundImage: participant.avatarUrl != null
                        ? NetworkImage(participant.avatarUrl!)
                        : null,
                    backgroundColor: const Color(0xFF6C3483),
                    child: participant.avatarUrl == null
                        ? Text(
                            participant.username.isNotEmpty
                                ? participant.username[0].toUpperCase()
                                : '?',
                            style: const TextStyle(
                                color: Colors.white, fontSize: 16),
                          )
                        : null,
                  ),
                ),
              ),

            // Camera off overlay
            if (participant.isCameraOff)
              Container(
                color: Colors.black54,
                child: const Center(
                  child: Icon(Icons.videocam_off,
                      color: Colors.white38, size: 18),
                ),
              ),

            // Name bar at bottom
            Positioned(
              bottom: 0, left: 0, right: 0,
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
                          color: Colors.white, fontSize: 9,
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

            // Host kick button
            if (isHost)
              Positioned(
                top: 4, right: 4,
                child: GestureDetector(
                  onTap: () =>
                      bloc.add(KickFromCallEvent(participant.userId)),
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color:  Colors.black54,
                      shape:  BoxShape.circle,
                    ),
                    child: const Icon(Icons.close,
                        color: Colors.white70, size: 11),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Call request dialog (shown to host) ──────────────────────────────────────

class _CallRequestDialog extends StatelessWidget {
  final CallRequest request;
  const _CallRequestDialog({required this.request});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin:  const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color:        const Color(0xFF1A0A2E),
        borderRadius: BorderRadius.circular(20),
        border:       Border.all(color: const Color(0xFF6C3483)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('📹 Call Join Request',
              style: TextStyle(
                color:      Colors.white,
                fontSize:   16,
                fontWeight: FontWeight.bold,
              )),
          const SizedBox(height: 16),
          CircleAvatar(
            radius: 28,
            backgroundImage: request.avatarUrl != null
                ? NetworkImage(request.avatarUrl!)
                : null,
            backgroundColor: const Color(0xFF2D1B4E),
            child: request.avatarUrl == null
                ? Text(
                    request.username.isNotEmpty
                        ? request.username[0].toUpperCase()
                        : '?',
                    style: const TextStyle(
                        color: Colors.white, fontSize: 20),
                  )
                : null,
          ),
          const SizedBox(height: 10),
          Text(request.username,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          const Text('wants to join your video call',
              style: TextStyle(color: Colors.white54, fontSize: 13)),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    context.read<LiveRoomBloc>().add(
                          RespondCallRequestEvent(
                            userId:   request.userId,
                            accepted: false,
                          ),
                        );
                    Navigator.pop(context);
                  },
                  style: OutlinedButton.styleFrom(
                    side:            const BorderSide(color: Colors.white24),
                    foregroundColor: Colors.white54,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('Decline'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    context.read<LiveRoomBloc>().add(
                          RespondCallRequestEvent(
                            userId:   request.userId,
                            accepted: true,
                          ),
                        );
                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF27AE60),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10))),
                  child: const Text('Accept'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── In-call control bar for co-broadcaster ────────────────────────────────────

class _InCallBar extends StatelessWidget {
  final bool         isMuted;
  final bool         isCameraOff;
  final LiveRoomBloc bloc;

  const _InCallBar({
    required this.isMuted,
    required this.isCameraOff,
    required this.bloc,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color:        Colors.black.withOpacity(0.7),
          borderRadius: BorderRadius.circular(30),
          border:       Border.all(color: const Color(0xFFFFD700)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _CallCtrlBtn(
              icon:  isMuted ? Icons.mic_off : Icons.mic_none,
              color: isMuted ? const Color(0xFFE74C3C) : Colors.white,
              onTap: () => bloc.add(CallToggleMuteEvent()),
            ),
            const SizedBox(width: 12),
            _CallCtrlBtn(
              icon:  isCameraOff ? Icons.videocam_off : Icons.videocam_outlined,
              color: isCameraOff ? const Color(0xFFE74C3C) : Colors.white,
              onTap: () => bloc.add(CallToggleCameraEvent()),
            ),
            const SizedBox(width: 12),
            _CallCtrlBtn(
              icon:  Icons.call_end,
              color: const Color(0xFFE74C3C),
              label: 'Leave',
              onTap: () => bloc.add(LeaveCallEvent()),
            ),
          ],
        ),
      ),
    );
  }
}

class _CallCtrlBtn extends StatelessWidget {
  final IconData     icon;
  final Color        color;
  final String?      label;
  final VoidCallback onTap;
  const _CallCtrlBtn({
    required this.icon,
    required this.color,
    required this.onTap,
    this.label,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width:  40,
              height: 40,
              decoration: BoxDecoration(
                color:  color.withOpacity(0.15),
                shape:  BoxShape.circle,
                border: Border.all(color: color.withOpacity(0.5)),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            if (label != null) ...[
              const SizedBox(height: 2),
              Text(label!,
                  style: TextStyle(color: color, fontSize: 9)),
            ],
          ],
        ),
      );
}

// ── Viewers Sheet ─────────────────────────────────────────────────────────────

class _ViewersSheet extends StatefulWidget {
  final String currentUserId;
  final String roomId;
  final bool   isHost;

  const _ViewersSheet({
    required this.currentUserId,
    required this.roomId,
    this.isHost = false,
  });

  @override
  State<_ViewersSheet> createState() => _ViewersSheetState();
}

class _ViewersSheetState extends State<_ViewersSheet> {
  final _roomApi = getIt<RoomApi>();

  List<Map<String, dynamic>> _viewers    = [];
  bool                       _loading    = true;
  final Map<String, bool>    _followState  = {};
  final Set<String>          _loadingUsers = {};

  @override
  void initState() {
    super.initState();
    _loadViewers();
  }

  Future<void> _loadViewers() async {
    setState(() => _loading = true);
    try {
      final list = await _roomApi.getRoomViewers(widget.roomId);
      setState(() {
        _viewers = list;
        for (final v in list) {
          final id = v['user_id']?.toString() ?? v['id']?.toString() ?? '';
          _followState[id] = v['is_following'] as bool? ?? false;
        }
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> _toggleFollow(String userId, bool isFollowing) async {
    setState(() {
      _loadingUsers.add(userId);
      _followState[userId] = !isFollowing;
    });
    try {
      final api = getIt<AuthApi>();
      if (isFollowing) {
        await api.unfollowUser(userId);
      } else {
        await api.followUser(userId);
      }
    } catch (_) {
      setState(() => _followState[userId] = isFollowing);
    }
    setState(() => _loadingUsers.remove(userId));
  }

  int _displayId(dynamic id) {
    final n = int.tryParse(id.toString()) ?? 0;
    return 100000 + n;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.6,
      decoration: const BoxDecoration(
        color:        Color(0xFF1A0A2E),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          // Handle
          Container(
            width:  40, height: 4,
            margin: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white24, borderRadius: BorderRadius.circular(2)),
          ),

          // Title
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.remove_red_eye_outlined,
                  color: Color(0xFFFFD700), size: 16),
              const SizedBox(width: 6),
              Text(
                _loading ? 'Viewers' : '${_viewers.length} Watching',
                style: const TextStyle(
                  color: Colors.white, fontSize: 16,
                  fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Divider(color: Colors.white12),

          // List
          Expanded(
            child: _viewers.isEmpty
                ? const Center(
                    child: Text('No viewers yet',
                        style: TextStyle(color: Colors.white38)))
                : ListView.separated(
                    padding:     const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 4),
                    itemCount:   _viewers.length,
                    separatorBuilder: (_, __) =>
                        const Divider(color: Colors.white10, height: 1),
                    itemBuilder: (_, i) {
                      final v          = _viewers[i];
                      final id         = v['user_id']?.toString() ??
                                         v['id']?.toString() ?? '';
                      final username   = v['username']   as String? ?? '';
                      final avatarUrl  = v['avatar']     as String? ??
                                         v['avatar_url'] as String?;
                      final level      = v['level']      as int? ?? 1;
                      final isMe       = id == widget.currentUserId;
                      final isFollowing = _followState[id] ?? false;
                      final isLoading   = _loadingUsers.contains(id);

                      final fixedAvatar = avatarUrl != null &&
                              avatarUrl.isNotEmpty
                          ? (avatarUrl.startsWith('http')
                              ? avatarUrl
                              : 'https://$avatarUrl')
                          : null;

                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 2),
                        onTap: () => ShortProfileSheet.show(context, id),
                        leading: Stack(
                          children: [
                            CircleAvatar(
                              radius:          20,
                              backgroundColor: const Color(0xFF2D1B4E),
                              backgroundImage: fixedAvatar != null
                                  ? CachedNetworkImageProvider(fixedAvatar)
                                  : null,
                              child: fixedAvatar == null
                                  ? Text(
                                      username.isNotEmpty
                                          ? username[0].toUpperCase()
                                          : '?',
                                      style: const TextStyle(
                                          color: Colors.white))
                                  : null,
                            ),
                            // Level badge
                            Positioned(
                              bottom: 0, right: 0,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 3, vertical: 1),
                                decoration: BoxDecoration(
                                  color:        const Color(0xFF6C3483),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text('$level',
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 8,
                                        fontWeight: FontWeight.bold)),
                              ),
                            ),
                          ],
                        ),
                        title: Text(
                          username,
                          style: const TextStyle(
                            color: Colors.white, fontSize: 13,
                            fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          'ID: ${_displayId(id)}',
                          style: const TextStyle(
                              color: Color(0xFF9B59B6), fontSize: 10)),
                        trailing: isMe
                            ? const Text('You',
                                style: TextStyle(
                                    color: Colors.white38, fontSize: 11))
                            : widget.isHost
                                ? _HostViewerActions(
                                    userId:   id,
                                    username: username,
                                    bloc:     context.read<LiveRoomBloc>(),
                                  )
                                : isLoading
                                    ? const SizedBox(
                                        width: 60, height: 28,
                                        child: Center(child: SizedBox(
                                          width: 16, height: 16,
                                          child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Color(0xFFFFD700)),
                                        )),
                                      )
                                    : GestureDetector(
                                        onTap: () =>
                                            _toggleFollow(id, isFollowing),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 5),
                                          decoration: BoxDecoration(
                                            color: isFollowing
                                                ? Colors.white10
                                                : const Color(0xFF6C3483),
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            border: isFollowing
                                                ? Border.all(
                                                    color: Colors.white24)
                                                : null,
                                          ),
                                          child: Text(
                                            isFollowing ? 'Following' : 'Follow',
                                            style: TextStyle(
                                              color: isFollowing
                                                  ? Colors.white54
                                                  : Colors.white,
                                              fontSize:   11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ── Live Timer ────────────────────────────────────────────────────────────────

class _LiveTimer extends StatefulWidget {
  const _LiveTimer();
  @override
  State<_LiveTimer> createState() => _LiveTimerState();
}

class _LiveTimerState extends State<_LiveTimer> {
  late Timer  _timer;
  int         _seconds = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _seconds++);
    });
  }

  @override
  void dispose() { _timer.cancel(); super.dispose(); }

  String get _formatted {
    final h = _seconds ~/ 3600;
    final m = (_seconds % 3600) ~/ 60;
    final s = _seconds % 60;
    if (h > 0) {
      final hs = h.toString().padLeft(2, '0');
      final ms = m.toString().padLeft(2, '0');
      final ss = s.toString().padLeft(2, '0');
      return '$hs:$ms:$ss';
    }
    final ms = m.toString().padLeft(2, '0');
    final ss = s.toString().padLeft(2, '0');
    return '$ms:$ss';
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color:        Colors.black54,
          borderRadius: BorderRadius.circular(12),
          border:       Border.all(color: Colors.white12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6, height: 6,
              decoration: const BoxDecoration(
                  color: Color(0xFFE74C3C), shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text(_formatted,
                style: const TextStyle(
                    color: Colors.white, fontSize: 11,
                    fontWeight: FontWeight.bold)),
          ],
        ),
      );
}

// ── Music Mini Bar ────────────────────────────────────────────────────────────

class _MusicMiniBar extends StatelessWidget {
  final String       trackName;
  final bool         isPlaying;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onStop;

  const _MusicMiniBar({
    required this.trackName,
    required this.isPlaying,
    required this.onPause,
    required this.onResume,
    required this.onStop,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color:        Colors.black.withOpacity(0.75),
          borderRadius: BorderRadius.circular(12),
          border:       Border.all(color: const Color(0xFF6C3483)),
        ),
        child: Row(
          children: [
            const Icon(Icons.music_note,
                color: Color(0xFF9B59B6), size: 16),
            const SizedBox(width: 8),
            Expanded(
              child: Text(trackName,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 12),
                  overflow: TextOverflow.ellipsis),
            ),
            GestureDetector(
              onTap: isPlaying ? onPause : onResume,
              child: Icon(
                isPlaying ? Icons.pause : Icons.play_arrow,
                color: Colors.white, size: 20),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: onStop,
              child: const Icon(Icons.stop,
                  color: Colors.white54, size: 20)),
          ],
        ),
      );
}

// ── Host viewer actions ───────────────────────────────────────────────────────

class _HostViewerActions extends StatelessWidget {
  final String       userId;
  final String       username;
  final LiveRoomBloc bloc;
  const _HostViewerActions({
    required this.userId,
    required this.username,
    required this.bloc,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _show(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color:        Colors.white10,
          borderRadius: BorderRadius.circular(14),
          border:       Border.all(color: Colors.white12),
        ),
        child: const Icon(Icons.more_horiz, color: Colors.white54, size: 16),
      ),
    );
  }

  void _show(BuildContext context) {
    showModalBottomSheet(
      context:         context,
      backgroundColor: const Color(0xFF1A0A2E),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40, height: 4,
              margin: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(username,
                  style: const TextStyle(
                      color: Colors.white54, fontSize: 12)),
            ),
            ListTile(
              leading: const Icon(Icons.close,
                  color: Color(0xFFE74C3C), size: 22),
              title:   const Text('Kick from room',
                  style: TextStyle(
                      color: Color(0xFFE74C3C), fontSize: 14)),
              onTap: () {
                Navigator.pop(context);
                bloc.add(KickFromRoomEvent(userId));
              },
            ),
            ListTile(
              leading: Icon(Icons.block,
                  color: Colors.red.shade900, size: 22),
              title:   Text('Ban from room',
                  style: TextStyle(
                      color: Colors.red.shade900, fontSize: 14)),
              onTap: () {
                Navigator.pop(context);
                bloc.add(BanFromRoomEvent(userId));
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}