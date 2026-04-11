import '../models/notification_item.dart';
import '../api/api_client.dart';

class NotificationApi {
  final ApiClient _client;
  NotificationApi({required ApiClient client}) : _client = client;

  Future<List<NotificationItem>> getNotifications() async {
    final res = await _client.get('/notifications') as Map<String, dynamic>;
    final list = res['data'] as List? ?? [];
    return list
        .map((e) => NotificationItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<int> getUnreadCount() async {
    final res = await _client.get('/notifications/unread') as Map<String, dynamic>;
    return res['count'] as int? ?? 0;
  }

  Future<void> markRead(String id) async {
    await _client.post('/notifications/$id/read');
  }

  Future<void> markAllRead() async {
    await _client.post('/notifications/read-all');
  }

  Future<void> delete(String id) async {
    await _client.delete('/notifications/$id');
  }

  Future<List<Map<String, dynamic>>> getFollowers() async {
    final res = await _client.get('/users/followers') as Map<String, dynamic>;
    final list = res['data'] as List? ?? [];
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }
}
