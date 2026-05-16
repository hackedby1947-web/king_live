//import 'package:flutter/material.dart';
part of 'live_room_bloc.dart';

abstract class LiveRoomEvent {}

class JoinRoomEvent extends LiveRoomEvent {
  final String roomId;
  final bool   isHost;
  final String? agoraToken;   // pre-fetched when creating room
  final String? channelId;
  JoinRoomEvent(this.roomId, this.isHost, {this.agoraToken, this.channelId});
}

class LeaveRoomEvent extends LiveRoomEvent {
  final String roomId;
  LeaveRoomEvent(this.roomId);
}

class AgoraJoinedEvent extends LiveRoomEvent {}

class AgoraRemoteUserJoinedEvent extends LiveRoomEvent {
  final int uid;
  AgoraRemoteUserJoinedEvent(this.uid);
}

class AgoraRemoteUserLeftEvent extends LiveRoomEvent {
  final int uid;
  AgoraRemoteUserLeftEvent(this.uid);
}

class AgoraRemoteVideoMutedEvent extends LiveRoomEvent {
  final int  uid;
  final bool isMuted;
  AgoraRemoteVideoMutedEvent(this.uid, this.isMuted);
}

class RealtimeEventReceived extends LiveRoomEvent {
  final RealtimeEvent event;
  RealtimeEventReceived(this.event);
}

class SendChatEvent extends LiveRoomEvent {
  final String roomId;
  final String message;
  SendChatEvent(this.roomId, this.message);
}

class SendGiftEvent extends LiveRoomEvent {
  final String roomId;
  final int    giftId;
  final int    targetUserId;
  final int    quantity;
  SendGiftEvent({
    required this.roomId,
    required this.giftId,
    required this.targetUserId,
    required this.quantity,
  });
}

class SeatTapEvent extends LiveRoomEvent {
  final int seatIndex;
  SeatTapEvent(this.seatIndex);
}

class SeatRequestApproveEvent extends LiveRoomEvent {
  final String userId;
  final int    seatIndex;
  final bool   accepted;
  SeatRequestApproveEvent({
    required this.userId,
    required this.seatIndex,
    required this.accepted,
  });
}

class GiftAnimationDoneEvent extends LiveRoomEvent {}

class KickFromRoomEvent extends LiveRoomEvent {
  final String userId;
  KickFromRoomEvent(this.userId);
}

class BanFromRoomEvent extends LiveRoomEvent {
  final String userId;
  BanFromRoomEvent(this.userId);
}

class LockSeatEvent extends LiveRoomEvent {
  final int  seatIndex;
  final bool lock;
  LockSeatEvent(this.seatIndex, this.lock);
}

class DeboardSeatEvent extends LiveRoomEvent {
  final int seatIndex;
  DeboardSeatEvent(this.seatIndex);
}

class ToggleMuteEvent      extends LiveRoomEvent {}
class ToggleCameraEvent    extends LiveRoomEvent {}
class SwitchCameraEvent    extends LiveRoomEvent {}

class OpenBeautyPanelEvent extends LiveRoomEvent {}

// ── Video call events ─────────────────────────────────────────────────────────

/// Viewer requests to join the video call
class RequestCallJoinEvent extends LiveRoomEvent {}

/// Host approves or denies a call join request
class RespondCallRequestEvent extends LiveRoomEvent {
  final String userId;
  final bool   accepted;
  RespondCallRequestEvent({required this.userId, required this.accepted});
}

/// Viewer or host ends their call participation
class LeaveCallEvent extends LiveRoomEvent {}

/// Host kicks a co-broadcaster from the call
class KickFromCallEvent extends LiveRoomEvent {
  final String userId;
  KickFromCallEvent(this.userId);
}

/// Toggle camera for call participant
class CallToggleCameraEvent extends LiveRoomEvent {}

/// Toggle mic for call participant
class CallToggleMuteEvent extends LiveRoomEvent {}

// ── PK & Follow ───────────────────────────────────────────────────────────────

class StartPkSearchEvent extends LiveRoomEvent {}

class FollowHostEvent extends LiveRoomEvent {}

class DismissPkInviteEvent extends LiveRoomEvent {}

class SendSeatEmojiEvent extends LiveRoomEvent {
  final int emojiIndex; // index into kSeatEmojis list
  SendSeatEmojiEvent(this.emojiIndex);
}

class SeatEmojiClearEvent extends LiveRoomEvent {
  final int seatIndex;
  SeatEmojiClearEvent(this.seatIndex);
}

class ToggleChatVisibilityEvent extends LiveRoomEvent {}

class ToggleScreenShareEvent extends LiveRoomEvent {}

class SetYoutubeUrlEvent extends LiveRoomEvent {
  final String url;
  SetYoutubeUrlEvent(this.url);
}

class UpdateVideoBoxOffsetEvent extends LiveRoomEvent {
  final Offset offset;
  UpdateVideoBoxOffsetEvent(this.offset);
}

// Party video events
class PlayPartyVideoEvent extends LiveRoomEvent {
  final String videoUrl;
  final int    videoId;
  PlayPartyVideoEvent({required this.videoUrl, required this.videoId});
}

class PausePartyVideoEvent extends LiveRoomEvent {}
class ResumePartyVideoEvent extends LiveRoomEvent {}

class SeekPartyVideoEvent extends LiveRoomEvent {
  final double position; // seconds
  SeekPartyVideoEvent(this.position);
}

class StopPartyVideoEvent extends LiveRoomEvent {}

class VideoPositionUpdateEvent extends LiveRoomEvent {
  final double position;
  VideoPositionUpdateEvent(this.position);
}

/// Dispatched by the screen to tell the bloc when the host goes in/out of background.
/// Used to suppress false room.ended events caused by transient WS disconnects.
class SetHostBackgroundEvent extends LiveRoomEvent {
  final bool isInBackground;
  SetHostBackgroundEvent(this.isInBackground);
}

/// Dispatched when the host resumes from background.
/// Hits the room API to check if the server ended the room during the background
/// period (long suspend). If ended → shows the dialog. If still live → clears
/// the background flag and carries on. This replaces the blind 5-second timer.
class VerifyRoomStillLiveEvent extends LiveRoomEvent {
  final String roomId;
  VerifyRoomStillLiveEvent(this.roomId);
}

class StartRandomPkSearchEvent extends LiveRoomEvent {}
class StopRandomPkSearchEvent extends LiveRoomEvent {}
class PkEngineReadyEvent       extends LiveRoomEvent {}
class RandomPkInviteReceivedEvent extends LiveRoomEvent {
  final Map<String, dynamic> invite;
  RandomPkInviteReceivedEvent(this.invite);
}

class RespondPkInviteEvent extends LiveRoomEvent {
  final String pkSessionId;
  final bool   accepted;
  RespondPkInviteEvent({required this.pkSessionId, required this.accepted});
}