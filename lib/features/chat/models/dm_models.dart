// ── DmUser ────────────────────────────────────────────────────────────────────

class DmUser {
  final int     id;
  final String  username;
  final String? avatarUrl;
  final String? frameUrl;
  final bool    isVerified;

  const DmUser({
    required this.id,
    required this.username,
    this.avatarUrl,
    this.frameUrl,
    this.isVerified = false,
  });

  factory DmUser.fromJson(Map<String, dynamic> j) => DmUser(
    id:         j['id']          as int,
    username:   j['username']    as String? ?? '',
    avatarUrl:  j['avatar_url']  as String?,
    frameUrl:   j['frame_url']   as String?,
    isVerified: j['is_verified'] as bool? ?? false,
  );
}

// ── DmLastMessage ─────────────────────────────────────────────────────────────

class DmLastMessage {
  final String  type;       // text | image | gift | voice
  final String  body;
  final int     senderId;
  final DateTime createdAt;

  const DmLastMessage({
    required this.type,
    required this.body,
    required this.senderId,
    required this.createdAt,
  });

  factory DmLastMessage.fromJson(Map<String, dynamic> j) => DmLastMessage(
    type:      j['type']      as String? ?? 'text',
    body:      j['body']      as String? ?? '',
    senderId:  j['sender_id'] as int,
    createdAt: DateTime.tryParse(j['created_at'] as String? ?? '') ?? DateTime.now(),
  );
}

// ── DmConversation ────────────────────────────────────────────────────────────

class DmConversation {
  final int            id;
  final DmUser         otherUser;
  final DmLastMessage? lastMessage;
  final int            unreadCount;
  final DateTime?      updatedAt;

  const DmConversation({
    required this.id,
    required this.otherUser,
    this.lastMessage,
    required this.unreadCount,
    this.updatedAt,
  });

  factory DmConversation.fromJson(Map<String, dynamic> j) => DmConversation(
    id:          j['id']          as int,
    otherUser:   DmUser.fromJson(j['other_user'] as Map<String, dynamic>),
    lastMessage: j['last_message'] != null
        ? DmLastMessage.fromJson(j['last_message'] as Map<String, dynamic>)
        : null,
    unreadCount: j['unread_count'] as int? ?? 0,
    updatedAt:   DateTime.tryParse(j['updated_at'] as String? ?? ''),
  );
}

// ── DmGift ────────────────────────────────────────────────────────────────────

class DmGift {
  final int    id;
  final String name;
  final String thumbnailUrl;
  final int    diamondValue;

  const DmGift({
    required this.id,
    required this.name,
    required this.thumbnailUrl,
    required this.diamondValue,
  });

  factory DmGift.fromJson(Map<String, dynamic> j) => DmGift(
    id:           j['id']            as int,
    name:         j['name']          as String? ?? '',
    thumbnailUrl: j['thumbnail_url'] as String? ?? '',
    diamondValue: j['diamond_value'] as int? ?? 0,
  );
}

// ── DmMessage ─────────────────────────────────────────────────────────────────

class DmMessage {
  final int      id;
  final int      conversationId;
  final int      senderId;
  final String   type;       // text | image | gift | voice
  final String?  body;
  final DmGift?  gift;
  final int      giftQuantity;
  final int      diamondValue;
  final bool     isRead;
  final DateTime createdAt;
  final int?         voiceDuration; // seconds, for voice messages
  final List<String> imageUrls;    // for image messages (1 or more)

  const DmMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.type,
    this.body,
    this.gift,
    required this.giftQuantity,
    required this.diamondValue,
    required this.isRead,
    required this.createdAt,
    this.voiceDuration,
    this.imageUrls = const [],
  });

  bool get isText  => type == 'text';
  bool get isImage => type == 'image';
  bool get isGift  => type == 'gift';
  bool get isVoice => type == 'voice';

  factory DmMessage.fromJson(Map<String, dynamic> j) {
    final type    = j['type'] as String? ?? 'text';
    final rawBody = j['body']?.toString();

    // Voice messages store body as JSON: {"url":"...","duration":30}
    String? body          = rawBody;
    int?    voiceDuration = j['voice_duration'] as int?;

    if (type == 'voice' && rawBody != null && rawBody.startsWith('{')) {
      try {
        final parsed  = Map<String, dynamic>.from(
            (rawBody.isNotEmpty ? Uri.splitQueryString(rawBody) : {}));
        // Use dart:convert for proper JSON parsing
        final decoded = (rawBody.startsWith('{'))
            ? _decodeVoiceBody(rawBody)
            : <String, dynamic>{};
        body          = decoded['url'] as String? ?? rawBody;
        voiceDuration = decoded['duration'] as int? ?? voiceDuration;
      } catch (_) {
        // Keep rawBody as-is if parsing fails
      }
    }

    return DmMessage(
      id:             (j['id'] as num?)?.toInt()              ?? 0,
      conversationId: (j['conversation_id'] as num?)?.toInt() ?? 0,
      senderId:       (j['sender_id'] as num?)?.toInt()       ?? 0,
      type:           type,
      body:           body,
      gift:           j['gift'] != null
          ? DmGift.fromJson(j['gift'] as Map<String, dynamic>)
          : null,
      giftQuantity:   (j['gift_quantity'] as num?)?.toInt()  ?? 1,
      diamondValue:   (j['diamond_value'] as num?)?.toInt()  ?? 0,
      isRead:         j['is_read']  as bool? ?? false,
      createdAt:      DateTime.tryParse(j['created_at']?.toString() ?? '')
                      ?? DateTime.now(),
      voiceDuration:  voiceDuration,
      imageUrls: [
        if (body != null && type == 'image') body,
        ...((j['extra_urls'] as List?)?.map((u) => u.toString()) ?? []),
      ],
    );
  }

  static Map<String, dynamic> _decodeVoiceBody(String json) {
    try {
      // Simple JSON decode without dart:convert import issues
      final urlMatch      = RegExp(r'"url"\s*:\s*"([^"]+)"').firstMatch(json);
      final durationMatch = RegExp(r'"duration"\s*:\s*(\d+)').firstMatch(json);
      return {
        'url':      urlMatch?.group(1),
        'duration': int.tryParse(durationMatch?.group(1) ?? ''),
      };
    } catch (_) {
      return {};
    }
  }
}