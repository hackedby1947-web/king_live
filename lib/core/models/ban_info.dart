class BanInfo {
  final String reason;
  final String? expiresAt;

  const BanInfo({required this.reason, this.expiresAt});

  factory BanInfo.fromJson(Map<String, dynamic> j) => BanInfo(
        reason:    j['message'] as String? ?? j['reason'] as String? ?? 'You have been banned from this room.',
        expiresAt: j['expires_at'] as String?,
      );
}
