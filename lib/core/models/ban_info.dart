class BanInfo {
  final String reason;
  final String? expiresAt;

  const BanInfo({required this.reason, this.expiresAt});

  factory BanInfo.fromJson(Map<String, dynamic> j) => BanInfo(
        reason:    j['reason'] as String? ?? 'Suspended',
        expiresAt: j['expires_at'] as String?,
      );
}
