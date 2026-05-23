// ── PkGifter ──────────────────────────────────────────────────────────────────

class PkGifter {
  final int    userId;
  final String username;
  final String avatar;
  final int    coins;

  const PkGifter({
    required this.userId,
    required this.username,
    required this.avatar,
    required this.coins,
  });

  factory PkGifter.fromJson(Map<String, dynamic> j) => PkGifter(
    userId:   (j['user_id'] as num?)?.toInt() ?? 0,
    username: j['username'] as String? ?? '',
    avatar:   j['avatar']   as String? ?? '',
    coins:    (j['coins']   as num?)?.toInt() ?? 0,
  );
}

// ── PkSession ─────────────────────────────────────────────────────────────────

class PkSession {
  final String pkSessionId;
  final String roomAId;
  final String roomBId;
  final String roomAName;
  final String roomBName;
  final String roomAAvatar;
  final String roomBAvatar;
  final int    roomAAgoraUid;
  final int    roomBAgoraUid;
  final int    scoreA;
  final int    scoreB;
  final int    durationSeconds;
  final int    remainingSeconds;
  final String? winnerRoomId;
  final String? pkChannelId;
  final List<PkGifter> topGiftersA;
  final List<PkGifter> topGiftersB;

  const PkSession({
    required this.pkSessionId,
    required this.roomAId,
    required this.roomBId,
    required this.roomAName,
    required this.roomBName,
    required this.roomAAvatar,
    required this.roomBAvatar,
    this.roomAAgoraUid = 0,
    this.roomBAgoraUid = 0,
    required this.scoreA,
    required this.scoreB,
    required this.durationSeconds,
    required this.remainingSeconds,
    this.winnerRoomId,
    this.pkChannelId,
    this.topGiftersA = const [],
    this.topGiftersB = const [],
  });

  factory PkSession.fromJson(Map<String, dynamic> j) {
    final duration = j['duration'] as int? ?? 300;
    int remaining  = duration;

    final startedAtRaw = j['started_at'];
    if (startedAtRaw != null) {
      DateTime? startedAt;
      if (startedAtRaw is int) {
        startedAt = DateTime.fromMillisecondsSinceEpoch(
            startedAtRaw * 1000, isUtc: true);
      }
      if (startedAtRaw is String) {
        startedAt = DateTime.tryParse(startedAtRaw);
      }
      if (startedAt != null) {
        final elapsed = DateTime.now().toUtc().difference(startedAt).inSeconds;
        remaining = (duration - elapsed).clamp(0, duration);
      }
    }

    final challengerRoom = j['challenger_room'] as String? ?? '';
    final targetRoom     = j['target_room']     as String? ?? '';

    // Parse top gifters per room from top_gifters map
    final topGiftersMap = j['top_gifters'] as Map<String, dynamic>? ?? {};

    List<PkGifter> parseGifters(String roomId) {
      final list = topGiftersMap[roomId] as List? ?? [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(PkGifter.fromJson)
          .toList();
    }

    return PkSession(
      pkSessionId:      j['pk_session_id']     as String? ?? '',
      roomAId:          challengerRoom,
      roomBId:          targetRoom,
      roomAName:        j['challenger_name']   as String? ?? 'Room A',
      roomBName:        j['target_name']       as String? ?? 'Room B',
      roomAAvatar:      j['challenger_avatar'] as String? ?? '',
      roomBAvatar:      j['target_avatar']     as String? ?? '',
      roomAAgoraUid:    j['challenger_agora_uid'] as int?
                        ?? j['challenger_uid']    as int? ?? 0,
      roomBAgoraUid:    j['target_agora_uid']  as int?
                        ?? j['target_uid']     as int? ?? 0,
      scoreA: (j['scores'] as Map<String, dynamic>?)?[challengerRoom] as int? ?? 0,
      scoreB: (j['scores'] as Map<String, dynamic>?)?[targetRoom]     as int? ?? 0,
      durationSeconds:  duration,
      remainingSeconds: remaining,
      winnerRoomId:     j['winner_room_id'] as String?,
      pkChannelId:      j['pk_channel_id']  as String?,
      topGiftersA:      parseGifters(challengerRoom),
      topGiftersB:      parseGifters(targetRoom),
    );
  }

  PkSession copyWith({
    int?          scoreA,
    int?          scoreB,
    int?          remainingSeconds,
    String?       winnerRoomId,
    List<PkGifter>? topGiftersA,
    List<PkGifter>? topGiftersB,
  }) => PkSession(
    pkSessionId:      pkSessionId,
    roomAId:          roomAId,
    roomBId:          roomBId,
    roomAName:        roomAName,
    roomBName:        roomBName,
    roomAAvatar:      roomAAvatar,
    roomBAvatar:      roomBAvatar,
    roomAAgoraUid:    roomAAgoraUid,
    roomBAgoraUid:    roomBAgoraUid,
    scoreA:           scoreA           ?? this.scoreA,
    scoreB:           scoreB           ?? this.scoreB,
    durationSeconds:  durationSeconds,
    remainingSeconds: remainingSeconds ?? this.remainingSeconds,
    winnerRoomId:     winnerRoomId     ?? this.winnerRoomId,
    pkChannelId:      pkChannelId,
    topGiftersA:      topGiftersA      ?? this.topGiftersA,
    topGiftersB:      topGiftersB      ?? this.topGiftersB,
  );
}