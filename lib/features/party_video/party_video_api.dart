import 'dart:io';
import 'package:dio/dio.dart';
import '../../core/api/api_client.dart';

class PartyVideoModel {
  final int     id;
  final String  title;
  final String  videoUrl;
  final String? thumbnailUrl;
  final int     durationSeconds;
  final String  createdAt;

  PartyVideoModel({
    required this.id,
    required this.title,
    required this.videoUrl,
    this.thumbnailUrl,
    required this.durationSeconds,
    required this.createdAt,
  });

  factory PartyVideoModel.fromJson(Map<String, dynamic> j) => PartyVideoModel(
    id:              j['id'] as int,
    title:           j['title'] as String? ?? 'Untitled',
    videoUrl:        j['video_url'] as String,
    thumbnailUrl:    j['thumbnail_url'] as String?,
    durationSeconds: j['duration_seconds'] as int? ?? 0,
    createdAt:       j['created_at'] as String? ?? '',
  );

  String get durationLabel {
    final m = durationSeconds ~/ 60;
    final s = durationSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
}

class MyVideosResult {
  final List<PartyVideoModel> videos;
  final int coinBalance;
  MyVideosResult({required this.videos, required this.coinBalance});
}

class SaveVideoResult {
  final PartyVideoModel video;
  final int coinBalance;
  SaveVideoResult({required this.video, required this.coinBalance});
}

class UploadUrlResult {
  final String uploadUrl;
  final String videoUrl;
  UploadUrlResult({required this.uploadUrl, required this.videoUrl});
}

class PartyVideoApi {
  final ApiClient _client;
  PartyVideoApi({required ApiClient client}) : _client = client;

  static int _parseInt(dynamic v) =>
      v == null ? 0 : int.tryParse(v.toString()) ?? 0;

  Future<MyVideosResult> myVideos() async {
    final res  = await _client.get('/party-videos');
    final data = res as Map<String, dynamic>;
    return MyVideosResult(
      videos: (data['videos'] as List? ?? [])
          .map((v) => PartyVideoModel.fromJson(v as Map<String, dynamic>))
          .toList(),
      coinBalance: _parseInt(data['coin_balance']),
    );
  }

  Future<UploadUrlResult> getUploadUrl(String ext) async {
    final res  = await _client.post('/party-videos/upload-url', data: {'ext': ext});
    final data = res as Map<String, dynamic>;
    return UploadUrlResult(
      uploadUrl: data['upload_url'] as String,
      videoUrl:  data['video_url']  as String,
    );
  }

  Future<void> uploadToS3(
    String uploadUrl,
    File   file,
    String ext, {
    void Function(double)? onProgress,
  }) async {
    final dio = Dio();
    await dio.put(
      uploadUrl,
      data:    file.openRead(),
      options: Options(headers: {
        'Content-Length': await file.length(),
        'Content-Type':   'video/$ext',
      }),
      onSendProgress: (sent, total) {
        if (total > 0) onProgress?.call(sent / total);
      },
    );
  }

  Future<SaveVideoResult> saveVideo({
    required String videoUrl,
    String? title,
    String? thumbnailUrl,
    int durationSeconds = 0,
    int fileSize        = 0,
  }) async {
    final res  = await _client.post('/party-videos', data: {
      'video_url':        videoUrl,
      if (title != null)           'title':           title,
      if (thumbnailUrl != null)    'thumbnail_url':   thumbnailUrl,
      'duration_seconds': durationSeconds,
      'file_size':        fileSize,
    });
    final data = res as Map<String, dynamic>;
    return SaveVideoResult(
      video:       PartyVideoModel.fromJson(data['video'] as Map<String, dynamic>),
      coinBalance: _parseInt(data['coin_balance']),
    );
  }

  Future<int> recordPlay(int videoId) async {
    final res = await _client.post(
        '/party-videos/record-play', data: {'video_id': videoId});
    return _parseInt((res as Map<String, dynamic>)['coin_balance']);
  }

  Future<void> deleteVideo(int id) => _client.delete('/party-videos/' + id.toString());
}