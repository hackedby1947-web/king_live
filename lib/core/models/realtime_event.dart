class RealtimeEvent {
  final String type;
  final Map<String, dynamic> data;

  const RealtimeEvent({required this.type, required this.data});

  factory RealtimeEvent.fromJson(Map<String, dynamic> j) => RealtimeEvent(
        type: j['type'] as String? ?? 'unknown',
        data: Map<String, dynamic>.from(j),
      );

  factory RealtimeEvent.connected() =>
      const RealtimeEvent(type: 'connected', data: {});

  factory RealtimeEvent.disconnected() =>
      const RealtimeEvent(type: 'disconnected', data: {});

  factory RealtimeEvent.error(String message) =>
      RealtimeEvent(type: 'error', data: {'message': message});
}
