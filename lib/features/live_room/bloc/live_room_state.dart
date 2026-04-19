part of 'live_room_bloc.dart';

enum RoomType { video, audio, audioBoard }

/// Represents a viewer who has joined the video call
class CallParticipant {
  final int     uid;       // Agora UID
  final String  userId;
  final String  username;
  final String? avatarUrl;
  final bool    isMuted;
  final bool    isCameraOff;
  

  const CallParticipant({
    required this.uid,
    required this.userId,
    required this.username,
    this.avatarUrl,
    this.isMuted      = false,
    this.isCameraOff  = false,
    //this.pkBlocked = false,
  });

  CallParticipant copyWith({bool? isMuted, bool? isCameraOff}) =>
      CallParticipant(
        uid:         uid,
        userId:      userId,
        username:    username,
        avatarUrl:   avatarUrl,
        isMuted:     isMuted     ?? this.isMuted,
        isCameraOff: isCameraOff ?? this.isCameraOff,
       //pkBlocked: pkBlocked,
      );
}

/// Pending call request from a viewer
class CallRequest {
  final String  userId;
  final String  username;
  final String? avatarUrl;
  const CallRequest({required this.userId, required this.username, this.avatarUrl});
}

class SeatRequest {
  final String userId;
  final String username;
  final String? avatarUrl;
  final int seatIndex;
  SeatRequest({
    required this.userId,
    required this.username,
    this.avatarUrl,
    required this.seatIndex,
  });
}

class LiveRoomState {
  final String       roomId;
  final bool         isHost;
  final RoomType     roomType;
  final bool         isLoading;
  final bool         isMuted;
  final bool         isCameraOff;
  final bool         remoteHostCameraOff; // true when remote host muted their camera
  final bool         isSpeakerOn;
  final bool         agoraJoined;
  final int?         remoteHostUid;           // remote video uid when viewer
  final List<int>    remoteAudioUids;         // all audio seat participants
  final List<ChatMessage>   chatMessages;
  final List<RoomSeat>      seats;
  final List<Gift>          availableGifts;
  final GiftAnimation?      activeGift;
  final PkSession?          pkSession;
  final SeatRequest?        pendingSeatRequest; // incoming seat request for host
  final Map<String, dynamic>? host;
  final int          viewerCount;
  final List<Map<String, dynamic>> activeViewers; // live viewer list
  final String?      channelId;
  final String?      agoraToken;
  final int?         hostUid;
  final bool         isBanned;
  final BanInfo?     banInfo;
  final int          userCoinBalance;
  final String       currentUserId;
  final String       currentUsername;
  final String?      currentUserAvatar;
  final bool         beautyEnabled;
  final bool         callRequestPending;
  final String?      pkChannelId;  // shared Agora channel during PK
  final int?         pkOpponentUid; // opponent's Agora UID in PK channel // true while waiting for host response
  final String?      callFeedback;       // 'rejected' | 'full' | null
  final String?      giftError;          // error message from server
  final bool         isFollowingHost;
  // Incoming PK invite shown as floating overlay
  final Map<String, dynamic>? pendingPkInvite;
  // ── Video call co-broadcasters ────────────────────────────────────────────
  final List<CallParticipant> callParticipants; // max 3
  final bool                  isMeInCall;       // current viewer is in call
  final bool                  seatRequestPending; // viewer waiting for host response
  final String?                currentBgUrl;       // audio party background
  final String?                currentMusicTrack;  // currently mixing track name
  final bool                   isMusicPlaying;
  final CallRequest?          pendingCallRequest; // for host dialog
  final bool pkBlocked;
  final int hostDiamondBalance;

  const LiveRoomState({
    this.roomId             = '',
    this.isHost             = false,
    this.roomType           = RoomType.video,
    this.isLoading          = false,
    this.isMuted            = false,
    this.isCameraOff        = false,
    this.remoteHostCameraOff = false,
    this.isSpeakerOn        = true,
    this.agoraJoined        = false,
    this.remoteHostUid,
    this.remoteAudioUids    = const [],
    this.chatMessages       = const [],
    this.seats              = const [],
    this.availableGifts     = const [],
    this.activeGift,
    this.pkSession,
    this.pendingSeatRequest,
    this.host,
    this.viewerCount        = 0,
    this.activeViewers      = const [],
    this.channelId,
    this.agoraToken,
    this.hostUid,
    this.isBanned           = false,
    this.banInfo,
    this.userCoinBalance    = 0,
    this.currentUserId      = '',
    this.currentUsername    = '',
    this.currentUserAvatar,
    this.beautyEnabled         = false,
    this.callRequestPending    = false,
    this.pkChannelId,
    this.pkOpponentUid,
    this.callFeedback,
    this.giftError,
    this.isFollowingHost    = false,
    this.pendingPkInvite,
    this.callParticipants      = const [],
    this.isMeInCall            = false,
    this.seatRequestPending    = false,
    this.currentBgUrl,
    this.currentMusicTrack,
    this.isMusicPlaying = false,
    this.pendingCallRequest,
    this.hostDiamondBalance = 0,
    this.pkBlocked = false,
  });

  LiveRoomState copyWith({
    String?       roomId,
    bool?         isHost,
    RoomType?     roomType,
    bool?         isLoading,
    bool?         isMuted,
    bool?         isCameraOff,
    bool?         remoteHostCameraOff,
    bool?         isSpeakerOn,
    bool?         agoraJoined,
    int?          remoteHostUid,
    List<int>?    remoteAudioUids,
    List<ChatMessage>?    chatMessages,
    List<RoomSeat>?       seats,
    List<Gift>?           availableGifts,
    GiftAnimation?        activeGift,
    bool                  clearGift  = false,
    PkSession?            pkSession,
    bool                  clearPk    = false,
    SeatRequest?          pendingSeatRequest,
    bool                  clearSeatRequest = false,
    Map<String, dynamic>? host,
    int?          viewerCount,
    List<Map<String, dynamic>>? activeViewers,
    String?       channelId,
    String?       agoraToken,
    int?          hostUid,
    bool?         isBanned,
    BanInfo?      banInfo,
    int?          userCoinBalance,
    int?          hostDiamondBalance,
    String?       currentUserId,
    String?       currentUsername,
    String?       currentUserAvatar,
    bool?         beautyEnabled,
    bool?         callRequestPending,
    String?       pkChannelId,
    int?          pkOpponentUid,
    String?       callFeedback,
    bool          clearGiftError = false,
    String?       giftError,
    bool          clearCallFeedback = false,
    bool?         isFollowingHost,
    Map<String, dynamic>? pendingPkInvite,
    bool          clearPkInvite = false,
    List<CallParticipant>? callParticipants,
    bool?                  isMeInCall,
    bool?                  seatRequestPending,
    String?                currentBgUrl,
    String?                currentMusicTrack,
    bool?                  isMusicPlaying,
    bool                   clearMusic = false,
    CallRequest?           pendingCallRequest,
    bool                   clearCallRequest = false,
    bool?                  pkBlocked,
  }) =>
      LiveRoomState(
        roomId:             roomId             ?? this.roomId,
        pkBlocked:          pkBlocked          ?? this.pkBlocked,
        isHost:             isHost             ?? this.isHost,
        roomType:           roomType           ?? this.roomType,
        isLoading:          isLoading          ?? this.isLoading,
        isMuted:            isMuted            ?? this.isMuted,
        isCameraOff:        isCameraOff        ?? this.isCameraOff,
        remoteHostCameraOff: remoteHostCameraOff ?? this.remoteHostCameraOff,
        isSpeakerOn:        isSpeakerOn        ?? this.isSpeakerOn,
        agoraJoined:        agoraJoined        ?? this.agoraJoined,
        remoteHostUid:      remoteHostUid      ?? this.remoteHostUid,
        remoteAudioUids:    remoteAudioUids    ?? this.remoteAudioUids,
        chatMessages:       chatMessages       ?? this.chatMessages,
        seats:              seats              ?? this.seats,
        availableGifts:     availableGifts     ?? this.availableGifts,
        activeGift:         clearGift   ? null : (activeGift   ?? this.activeGift),
        pkSession:          clearPk     ? null : (pkSession    ?? this.pkSession),
        pendingSeatRequest: clearSeatRequest ? null
            : (pendingSeatRequest ?? this.pendingSeatRequest),
        host:               host               ?? this.host,
        viewerCount:        viewerCount        ?? this.viewerCount,
        activeViewers:      activeViewers      ?? this.activeViewers,
        channelId:          channelId          ?? this.channelId,
        agoraToken:         agoraToken         ?? this.agoraToken,
        hostUid:            hostUid            ?? this.hostUid,
        isBanned:           isBanned           ?? this.isBanned,
        banInfo:            banInfo            ?? this.banInfo,
        userCoinBalance:        userCoinBalance        ?? this.userCoinBalance,
        hostDiamondBalance:     hostDiamondBalance     ?? this.hostDiamondBalance,
        currentUserId:      currentUserId      ?? this.currentUserId,
        currentUsername:    currentUsername    ?? this.currentUsername,
        currentUserAvatar:  currentUserAvatar  ?? this.currentUserAvatar,
        beautyEnabled:        beautyEnabled        ?? this.beautyEnabled,
        callRequestPending:   callRequestPending   ?? this.callRequestPending,
        pkChannelId:          pkChannelId          ?? this.pkChannelId,
        pkOpponentUid:        pkOpponentUid        ?? this.pkOpponentUid,
        callFeedback:         clearCallFeedback ? null : (callFeedback ?? this.callFeedback),
        giftError:            clearGiftError    ? null : (giftError    ?? this.giftError),
        isFollowingHost:      isFollowingHost      ?? this.isFollowingHost,
        pendingPkInvite:     clearPkInvite ? null : (pendingPkInvite ?? this.pendingPkInvite),
        callParticipants:   callParticipants   ?? this.callParticipants,
        isMeInCall:         isMeInCall         ?? this.isMeInCall,
        seatRequestPending: seatRequestPending ?? this.seatRequestPending,
        currentBgUrl:       currentBgUrl       ?? this.currentBgUrl,
        currentMusicTrack:  clearMusic ? null : (currentMusicTrack ?? this.currentMusicTrack),
        isMusicPlaying:     isMusicPlaying     ?? this.isMusicPlaying,
        pendingCallRequest: clearCallRequest ? null
            : (pendingCallRequest ?? this.pendingCallRequest),
      );
}
