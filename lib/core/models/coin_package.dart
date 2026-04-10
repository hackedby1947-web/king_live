class CoinPackage {
  final int id;
  final String name;
  final int coinAmount;
  final int bonusCoins;
  final double priceUsd;
  final String storeProductId;

  const CoinPackage({
    required this.id,
    required this.name,
    required this.coinAmount,
    required this.bonusCoins,
    required this.priceUsd,
    required this.storeProductId,
  });

  int get totalCoins => coinAmount + bonusCoins;

  factory CoinPackage.fromJson(Map<String, dynamic> j) => CoinPackage(
        id:             j['id'] as int,
        name:           j['name'] as String,
        coinAmount:     j['coin_amount'] as int,
        bonusCoins:     j['bonus_coins'] as int? ?? 0,
        priceUsd:       (j['price_usd'] as num).toDouble(),
        storeProductId: j['store_product_id'] as String? ?? '',
      );
}
