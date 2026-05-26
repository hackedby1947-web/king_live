import 'dart:convert';
import 'dart:async';
import 'package:dexo_live/core/api/api_client.dart';
import 'package:dexo_live/core/di/injection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/api/gift_api.dart';
import '../../../core/api/room_api.dart';
import '../../../core/models/ban_info.dart';
import '../../../core/models/chat_message.dart';
import '../../../core/models/gift.dart';
import '../../../core/models/gift_animation.dart';
import '../../../core/models/pk_session.dart';
import '../../../core/models/realtime_event.dart';
import '../../../core/models/room_seat.dart';
import 'package:dio/dio.dart';
import '../../../core/services/agora_service.dart';
import '../../../core/services/beauty_service.dart';
import '../../../core/services/realtime_service.dart';
import '../widgets/audio_seat_board.dart' show kSeatEmojis;
import '../../party_video/party_video_api.dart';

part 'live_room_event.dart';
part 'live_room_state.dart';

class LiveRoomBloc extends Bloc<LiveRoomEvent, LiveRoomState> {
  final RealtimeService _realtime;
  final RoomApi         _roomApi;
  final GiftApi         _giftApi;
  final AgoraService    _agora;

  final BeautyService  _beauty    = BeautyService();
  final PartyVideoApi  _videoApi  = PartyVideoApi(client: getIt<ApiClient>());

  AgoraService    get agora    => _agora;
  BeautyService   get beauty   => _beauty;
  RealtimeService get realtime => _realtime;

  StreamSubscription<RealtimeEvent>? _eventSub;
  Map<String, dynamic>?               _pendingSeatData;
  List<CallParticipant>                _pendingCallParticipants = [];
  Timer? _heartbeatTimer;
  Timer? _viewerCountTimer;
  bool   _roomJoinSent  = false;
  bool   _joinCancelled = false; // set true when LeaveRoomEvent fires mid-join
  bool   _isHostInBackground = false;
  void Function(Map<String, dynamic>)? onGlobalNotify; // true while host has minimised the app
  String? _previousRoomId;
  CancelToken _cancelToken = CancelToken(); // cancelled on leave to free connection pool      // room we were in before this join (for deferred WS leave)

  LiveRoomBloc({
    required RealtimeService realtime,
    required RoomApi         roomApi,
    required GiftApi         giftApi,
    required AgoraService    agora,
  })  : _realtime = realtime,
        _roomApi  = roomApi,
        _giftApi  = giftApi,
        _agora    = agora,
        super(const LiveRoomState()) {
    on<JoinRoomEvent>(_onJoin);
    on<LeaveRoomEvent>(_onLeave);
    on<SetHostBackgroundEvent>((e, _) => _isHostInBackground = e.isInBackground);
    on<VerifyRoomStillLiveEvent>(_onVerifyRoom);
    on<AgoraJoinedEvent>(_onAgoraJoined);
    on<AgoraRemoteUserJoinedEvent>(_onRemoteJoined);
    on<AgoraRemoteUserLeftEvent>(_onRemoteLeft);
    on<AgoraRemoteVideoMutedEvent>(_onRemoteVideoMuted);
    on<RealtimeEventReceived>(_onRealtime);
    on<SendChatEvent>(_onSendChat);
    on<SendGiftEvent>(_onSendGift);
    on<SeatTapEvent>(_onSeatTap);
    on<SeatRequestApproveEvent>(_onSeatApprove);
    on<GiftAnimationDoneEvent>(_onGiftDone);
    on<KickFromRoomEvent>(_onKickFromRoom);
    on<BanFromRoomEvent>(_onBanFromRoom);
    on<LockSeatEvent>(_onLockSeat);
    on<DeboardSeatEvent>(_onDeboardSeat);
    on<ToggleMuteEvent>(_onToggleMute);
    on<OpenBeautyPanelEvent>((_,__) {});
    on<RequestCallJoinEvent>(_onRequestCall);
    on<RespondCallRequestEvent>(_onRespondCall);
    on<LeaveCallEvent>(_onLeaveCall);
    on<KickFromCallEvent>(_onKickFromCall);
    on<CallToggleCameraEvent>(_onCallToggleCamera);
    on<CallToggleMuteEvent>(_onCallToggleMute);
    on<StartPkSearchEvent>(_onStartPk);
    on<StartRandomPkSearchEvent>(_onStartRandomPk);
    on<StopRandomPkSearchEvent>(_onStopRandomPk);
    on<PkEngineReadyEvent>((_, emit) => emit(state.copyWith(pkEngineReady: true)));
    on<DismissPkInviteEvent>((_, emit) => emit(state.copyWith(clearPkInvite: true)));
    on<RespondPkInviteEvent>((e, emit) {
      _realtime.respondPk(e.pkSessionId, e.accepted);
      emit(state.copyWith(clearRandomPkInvite: true));
    });
    on<FollowHostEvent>(_onFollowHost);
    on<ToggleCameraEvent>(_onToggleCamera);
    on<SwitchCameraEvent>(_onSwitchCamera);
    on<SendSeatEmojiEvent>(_onSendSeatEmoji);
    on<SeatEmojiClearEvent>((e, emit) {
      final updated = Map<int, String>.from(state.seatEmojis)..remove(e.seatIndex);
      emit(state.copyWith(seatEmojis: updated));
    });
    on<ToggleChatVisibilityEvent>((_, emit) =>
        emit(state.copyWith(chatVisible: !state.chatVisible)));
    on<ToggleScreenShareEvent>(_onToggleScreenShare);
    on<PlayPartyVideoEvent>(_onPlayVideo);
    on<PausePartyVideoEvent>(_onPauseVideo);
    on<ResumePartyVideoEvent>(_onResumeVideo);
    on<SeekPartyVideoEvent>(_onSeekVideo);
    on<StopPartyVideoEvent>(_onStopVideo);
    on<VideoPositionUpdateEvent>((e, emit) =>
        emit(state.copyWith(videoPosition: e.position)));
    on<SetYoutubeUrlEvent>((e, emit) => emit(state.copyWith(partyVideoUrl: e.url)));
    on<UpdateVideoBoxOffsetEvent>((e, emit) =>
        emit(state.copyWith(videoBoxOffset: e.offset)));
  }

  // ── Join ──────────────────────────────────────────────────────────────────

  Future<void> _onJoin(JoinRoomEvent e, Emitter<LiveRoomState> emit) async {
    // Reset cancellation flag and create fresh cancel token for this join
    _joinCancelled = false;
    _cancelToken   = CancelToken();

    emit(state.copyWith(
      isLoading: true,
      roomId:    e.roomId,
      isHost:    e.isHost,
    ));

    _eventSub?.cancel();
    _roomJoinSent = false;
    _eventSub = _realtime.events.listen((ev) {
      add(RealtimeEventReceived(ev));
      if (ev.type == 'connected' && state.roomId.isNotEmpty && _roomJoinSent) {
        _realtime.joinRoom(state.roomId);
      }
    });

    // Store previous room — WS leave/join happens AFTER Agora joins
    // This prevents leaving the old WS room before the user is fully on the new one
    _previousRoomId = state.roomId.isNotEmpty ? state.roomId : null;
    // Do NOT send room.join yet — deferred until after Agora joins successfully

    Future.microtask(() async {
      try {
        final viewers = await _roomApi.getRoomViewers(e.roomId);
        if (!isClosed) {
          add(RealtimeEventReceived(RealtimeEvent(
            type: 'viewers.loaded',
            data: {'viewers': viewers},
          )));
        }
      } catch (_) {}
    });

    if (e.isHost) {
      _roomApi.heartbeat(e.roomId);
      _heartbeatTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        _roomApi.heartbeat(e.roomId);
      });
    }

    _viewerCountTimer = Timer.periodic(const Duration(seconds: 10), (_) async {
      try {
        final count = await _roomApi.getViewerCount(e.roomId);
        if (!isClosed) emit(state.copyWith(viewerCount: count));
      } catch (_) {}
    });

    try {
      final roomData = await _roomApi.getRoom(e.roomId, cancelToken: _cancelToken);

      // Check if user swiped away while we were fetching
      if (_joinCancelled || isClosed) return;

      // Use cached gifts if already loaded — gifts never change per session
      final gifts = state.availableGifts.isNotEmpty
          ? state.availableGifts
          : await _giftApi.getGifts();

      if (_joinCancelled || isClosed) return;
      final roomJson = roomData['room'] as Map<String, dynamic>;
      final type     = _parseType(roomJson['type'] as String? ?? 'video');
      final seats    = List.generate(
        roomJson['seat_count'] as int? ?? 16,
        RoomSeat.empty,
      );

      final token   = e.agoraToken ?? roomData['agora_token'] as String?;
      final channel = e.channelId  ?? roomJson['agora_channel_id'] as String?;
      final uid     = int.tryParse(roomData['current_user_id'].toString()) ?? 0;
      final hostUid = (roomJson['host'] as Map<String, dynamic>?)?['id'] as int?;

      final initialSeats = _pendingSeatData != null
          ? _applySeatsData(seats, _pendingSeatData!)
          : seats;
      _pendingSeatData = null;

      // Apply any call participants that arrived in room.state before getRoom completed
      final initialCallParticipants = _pendingCallParticipants.isNotEmpty
          ? _pendingCallParticipants
          : state.callParticipants;
      _pendingCallParticipants = [];

      emit(state.copyWith(
        isLoading:           false,
        roomType:            type,
        host:                roomJson['host'] as Map<String, dynamic>?,
        channelId:           channel,
        agoraToken:          token,
        hostUid:             hostUid,
        availableGifts:      gifts,
        seats:               initialSeats,
        currentUserId:       roomData['current_user_id'].toString(),
        isFollowingHost:     roomData['is_following'] as bool? ?? false,
        currentBgUrl: (roomData['current_bg_url'] as String?) ?? state.currentBgUrl,
        currentUsername:     roomData['current_username']  as String? ?? '',
        currentUserAvatar:   roomData['current_user_avatar'] as String?,
        currentUserLevel:    roomData['current_user_level']    as int? ?? state.currentUserLevel,
        userCoinBalance:     roomData['user_coin_balance']     as int? ?? 0,
        hostDiamondBalance:  roomData['host_diamond_balance']  as int? ?? 0,
        viewerCount:         state.viewerCount > 0
            ? state.viewerCount
            : (roomData['viewer_count'] as int? ?? 0),
        callParticipants:    initialCallParticipants,
      ));

      // FIX 3: Joiner sees their own join message locally.
      // Server broadcasts user.joined to everyone EXCEPT the joining user,
      // so the joiner never receives it — add it locally here.
      if (!e.isHost) {
        final selfJoin = ChatMessage.system(
          userId:     roomData['current_user_id'].toString(),
          username:   roomData['current_username'] as String? ?? '',
          avatarUrl:  roomData['current_user_avatar'] as String?,
          systemType: 'joined',
        );
        final chats = List<ChatMessage>.from(state.chatMessages)..add(selfJoin);
        emit(state.copyWith(chatMessages: chats));
      }

      final isVideo = type == RoomType.video;
      await _agora.initialize(isVideo: isVideo);

      _agora.onJoinedChannel    = () => add(AgoraJoinedEvent());
      _agora.onUserJoined       = (u) => add(AgoraRemoteUserJoinedEvent(u));
      _agora.onUserOffline      = (u) => add(AgoraRemoteUserLeftEvent(u));
      _agora.onRemoteVideoMuted = (uid, muted) => add(AgoraRemoteVideoMutedEvent(uid, muted));
      _agora.onError            = (msg) {
        debugPrint('[LiveRoomBloc] Agora error: $msg');
        if (!isClosed) {
          add(RealtimeEventReceived(RealtimeEvent(
            type: 'agora.error',
            data: {'message': msg},
          )));
        }
      };
      _agora.onUserSpeaking = (uid) {
        // Check if host is speaking
        if (uid == state.hostUid) {
          emit(state.copyWith(isHostSpeaking: true));
          Future.delayed(const Duration(milliseconds: 800), () {
            if (!isClosed) emit(state.copyWith(isHostSpeaking: false));
          });
          return;
        }
        // Check seat participants
        final seats = List<RoomSeat>.from(state.seats);
        for (var i = 0; i < seats.length; i++) {
          final seat = seats[i];
          if (seat.agoraUid == null) continue;
          if (seat.agoraUid == uid) {
            if (seat.isMuted) return;
            seats[i] = seat.copyWith(isSpeaking: true);
            emit(state.copyWith(seats: seats));
            Future.delayed(const Duration(milliseconds: 600), () {
              if (!isClosed) {
                final resetSeats  = List<RoomSeat>.from(state.seats);
                final currentSeat = resetSeats[i];
                if (currentSeat.agoraUid == uid) {
                  resetSeats[i] = currentSeat.copyWith(isSpeaking: false);
                  emit(state.copyWith(seats: resetSeats));
                }
              }
            });
            break;
          }
        }
      };

      if (token != null && channel != null) {
        // Final cancellation check before Agora join
        if (_joinCancelled || isClosed) return;
        debugPrint('[LiveRoomBloc] 🔑 Token: $token');
        debugPrint('[LiveRoomBloc] 📡 Channel: $channel');
        debugPrint('[LiveRoomBloc] 👤 UID: $uid  isHost: ${e.isHost}');
        await _agora.joinChannel(
          token:     token,
          channelId: channel,
          uid:       uid,
          isHost:    e.isHost,
        );

        // ── Agora joined — NOW switch WS rooms ──────────────────────────────
        // User is fully on the new stream. Leave old WS room and join new one.
        if (!_joinCancelled && !isClosed) {
          // Leave old room first
          if (_previousRoomId != null && _previousRoomId != e.roomId) {
            _realtime.leaveRoom(_previousRoomId!);
            debugPrint('[LiveRoomBloc] WS left old room: $_previousRoomId');
          }
          _previousRoomId = null;

          // Join new room
          if (_realtime.isConnected) {
            _realtime.joinRoom(e.roomId);
            _roomJoinSent = true;
            debugPrint('[LiveRoomBloc] WS joined new room: ${e.roomId}');
          } else {
            _realtime.events
                .where((ev) => ev.type == 'connected')
                .first
                .timeout(const Duration(seconds: 8),
                    onTimeout: () => RealtimeEvent.error('WS timeout'))
                .then((_) {
              if (!_joinCancelled && !isClosed) {
                _realtime.joinRoom(e.roomId);
                _roomJoinSent = true;
              }
            });
          }
        }
      } else {
        debugPrint('[LiveRoomBloc] ❌ Cannot join — token=$token channel=$channel');
      }
    } catch (err) {
      // Ignore cancellation — user swiped away intentionally
      if (err is DioException && err.type == DioExceptionType.cancel) return;

      final msg = err.toString().toLowerCase();
      if (msg.contains('ended') || msg.contains('404') ||
          msg.contains('not found') || msg.contains('has ended')) {
        emit(state.copyWith(isLoading: false, streamEnded: true));
      } else {
        emit(state.copyWith(isLoading: false));
      }
    }
  }

  // ── Leave ─────────────────────────────────────────────────────────────────

  Future<void> _onLeave(LeaveRoomEvent e, Emitter<LiveRoomState> emit) async {
    // Cancel any in-progress join immediately — frees Dio connection pool
    _joinCancelled = true;
    _cancelToken.cancel('room_left');

    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _viewerCountTimer?.cancel();
    _viewerCountTimer = null;

    // Cancel event subscription IMMEDIATELY — critical for feed mode.
    // The 200ms delay was causing old bloc to still receive WS events
    // while the new room's bloc was already joining. This caused gifts/chat
    // to route to the wrong room on the server.
    _eventSub?.cancel();
    _eventSub = null;

    if (state.isHost) {
      // Step 1: Broadcast stream.end to all audience FIRST — before disconnecting
      // This ensures audience gets the signal before WS closes
      if (_roomJoinSent) {
        _realtime.sendStreamEnd(e.roomId);
        await Future.delayed(const Duration(milliseconds: 300));
      }

      // Step 2: Call REST to mark room ended and get reward
      try {
        final result = await _roomApi.endRoom(e.roomId);
        final reward = result['diamond_reward'] as int? ?? 0;
        if (reward > 0) emit(state.copyWith(diamondReward: reward));
      } catch (_) {}
    }

    // Send WS leave only if we successfully joined WS
    if (_roomJoinSent) {
      _realtime.leaveRoom(e.roomId);
      debugPrint('[LiveRoomBloc] WS leave sent for ${e.roomId}');
    }
    _roomJoinSent  = false;
    _previousRoomId = null;

    await _agora.dispose();
  }

  // ── Verify room still live after background resume ────────────────────────

  Future<void> _onVerifyRoom(VerifyRoomStillLiveEvent e, Emitter<LiveRoomState> emit) async {
    try {
      final room = await _roomApi.getRoom(e.roomId);
      final status = room['status'] as String? ?? 'live';
      if (status == 'ended') {
        debugPrint('[LiveRoomBloc] Room confirmed ended by server after long background — showing dialog');
        emit(state.copyWith(streamEnded: true));
      } else {
        debugPrint('[LiveRoomBloc] Room still live after background resume ✓');
      }
    } catch (err) {
      // 404 or network error — treat as ended so the host isn't stuck
      debugPrint('[LiveRoomBloc] Room verify failed ($err) — treating as ended');
      emit(state.copyWith(streamEnded: true));
    } finally {
      // Always clear the flag here — verification is the single owner of this
      _isHostInBackground = false;
    }
  }

  // ── Agora callbacks ───────────────────────────────────────────────────────

  void _onAgoraJoined(AgoraJoinedEvent e, Emitter<LiveRoomState> emit) {
    emit(state.copyWith(agoraJoined: true));
  }

  void _onRemoteJoined(AgoraRemoteUserJoinedEvent e, Emitter<LiveRoomState> emit) {
    // Screen share for audio board is now WebView-based (no Agora video track)
    // So we don't set screenShareUid here anymore
    if (state.roomType == RoomType.video) {
      if (e.uid == state.hostUid) {
        emit(state.copyWith(remoteHostUid: e.uid, remoteHostCameraOff: false));
      }
      // Note: camera state is updated via _onRemoteVideoMuted when Agora
      // reports whether the remote user is publishing video or not.
      // We do NOT set isCameraOff here — let Agora tell us the actual state.
    } else {
      final uids = List<int>.from(state.remoteAudioUids)..add(e.uid);
      emit(state.copyWith(remoteAudioUids: uids));
    }
  }

  void _onRemoteLeft(AgoraRemoteUserLeftEvent e, Emitter<LiveRoomState> emit) {
    if (state.screenShareUid == e.uid) {
      emit(state.copyWith(clearScreenShare: true));
      return;
    }
    if (state.remoteHostUid == e.uid) {
      emit(state.copyWith(remoteHostUid: null));
    }
    final uids = List<int>.from(state.remoteAudioUids)..remove(e.uid);
    emit(state.copyWith(remoteAudioUids: uids));
  }

  void _onRemoteVideoMuted(AgoraRemoteVideoMutedEvent e, Emitter<LiveRoomState> emit) {
    if (e.uid == state.remoteHostUid || e.uid == state.hostUid) {
      emit(state.copyWith(remoteHostCameraOff: e.isMuted));
      return;
    }
    // Update call participant camera state based on Agora's report
    // This is the source of truth — fires for ALL remote users including
    // those already publishing when a new viewer joins
    final participants = state.callParticipants.map((p) {
      if (p.uid == e.uid) return p.copyWith(isCameraOff: e.isMuted);
      return p;
    }).toList();
    if (participants.toString() != state.callParticipants.toString()) {
      emit(state.copyWith(callParticipants: participants));
    }
  }

  Future<void> _onRealtime(RealtimeEventReceived e, Emitter<LiveRoomState> emit) async {
    final ev = e.event;
    switch (ev.type) {
      case 'chat.message':
        // Drop if for wrong room
        final chatRoomId = ev.data['room_id'] as String?;
        if (chatRoomId != null && state.roomId.isNotEmpty && chatRoomId != state.roomId) break;
        final incoming = ChatMessage.fromJson(ev.data);
        final existing = List<ChatMessage>.from(state.chatMessages);
        existing.add(incoming);
        if (existing.length > 200) existing.removeAt(0);
        emit(state.copyWith(chatMessages: existing));

      case 'balance.update':
        final newCoins = ev.data['coin_balance'] as int?;
        if (newCoins != null) emit(state.copyWith(userCoinBalance: newCoins));

      case 'diamond.update':
        final diamonds = ev.data['diamond_balance'] as int?;
        if (diamonds != null) emit(state.copyWith(hostDiamondBalance: diamonds));

      case 'gift.error':
        emit(state.copyWith(
          giftError: ev.data['message'] as String? ?? 'Not enough coins.',
        ));
        Future.delayed(const Duration(seconds: 3), () {
          if (!isClosed) add(RealtimeEventReceived(
              RealtimeEvent(type: '_clear_gift_error', data: {})));
        });

      case '_clear_gift_error':
        emit(state.copyWith(clearGiftError: true));

      case 'gift.animation':
        final animation    = GiftAnimation.fromJson(ev.data);
        final targetUserId = ev.data['target_user_id']?.toString();
        final coins        = (ev.data['coins'] ?? 0) as int;
        final seats        = List<RoomSeat>.from(state.seats);

        if (targetUserId != null) {
          for (var i = 0; i < seats.length; i++) {
            if (seats[i].userId == targetUserId) {
              seats[i] = seats[i].copyWith(giftCoins: seats[i].giftCoins + coins);
              break;
            }
          }
        }

        // Resolve target name from seats first, fallback to host
        final tid = ev.data['target_user_id']?.toString();
        String targetName;
        if (tid != null) {
          final seat = state.seats.where((s) => s.userId == tid).firstOrNull;
          targetName = (seat?.username?.isNotEmpty == true)
              ? seat!.username!
              : (state.host?['display_name'] as String? ??
                 state.host?['username']     as String? ?? 'Host');
        } else {
          targetName = state.host?['display_name'] as String? ??
                       state.host?['username']     as String? ?? 'Host';
        }

        final senderLvl = ((ev.data['sender_level'] as int?) ?? 0);
        final giftMsg = ChatMessage.gift(
          senderId:      animation.senderId,
          senderName:    animation.senderName,
          senderAvatar:  animation.senderAvatar.isNotEmpty
              ? animation.senderAvatar : null,
          giftName:      animation.giftName,
          giftThumbnail: animation.giftThumbnail,
          quantity:      animation.quantity,
          targetName:    targetName,
          senderLevel:   senderLvl > 0 ? senderLvl : 1,
        );
        final giftChats = List<ChatMessage>.from(state.chatMessages)..add(giftMsg);
        if (giftChats.length > 200) giftChats.removeAt(0);
        emit(state.copyWith(
          activeGift:   animation,
          seats:        seats,
          chatMessages: giftChats,
        ));
        break;

      case 'viewers.loaded':
        final list = ev.data['viewers'] as List? ?? [];
        emit(state.copyWith(
          activeViewers: list
              .map((v) => Map<String, dynamic>.from(v as Map))
              .toList(),
        ));

      case 'user.joined':
        final joinedUserId = ev.data['user_id']?.toString() ?? '';
        // Skip own join event
        if (joinedUserId == state.currentUserId) break;
        // Skip host's join event — host is not a "viewer joining"
        final hostId = state.host?['id']?.toString();
        if (hostId != null && joinedUserId == hostId) break;

        final joined = {
          'user_id':  ev.data['user_id'],
          'username': ev.data['username'] as String? ?? '',
          'avatar':   ev.data['avatar']   as String? ?? '',
          'level':    ev.data['level']    as int?    ?? 1,
        };
        final newViewers = List<Map<String, dynamic>>.from(state.activeViewers);
        if (!newViewers.any((v) => v['user_id'] == joined['user_id'])) {
          newViewers.add(joined);
        }
        final joinLevel = ((ev.data['level'] as int?) ?? 0);
        final joinMsg = ChatMessage.system(
          userId:     joinedUserId,
          username:   ev.data['username'] as String? ?? '',
          avatarUrl:  ev.data['avatar']   as String?,
          systemType: 'joined',
          userLevel:  joinLevel > 0 ? joinLevel : 1,
        );
        final joinChats = List<ChatMessage>.from(state.chatMessages)..add(joinMsg);
        if (joinChats.length > 200) joinChats.removeAt(0);
        final joinedVc = ev.data['viewer_count'] as int?;
        emit(state.copyWith(
          viewerCount:   joinedVc ?? (state.viewerCount + 1),
          activeViewers: newViewers,
          chatMessages:  joinChats,
        ));

      case 'user.left':
        final leftId  = ev.data['user_id'];
        final updated = state.activeViewers
            .where((v) => v['user_id'] != leftId)
            .toList();
        final leftMsg = ChatMessage.system(
          userId:     leftId.toString(),
          username:   ev.data['username'] as String? ?? '',
          systemType: 'left',
        );
        final leftChats = List<ChatMessage>.from(state.chatMessages)..add(leftMsg);
        if (leftChats.length > 200) leftChats.removeAt(0);
        final leftVc = ev.data['viewer_count'] as int?;
        final vc     = leftVc ?? (state.viewerCount - 1);
        emit(state.copyWith(
          viewerCount:   vc < 0 ? 0 : vc,
          activeViewers: updated,
          chatMessages:  leftChats,
        ));

      case 'seat.request':
        emit(state.copyWith(
          pendingSeatRequest: SeatRequest(
            userId:    ev.data['user_id'].toString(),
            username:  ev.data['username'] as String? ?? '',
            avatarUrl: ev.data['avatar']   as String?,
            seatIndex: ev.data['seat_index'] as int? ?? 0,
          ),
        ));

      case 'seat.error':
        emit(state.copyWith(
          giftError: ev.data['message'] as String? ?? 'Cannot request seat.',
        ));
        Future.delayed(const Duration(seconds: 3), () {
          if (!isClosed) add(RealtimeEventReceived(
              RealtimeEvent(type: '_clear_gift_error', data: {})));
        });

      case 'seat.lock_changed':
        final lockIdx  = ev.data['seat_index'] as int? ?? -1;
        final isLocked = ev.data['is_locked']  as bool? ?? false;
        if (lockIdx >= 0 && lockIdx < state.seats.length) {
          final seats = List<RoomSeat>.from(state.seats);
          seats[lockIdx] = seats[lockIdx].copyWith(isLocked: isLocked);
          emit(state.copyWith(seats: seats));
        }

      case 'seat.deboarded':
        final dIdx = ev.data['seat_index'] as int? ?? -1;
        if (dIdx >= 0) {
          _agora.setClientRole(false);
          final seats = List<RoomSeat>.from(state.seats);
          if (dIdx < seats.length) seats[dIdx] = RoomSeat.empty(dIdx);
          emit(state.copyWith(seats: seats, seatRequestPending: false));
        }

      case 'agora.demote':
        await _agora.setClientRole(false);

      case 'seat.assigned':
        emit(state.copyWith(seatRequestPending: false));
        _updateSeat(ev.data, emit);

      case 'seat.vacated':
        _clearSeat(ev.data, emit);

      case 'seat.muted':
        final index = ev.data['seat_index'] as int? ?? -1;
        final muted = ev.data['is_muted']   as bool? ?? false;
        if (index >= 0 && index < state.seats.length) {
          final seats = List<RoomSeat>.from(state.seats);
          seats[index] = seats[index].copyWith(isMuted: muted);
          emit(state.copyWith(seats: seats));
        }
        break;

      case 'seat.response':
        emit(state.copyWith(seatRequestPending: false));
        if (ev.data['accepted'] == true) _agora.setClientRole(true, publishCamera: false);

      case 'pk.random_invite':
        // TARGET host receives this — show the top-right PkInviteOverlay
        // (same overlay used for regular PK invites)
        if (state.isHost) {
          emit(state.copyWith(
            pendingPkInvite: Map<String, dynamic>.from(ev.data),
          ));
          // Auto-decline after 5 seconds if not acted on
          final inviteId = (ev.data['pk_session_id'] as String?) ?? '';
          Future.delayed(const Duration(seconds: 6), () {
            if (!isClosed && state.pendingPkInvite != null) {
              if (inviteId.isNotEmpty) _realtime.respondPk(inviteId, false);
              emit(state.copyWith(clearPkInvite: true));
            }
          });
        }

      case 'pk.random_searching':
        // CHALLENGER receives this — server found a target and is waiting
        // Just update the PK panel search status (no popup needed)
        debugPrint('[PK] Searching: target=${ev.data['target_name']}');

      case 'pk.invite':
        if (!state.isHost) {
          emit(state.copyWith(
            pendingPkInvite: Map<String, dynamic>.from(ev.data),
          ));
        }

      case 'pk.running':
        // Audience joining a room where PK is already running
        // Build a PkSession from the running data and join the PK channel
        final runningSession = PkSession.fromJson(ev.data);
        emit(state.copyWith(
          pkBlocked:   true,
          pkSession:   runningSession,
          pkChannelId: runningSession.pkChannelId,
        ));

        // Set opponent stream for split screen — no channel switching needed
        // Left side: current room's host (already subscribed via main channel)
        // Right side: opponent host via their channel
        final opponentChannelId = ev.data['opponent_channel_id'] as String? ?? '';
        final opponentToken     = ev.data['opponent_token']      as String? ?? '';
        final opponentUid       = ev.data['opponent_uid']        as int?    ?? 0;
        if (opponentChannelId.isNotEmpty) {
          emit(state.copyWith(
            pkOpponentChannelId: opponentChannelId,
            pkOpponentToken:     opponentToken,
            pkOpponentStreamUid: opponentUid,
          ));
          _agora.onPkEngineReady = () {
            if (!isClosed) add(PkEngineReadyEvent());
          };
          await _agora.startPkOpponentStream(
            channelId: opponentChannelId,
            token:     opponentToken,
            uid:       0,
          );
        }
        break;

      case 'pk.full':
        emit(state.copyWith(clearPkInvite: true));

      case 'pk.join_channel':
        // Host stays on own channel — second engine subscribes to opponent's channel
        final opponentChannelId = ev.data['opponent_channel_id'] as String? ?? '';
        final opponentToken     = ev.data['opponent_token']      as String? ?? '';
        final opponentUid       = ev.data['opponent_uid']        as int?    ?? 0;
        if (opponentChannelId.isNotEmpty) {
          emit(state.copyWith(
            pkOpponentChannelId: opponentChannelId,
            pkOpponentToken:     opponentToken,
            pkOpponentStreamUid: opponentUid,
            pkOpponentUid:       opponentUid,
          ));
          // Join opponent's channel as audience — uid=0 means anonymous
          _agora.onPkEngineReady = () {
            if (!isClosed) add(PkEngineReadyEvent());
          };
          await _agora.startPkOpponentStream(
            channelId: opponentChannelId,
            token:     opponentToken,
            uid:       0,
          );
        }

      case 'pk.started':
        final pkSession = PkSession.fromJson(ev.data);
        final pkCh      = ev.data['pk_channel_id'] as String?;
        emit(state.copyWith(
          pkSession:   pkSession,
          pkChannelId: pkCh ?? state.pkChannelId,
          pkBlocked:   true,
        ));

        // Set opponent stream info — no channel switching
        final pkOpponentCh  = ev.data['opponent_channel_id'] as String? ?? '';
        final pkOpponentTok = ev.data['opponent_token']      as String? ?? '';
        final pkOpponentUid = ev.data['opponent_uid']        as int?    ?? 0;
        if (pkOpponentCh.isNotEmpty) {
          emit(state.copyWith(
            pkOpponentChannelId: pkOpponentCh,
            pkOpponentToken:     pkOpponentTok,
            pkOpponentStreamUid: pkOpponentUid,
          ));
          _agora.onPkEngineReady = () {
            if (!isClosed) add(PkEngineReadyEvent());
          };
          await _agora.startPkOpponentStream(
            channelId: pkOpponentCh,
            token:     pkOpponentTok,
            uid:       0, // anonymous audience on opponent's channel
          );
        }

      case 'pk.scores':
        if (state.pkSession != null) {
          final sc         = ev.data['scores']      as Map<String, dynamic>? ?? {};
          final tg         = ev.data['top_gifters'] as Map<String, dynamic>? ?? {};
          final pk         = state.pkSession!;
          final giftersA   = (tg[pk.roomAId] as List? ?? [])
              .whereType<Map<String, dynamic>>()
              .map(PkGifter.fromJson).toList();
          final giftersB   = (tg[pk.roomBId] as List? ?? [])
              .whereType<Map<String, dynamic>>()
              .map(PkGifter.fromJson).toList();
          emit(state.copyWith(
            pkSession: pk.copyWith(
              scoreA:      (sc[pk.roomAId] as num?)?.toInt() ?? pk.scoreA,
              scoreB:      (sc[pk.roomBId] as num?)?.toInt() ?? pk.scoreB,
              topGiftersA: giftersA.isNotEmpty ? giftersA : null,
              topGiftersB: giftersB.isNotEmpty ? giftersB : null,
            ),
          ));
        }

      case 'pk.ended':
        if (state.pkSession != null) {
          final winnerRoom = ev.data['winner_room_id'] as String?;
          emit(state.copyWith(
            pkSession: state.pkSession!.copyWith(
              winnerRoomId: winnerRoom, remainingSeconds: 0),
          ));
          Future.delayed(const Duration(seconds: 5), () {
            if (!isClosed) add(RealtimeEventReceived(
                RealtimeEvent(type: 'pk.clear', data: {})));
          });
        } else {
          emit(state.copyWith(clearPk: true));
        }

      case 'pk.clear':
        // Stop second engine and clear opponent stream
        _agora.stopPkOpponentStream();
        emit(state.copyWith(clearPk: true, clearPkOpponent: true));
        if (false && state.channelId != null && state.agoraToken != null) {
          // dead code — kept for reference only
          final channelId = state.channelId!;
          final token     = state.agoraToken!;
          final uid       = state.hostUid ?? int.tryParse(state.currentUserId) ?? 0;
          final amIHost   = state.isHost;
          Future.microtask(() async {
            await _agora.leaveChannel();
            await _agora.joinChannel(
              token: token, channelId: channelId,
              uid: uid, isHost: amIHost,
            );
          });
        }
        emit(state.copyWith(clearPk: true));

      case 'call.request':
        if (state.isHost) {
          emit(state.copyWith(
            pendingCallRequest: CallRequest(
              userId:    ev.data['user_id'].toString(),
              username:  ev.data['username'] as String? ?? '',
              avatarUrl: ev.data['avatar']   as String?,
            ),
          ));
        }

      case 'call.joined':
        final newParticipant = CallParticipant(
          uid:         ev.data['agora_uid'] as int?   ?? 0,
          userId:      ev.data['user_id'].toString(),
          username:    ev.data['username'] as String? ?? '',
          avatarUrl:   ev.data['avatar']    as String?,
          frameUrl:    ev.data['frame_url']  as String?,
          isCameraOff: true,
        );
        final participants = List<CallParticipant>.from(state.callParticipants);
        if (!participants.any((p) => p.userId == newParticipant.userId)) {
          participants.add(newParticipant);
        }
        emit(state.copyWith(callParticipants: participants));

      case 'call.ws_dropped':
        // Participant WS dropped but may still be on Agora — keep tile, mark visually
        final droppedId = ev.data['user_id']?.toString() ?? '';
        final droppedList = state.callParticipants.map((p) {
          if (p.userId == droppedId) return p.copyWith(wsDropped: true);
          return p;
        }).toList();
        emit(state.copyWith(callParticipants: droppedList));

      case 'call.left':
      case 'call.kicked':
        final leftUserId   = ev.data['user_id'].toString();
        final updatedParts = state.callParticipants
            .where((p) => p.userId != leftUserId).toList();
        final meShouldLeave = leftUserId == state.currentUserId;
        // Emit updated participants FIRST so host's callParticipants count is immediately correct
        emit(state.copyWith(
          callParticipants: updatedParts,
          isMeInCall: meShouldLeave ? false : state.isMeInCall,
          // Reset feedback so host can accept new requests
          clearCallRequest: meShouldLeave ? false : state.pendingCallRequest != null,
        ));
        if (meShouldLeave) {
          Future.microtask(() async {
            await _agora.setClientRole(false);
            await _agora.stopVideoPreview();
          });
        }

      case 'call.accepted':
        emit(state.copyWith(
          isMeInCall: true, callRequestPending: false, isCameraOff: true));
        Future.microtask(() async {
          // Become broadcaster with mic ON, camera OFF
          // Camera is off by default — participant taps to turn on
          await _agora.setClientRole(true, publishCamera: false);
          // Explicitly mute local video so Agora knows camera is off
          await _agora.muteLocalVideo(true);
        });

      case 'call.rejected':
        emit(state.copyWith(callRequestPending: false, callFeedback: 'rejected'));

      case 'call.full':
        emit(state.copyWith(callRequestPending: false, callFeedback: 'full'));

      case 'agora.error':
        final errMsg = ev.data['message'] as String? ?? 'Stream connection failed';
        debugPrint('[LiveRoomBloc] agora.error: $errMsg');
        // Do NOT set streamEnded here. Agora errors are often transient
        // (network blip, background suspend). Only the server's room.ended
        // event should end the stream. Setting streamEnded on every Agora
        // error caused the host's "Stream Ended" dialog to appear on minimize,
        // leading to accidental endRoom() calls.

      case 'seat.emoji':
        final emojiSeatIdx   = ev.data['seat_index']  as int? ?? -1;
        final emojiIdx       = ev.data['emoji_index'] as int? ?? -1;
        if (emojiSeatIdx >= -1 && emojiIdx >= 0 && emojiIdx < kSeatEmojis.length) {
          final emojiChar = kSeatEmojis[emojiIdx];
          final updated   = Map<int, String>.from(state.seatEmojis);
          updated[emojiSeatIdx] = emojiChar;
          emit(state.copyWith(seatEmojis: updated));
          Future.delayed(const Duration(milliseconds: 2500), () {
            if (!isClosed) add(SeatEmojiClearEvent(emojiSeatIdx));
          });
        }

      case 'video.play':
        final playUrl = ev.data['video_url'] as String? ?? '';
        final playPos = (ev.data['position'] as num?)?.toDouble() ?? 0;
        final playTs  = ev.data['timestamp'] as int? ?? 0;
        // Compute adjusted position for network delay (~0.5s average)
        final adjustedPos = playPos + (playTs > 0
            ? (DateTime.now().millisecondsSinceEpoch ~/ 1000 - playTs).toDouble()
            : 0);
        emit(state.copyWith(
          partyVideoUrl:      playUrl,
          videoIsPlaying:     true,
          videoPosition:      adjustedPos.clamp(0, double.infinity),
          videoSyncTimestamp: playTs,
          isScreenSharing:    true,
        ));

      case 'video.pause':
        final pausePos = (ev.data['position'] as num?)?.toDouble() ?? state.videoPosition;
        emit(state.copyWith(videoIsPlaying: false, videoPosition: pausePos));

      case 'video.seek':
        final seekPos = (ev.data['position'] as num?)?.toDouble() ?? 0;
        emit(state.copyWith(videoPosition: seekPos));

      case 'video.stop':
        emit(state.copyWith(clearVideo: true));

      case 'screen.share':
        final sharing = ev.data['sharing'] as bool? ?? false;
        final url     = ev.data['youtube_url'] as String?;
        if (sharing && url != null && url.isNotEmpty) {
          emit(state.copyWith(isScreenSharing: true, partyVideoUrl: url));
        } else {
          emit(state.copyWith(isScreenSharing: false, partyVideoUrl: null));
        }

      case 'level.up':
        final newLvl   = ev.data['new_level'] as int? ?? 0;
        final lvlUid   = ev.data['user_id']   as int? ?? 0;
        // If it's the current user, update their level
        if (lvlUid.toString() == state.currentUserId && newLvl > 0) {
          emit(state.copyWith(currentUserLevel: newLvl));
        }
        // Show level-up celebration in chat overlay
        emit(state.copyWith(levelUpEvent: LevelUpEvent(userId: lvlUid, level: newLvl)));
        Future.delayed(const Duration(seconds: 4), () {
          if (!isClosed) emit(state.copyWith(clearLevelUp: true));
        });

      case 'viewer.count':
        final vc = ev.data['viewer_count'] as int?;
        if (vc != null) emit(state.copyWith(viewerCount: vc));

      case 'room.bg_change':
        emit(state.copyWith(currentBgUrl: ev.data['bg_url'] as String?));

      case 'global.notify':
        // Fire to UI layer via callback — let screen handle overlay
        onGlobalNotify?.call(ev.data);

      case 'room.admin_off':
        // Admin force-stopped the stream — show special message to everyone
        emit(state.copyWith(
          streamEnded:  true,
          adminForcedOff: true,
        ));

      case 'room.ended':
        // If the host receives room.ended while they're in the background,
        // it's almost certainly caused by the server closing the WS after the
        // OS suspended the app. Suppress it — the host is reconnecting and
        // the room should stay alive. Viewers (isHost == false) always see it.
        if (state.isHost && _isHostInBackground) {
          debugPrint('[LiveRoomBloc] room.ended suppressed — host is in background (transient WS drop)');
          break;
        }
        emit(state.copyWith(streamEnded: true));

      case 'mod.kicked':
      case 'banned':
        emit(state.copyWith(
          isBanned: true,
          banInfo:  BanInfo.fromJson(ev.data),
        ));

      case 'room.state':
        // Ignore if this event is for a different room (happens during fast swipes)
        final eventRoomId = ev.data['room_id'] as String?;
        if (eventRoomId != null &&
            state.roomId.isNotEmpty &&
            eventRoomId != state.roomId) {
          debugPrint('[LiveRoomBloc] Ignoring room.state for wrong room: $eventRoomId != ${state.roomId}');
          break;
        }
        final vc      = ev.data['viewer_count'] as int?;
        final rawChat = ev.data['recent_chat']  as List?;

        // seats can arrive as Map (old WS format: {index: jsonString})
        // OR as Map of parsed objects (new WS format: {index: {user_id:...}})
        // Normalise to Map regardless
        final seatsRaw = ev.data['seats'];
        Map? rawSeats;
        if (seatsRaw is Map) {
          rawSeats = seatsRaw;
        } else if (seatsRaw is List) {
          // Convert list to index-keyed map
          rawSeats = { for (var i = 0; i < seatsRaw.length; i++) '$i': seatsRaw[i] };
        }

        List<RoomSeat> updatedSeats = List<RoomSeat>.from(state.seats);

        if (rawSeats != null && rawSeats.isNotEmpty && updatedSeats.isEmpty) {
          _pendingSeatData = Map<String, dynamic>.from(rawSeats as Map<String, dynamic>);
        } else if (rawSeats != null && rawSeats.isNotEmpty) {
          updatedSeats = _applySeatsData(updatedSeats, rawSeats);
          _pendingSeatData = null;
        }

        final history = (rawChat ?? [])
            .whereType<Map<String, dynamic>>()
            .map(ChatMessage.fromJson)
            .toList();

        final rawCallParticipants = ev.data['call_participants'] as List?;
        List<CallParticipant> callParticipants = state.callParticipants;
        if (rawCallParticipants != null && rawCallParticipants.isNotEmpty) {
          callParticipants = rawCallParticipants
              .whereType<Map<String, dynamic>>()
              .map((p) => CallParticipant(
                    uid:         p['agora_uid'] as int? ??
                                 int.tryParse(p['user_id']?.toString() ?? '0') ?? 0,
                    userId:      p['user_id']?.toString() ?? '',
                    username:    p['username']  as String? ?? '',
                    avatarUrl:   p['avatar']    as String?,
                    frameUrl:    p['frame_url']  as String?,
                    isCameraOff: p['camera_off']      as bool? ?? true,
                    wsDropped:   p['ws_disconnected'] as bool? ?? false,
                  ))
              .toList();

          // If getRoom hasn't completed yet (state.currentUserId empty),
          // cache for later so they aren't lost when getRoom emits
          if (state.currentUserId.isEmpty) {
            _pendingCallParticipants = callParticipants;
          }
        }

        final bgUrl       = ev.data['current_bg_url'] as String?;
        final screenShare = ev.data['screen_share'] as Map<String, dynamic>?;
        final ssUrl = screenShare?['youtube_url'] as String?;
        if (screenShare != null && screenShare['sharing'] == true
            && ssUrl != null && ssUrl.isNotEmpty) {
          emit(state.copyWith(isScreenSharing: true, partyVideoUrl: ssUrl));
        }

        // Late joiner video sync
        final videoState = ev.data['video_state'] as Map<String, dynamic>?;
        if (videoState != null && videoState['video_url'] != null) {
          final vsUrl  = videoState['video_url'] as String;
          final vsPos  = (videoState['position'] as num?)?.toDouble() ?? 0;
          final vsTs   = videoState['timestamp'] as int? ?? 0;
          final vsPlay = videoState['is_playing'] as bool? ?? false;
          // Adjust for time elapsed since server recorded position
          final elapsed   = vsTs > 0
              ? (DateTime.now().millisecondsSinceEpoch ~/ 1000 - vsTs).toDouble()
              : 0.0;
          final syncedPos = vsPlay ? (vsPos + elapsed) : vsPos;
          emit(state.copyWith(
            partyVideoUrl:   vsUrl,
            videoIsPlaying:  vsPlay,
            videoPosition:   syncedPos.clamp(0, double.infinity),
            isScreenSharing: true,
          ));
        }
        emit(state.copyWith(
          viewerCount:      vc ?? state.viewerCount,
          seats:            updatedSeats,
          chatMessages:     history.isNotEmpty ? history : state.chatMessages,
          callParticipants: callParticipants,
          currentBgUrl:     bgUrl ?? state.currentBgUrl,
        ));
    }
  }

  void showPkRunningMessage(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('PK battle in progress. Please wait.')),
    );
  }

  List<RoomSeat> _applySeatsData(List<RoomSeat> seats, Map rawSeats) {
    final updated = List<RoomSeat>.from(seats);
    for (final entry in rawSeats.entries) {
      final seatIndex = int.tryParse(entry.key.toString());
      if (seatIndex == null || seatIndex >= updated.length) continue;
      final raw = entry.value;
      Map<String, dynamic> seatData;
      if (raw is String) {
        try {
          seatData = Map<String, dynamic>.from(json.decode(raw) as Map);
        } catch (_) { continue; }
      } else if (raw is Map) {
        seatData = Map<String, dynamic>.from(raw);
      } else {
        continue;
      }
      final userId   = seatData['user_id']?.toString();
      final agoraUid = seatData['agora_uid'] as int?
          ?? int.tryParse(userId ?? '');
      updated[seatIndex] = updated[seatIndex].copyWith(
        userId:    userId,
        username:  seatData['username']  as String?,
        avatarUrl: seatData['avatar']    as String?,
        isLocked:  seatData['is_locked'] as bool? ?? false,
        agoraUid:  agoraUid,
      );
    }
    return updated;
  }

  void _onKickFromRoom(KickFromRoomEvent e, Emitter<LiveRoomState> emit) =>
      _realtime.kickFromRoom(state.roomId, e.userId);

  void _onBanFromRoom(BanFromRoomEvent e, Emitter<LiveRoomState> emit) =>
      _realtime.banFromRoom(state.roomId, e.userId);

  void _onLockSeat(LockSeatEvent e, Emitter<LiveRoomState> emit) =>
      _realtime.lockSeat(state.roomId, e.seatIndex, e.lock);

  void _onDeboardSeat(DeboardSeatEvent e, Emitter<LiveRoomState> emit) =>
      _realtime.deboardSeat(state.roomId, e.seatIndex);

  void _onSendChat(SendChatEvent e, Emitter<LiveRoomState> emit) {
    // Guard: only send if roomId matches current state (prevents wrong-room sends during swipe)
    if (e.roomId != state.roomId) return;
    _realtime.sendChat(e.roomId, e.message);
    final echo = ChatMessage(
      id:        'local_${DateTime.now().millisecondsSinceEpoch}',
      userId:    state.currentUserId,
      username:  state.currentUsername.isNotEmpty ? state.currentUsername : 'You',
      avatarUrl: state.currentUserAvatar,
      text:      e.message,
      userLevel: state.currentUserLevel,
      createdAt: DateTime.now(),
    );
    final msgs = List<ChatMessage>.from(state.chatMessages)..add(echo);
    if (msgs.length > 200) msgs.removeAt(0);
    emit(state.copyWith(chatMessages: msgs));
  }

  void _onSendGift(SendGiftEvent e, Emitter<LiveRoomState> emit) {
    // Guard: only send if roomId matches current state
    if (e.roomId != state.roomId) return;
    _realtime.sendGift(e.roomId, e.giftId, e.targetUserId, e.quantity);
  }

  void _onSeatTap(SeatTapEvent e, Emitter<LiveRoomState> emit) {
    if (e.seatIndex >= state.seats.length) return;
    final seat = state.seats[e.seatIndex];
    if (seat.isLocked) return;
    if (state.isHost) return;
    if (seat.userId == state.currentUserId) {
      _realtime.leaveSeat(state.roomId, e.seatIndex);
      _agora.setClientRole(false);
    } else if (seat.userId == null) {
      if (state.seats.any((s) => s.userId == state.currentUserId)) return;
      _realtime.requestSeat(state.roomId, e.seatIndex);
      emit(state.copyWith(seatRequestPending: true));
    }
  }

  void _onSeatApprove(SeatRequestApproveEvent e, Emitter<LiveRoomState> emit) {
    _realtime.respondSeat(state.roomId, e.userId, e.accepted, e.seatIndex);
    emit(state.copyWith(clearSeatRequest: true));
  }

  void _onGiftDone(GiftAnimationDoneEvent e, Emitter<LiveRoomState> emit) =>
      emit(state.copyWith(clearGift: true));

  void _onSendSeatEmoji(SendSeatEmojiEvent e, Emitter<LiveRoomState> emit) {
    // Find current user's seat index
    int mySeatIndex = -1;
    if (state.isHost) {
      mySeatIndex = -1; // host uses seat index -1 (special host position)
    } else {
      for (var i = 0; i < state.seats.length; i++) {
        if (state.seats[i].userId == state.currentUserId) {
          mySeatIndex = i;
          break;
        }
      }
    }
    if (mySeatIndex == -1 && !state.isHost) return; // not on a seat

    // Show emoji locally immediately — server broadcasts index to others
    if (e.emojiIndex >= 0 && e.emojiIndex < kSeatEmojis.length) {
      final emojiChar = kSeatEmojis[e.emojiIndex];
      final updated   = Map<int, String>.from(state.seatEmojis);
      updated[mySeatIndex] = emojiChar;
      emit(state.copyWith(seatEmojis: updated));
      Future.delayed(const Duration(milliseconds: 2500), () {
        if (!isClosed) add(SeatEmojiClearEvent(mySeatIndex));
      });
    }

    _realtime.sendSeatEmoji(state.roomId, e.emojiIndex);
  }

  Future<void> _onPlayVideo(PlayPartyVideoEvent e, Emitter<LiveRoomState> emit) async {
    try {
      // Deduct play cost
      final newBalance = await _videoApi.recordPlay(e.videoId);
      emit(state.copyWith(userCoinBalance: newBalance));
    } catch (_) {
      // If deduction fails still try to play — server validates
    }
    emit(state.copyWith(
      partyVideoUrl:   e.videoUrl,
      videoIsPlaying:  true,
      videoPosition:   0,
      isScreenSharing: true,
    ));
    _realtime.sendVideoPlay(state.roomId, e.videoUrl, 0);
  }

  void _onPauseVideo(PausePartyVideoEvent e, Emitter<LiveRoomState> emit) {
    emit(state.copyWith(videoIsPlaying: false));
    _realtime.sendVideoPause(state.roomId, state.videoPosition);
  }

  void _onResumeVideo(ResumePartyVideoEvent e, Emitter<LiveRoomState> emit) {
    emit(state.copyWith(videoIsPlaying: true));
    _realtime.sendVideoPlay(state.roomId, state.partyVideoUrl ?? '', state.videoPosition);
  }

  void _onSeekVideo(SeekPartyVideoEvent e, Emitter<LiveRoomState> emit) {
    emit(state.copyWith(videoPosition: e.position));
    _realtime.sendVideoSeek(state.roomId, e.position);
  }

  void _onStopVideo(StopPartyVideoEvent e, Emitter<LiveRoomState> emit) {
    emit(state.copyWith(clearVideo: true));
    _realtime.sendVideoStop(state.roomId);
  }

  Future<void> _onToggleScreenShare(ToggleScreenShareEvent e, Emitter<LiveRoomState> emit) async {
    if (!state.isScreenSharing) {
      // Just set state and broadcast URL — everyone loads WebView locally
      emit(state.copyWith(isScreenSharing: true));
      _realtime.sendScreenShare(state.roomId, true, state.partyVideoUrl);
    } else {
      emit(state.copyWith(isScreenSharing: false, partyVideoUrl: null));
      _realtime.sendScreenShare(state.roomId, false, null);
    }
  }

  Future<void> _onToggleMute(ToggleMuteEvent e, Emitter<LiveRoomState> emit) async {
    final muted = !state.isMuted;
    await _agora.muteLocalAudio(muted);
    emit(state.copyWith(isMuted: muted));
  }

  Future<void> _onToggleCamera(ToggleCameraEvent e, Emitter<LiveRoomState> emit) async {
    final off = !state.isCameraOff;
    await _agora.muteLocalVideo(off);
    emit(state.copyWith(isCameraOff: off));
  }

  Future<void> _onSwitchCamera(SwitchCameraEvent e, Emitter<LiveRoomState> emit) async =>
      await _agora.switchCamera();

  void _updateSeat(Map<String, dynamic> data, Emitter<LiveRoomState> emit) {
    final idx = data['seat_index'] as int?;
    if (idx == null || idx >= state.seats.length) return;
    final seats = List<RoomSeat>.from(state.seats);
    final userId = data['user_id']?.toString();
    // agora_uid can come as int or be derived from user_id
    final agoraUid = data['agora_uid'] as int?
        ?? int.tryParse(userId ?? '');
    seats[idx] = seats[idx].copyWith(
      userId:    userId,
      username:  data['username']  as String?,
      avatarUrl: data['avatar']    as String?,
      frameUrl:  data['frame_url'] as String?,
      agoraUid:  agoraUid,
    );
    emit(state.copyWith(seats: seats));
  }

  void _clearSeat(Map<String, dynamic> data, Emitter<LiveRoomState> emit) {
    final idx = data['seat_index'] as int?;
    if (idx == null || idx >= state.seats.length) return;
    final seats = List<RoomSeat>.from(state.seats);
    seats[idx] = RoomSeat.empty(idx);
    emit(state.copyWith(seats: seats));
  }

  RoomType _parseType(String type) => switch (type) {
    'audio'       => RoomType.audio,
    'audio_board' => RoomType.audioBoard,
    _             => RoomType.video,
  };

  void _onRequestCall(RequestCallJoinEvent e, Emitter<LiveRoomState> emit) {
    // Let server be the source of truth for call capacity.
    // We only block locally if we KNOW it's full from server state.
    // Server will respond with call.full if over limit.
    if (state.callParticipants.length >= 3) {
      emit(state.copyWith(callFeedback: 'full'));
      return;
    }
    _realtime.sendCallRequest(state.roomId, state.currentUserId);
    emit(state.copyWith(callRequestPending: true));
  }

  void _onRespondCall(RespondCallRequestEvent e, Emitter<LiveRoomState> emit) {
    _realtime.respondCallRequest(state.roomId, e.userId, e.accepted);
    emit(state.copyWith(clearCallRequest: true));
  }

  Future<void> _onLeaveCall(LeaveCallEvent e, Emitter<LiveRoomState> emit) async {
    _realtime.leaveCall(state.roomId);
    await _agora.setClientRole(false);
    await _agora.stopVideoPreview();
    emit(state.copyWith(isMeInCall: false));
  }

  void _onKickFromCall(KickFromCallEvent e, Emitter<LiveRoomState> emit) =>
      _realtime.kickFromCall(state.roomId, e.userId);

  Future<void> _onCallToggleCamera(CallToggleCameraEvent e, Emitter<LiveRoomState> emit) async {
    final off = !state.isCameraOff;
    await _agora.muteLocalVideo(off);
    emit(state.copyWith(isCameraOff: off));
  }

  Future<void> _onCallToggleMute(CallToggleMuteEvent e, Emitter<LiveRoomState> emit) async {
    final muted = !state.isMuted;
    await _agora.muteLocalAudio(muted);
    emit(state.copyWith(isMuted: muted));
  }

  void _onStartPk(StartPkSearchEvent e, Emitter<LiveRoomState> emit) {}

  void _onStartRandomPk(StartRandomPkSearchEvent e, Emitter<LiveRoomState> emit) {
    emit(state.copyWith(isRandomPkEnabled: true));
    _realtime.sendRandomPkToggle(state.roomId, true, state.roomType.name);
  }

  void _onStopRandomPk(StopRandomPkSearchEvent e, Emitter<LiveRoomState> emit) {
    emit(state.copyWith(isRandomPkEnabled: false));
    _realtime.sendRandomPkToggle(state.roomId, false, state.roomType.name);
  }

  void setMusicState(String? trackName, bool playing) {
    emit(state.copyWith(
      currentMusicTrack: trackName,
      isMusicPlaying:    playing,
      clearMusic:        trackName == null,
    ));
  }

  void dismissPkInvite(Emitter<LiveRoomState>? emit) {}

  Future<void> _onFollowHost(FollowHostEvent e, Emitter<LiveRoomState> emit) async {
    final wasFollowing = state.isFollowingHost;
    emit(state.copyWith(isFollowingHost: !wasFollowing));
    try {
      final hostId = state.hostUid?.toString() ?? '';
      if (hostId.isEmpty) return;
      if (wasFollowing) {
        await _roomApi.unfollowUser(hostId);
      } else {
        await _roomApi.followUser(hostId);
      }
    } catch (_) {
      emit(state.copyWith(isFollowingHost: wasFollowing));
    }
  }

  @override
  Future<void> close() async {
    _heartbeatTimer?.cancel();
    _viewerCountTimer?.cancel();
    _eventSub?.cancel();
    // Await dispose so leaveChannel() completes before the engine is released.
    // Without await, the unawaited Future left the Agora channel open, causing
    // viewers to remain in the channel after pressing "Go Back".
    await _agora.dispose();
    return super.close();
  }
}