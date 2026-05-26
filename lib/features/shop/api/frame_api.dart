import '../../../core/api/api_client.dart';
import '../../../core/di/injection.dart';

class FrameModel {
  final int     id;
  final String  name;
  final String  svgaUrl;
  final String? thumbnailUrl;
  final int     price;
  final bool    owned;
  final bool    isApplied;

  const FrameModel({
    required this.id,
    required this.name,
    required this.svgaUrl,
    this.thumbnailUrl,
    this.price    = 0,
    this.owned    = false,
    this.isApplied = false,
  });

  factory FrameModel.fromJson(Map<String, dynamic> j) => FrameModel(
    id:           j['id']            as int,
    name:         j['name']          as String,
    svgaUrl:      j['svga_url']      as String,
    thumbnailUrl: j['thumbnail_url'] as String?,
    price:        j['price']         as int? ?? 0,
    owned:        j['owned']         as bool? ?? false,
    isApplied:    j['is_applied']    as bool? ?? false,
  );
}

class FrameApi {
  final _client = getIt<ApiClient>();

  Future<List<FrameModel>> getShop() async {
    final data = await _client.get('/frames/shop');
    return (data as List).map((j) => FrameModel.fromJson(j)).toList();
  }

  Future<List<FrameModel>> getInventory() async {
    final data = await _client.get('/frames/inventory');
    return (data as List).map((j) => FrameModel.fromJson(j)).toList();
  }

  Future<Map<String, dynamic>> buy(int frameId) async {
    return await _client.post('/frames/buy', data: {'frame_id': frameId});
  }

  Future<Map<String, dynamic>> apply(int? frameId) async {
    return await _client.post('/frames/apply', data: {'frame_id': frameId});
  }
}
