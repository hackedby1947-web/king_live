import '../models/coin_package.dart';
import 'api_client.dart';

class WalletApi {
  final ApiClient _client;

  WalletApi({required ApiClient client}) : _client = client;

  Future<Map<String, dynamic>> getBalance() async {
    return await _client.get('/wallet/balance') as Map<String, dynamic>;
  }

  Future<List<CoinPackage>> getPackages() async {
    final res = await _client.get('/wallet/packages');
    final list = res is List ? res : (res as Map<String, dynamic>)['data'] as List;
    return list
        .map((e) => CoinPackage.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Map<String, dynamic>> purchaseCoins({
    required int packageId,
    required String receipt,
    required String store,
  }) async {
    return await _client.post('/wallet/purchase', data: {
      'package_id':    packageId,
      'store_receipt': receipt,
      'store':         store,
    }) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> requestWithdrawal({
    required int diamonds,
    required String method,
    required Map<String, dynamic> details,
  }) async {
    return await _client.post('/wallet/withdraw', data: {
      'diamond_amount':  diamonds,
      'payment_method':  method,
      'payment_details': details,
    }) as Map<String, dynamic>;
  }
}
