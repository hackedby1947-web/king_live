import 'api_client.dart';

class BannerApi {
  final ApiClient _client;
  BannerApi({required ApiClient client}) : _client = client;

  Future<List<Map<String, dynamic>>> getBanners() async {
    final res = await _client.get('/banners');
    final list = res is List ? res : (res as Map)['data'] as List? ?? [];
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }
}
