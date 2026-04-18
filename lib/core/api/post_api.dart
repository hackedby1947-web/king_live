import 'dart:io';

import 'package:dio/dio.dart';

import 'api_client.dart';

class PostApi {
  final ApiClient _client;
  PostApi({required ApiClient client}) : _client = client;

  Future<Map<String, dynamic>> getFeed({int page = 1}) async {
    final res = await _client.get('/posts', params: {'page': page});
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> getUserPosts(String userId, {int page = 1}) async {
    final res = await _client.get('/posts/user/$userId', params: {'page': page});
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> createPost({
    String? caption,
    List<Map<String, String>> media = const [],
  }) async {
    final res = await _client.post('/posts', data: {
      'caption': caption,
      'media':   media,
    });
    return Map<String, dynamic>.from(res as Map);
  }

  Future<void> deletePost(int id) => _client.delete('/posts/$id');

  Future<Map<String, dynamic>> toggleLike(int id) async {
    final res = await _client.post('/posts/$id/like');
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> addComment(int id, String body) async {
    final res = await _client.post('/posts/$id/comments', data: {'body': body});
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> getComments(int id, {int page = 1}) async {
    final res = await _client.get('/posts/$id/comments', params: {'page': page});
    return Map<String, dynamic>.from(res as Map);
  }

  /// Get presigned upload URL then upload file directly to S3/CDN
  Future<String> uploadMedia(File file) async {
    final ext = file.path.split('.').last.toLowerCase();

    // 1. Get presigned URL from our server
    final res = await _client.post('/posts/media-upload-url', data: {'ext': ext});
    final data      = res as Map<String, dynamic>;
    final uploadUrl = data['upload_url'] as String;
    final fileUrl   = data['file_url']   as String;

    // 2. Upload directly to S3 — same pattern as MediaApi
    final bytes     = await file.readAsBytes();
    final uploadDio = Dio();
    await uploadDio.put(
      uploadUrl,
      data: bytes,
      options: Options(headers: {
        'Content-Type': ext == 'png' ? 'image/png' : 'image/jpeg',
      }),
    );

    return fileUrl;
  }
}
