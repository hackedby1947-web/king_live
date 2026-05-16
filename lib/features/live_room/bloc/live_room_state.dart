part of 'live_room_bloc.dart';
class LevelUpEvent {
  final int userId;
  final int level;
  const LevelUpEvent({required this.userId, required this.level});
}

//import 'package:flutter/material.dart';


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
  });

  CallParticipant copyWith({bool? isMuted, bool? isCameraOff}) =>
      CallParticipant(
        uid:         uid,
        userId:      userId,
        username:    username,
        avatarUrl:   avatarUrl,
        isMuted:     isMuted     ?? this.isMuted,
        isCameraOff: isCameraOff ?? this.isCameraOff,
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
  final bool         remoteHostCameraOff;
  final bool         isSpeakerOn;
  final bool         agoraJoined;
  final int?         remoteHostUid;
  final List<int>    remoteAudioUids;
  final List<ChatMessage>   chatMessages;
  final List<RoomSeat>      seats;
  final List<Gift>          availableGifts;
  final GiftAnimation?      activeGift;
  final PkSession?          pkSession;
  final SeatRequest?        pendingSeatRequest;
  final Map<String, dynamic>? host;
  final int          viewerCount;
  final List<Map<String, dynamic>> activeViewers;
  final String?      channelId;
  final String?      agoraToken;
  final int?         hostUid;
  final int           currentUserLevel;
  final LevelUpEvent? levelUpEvent;
  final bool          pkEngineReady;
  final bool          isHostSpeaking;
  final bool         isScreenSharing;      // video is playing in room
  final int?         screenShareUid;       // unused — kept for compat
  final String?      partyVideoUrl;        // current video URL playing
  final double       videoPosition;        // current playback position in seconds
  final bool         videoIsPlaying;       // play/pause state
  final int?         videoSyncTimestamp;   // server timestamp when position was recorded
  final Offset       videoBoxOffset;       // draggable position
  final bool         chatVisible;
  final Map<int, String> seatEmojis; // seatIndex → emoji char, cleared after animation
  final bool         isBanned;
  final BanInfo?     banInfo;
  final int          userCoinBalance;
  final int          hostDiamondBalance;
  final String       currentUserId;
  final String       currentUsername;
  final String?      currentUserAvatar;
  final bool         beautyEnabled;
  final bool         callRequestPending;
  final String?      pkChannelId;
  final int?         pkOpponentUid;
  final String?      pkOpponentChannelId;  // opponent's main room channel
  final String?      pkOpponentToken;      // token to subscribe to opponent
  final int?         pkOpponentStreamUid;  // opponent host's agora uid
  final String?      callFeedback;
  final String?      giftError;
  final bool         isFollowingHost;
  final Map<String, dynamic>? pendingPkInvite;
  final List<CallParticipant> callParticipants;
  final bool                  isMeInCall;
  final bool                  seatRequestPending;
  final String?                currentBgUrl;
  final String?                currentMusicTrack;
  final bool                   isMusicPlaying;
  final CallRequest?          pendingCallRequest;
  final bool pkBlocked;
  final bool isRandomPkEnabled;      // host toggled random PK search
  final Map<String, dynamic>? pendingRandomPkInvite; // incoming random invite
  final int  diamondReward;
  final bool streamEnded; // set when host ends stream with reward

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
    this.currentUserLevel = 1,
    this.levelUpEvent,
    this.pkEngineReady     = false,
    this.isHostSpeaking    = false,
    this.isScreenSharing   = false,
    this.screenShareUid,
    this.partyVideoUrl,
    this.videoPosition     = 0,
    this.videoIsPlaying    = false,
    this.videoSyncTimestamp,
    this.videoBoxOffset    = const Offset(16, 100),
    this.chatVisible      = true,
    this.seatEmojis       = const {},
    this.isBanned           = false,
    this.banInfo,
    this.userCoinBalance    = 0,
    this.hostDiamondBalance = 0,
    this.currentUserId      = '',
    this.currentUsername    = '',
    this.currentUserAvatar,
    this.beautyEnabled         = false,
    this.callRequestPending    = false,
    this.pkChannelId,
    this.pkOpponentChannelId,
    this.pkOpponentToken,
    this.pkOpponentStreamUid,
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
    this.pkBlocked = false,
    this.isRandomPkEnabled        = false,
    this.pendingRandomPkInvite,
    this.diamondReward = 0,
    this.streamEnded = false,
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
    int?          currentUserLevel,
    LevelUpEvent? levelUpEvent,
    bool          clearLevelUp = false,
    bool?         pkEngineReady,
    bool?         isHostSpeaking,
    bool?         isScreenSharing,
    int?          screenShareUid,
    String?       partyVideoUrl,
    double?       videoPosition,
    bool?         videoIsPlaying,
    int?          videoSyncTimestamp,
    Offset?       videoBoxOffset,
    bool          clearScreenShare = false,
    bool          clearVideo = false,
    bool?         chatVisible,
    Map<int, String>? seatEmojis,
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
    String?       pkOpponentChannelId,
    String?       pkOpponentToken,
    int?          pkOpponentStreamUid,
    bool          clearPkOpponent = false,
    bool          clearPkInvite   = false,
    int?          pkOpponentUid,
    String?       callFeedback,
    bool          clearGiftError = false,
    String?       giftError,
    bool          clearCallFeedback = false,
    bool?         isFollowingHost,
    Map<String, dynamic>? pendingPkInvite,
    //bool          clearPkInvite      = false,
    bool?         isRandomPkEnabled,
    Map<String, dynamic>? pendingRandomPkInvite,
    bool          clearRandomPkInvite = false,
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
    int?                   diamondReward,
    bool?                  streamEnded,
  }) =>
      LiveRoomState(
        roomId:             roomId             ?? this.roomId,
        pkBlocked:             pkBlocked             ?? this.pkBlocked,
        isRandomPkEnabled:     isRandomPkEnabled     ?? this.isRandomPkEnabled,
        pendingRandomPkInvite: clearRandomPkInvite ? null
                               : (pendingRandomPkInvite ?? this.pendingRandomPkInvite),
        diamondReward:      diamondReward      ?? this.diamondReward,
        streamEnded:        streamEnded        ?? this.streamEnded,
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
        currentUserLevel:    currentUserLevel   ?? this.currentUserLevel,
        levelUpEvent:        clearLevelUp ? null : (levelUpEvent ?? this.levelUpEvent),
        pkEngineReady:       pkEngineReady      ?? this.pkEngineReady,
        isHostSpeaking:      isHostSpeaking     ?? this.isHostSpeaking,
        isScreenSharing:     clearVideo ? false : (isScreenSharing ?? this.isScreenSharing),
        screenShareUid:      clearScreenShare ? null : (screenShareUid ?? this.screenShareUid),
        partyVideoUrl:       clearVideo ? null  : (partyVideoUrl ?? this.partyVideoUrl),
        videoPosition:       clearVideo ? 0     : (videoPosition ?? this.videoPosition),
        videoIsPlaying:      clearVideo ? false : (videoIsPlaying ?? this.videoIsPlaying),
        videoSyncTimestamp:  clearVideo ? null  : (videoSyncTimestamp ?? this.videoSyncTimestamp),
        videoBoxOffset:      videoBoxOffset     ?? this.videoBoxOffset,
        chatVisible:        chatVisible        ?? this.chatVisible,
        seatEmojis:         seatEmojis         ?? this.seatEmojis,
        isBanned:           isBanned           ?? this.isBanned,
        banInfo:            banInfo            ?? this.banInfo,
        userCoinBalance:        userCoinBalance        ?? this.userCoinBalance,
        hostDiamondBalance:     hostDiamondBalance     ?? this.hostDiamondBalance,
        currentUserId:      currentUserId      ?? this.currentUserId,
        currentUsername:    currentUsername    ?? this.currentUsername,
        currentUserAvatar:  currentUserAvatar  ?? this.currentUserAvatar,
        beautyEnabled:        beautyEnabled        ?? this.beautyEnabled,
        callRequestPending:   callRequestPending   ?? this.callRequestPending,
        pkChannelId:           pkChannelId           ?? this.pkChannelId,
        pendingPkInvite:       clearPkInvite   ? null : (pendingPkInvite   ?? this.pendingPkInvite),
        pkOpponentChannelId:   clearPkOpponent ? null : (pkOpponentChannelId ?? this.pkOpponentChannelId),
        pkOpponentToken:       clearPkOpponent ? null : (pkOpponentToken     ?? this.pkOpponentToken),
        pkOpponentStreamUid:   clearPkOpponent ? null : (pkOpponentStreamUid ?? this.pkOpponentStreamUid),
        pkOpponentUid:        pkOpponentUid        ?? this.pkOpponentUid,
        callFeedback:         clearCallFeedback ? null : (callFeedback ?? this.callFeedback),
        giftError:            clearGiftError    ? null : (giftError    ?? this.giftError),
        isFollowingHost:      isFollowingHost      ?? this.isFollowingHost,
        //pendingPkInvite:     clearPkInvite ? null : (pendingPkInvite ?? this.pendingPkInvite),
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