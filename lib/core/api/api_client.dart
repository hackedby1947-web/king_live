import 'dart:io';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../constants/api_constants.dart';

class ApiClient {
  final Dio _dio;
  final FlutterSecureStorage _storage;

  ApiClient({required FlutterSecureStorage storage})
      : _storage = storage,
        _dio = Dio(
          BaseOptions(
            baseUrl:         ApiConstants.baseUrl,
            connectTimeout:  const Duration(seconds: 6),
            receiveTimeout:  const Duration(seconds: 12),
            sendTimeout:     const Duration(seconds: 10),
            headers: {
              'Accept':       'application/json',
              'Content-Type': 'application/json',
              'Connection':   'keep-alive',
            },
            // Persist connections across requests
            persistentConnection: true,
          ),
        ) {
    // ── HTTP adapter with connection pooling ──────────────────────────────
    // Forces HTTP/1.1 keep-alive with a proper connection pool
    // This prevents the "stuck after screen switch" issue
    _dio.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () {
        final client = HttpClient();
        // Keep connections alive for 60 seconds
        client.idleTimeout              = const Duration(seconds: 20);
        // Max connections per host — prevents starvation
        client.maxConnectionsPerHost    = 4;
        // Don't wait forever for connection
        client.connectionTimeout        = const Duration(seconds: 5);
        // Allow HTTP/1.1 keep-alive
        client.autoUncompress           = true;
        return client;
      },
    );

    _dio.interceptors.addAll([
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _storage.read(key: 'auth_token');
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          // Auto-retry once on stale/dead connection errors
          final isConnErr = error.type == DioExceptionType.connectionError
              || error.type == DioExceptionType.connectionTimeout
              || (error.error is SocketException);
          final alreadyRetried = error.requestOptions.extra['_retried'] == true;

          if (isConnErr && !alreadyRetried) {
            closeIdleConnections();
            await Future.delayed(const Duration(milliseconds: 200));
            try {
              final opts = error.requestOptions;
              opts.extra['_retried'] = true;
              final response = await _dio.fetch(opts);
              handler.resolve(response);
              return;
            } catch (_) {}
          }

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
              error:          code != null ? '\$message|code:\$code' : message,
            ),
          );
        },
      ),

      // ── Request deduplication interceptor ────────────────────────────────
      // Cancels duplicate in-flight GET requests to the same URL
      // Prevents stacking when user swipes quickly between screens
      _DedupeInterceptor(),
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

  /// Force-close all idle connections.
  /// Call this when leaving a live room or navigating away from
  /// a screen that made many requests — clears stale connections.
  void closeIdleConnections() {
    try {
      (_dio.httpClientAdapter as IOHttpClientAdapter)
          .close(force: false); // false = finish in-flight, close idle
    } catch (_) {}
  }
}

// ── Deduplication interceptor ─────────────────────────────────────────────────
// If the same GET URL is requested while one is already in-flight,
// cancel the previous one. Prevents connection queue buildup on fast navigation.

class _DedupeInterceptor extends Interceptor {
  final _inFlight = <String, CancelToken>{};

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (options.method != 'GET') {
      handler.next(options);
      return;
    }

    final key = '${options.method}:${options.path}:${options.queryParameters}';

    // Cancel previous identical request if still in-flight
    _inFlight[key]?.cancel('Superseded by newer request');
    
    final token = options.cancelToken ?? CancelToken();
    options.cancelToken = token;
    _inFlight[key] = token;

    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final key = '${response.requestOptions.method}:'
        '${response.requestOptions.path}:'
        '${response.requestOptions.queryParameters}';
    _inFlight.remove(key);
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final key = '${err.requestOptions.method}:'
        '${err.requestOptions.path}:'
        '${err.requestOptions.queryParameters}';
    _inFlight.remove(key);
    handler.next(err);
  }
}