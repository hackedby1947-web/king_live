import 'dart:io';
import 'package:dio/dio.dart';

import '../../../core/api/api_client.dart';
import '../models/reel_models.dart';

class ReelApi {
  final ApiClient _client;
  ReelApi({required ApiClient client}) : _client = client;

  // ── Feed ──────────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> getFeed({String? sessionToken}) async {
    final res  = await _client.get('/reels', params: {
      if (sessionToken != null) 'session_token': sessionToken,
    });
    final map  = res as Map<String, dynamic>;
    final list = map['data'] as List? ?? [];
    return {
      'reels':    list.whereType<Map<String, dynamic>>().map(Reel.fromJson).toList(),
      'has_more': map['has_more'] as bool? ?? false,
    };
  }

  // ── Upload ────────────────────────────────────────────────────────────────

  Future<Map<String, String>> getVideoUploadUrl(String ext) async {
    final res = await _client.post('/reels/upload-url', data: {'ext': ext});
    final d   = res as Map<String, dynamic>;
    return {
      'upload_url': d['upload_url'] as String,
      'video_url':  d['video_url']  as String,
    };
  }

  Future<Map<String, String>> getThumbnailUploadUrl() async {
    final res = await _client.post('/reels/thumbnail-upload-url');
    final d   = res as Map<String, dynamic>;
    return {
      'upload_url':    d['upload_url']    as String,
      'thumbnail_url': d['thumbnail_url'] as String,
    };
  }

  Future<String> uploadFileToS3(String uploadUrl, File file, String contentType) async {
    final dio = Dio();
    await dio.put(
      uploadUrl,
      data:    file.openRead(),
      options: Options(headers: {
        'Content-Length': await file.length(),
        'Content-Type':   contentType,
      }),
    );
    return uploadUrl.split('?').first; // return clean CDN url
  }

  Future<Reel> createReel({
    required String videoUrl,
    String? thumbnailUrl,
    String? title,
    String? description,
    String? musicTitle,
  }) async {
    final res = await _client.post('/reels', data: {
      'video_url':     videoUrl,
      if (thumbnailUrl != null) 'thumbnail_url': thumbnailUrl,
      if (title != null)        'title':         title,
      if (description != null)  'description':   description,
      if (musicTitle != null)   'music_title':   musicTitle,
    });
    return Reel.fromJson(res as Map<String, dynamic>);
  }

  // ── Interactions ──────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> recordView(int reelId) async {
    final res = await _client.post('/reels/$reelId/view');
    return res as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> toggleLike(int reelId) async {
    final res = await _client.post('/reels/$reelId/like');
    return res as Map<String, dynamic>;
  }

  Future<List<ReelComment>> getComments(int reelId, {int page = 1}) async {
    final res  = await _client.get('/reels/$reelId/comments', params: {'page': page});
    final list = (res as Map<String, dynamic>)['data'] as List? ?? [];
    return list.whereType<Map<String, dynamic>>().map(ReelComment.fromJson).toList();
  }

  Future<ReelComment> addComment(int reelId, String body) async {
    final res = await _client.post('/reels/$reelId/comments', data: {'body': body});
    return ReelComment.fromJson(res as Map<String, dynamic>);
  }

  Future<void> deleteReel(int reelId) => _client.delete('/reels/$reelId');

  Future<List<Reel>> getMyReels({int page = 1}) async {
    final res  = await _client.get('/reels/my', params: {'page': page});
    final list = (res as Map<String, dynamic>)['data'] as List? ?? [];
    return list.whereType<Map<String, dynamic>>().map(Reel.fromJson).toList();
  }

  Future<List<Reel>> getUserReels(int userId, {int page = 1}) async {
    final res  = await _client.get('/reels/user/$userId', params: {'page': page});
    final list = (res as Map<String, dynamic>)['data'] as List? ?? [];
    return list.whereType<Map<String, dynamic>>().map(Reel.fromJson).toList();
  }
}