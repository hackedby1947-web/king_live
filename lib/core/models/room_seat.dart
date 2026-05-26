class RoomSeat {
  final int index;
  final String? userId;
  final String? username;
  final String? avatarUrl;
  final String? frameUrl;
  final bool isMuted;
  final bool isLocked;
  final bool isSpeaking;   // NEW
  final int giftCoins;
  final int? agoraUid; 

  const RoomSeat({
    required this.index,
    this.userId,
    this.username,
    this.avatarUrl,
    this.frameUrl,
    this.agoraUid,
    this.isMuted = false,
    this.isLocked = false,
    this.isSpeaking = false,
    this.giftCoins = 0,
  });

  factory RoomSeat.empty(int index) => RoomSeat(index: index);

  factory RoomSeat.fromJson(Map<String, dynamic> j) => RoomSeat(
        index:     j['seat_index'] as int? ?? 0,
        userId:    j['user_id']?.toString(),
        username:  j['username'] as String?,
        avatarUrl: j['avatar_url'] as String?,
        frameUrl:  j['frame_url']  as String?,
        isMuted:   j['is_muted'] as bool? ?? false,
        isLocked:  j['is_locked'] as bool? ?? false,
        agoraUid:  j['agora_uid'] as int?,
      );

  RoomSeat copyWith({
    String? userId,
    String? username,
    String? avatarUrl,
    String? frameUrl,
    bool? isMuted,
    bool? isLocked,
    bool? isSpeaking,
    int? giftCoins,
    int? agoraUid,
  }) =>
      RoomSeat(
        index:     index,
        userId:    userId ?? this.userId,
        username:  username ?? this.username,
        avatarUrl: avatarUrl ?? this.avatarUrl,
        frameUrl:  frameUrl  ?? this.frameUrl,
        agoraUid: agoraUid ?? this.agoraUid,
        isMuted:   isMuted ?? this.isMuted,
        isLocked:  isLocked ?? this.isLocked,
        isSpeaking: isSpeaking ?? this.isSpeaking,
        giftCoins: giftCoins ?? this.giftCoins,
      );
}
