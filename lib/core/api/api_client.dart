import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';
import '../constants/api_constants.dart';

class ApiClient {
  final Dio _dio;
  final FlutterSecureStorage _storage;

  ApiClient({required FlutterSecureStorage storage})
      : _storage = storage,
        _dio = Dio(
          BaseOptions(
            baseUrl:        ApiConstants.baseUrl,
            connectTimeout: const Duration(seconds: 10),  // reduced from 15
            receiveTimeout: const Duration(seconds: 15),  // reduced from 30
            headers: {
              'Accept':       'application/json',
              'Content-Type': 'application/json',
            },
          ),
        ) {
    _dio.interceptors.addAll([
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _storage.read(key: 'auth_token');
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) {
          // Ignore cancellation errors — these are intentional (swipe away)
          if (error.type == DioExceptionType.cancel) {
            handler.reject(error);
            return;
          }
          if (error.response?.statusCode == 401) {
            _storage.delete(key: 'auth_token');
          }
          final data    = error.response?.data;
          final message = data is Map
              ? (data['message'] as String? ?? error.message ?? 'Request failed')
              : error.message ?? 'Request failed';
          final code = data is Map ? (data['code'] as String?) : null;
          handler.reject(
            DioException(
              requestOptions: error.requestOptions,
              response:       error.response,
              type:           error.type,
              error:          code != null ? '$message|code:$code' : message,
            ),
          );
        },
      ),
      PrettyDioLogger(
        requestBody:  true,
        responseBody: false,
        error:        true,
      ),
    ]);
  }

  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? params,
    CancelToken? cancelToken,
  }) async {
    final res = await _dio.get(path,
        queryParameters: params, cancelToken: cancelToken);
    return res.data;
  }

  Future<dynamic> post(
    String path, {
    Object? data,
    CancelToken? cancelToken,
  }) async {
    final res = await _dio.post(path, data: data, cancelToken: cancelToken);
    return res.data;
  }

  Future<dynamic> put(
    String path, {
    Object? data,
    CancelToken? cancelToken,
  }) async {
    final res = await _dio.put(path, data: data, cancelToken: cancelToken);
    return res.data;
  }

  Future<void> delete(String path, {CancelToken? cancelToken}) =>
      _dio.delete(path, cancelToken: cancelToken);
}