import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../constants/api_constants.dart';

/// Handles all uploads using PRESIGNED URLs.
/// Flutter uploads directly to storage (S3/R2).
/// Laravel only generates upload URLs.
class MediaApi {
  final Dio _dio;
  final FlutterSecureStorage _storage;

  MediaApi({required FlutterSecureStorage storage})
      : _storage = storage,
        _dio = Dio(BaseOptions(
          baseUrl: ApiConstants.baseUrl,
          connectTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(seconds: 120),
        )) {
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await _storage.read(key: 'auth_token');
        if (token != null) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
    ));
  }

  // ─────────────────────────────────────────────────────────────
  // Internal helper
  // ─────────────────────────────────────────────────────────────

  Future<String> _directUpload({
  required String presignEndpoint,
  required File file,
}) async {
  // 1️⃣ get signed URL
  final res = await _dio.post(presignEndpoint);

  final data = res.data as Map<String, dynamic>;

  final uploadUrl = data['upload_url'];
  final fileUrl = data['file_url'];
 print("UPLOAD URL:");
  print(uploadUrl);

  print("FINAL FILE URL:");
  print(fileUrl);
  // 2️⃣ read file bytes
  final bytes = await file.readAsBytes();

  // 3️⃣ upload directly
  final uploadDio = Dio();
try{
final uploadRes = await uploadDio.put(
    uploadUrl,
    data: bytes,
    
  );
  if (uploadRes.statusCode != 200 && uploadRes.statusCode != 204) {
    print("UPLOAD STATUS: ${uploadRes.statusCode}");
print("UPLOAD RESPONSE: ${uploadRes.data}");
    throw Exception("Upload failed: ${uploadRes.statusCode}");
  }
} on DioException catch (e) {

  print("UPLOAD ERROR");
  print("TYPE: ${e.type}");
  print("MESSAGE: ${e.message}");

  if (e.response != null) {
    print("STATUS: ${e.response?.statusCode}");
    print("BODY: ${e.response?.data}");
  }
}
  

  

  

  return fileUrl;
}

  // ── Avatar ─────────────────────────────────────────────────

  Future<String> uploadAvatar(File file) async {
    return _directUpload(
      presignEndpoint: '/media/avatar-upload-url',
      file: file,
    );
  }

  // ── Cover ──────────────────────────────────────────────────

  Future<String> uploadCover(File file) async {
    return _directUpload(
      presignEndpoint: '/media/cover-upload-url',
      file: file,
    );
  }

  // ── Room thumbnail ─────────────────────────────────────────

  Future<String> uploadRoomThumbnail(File file) async {
    return _directUpload(
      presignEndpoint: '/media/thumbnail-upload-url',
      file: file,
    );
  }

  // ── Gift SVGA ──────────────────────────────────────────────

  Future<Map<String, String?>> uploadGiftSvga({
    required File svgaFile,
    File? thumbnailFile,
    required String giftName,
  }) async {
    /// get SVGA upload URL
    final res = await _dio.post(
      '/media/gift-upload-url',
      data: {"name": giftName},
    );

    final data = res.data as Map<String, dynamic>;

    final uploadUrl = data['upload_url'];
    final fileUrl = data['file_url'];

   

    final uploadDio = Dio();

    await uploadDio.put(
      uploadUrl,
      data: svgaFile.openRead(),
      options: Options(
        headers: {
          "Content-Type": "application/octet-stream",
        },
      ),
    );

    return {
      "svga_url": fileUrl,
      "thumbnail_url": null,
    };
  }
}
