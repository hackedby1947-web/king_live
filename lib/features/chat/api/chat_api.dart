import 'dart:io';
import 'package:dio/dio.dart';

import '../../../core/api/api_client.dart';
import '../models/dm_models.dart';

class ChatApi {
  final ApiClient _client;
  ChatApi({required ApiClient client}) : _client = client;

  // ── Conversations ─────────────────────────────────────────────────────────

  Future<List<DmConversation>> getConversations() async {
    final res  = await _client.get('/dm/conversations');
    final list = (res as Map<String, dynamic>)['data'] as List? ?? [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(DmConversation.fromJson)
        .toList();
  }

  Future<Map<String, dynamic>> findOrCreate(int userId) async {
    final res = await _client.post('/dm/conversations/find-or-create',
        data: {'user_id': userId});
    return res as Map<String, dynamic>;
  }

  Future<int> getUnreadCount() async {
    final res = await _client.get('/dm/unread');
    return (res as Map<String, dynamic>)['unread_count'] as int? ?? 0;
  }

  // ── Messages ──────────────────────────────────────────────────────────────

  Future<List<DmMessage>> getMessages(int conversationId, {int page = 1}) async {
    final res  = await _client.get(
      '/dm/conversations/$conversationId/messages',
      params: {'page': page},
    );
    final list = (res as Map<String, dynamic>)['data'] as List? ?? [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(DmMessage.fromJson)
        .toList();
  }

  Future<DmMessage> sendText(int conversationId, String text) async {
    final res = await _client.post(
      '/dm/conversations/$conversationId/messages/text',
      data: {'body': text},
    );
    return DmMessage.fromJson(
        (res as Map<String, dynamic>)['message'] as Map<String, dynamic>);
  }

  Future<DmMessage> sendImage(int conversationId, String imageUrl) async {
    final res = await _client.post(
      '/dm/conversations/$conversationId/messages/image',
      data: {'image_url': imageUrl},
    );
    return DmMessage.fromJson(
        (res as Map<String, dynamic>)['message'] as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> sendGift(
      int conversationId, int giftId, int quantity) async {
    final res = await _client.post(
      '/dm/conversations/$conversationId/messages/gift',
      data: {'gift_id': giftId, 'quantity': quantity},
    );
    return res as Map<String, dynamic>;
  }

  // ── Voice message ────────────────────────────────────────────────────────

  Future<DmMessage> sendVoice(
      int conversationId, String voiceUrl, int durationSeconds) async {
    final res = await _client.post(
      '/dm/conversations/$conversationId/messages/voice',
      data: {'audio_url': voiceUrl, 'duration': durationSeconds},
    );
    return DmMessage.fromJson(
        (res as Map<String, dynamic>)['message'] as Map<String, dynamic>);
  }

  Future<String> uploadVoice(File file, int durationSeconds) async {
    final res = await _client.post('/dm/voice-upload-url',
        data: {'ext': 'm4a', 'duration': durationSeconds});
    final uploadUrl = (res as Map<String, dynamic>)['upload_url'] as String;
    final cdnUrl    = (res['audio_url'] ?? res['cdn_url'] ?? res['file_url'])?.toString() ?? '';

    final dio = Dio();
    await dio.put(
      uploadUrl,
      data:    file.openRead(),
      options: Options(
        headers: {
          'Content-Length': await file.length(),
          'Content-Type':   'audio/m4a',
        },
      ),
    );
    return cdnUrl;
  }

  // ── Image upload ──────────────────────────────────────────────────────────

  // Send multiple images as one message
  Future<DmMessage> sendImages(int conversationId, List<String> imageUrls) async {
    final res = await _client.post('/dm/conversations/$conversationId/messages', data: {
      'type':       'image',
      'image_url':  imageUrls[0],
      'extra_urls': imageUrls.skip(1).toList(),
    });
    return DmMessage.fromJson(res as Map<String, dynamic>);
  }

  Future<String> uploadImage(File file) async {
    // 1. Get presigned URL from our server
    final ext = file.path.split('.').last.toLowerCase();
    final res = await _client.post('/dm/image-upload-url', data: {'ext': ext});
    final uploadUrl = (res as Map<String, dynamic>)['upload_url'] as String;
    final cdnUrl    = (res['audio_url'] ?? res['cdn_url'] ?? res['file_url'])?.toString() ?? '';

    // 2. Upload directly to S3 via presigned URL
    final dio = Dio();
    await dio.put(
      uploadUrl,
      data:    file.openRead(),
      options: Options(
        headers: {
          'Content-Length': await file.length(),
          'Content-Type':   'image/${ext == 'jpg' ? 'jpeg' : ext}',
        },
      ),
    );

    return cdnUrl;
  }
}