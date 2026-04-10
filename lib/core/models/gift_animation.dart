class GiftAnimation {
  final String giftId;
  final String giftName;
  final String svgaUrl;
  final String giftThumbnail;
  final String senderId;
  final String senderName;
  final String senderAvatar;
  final String targetUserId;
  final int quantity;

  const GiftAnimation({
    required this.giftId,
    required this.giftName,
    required this.svgaUrl,
    required this.giftThumbnail,
    required this.senderId,
    required this.senderName,
    required this.senderAvatar,
    required this.targetUserId,
    required this.quantity,
  });

  factory GiftAnimation.fromJson(Map<String, dynamic> j) => GiftAnimation(
        giftId:        j['gift_id'].toString(),
        giftName:      j['gift_name'] as String? ?? '',
        svgaUrl:       j['svga_url'] as String? ?? '',
        giftThumbnail: j['gift_thumbnail'] as String? ?? '',
        senderId:      j['sender_id'].toString(),
        senderName:    j['sender_name'] as String? ?? '',
        senderAvatar:  j['sender_avatar'] as String? ?? '',
        targetUserId:  j['target_user_id'].toString(),
        quantity:      j['quantity'] as int? ?? 1,
      );
}
