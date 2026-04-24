import 'dart:convert';
import 'dart:async';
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
import '../../../core/services/agora_service.dart';
import '../../../core/services/beauty_service.dart';
import '../../../core/services/realtime_service.dart';

part 'live_room_event.dart';
part 'live_room_state.dart';

class LiveRoomBloc extends Bloc<LiveRoomEvent, LiveRoomState> {
  final RealtimeService _realtime;
  final RoomApi         _roomApi;
  final GiftApi         _giftApi;
  final AgoraService    _agora;

  final BeautyService _beauty = BeautyService();

  // Public getters — screen uses these
  AgoraService    get agora    => _agora;
  BeautyService   get beauty   => _beauty;
  RealtimeService get realtime => _realtime;

  StreamSubscription<RealtimeEvent>? _eventSub;
  Map<String, dynamic>?               _pendingSeatData; // from room.state before seats initialized
  Timer? _heartbeatTimer;
  Timer? _viewerCountTimer;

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
    on<DismissPkInviteEvent>((_, emit) => emit(state.copyWith(clearPkInvite: true)));
    on<FollowHostEvent>(_onFollowHost);
    on<ToggleCameraEvent>(_onToggleCamera);
    on<SwitchCameraEvent>(_onSwitchCamera);
  }

  // ── Join ──────────────────────────────────────────────────────────────────

  Future<void> _onJoin(JoinRoomEvent e, Emitter<LiveRoomState> emit) async {
    emit(state.copyWith(
      isLoading: true,
      roomId:    e.roomId,
      isHost:    e.isHost,
    ));

    // Subscribe to WS events BEFORE joining room
    // so we don't miss the immediate room.state response
    _eventSub = _realtime.events.listen((ev) {
      add(RealtimeEventReceived(ev));
      // Auto-rejoin room after WS reconnect
      if (ev.type == 'connected' && state.roomId.isNotEmpty) {
        _realtime.joinRoom(state.roomId);
      }
    });

    // If WS is not connected yet, wait for the connected event first
    if (!_realtime.isConnected) {
      await _realtime.events
          .where((ev) => ev.type == 'connected')
          .first
          .timeout(
            const Duration(seconds: 8),
            onTimeout: () => RealtimeEvent.error('WS timeout'),
          );
    }

    _realtime.joinRoom(e.roomId);

    // Load current viewers list from API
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

    // Host sends heartbeat every 30s so server knows stream is alive
    if (e.isHost) {
      _roomApi.heartbeat(e.roomId); // immediate first heartbeat
      _heartbeatTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        _roomApi.heartbeat(e.roomId);
      });
    }

    // Poll viewer count every 10s for everyone — most reliable source
    _viewerCountTimer = Timer.periodic(const Duration(seconds: 10), (_) async {
      try {
        final count = await _roomApi.getViewerCount(e.roomId);
        if (!isClosed) emit(state.copyWith(viewerCount: count));
      } catch (_) {}
    });

    try {
      final roomData = await _roomApi.getRoom(e.roomId);
      final gifts    = await _giftApi.getGifts();
      final roomJson = roomData['room'] as Map<String, dynamic>;
      final type     = _parseType(roomJson['type'] as String? ?? 'video');
      final seats    = List.generate(
        roomJson['seat_count'] as int? ?? 16,
        RoomSeat.empty,
      );

      // Use pre-fetched token (host) or token from API (viewer)
      final token   = e.agoraToken ?? roomData['agora_token'] as String?;
      final channel = e.channelId  ?? roomJson['agora_channel_id'] as String?;
      final uid     = int.tryParse(roomData['current_user_id'].toString()) ?? 0;
      final hostUid = (roomJson['host'] as Map<String, dynamic>?)?['id'] as int?;

      // Apply any pending seat data from room.state that arrived before getRoom
      final initialSeats = _pendingSeatData != null
          ? _applySeatsData(seats, _pendingSeatData!)
          : seats;
      _pendingSeatData = null;

      emit(state.copyWith(
        isLoading:       false,
        roomType:        type,
        host:            roomJson['host'] as Map<String, dynamic>?,
        channelId:       channel,
        agoraToken:      token,
        hostUid:         hostUid,
        availableGifts:  gifts,
        seats:           initialSeats,
        currentUserId:       roomData['current_user_id'].toString(),
        isFollowingHost:     roomData['is_following'] as bool? ?? false,
        currentBgUrl:        roomData['current_bg_url'] as String?,
        currentUsername:     roomData['current_username']  as String? ?? '',
        currentUserAvatar:   roomData['current_user_avatar'] as String?,
        userCoinBalance:     roomData['user_coin_balance']     as int? ?? 0,
        hostDiamondBalance:  roomData['host_diamond_balance']  as int? ?? 0,
        // Only set viewerCount from API if WS room.state hasn't set it yet
        viewerCount:         state.viewerCount > 0
            ? state.viewerCount
            : (roomData['viewer_count'] as int? ?? 0),
      ));

      // final myJoinMsg = ChatMessage.system(
      //   userId:     state.currentUserId,
      //   username:   roomData['current_username'] as String? ?? 'You',
      //   avatarUrl:  roomData['current_user_avatar'] as String?,
      //   systemType: 'joined',
      // );
      // final withJoin = List<ChatMessage>.from(state.chatMessages)..add(myJoinMsg);
      // emit(state.copyWith(chatMessages: withJoin));

      // Init Agora
      final isVideo = type == RoomType.video;
      await _agora.initialize(isVideo: isVideo);

      _agora.onJoinedChannel = () => add(AgoraJoinedEvent());
      _agora.onUserJoined    = (u) => add(AgoraRemoteUserJoinedEvent(u));
      _agora.onUserOffline        = (u) => add(AgoraRemoteUserLeftEvent(u));
      _agora.onRemoteVideoMuted   = (uid, muted) => add(AgoraRemoteVideoMutedEvent(uid, muted));
      _agora.onUserSpeaking = (uid) {

  final seats = List<RoomSeat>.from(state.seats);

  for (var i = 0; i < seats.length; i++) {

    final seat = seats[i];

    // ignore empty seats
    if (seat.agoraUid == null) continue;

    // match agora uid
    if (seat.agoraUid == uid) {

      // DO NOT show speaking if muted
      if (seat.isMuted) {
        return;
      }

      seats[i] = seat.copyWith(isSpeaking: true);

      emit(state.copyWith(seats: seats));

      Future.delayed(const Duration(milliseconds: 600), () {

        if (!isClosed) {

          final resetSeats = List<RoomSeat>.from(state.seats);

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
        await _agora.joinChannel(
          token:     token,
          channelId: channel,
          uid:       uid,
          isHost:    e.isHost,
        );
      }
    } catch (_) {
      emit(state.copyWith(isLoading: false));
    }
  }

  // ── Leave ─────────────────────────────────────────────────────────────────

  Future<void> _onLeave(LeaveRoomEvent e, Emitter<LiveRoomState> emit) async {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _viewerCountTimer?.cancel();
    _viewerCountTimer = null;

    // If host, call end API to save live stats + trigger diamond reward
    if (state.isHost) {
      try {
        final result = await _roomApi.endRoom(e.roomId);
        final reward = result['diamond_reward'] as int? ?? 0;
        if (reward > 0) {
          emit(state.copyWith(diamondReward: reward));
        }
      } catch (_) {}
    }

    _realtime.leaveRoom(e.roomId);
    _eventSub?.cancel();
    await _agora.dispose();
  }

  // ── Agora callbacks ───────────────────────────────────────────────────────

  void _onAgoraJoined(AgoraJoinedEvent e, Emitter<LiveRoomState> emit) {
    emit(state.copyWith(agoraJoined: true));
  }

  void _onRemoteJoined(AgoraRemoteUserJoinedEvent e, Emitter<LiveRoomState> emit) {
    if (state.roomType == RoomType.video) {
      // Only set remoteHostUid if the joining user IS the actual host
      // Co-hosts (call participants) must NOT replace the main video
      if (e.uid == state.hostUid) {
        emit(state.copyWith(remoteHostUid: e.uid, remoteHostCameraOff: false));
      }
      // Co-hosts are tracked in callParticipants via call.joined WS event
    } else {
      final uids = List<int>.from(state.remoteAudioUids)..add(e.uid);
      emit(state.copyWith(remoteAudioUids: uids));
    }
  }

  void _onRemoteLeft(AgoraRemoteUserLeftEvent e, Emitter<LiveRoomState> emit) {
    if (state.remoteHostUid == e.uid) {
      emit(state.copyWith(remoteHostUid: null));
    }
    final uids = List<int>.from(state.remoteAudioUids)..remove(e.uid);
    emit(state.copyWith(remoteAudioUids: uids));
  }

  // ── Realtime events ───────────────────────────────────────────────────────

  void _onRemoteVideoMuted(AgoraRemoteVideoMutedEvent e, Emitter<LiveRoomState> emit) {
    // Check if this uid belongs to the main host
    if (e.uid == state.remoteHostUid || e.uid == state.hostUid) {
      emit(state.copyWith(remoteHostCameraOff: e.isMuted));
      return;
    }

    // Check if uid belongs to a call participant (co-host)
    final participants = state.callParticipants.map((p) {
      if (p.uid == e.uid) return p.copyWith(isCameraOff: e.isMuted);
      return p;
    }).toList();

    if (participants != state.callParticipants) {
      emit(state.copyWith(callParticipants: participants));
    }
  }

  Future<void> _onRealtime(RealtimeEventReceived e, Emitter<LiveRoomState> emit) async {
    final ev = e.event;
    switch (ev.type) {
      case 'chat.message':
        final incoming = ChatMessage.fromJson(ev.data);
        final existing = List<ChatMessage>.from(state.chatMessages);
        existing.add(incoming);
        if (existing.length > 200) existing.removeAt(0);
        emit(state.copyWith(chatMessages: existing));

      case 'balance.update':
        final newCoins = ev.data['coin_balance'] as int?;
        if (newCoins != null) {
          emit(state.copyWith(userCoinBalance: newCoins));
        }

      case 'diamond.update':
        final diamonds = ev.data['diamond_balance'] as int?;
        if (diamonds != null) {
          emit(state.copyWith(hostDiamondBalance: diamonds));
        }

      case 'gift.error':
        emit(state.copyWith(
          giftError: ev.data['message'] as String? ?? 'Not enough coins.',
        ));
        // Auto-clear after 3 seconds
        Future.delayed(const Duration(seconds: 3), () {
          if (!isClosed) add(RealtimeEventReceived(
            RealtimeEvent(type: '_clear_gift_error', data: {})));
        });

      case '_clear_gift_error':
        emit(state.copyWith(clearGiftError: true));

      case 'gift.animation':
          final animation = GiftAnimation.fromJson(ev.data);

          final targetUserId = ev.data['target_user_id']?.toString();
          final coins = (ev.data['coins'] ?? 0) as int;

          final seats = List<RoomSeat>.from(state.seats);

          if (targetUserId != null) {
            for (var i = 0; i < seats.length; i++) {
              if (seats[i].userId == targetUserId) {
                seats[i] = seats[i].copyWith(
                  giftCoins: seats[i].giftCoins + coins,
                );
                break;
              }
            }
          }

          // Add gift notification to chat
          final giftMsg = ChatMessage.gift(
            senderId:      animation.senderId,
            senderName:    animation.senderName,
            senderAvatar:  animation.senderAvatar.isNotEmpty
                               ? animation.senderAvatar : null,
            giftName:      animation.giftName,
            giftThumbnail: animation.giftThumbnail,
            quantity:      animation.quantity,
            targetName: () {
                  final tid = ev.data['target_user_id']?.toString();
                  if (tid != null) {
                    final seat = state.seats.where((s) => s.userId == tid).firstOrNull;
                    if (seat?.username?.isNotEmpty == true) return seat!.username!;
                  }
                  return state.host?['display_name'] as String? ??
                        state.host?['username']     as String? ?? 'Host';
                }(),
          );
          final giftChats = List<ChatMessage>.from(state.chatMessages)
              ..add(giftMsg);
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
        // Add join system message to chat — visible to everyone in room
        final joinMsg = ChatMessage.system(
          userId:     ev.data['user_id'].toString(),
          username:   ev.data['username'] as String? ?? '',
          avatarUrl:  ev.data['avatar']   as String?,
          systemType: 'joined',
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
        // Add leave system message to chat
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
        // Host receives incoming seat request
        emit(state.copyWith(
          pendingSeatRequest: SeatRequest(
            userId:    ev.data['user_id'].toString(),
            username:  ev.data['username'] as String? ?? '',
            avatarUrl: ev.data['avatar']   as String?,
            seatIndex: ev.data['seat_index'] as int? ?? 0,
          ),
        ));

      case 'seat.error':
        // Seat request blocked — show snackbar via giftError field (reuse)
        emit(state.copyWith(
          giftError: ev.data['message'] as String? ?? 'Cannot request seat.',
        ));
        Future.delayed(const Duration(seconds: 3), () {
          if (!isClosed) add(RealtimeEventReceived(
              RealtimeEvent(type: '_clear_gift_error', data: {})));
        });

      case 'seat.lock_changed':
        final lockIdx      = ev.data['seat_index'] as int? ?? -1;
        final isLocked     = ev.data['is_locked']  as bool? ?? false;
        if (lockIdx >= 0 && lockIdx < state.seats.length) {
          final seats = List<RoomSeat>.from(state.seats);
          seats[lockIdx] = seats[lockIdx].copyWith(isLocked: isLocked);
          emit(state.copyWith(seats: seats));
        }

      case 'seat.deboarded':
        // I was deboarded — demote to audience
        final dIdx = ev.data['seat_index'] as int? ?? -1;
        if (dIdx >= 0) {
          _agora.setClientRole(false);
          final seats = List<RoomSeat>.from(state.seats);
          if (dIdx < seats.length) {
            seats[dIdx] = RoomSeat.empty(dIdx);
          }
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
          final muted = ev.data['is_muted'] as bool? ?? false;

          if (index >= 0 && index < state.seats.length) {

            final seats = List<RoomSeat>.from(state.seats);

            seats[index] = seats[index].copyWith(
              isMuted: muted,
            );

            emit(state.copyWith(seats: seats));

          }

        break;

      case 'seat.response':
        // Clear pending request state
        emit(state.copyWith(seatRequestPending: false));
        if (ev.data['accepted'] == true) {
          _agora.setClientRole(true);
        }

      case 'pk.invite':
        // We received a PK challenge while in a room
        if (!state.isHost) {
          emit(state.copyWith(
            pendingPkInvite: Map<String, dynamic>.from(ev.data),
          ));
        }

        case 'pk.running':
        emit(state.copyWith(pkBlocked: true));
        break;

      case 'pk.full':
        // We tried to accept but someone else already did
        emit(state.copyWith(clearPkInvite: true));

      case 'pk.join_channel':
        // Hosts receive this privately — join the shared PK Agora channel
        final pkChannelId  = ev.data['pk_channel_id']  as String? ?? '';
        final agoraToken   = ev.data['agora_token']    as String? ?? '';
        final agoraUid     = ev.data['agora_uid']      as int?    ?? 0;
        final opponentUid  = ev.data['opponent_uid']   as int?    ?? 0;
        emit(state.copyWith(
          pkChannelId:   pkChannelId,
          pkOpponentUid: opponentUid,
        ));
        // Leave current room channel and join shared PK channel
        Future.microtask(() async {
          await _agora.leaveChannel();
          await _agora.joinChannel(
            token:     agoraToken,
            channelId: pkChannelId,
            uid:       agoraUid,
            isHost:    true, // both sides publish video in PK
          );
        });

      case 'pk.started':
        final pkSession = PkSession.fromJson(ev.data);
        // Also store pkChannelId from pk.started payload for viewers
        final pkCh = ev.data['pk_channel_id'] as String?;
        emit(state.copyWith(
          pkSession:   pkSession,
          pkChannelId: pkCh ?? state.pkChannelId,
        ));

      case 'pk.scores':
        if (state.pkSession != null) {
          final sc = ev.data['scores'] as Map<String, dynamic>?;
          if (sc != null) {
            emit(state.copyWith(
              pkSession: state.pkSession!.copyWith(
                scoreA: sc[state.pkSession!.roomAId] as int?
                    ?? state.pkSession!.scoreA,
                scoreB: sc[state.pkSession!.roomBId] as int?
                    ?? state.pkSession!.scoreB,
              ),
            ));
          }
        }

      case 'pk.ended':
        // Show winner overlay then clear PK
        if (state.pkSession != null) {
          final winnerRoom = ev.data['winner_room_id'] as String?;
          emit(state.copyWith(
            pkSession: state.pkSession!.copyWith(
              winnerRoomId: winnerRoom,
              remainingSeconds: 0,
            ),
          ));
          // Clear PK after 5 seconds (to show winner overlay)
          Future.delayed(const Duration(seconds: 5), () {
            if (!isClosed) add(RealtimeEventReceived(
                RealtimeEvent(type: 'pk.clear', data: {})));
          });
        } else {
          emit(state.copyWith(clearPk: true));
        }

      case 'pk.clear':
        // Rejoin original room channel after PK ends
        if (state.channelId != null && state.agoraToken != null) {
          final channelId = state.channelId!;
          final token     = state.agoraToken!;
          final uid       = state.hostUid ?? int.tryParse(state.currentUserId) ?? 0;
          bool amIHost = state.isHost;
          Future.microtask(() async {
            await _agora.leaveChannel();
            await _agora.joinChannel(
              token:     token,
              channelId: channelId,
              uid:       uid,
              isHost:    amIHost,
            );
          });
        }
        emit(state.copyWith(clearPk: true));

      case 'call.request':
        // Host receives call join request from viewer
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
        // A new co-broadcaster joined the call — camera OFF by default
        final newParticipant = CallParticipant(
          uid:        ev.data['agora_uid'] as int?   ?? 0,
          userId:     ev.data['user_id'].toString(),
          username:   ev.data['username'] as String? ?? '',
          avatarUrl:  ev.data['avatar'] as String?,
          isCameraOff: true, // camera off until they turn it on
        );
        final participants = List<CallParticipant>.from(state.callParticipants);
        if (!participants.any((p) => p.userId == newParticipant.userId)) {
          participants.add(newParticipant);
        }
        emit(state.copyWith(callParticipants: participants));

      case 'call.left':
      case 'call.kicked':
        // Someone left or was kicked from the call
        final leftUserId = ev.data['user_id'].toString();
        final updated = state.callParticipants
            .where((p) => p.userId != leftUserId)
            .toList();
        final meShouldLeave = leftUserId == state.currentUserId;
        emit(state.copyWith(
          callParticipants: updated,
          isMeInCall: meShouldLeave ? false : state.isMeInCall,
        ));
        // If we were kicked, demote back to audience
        if (meShouldLeave) {
          Future.microtask(() async {
            await _agora.setClientRole(false);
            await _agora.stopVideoPreview();
          });
        }

      case 'call.accepted':
        // Our call join was accepted — promote to Agora broadcaster
        // Camera starts OFF by default — user can turn it on manually
        emit(state.copyWith(
          isMeInCall:   true,
          callRequestPending: false,
          isCameraOff:  true,
        ));
        Future.microtask(() async {
          await _agora.setClientRole(true);
          // Do NOT start video preview — camera is off by default
        });

      case 'call.rejected':
        emit(state.copyWith(
          callRequestPending: false,
          callFeedback: 'rejected',
        ));

      case 'call.full':
        emit(state.copyWith(
          callRequestPending: false,
          callFeedback: 'full',
        ));

      case 'room.bg_change':
        emit(state.copyWith(
            currentBgUrl: ev.data['bg_url'] as String?));

      case 'room.ended':
        // Host ended the stream — show stream ended dialog
        emit(state.copyWith(streamEnded: true));

      case 'mod.kicked':
      case 'banned':
        emit(state.copyWith(
          isBanned: true,
          banInfo:  BanInfo.fromJson(ev.data),
        ));

      case 'room.state':
        final vc      = ev.data['viewer_count'] as int?;
        final rawChat = ev.data['recent_chat']  as List?;

        // Parse seats from Redis hash — keys are seat indices, values are JSON strings
        final rawSeats = ev.data['seats'] as Map?;
        List<RoomSeat> updatedSeats = List<RoomSeat>.from(state.seats);

        // If seats not yet initialized (still empty), cache for later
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

        // Parse active call participants so new joiners see co-broadcasters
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
                    isCameraOff: p['camera_off'] as bool? ?? true,
                  ))
              .toList();
        }

        emit(state.copyWith(
          viewerCount:      vc ?? state.viewerCount,
          seats:            updatedSeats,
          chatMessages:     history.isNotEmpty ? history : state.chatMessages,
          callParticipants: callParticipants,
        ));
    }
  }

  void showPkRunningMessage(BuildContext context) {
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text("PK battle in progress. Please wait."),
    ),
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

      updated[seatIndex] = updated[seatIndex].copyWith(
        userId:    seatData['user_id']?.toString(),
        username:  seatData['username'] as String?,
        avatarUrl: seatData['avatar']   as String?,
        isLocked:  seatData['is_locked'] as bool? ?? false,
      );
    }
    return updated;
  }

  void _onKickFromRoom(KickFromRoomEvent e, Emitter<LiveRoomState> emit) {
    _realtime.kickFromRoom(state.roomId, e.userId);
  }

  void _onBanFromRoom(BanFromRoomEvent e, Emitter<LiveRoomState> emit) {
    _realtime.banFromRoom(state.roomId, e.userId);
  }

  void _onLockSeat(LockSeatEvent e, Emitter<LiveRoomState> emit) {
    _realtime.lockSeat(state.roomId, e.seatIndex, e.lock);
  }

  void _onDeboardSeat(DeboardSeatEvent e, Emitter<LiveRoomState> emit) {
    _realtime.deboardSeat(state.roomId, e.seatIndex);
  }

  // ── Chat / Gift ───────────────────────────────────────────────────────────

  void _onSendChat(SendChatEvent e, Emitter<LiveRoomState> emit) {
    // Send to server
    _realtime.sendChat(e.roomId, e.message);

    // Optimistic local echo — sender sees their message immediately
    // The server will also broadcast it back, but we deduplicate by ts
    // If server broadcast arrives, it replaces nothing (same content)
    final echo = ChatMessage(
      id:        'local_${DateTime.now().millisecondsSinceEpoch}',
      userId:    state.currentUserId,
      username:  state.currentUsername.isNotEmpty
                     ? state.currentUsername
                     : 'You',
      avatarUrl: state.currentUserAvatar,
      text:      e.message,
      userLevel: 1,
      createdAt: DateTime.now(),
    );
    final msgs = List<ChatMessage>.from(state.chatMessages)..add(echo);
    if (msgs.length > 200) msgs.removeAt(0);
    emit(state.copyWith(chatMessages: msgs));
  }

  void _onSendGift(SendGiftEvent e, Emitter<LiveRoomState> emit) {
    _realtime.sendGift(e.roomId, e.giftId, e.targetUserId, e.quantity);
  }

  // ── Seats ─────────────────────────────────────────────────────────────────

  void _onSeatTap(SeatTapEvent e, Emitter<LiveRoomState> emit) {
    if (e.seatIndex >= state.seats.length) return;
    final seat = state.seats[e.seatIndex];
    if (seat.isLocked) return;

    // Host can speak freely — no need to join a seat
    if (state.isHost) return;

    if (seat.userId == state.currentUserId) {
      // Leave seat
      _realtime.leaveSeat(state.roomId, e.seatIndex);
      _agora.setClientRole(false);
    } else if (seat.userId == null) {
      // Check if already on another seat
      final alreadySeated = state.seats.any(
          (s) => s.userId == state.currentUserId);
      if (alreadySeated) return;
      _realtime.requestSeat(state.roomId, e.seatIndex);
      emit(state.copyWith(seatRequestPending: true));
    }
  }

  void _onSeatApprove(SeatRequestApproveEvent e, Emitter<LiveRoomState> emit) {
    _realtime.respondSeat(
        state.roomId, e.userId, e.accepted, e.seatIndex);
    emit(state.copyWith(clearSeatRequest: true));
  }

  void _onGiftDone(GiftAnimationDoneEvent e, Emitter<LiveRoomState> emit) {
    emit(state.copyWith(clearGift: true));
  }

  // ── Controls ──────────────────────────────────────────────────────────────

  Future<void> _onToggleMute(
      ToggleMuteEvent e, Emitter<LiveRoomState> emit) async {
    final muted = !state.isMuted;
    await _agora.muteLocalAudio(muted);
    emit(state.copyWith(isMuted: muted));
  }

  Future<void> _onToggleCamera(
      ToggleCameraEvent e, Emitter<LiveRoomState> emit) async {
    final off = !state.isCameraOff;
    await _agora.muteLocalVideo(off);
    emit(state.copyWith(isCameraOff: off));
  }

  Future<void> _onSwitchCamera(
      SwitchCameraEvent e, Emitter<LiveRoomState> emit) async {
    await _agora.switchCamera();
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  void _updateSeat(Map<String, dynamic> data, Emitter<LiveRoomState> emit) {
    final idx = data['seat_index'] as int?;
    if (idx == null || idx >= state.seats.length) return;
    final seats = List<RoomSeat>.from(state.seats);
    seats[idx] = seats[idx].copyWith(
      userId:    data['user_id']?.toString(),
      username:  data['username']  as String?,
      avatarUrl: data['avatar']    as String?,
    );
    emit(state.copyWith(seats: seats));
  }

  void _clearSeat(Map<String, dynamic> data, Emitter<LiveRoomState> emit) {
    final idx = data['seat_index'] as int?;
    if (idx == null || idx >= state.seats.length) return;
    final seats = List<RoomSeat>.from(state.seats);
    seats[idx]  = RoomSeat.empty(idx);
    emit(state.copyWith(seats: seats));
  }

  RoomType _parseType(String type) => switch (type) {
        'audio'       => RoomType.audio,
        'audio_board' => RoomType.audioBoard,
        _             => RoomType.video,
      };

  // ── Call handlers ────────────────────────────────────────────────────────

  void _onRequestCall(RequestCallJoinEvent e, Emitter<LiveRoomState> emit) {
    if (state.callParticipants.length >= 3) return;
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

  void _onKickFromCall(KickFromCallEvent e, Emitter<LiveRoomState> emit) {
    _realtime.kickFromCall(state.roomId, e.userId);
  }

  Future<void> _onCallToggleCamera(
      CallToggleCameraEvent e, Emitter<LiveRoomState> emit) async {
    final off = !state.isCameraOff;
    await _agora.muteLocalVideo(off);
    emit(state.copyWith(isCameraOff: off));
  }

  Future<void> _onCallToggleMute(
      CallToggleMuteEvent e, Emitter<LiveRoomState> emit) async {
    final muted = !state.isMuted;
    await _agora.muteLocalAudio(muted);
    emit(state.copyWith(isMuted: muted));
  }

  // ── PK & Follow ──────────────────────────────────────────────────────────

  void _onStartPk(StartPkSearchEvent e, Emitter<LiveRoomState> emit) {
    // Opens the PK invite dialog — handled in UI
  }

  void setMusicState(String? trackName, bool playing) {
    emit(state.copyWith(
      currentMusicTrack: trackName,
      isMusicPlaying:    playing,
      clearMusic:        trackName == null,
    ));
  }

  void dismissPkInvite(Emitter<LiveRoomState>? emit) {
    // Called from screen when overlay is dismissed
  }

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
      emit(state.copyWith(isFollowingHost: wasFollowing)); // rollback
    }
  }

  @override
  Future<void> close() {
    _heartbeatTimer?.cancel();
    _eventSub?.cancel();
    _agora.dispose();
    return super.close();
  }
}