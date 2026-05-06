import 'package:dio/dio.dart';
import '../models/live_room.dart';
import 'api_client.dart';

class PaginatedRooms {
  final List<LiveRoom> data;
  final bool hasMore;

  const PaginatedRooms({required this.data, required this.hasMore});
}

class RoomApi {
  final ApiClient _client;

  RoomApi({required ApiClient client}) : _client = client;

  Future<PaginatedRooms> getRooms({int page = 1, String? type, String? query}) async {
    final res = await _client.get(
      '/rooms',
      params: {
        'page': page,
        if (type != null && type != 'recommended') 'type': type,
        if (query != null && query.isNotEmpty) 'search': query,
      },
    ) as Map<String, dynamic>;

    final list = (res['data'] as List)
        .map((e) => LiveRoom.fromJson(e as Map<String, dynamic>))
        .toList();

    return PaginatedRooms(
      data:    list,
      hasMore: (res['current_page'] as int? ?? 1) <
               (res['last_page'] as int? ?? 1),
    );
  }

  Future<Map<String, dynamic>> getRoom(String roomId, {CancelToken? cancelToken}) async {
    return await _client.get('/rooms/$roomId', cancelToken: cancelToken) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> createRoom({
    required String title,
    required String type,
    String? category,
    String? thumbnailUrl,
    int seatCount = 8,
  }) async {
    return await _client.post('/rooms', data: {
      'title':      title,
      'type':       type,
      if (category != null)     'category':      category,
      if (thumbnailUrl != null) 'thumbnail_url': thumbnailUrl,
      'seat_count': seatCount,
    }) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> endRoom(String roomId) async {
    return await _client.post('/rooms/$roomId/end') as Map<String, dynamic>;
  }

  Future<void> followUser(String userId) async {
    await _client.post('/users/$userId/follow');
  }

  Future<void> unfollowUser(String userId) async {
    await _client.delete('/users/$userId/follow');
  }

  Future<List<Map<String, dynamic>>> getRoomViewers(String roomId) async {
    try {
      final res = await _client.get('/rooms/$roomId/viewers');
      final list = res is List ? res : (res as Map)['viewers'] as List? ?? [];
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getBackgrounds() async {
    final res = await _client.get('/backgrounds');
    final list = res is List ? res : (res as Map)['data'] as List? ?? [];
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<int> getViewerCount(String roomId) async {
    final res = await _client.get('/rooms/$roomId/viewer-count');
    return (res as Map<String, dynamic>)['viewer_count'] as int? ?? 0;
  }

  Future<void> heartbeat(String roomId) async {
    await _client.post('/rooms/$roomId/heartbeat');
  }

  Future<Map<String, dynamic>> refreshToken(String roomId) async {
    return await _client.post('/rooms/$roomId/token') as Map<String, dynamic>;
  }
}