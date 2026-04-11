import 'realtime_event.dart';

class NotificationItem {
  final String               id;
  final String               type;
  final Map<String, dynamic> data;
  final bool                 isRead;
  final DateTime             createdAt;

  const NotificationItem({
    required this.id,
    required this.type,
    required this.data,
    required this.isRead,
    required this.createdAt,
  });

  factory NotificationItem.fromJson(Map<String, dynamic> j) => NotificationItem(
        id:        j['id'] as String,
        type:      j['type'] as String,
        data:      Map<String, dynamic>.from(j['data'] as Map? ?? {}),
        isRead:    j['read_at'] != null,
        createdAt: DateTime.tryParse(j['created_at'] as String? ?? '') ??
                   DateTime.now(),
      );

  factory NotificationItem.fromRealtimeEvent(RealtimeEvent ev) =>
      NotificationItem(
        id:        'rt_${DateTime.now().millisecondsSinceEpoch}',
        type:      'pk_invite',
        data:      Map<String, dynamic>.from(ev.data),
        isRead:    false,
        createdAt: DateTime.now(),
      );

  NotificationItem copyWith({bool? isRead}) => NotificationItem(
        id:        id,
        type:      type,
        data:      data,
        isRead:    isRead ?? this.isRead,
        createdAt: createdAt,
      );

  String get title {
    switch (type) {
      case 'pk_invite': return '⚔ PK Battle Challenge';
      case 'host_live': return '🔴 Someone went live';
      default:          return 'Notification';
    }
  }

  String get body => data['message'] as String? ?? '';

  bool    get isPkInvite      => type == 'pk_invite';
  String? get pkSessionId     => data['pk_session_id']      as String?;
  String? get challengerRoomId => data['challenger_room_id'] as String?;
  String? get challengerName  => data['challenger_name']     as String?;
  String? get challengerAvatar => data['challenger_avatar']  as String?;
}
