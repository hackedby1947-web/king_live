import 'app_user.dart';

class LiveRoom {
  final String id;
  final String title;
  final String? thumbnailUrl;
  final String type;
  final String status;
  final int viewerCount;
  final AppUser? host;
  final String? category;
  final bool isPasswordProtected;

  const LiveRoom({
    required this.id,
    required this.title,
    this.thumbnailUrl,
    required this.type,
    required this.status,
    required this.viewerCount,
    this.host,
    this.category,
    this.isPasswordProtected = false,
  });

  factory LiveRoom.fromJson(Map<String, dynamic> j) => LiveRoom(
        id:                  j['id'] as String,
        title:               j['title'] as String,
        thumbnailUrl:        j['thumbnail_url'] as String?,
        type:                j['type'] as String? ?? 'video',
        status:              j['status'] as String? ?? 'live',
        viewerCount:         j['viewer_count'] as int? ?? 0,
        host:                j['host'] != null
                                 ? AppUser.fromJson(j['host'] as Map<String, dynamic>)
                                 : null,
        category:            j['category'] as String?,
        isPasswordProtected: j['is_password_protected'] as bool? ?? false,
      );
}
