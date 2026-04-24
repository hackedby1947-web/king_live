class ReelUser {
  final int     id;
  final String  username;
  final String? avatarUrl;
  final bool    isVerified;

  const ReelUser({
    required this.id,
    required this.username,
    this.avatarUrl,
    this.isVerified = false,
  });

  factory ReelUser.fromJson(Map<String, dynamic> j) => ReelUser(
    id:         j['id']          as int,
    username:   j['username']    as String? ?? '',
    avatarUrl:  j['avatar_url']  as String?,
    isVerified: j['is_verified'] as bool? ?? false,
  );
}

class Reel {
  final int      id;
  final String   videoUrl;
  final String?  thumbnailUrl;
  final String?  title;
  final String?  description;
  final String?  musicTitle;
  final int      viewCount;
  final int      likeCount;
  final int      commentCount;
  final int      diamondEarned;
  final bool     isLiked;
  final DateTime createdAt;
  final ReelUser user;

  const Reel({
    required this.id,
    required this.videoUrl,
    this.thumbnailUrl,
    this.title,
    this.description,
    this.musicTitle,
    required this.viewCount,
    required this.likeCount,
    required this.commentCount,
    required this.diamondEarned,
    required this.isLiked,
    required this.createdAt,
    required this.user,
  });

  Reel copyWith({bool? isLiked, int? likeCount, int? viewCount, int? commentCount}) =>
      Reel(
        id:            id,
        videoUrl:      videoUrl,
        thumbnailUrl:  thumbnailUrl,
        title:         title,
        description:   description,
        musicTitle:    musicTitle,
        viewCount:     viewCount     ?? this.viewCount,
        likeCount:     likeCount     ?? this.likeCount,
        commentCount:  commentCount  ?? this.commentCount,
        diamondEarned: diamondEarned,
        isLiked:       isLiked       ?? this.isLiked,
        createdAt:     createdAt,
        user:          user,
      );

  factory Reel.fromJson(Map<String, dynamic> j) => Reel(
    id:            j['id']            as int,
    videoUrl:      j['video_url']     as String,
    thumbnailUrl:  j['thumbnail_url'] as String?,
    title:         j['title']         as String?,
    description:   j['description']   as String?,
    musicTitle:    j['music_title']   as String?,
    viewCount:     j['view_count']    as int? ?? 0,
    likeCount:     j['like_count']    as int? ?? 0,
    commentCount:  j['comment_count'] as int? ?? 0,
    diamondEarned: j['diamond_earned'] as int? ?? 0,
    isLiked:       j['is_liked']      as bool? ?? false,
    createdAt: DateTime.tryParse(j['created_at'] as String? ?? '') ?? DateTime.now(),
    user:    ReelUser.fromJson(j['user'] as Map<String, dynamic>),
  );
}

class ReelComment {
  final int      id;
  final String   body;
  final DateTime createdAt;
  final ReelUser user;

  const ReelComment({
    required this.id,
    required this.body,
    required this.createdAt,
    required this.user,
  });

  factory ReelComment.fromJson(Map<String, dynamic> j) => ReelComment(
    id:        j['id']   as int,
    body:      j['body'] as String,
    createdAt: DateTime.tryParse(j['created_at'] as String? ?? '') ?? DateTime.now(),
    user:      ReelUser.fromJson(j['user'] as Map<String, dynamic>),
  );
}
