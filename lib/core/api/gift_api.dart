import '../models/gift.dart';
import 'api_client.dart';

class GiftApi {
  final ApiClient _client;

  GiftApi({required ApiClient client}) : _client = client;

  Future<List<Gift>> getGifts() async {
    final res = await _client.get('/gifts');
    final gifts = <Gift>[];

    if (res is Map<String, dynamic>) {
      for (final category in res.values) {
        if (category is List) {
          gifts.addAll(
            category.map((e) => Gift.fromJson(e as Map<String, dynamic>)),
          );
        }
      }
    }
    return gifts;
  }

  Future<void> sendGift({
    required int giftId,
    required String roomId,
    required int targetUserId,
    required int quantity,
  }) async {
    await _client.post('/gifts/send', data: {
      'gift_id':        giftId,
      'room_id':        roomId,
      'target_user_id': targetUserId,
      'quantity':       quantity,
    });
  }
}
