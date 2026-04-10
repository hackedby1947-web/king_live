class RoomSeat {
  final int index;
  final String? userId;
  final String? username;
  final String? avatarUrl;
  final bool isMuted;
  final bool isLocked;

  const RoomSeat({
    required this.index,
    this.userId,
    this.username,
    this.avatarUrl,
    this.isMuted = false,
    this.isLocked = false,
  });

  factory RoomSeat.empty(int index) => RoomSeat(index: index);

  factory RoomSeat.fromJson(Map<String, dynamic> j) => RoomSeat(
        index:     j['seat_index'] as int? ?? 0,
        userId:    j['user_id']?.toString(),
        username:  j['username'] as String?,
        avatarUrl: j['avatar_url'] as String?,
        isMuted:   j['is_muted'] as bool? ?? false,
        isLocked:  j['is_locked'] as bool? ?? false,
      );

  RoomSeat copyWith({
    String? userId,
    String? username,
    String? avatarUrl,
    bool? isMuted,
    bool? isLocked,
  }) =>
      RoomSeat(
        index:     index,
        userId:    userId ?? this.userId,
        username:  username ?? this.username,
        avatarUrl: avatarUrl ?? this.avatarUrl,
        isMuted:   isMuted ?? this.isMuted,
        isLocked:  isLocked ?? this.isLocked,
      );
}
