class ChatMessage {
  final String    id;
  final String    userId;
  final String    username;
  final String?   avatarUrl;
  final String    text;
  final int       userLevel;
  final DateTime  createdAt;
  final bool      isSystem;     // true for join/leave/gift notifications
  final String?   systemType;   // 'joined' | 'left' | 'gift'
  final Map<String, dynamic>? meta; // extra data for gift notifications

  const ChatMessage({
    required this.id,
    required this.userId,
    required this.username,
    this.avatarUrl,
    required this.text,
    required this.userLevel,
    required this.createdAt,
    this.isSystem   = false,
    this.systemType,
    this.meta,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        id:        j['id']?.toString() ??
                   DateTime.now().millisecondsSinceEpoch.toString(),
        userId:    j['user_id'].toString(),
        username:  j['username'] as String? ?? '',
        avatarUrl: j['avatar'] as String?,
        text:      j['message'] as String? ?? '',
        userLevel: ((j['level'] as int?) ?? 0) > 0 ? (j['level'] as int) : 1,
        createdAt: j['ts'] != null
            ? DateTime.fromMillisecondsSinceEpoch((j['ts'] as int) * 1000)
            : DateTime.now(),
      );

  // Factory for join/leave system messages
  factory ChatMessage.system({
    required String userId,
    required String username,
    String? avatarUrl,
    required String systemType, // 'joined' | 'left'
    int userLevel = 1,
  }) =>
      ChatMessage(
        id:         'sys_${DateTime.now().millisecondsSinceEpoch}',
        userId:     userId,
        username:   username,
        avatarUrl:  avatarUrl,
        text:       systemType == 'joined' ? 'joined the room' : 'left the room',
        userLevel:  userLevel > 0 ? userLevel : 1,
        createdAt:  DateTime.now(),
        isSystem:   true,
        systemType: systemType,
      );

  // Factory for gift notification
  factory ChatMessage.gift({
    required String senderId,
    required String senderName,
    String? senderAvatar,
    required String giftName,
    required String giftThumbnail,
    required int    quantity,
    required String targetName,
    int senderLevel = 1,
  }) =>
      ChatMessage(
        id:         'gift_${DateTime.now().millisecondsSinceEpoch}',
        userId:     senderId,
        username:   senderName,
        avatarUrl:  senderAvatar,
        text:       'sent $giftName',
        userLevel:  senderLevel > 0 ? senderLevel : 1,
        createdAt:  DateTime.now(),
        isSystem:   true,
        systemType: 'gift',
        meta: {
          'gift_name':      giftName,
          'gift_thumbnail': giftThumbnail,
          'quantity':       quantity,
          'target_name':    targetName,
        },
      );
}