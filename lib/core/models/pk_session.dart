class PkSession {
  final String pkSessionId;
  final String roomAId;
  final String roomBId;
  final String roomAName;
  final String roomBName;
  final String roomAAvatar;
  final String roomBAvatar;
  final int    scoreA;
  final int    scoreB;
  final int    durationSeconds;
  final int    remainingSeconds;
  final int    roomAAgoraUid;   // Agora UID of challenger host
  final int    roomBAgoraUid;   // Agora UID of target host
  final String? winnerRoomId;  // set when PK ends
  final String? pkChannelId;   // shared Agora channel for PK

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
    this.roomAAgoraUid = 0,
    this.roomBAgoraUid = 0,
    this.winnerRoomId,
    this.pkChannelId,
  });

  factory PkSession.fromJson(Map<String, dynamic> j) {
  final duration = j['duration'] as int? ?? 300;

  int remaining = duration;

  final startedAtRaw = j['started_at'];

  if (startedAtRaw != null) {
    DateTime? startedAt;

    // Case 1: server sends unix timestamp
    if (startedAtRaw is int) {
      startedAt = DateTime.fromMillisecondsSinceEpoch(
        startedAtRaw * 1000,
        isUtc: true,
      );
    }

    // Case 2: server sends ISO string
    if (startedAtRaw is String) {
      startedAt = DateTime.tryParse(startedAtRaw);
    }

    if (startedAt != null) {
      final elapsed =
          DateTime.now().toUtc().difference(startedAt).inSeconds;

      remaining = (duration - elapsed).clamp(0, duration);
    }
  }

  return PkSession(
    pkSessionId: j['pk_session_id'] as String? ?? '',
    roomAId: j['challenger_room'] as String? ?? '',
    roomBId: j['target_room'] as String? ?? '',
    roomAName: j['challenger_name'] as String? ?? 'Room A',
    roomBName: j['target_name'] as String? ?? 'Room B',
    roomAAvatar: j['challenger_avatar'] as String? ?? '',
    roomBAvatar: j['target_avatar'] as String? ?? '',
    scoreA: (j['scores'] as Map<String, dynamic>?)?[j['challenger_room']] as int? ?? 0,
    scoreB: (j['scores'] as Map<String, dynamic>?)?[j['target_room']] as int? ?? 0,
    durationSeconds: duration,
    remainingSeconds: remaining,
    roomAAgoraUid: j['challenger_agora_uid'] as int? ?? j['challenger_uid'] as int? ?? 0,
    roomBAgoraUid: j['target_agora_uid'] as int? ?? j['target_uid'] as int? ?? 0,
    winnerRoomId: j['winner_room_id'] as String?,
    pkChannelId: j['pk_channel_id'] as String?,
  );
}

  PkSession copyWith({int? scoreA, int? scoreB, int? remainingSeconds, String? winnerRoomId}) => PkSession(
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
        roomAAgoraUid:    roomAAgoraUid,
        roomBAgoraUid:    roomBAgoraUid,
        winnerRoomId:     winnerRoomId ?? this.winnerRoomId,
        pkChannelId:      pkChannelId ?? this.pkChannelId,
        remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      );
}
