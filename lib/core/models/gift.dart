import '../constants/api_constants.dart';

class Gift {
  final int    id;
  final String name;
  final String svgaUrl;       // full URL to .svga file on CDN
  final String thumbnailUrl;  // full URL to thumbnail on CDN
  final int    coinPrice;
  final int    diamondValue;
  final String category;
  final String rarity;
  final bool   isActive;

  const Gift({
    required this.id,
    required this.name,
    required this.svgaUrl,
    required this.thumbnailUrl,
    required this.coinPrice,
    required this.diamondValue,
    required this.category,
    required this.rarity,
    this.isActive = true,
  });

  factory Gift.fromJson(Map<String, dynamic> j) => Gift(
        id:           j['id'] as int,
        name:         j['name'] as String,
        // Prepend CDN URL if path is relative
        svgaUrl:      ApiConstants.cdnPath(
                          j['svga_url'] as String? ?? ''),
        thumbnailUrl: ApiConstants.cdnPath(
                          j['thumbnail_url'] as String? ?? ''),
        coinPrice:    j['coin_price']    as int?    ?? 0,
        diamondValue: j['diamond_value'] as int?    ?? 0,
        category:     j['category']      as String? ?? 'normal',
        rarity:       j['rarity']        as String? ?? 'common',
        isActive:     j['is_active']     as bool?   ?? true,
      );
}
