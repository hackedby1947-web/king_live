import 'api_client.dart';

class LeaderboardApi {
  final ApiClient _client;
  LeaderboardApi({required ApiClient client}) : _client = client;

  Future<List<Map<String, dynamic>>> getLeaderboard({
    required String type,   // gifting | agency | income
    required String period, // daily | weekly | monthly
  }) async {
    final res = await _client.get(
      '/leaderboard',
      params: {'type': type, 'period': period},
    );
    final list = res is List ? res : (res as Map)['data'] as List? ?? [];
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<Map<String, dynamic>> getMyAgency() async {
    final res = await _client.get('/agency/mine') as Map<String, dynamic>;
    return res;
  }

  Future<Map<String, dynamic>> requestJoinAgency(String code) async {
    final res = await _client.post('/agency/request', data: {'code': code})
        as Map<String, dynamic>;
    return res;
  }

  Future<Map<String, dynamic>> getMyRequest() async {
    final res = await _client.get('/agency/request') as Map<String, dynamic>;
    return res;
  }

  Future<void> leaveAgency() async {
    await _client.post('/agency/leave');
  }
}
