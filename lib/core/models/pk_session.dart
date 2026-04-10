class PkSession {
  final String pkSessionId;
  final String roomAId;
  final String roomBId;
  final String roomAName;
  final String roomBName;
  final String roomAAvatar;
  final String roomBAvatar;
  final int scoreA;
  final int scoreB;
  final int durationSeconds;
  final int remainingSeconds;

  const PkSession({
    required this.pkSessionId,
    required this.roomAId,
    required this.roomBId,
    required this.roomAName,
    required this.roomBName,
    required this.roomAAvatar,
    required this.roomBAvatar,
    required this.scoreA,
    required this.scoreB,
    required this.durationSeconds,
    required this.remainingSeconds,
  });

  factory PkSession.fromJson(Map<String, dynamic> j) {
    final duration = j['duration'] as int? ?? 300;
    final startedAt = j['started_at'] != null
        ? DateTime.tryParse(j['started_at'].toString()) ?? DateTime.now()
        : DateTime.now();
    final elapsed = DateTime.now().difference(startedAt).inSeconds;

    return PkSession(
      pkSessionId:      j['pk_session_id'] as String? ?? '',
      roomAId:          j['challenger_room'] as String? ?? '',
      roomBId:          j['target_room'] as String? ?? '',
      roomAName:        j['challenger_name'] as String? ?? 'Room A',
      roomBName:        j['target_name'] as String? ?? 'Room B',
      roomAAvatar:      j['challenger_avatar'] as String? ?? '',
      roomBAvatar:      j['target_avatar'] as String? ?? '',
      scoreA:           (j['scores'] as Map<String, dynamic>?)?[j['challenger_room']] as int? ?? 0,
      scoreB:           (j['scores'] as Map<String, dynamic>?)?[j['target_room']] as int? ?? 0,
      durationSeconds:  duration,
      remainingSeconds: (duration - elapsed).clamp(0, duration),
    );
  }

  PkSession copyWith({int? scoreA, int? scoreB, int? remainingSeconds}) => PkSession(
        pkSessionId:      pkSessionId,
        roomAId:          roomAId,
        roomBId:          roomBId,
        roomAName:        roomAName,
        roomBName:        roomBName,
        roomAAvatar:      roomAAvatar,
        roomBAvatar:      roomBAvatar,
        scoreA:           scoreA ?? this.scoreA,
        scoreB:           scoreB ?? this.scoreB,
        durationSeconds:  durationSeconds,
        remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      );
}
