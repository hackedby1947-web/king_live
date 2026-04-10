class ChatMessage {
  final String id;
  final String userId;
  final String username;
  final String? avatarUrl;
  final String text;
  final int userLevel;
  final DateTime createdAt;

  const ChatMessage({
    required this.id,
    required this.userId,
    required this.username,
    this.avatarUrl,
    required this.text,
    required this.userLevel,
    required this.createdAt,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        id:        j['id']?.toString() ??
                   DateTime.now().millisecondsSinceEpoch.toString(),
        userId:    j['user_id'].toString(),
        username:  j['username'] as String? ?? '',
        avatarUrl: j['avatar'] as String?,
        text:      j['message'] as String? ?? '',
        userLevel: j['level'] as int? ?? 1,
        createdAt: j['ts'] != null
            ? DateTime.fromMillisecondsSinceEpoch((j['ts'] as int) * 1000)
            : DateTime.now(),
      );
}
