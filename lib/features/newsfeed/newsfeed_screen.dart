import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api/post_api.dart';
import '../profile/widgets/short_profile_sheet.dart';
import 'package:carousel_slider/carousel_slider.dart';
import '../../core/di/injection.dart';
import '../../features/auth/bloc/auth_bloc.dart';

class NewsfeedScreen extends StatefulWidget {
  const NewsfeedScreen({super.key});

  @override
  State<NewsfeedScreen> createState() => _NewsfeedScreenState();
}

class _NewsfeedScreenState extends State<NewsfeedScreen> {
  final _api        = getIt<PostApi>();
  final _scroll     = ScrollController();

  List<Map<String, dynamic>> _posts   = [];
  bool  _loading  = true;
  bool  _loadMore = false;
  bool  _hasMore  = true;
  int   _page     = 1;

  @override
  void initState() {
    super.initState();
    _load();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 200
        && !_loadMore && _hasMore) {
      _loadMorePosts();
    }
  }

  Future<void> _load() async {
    setState(() { _loading = true; _page = 1; _hasMore = true; });
    try {
      final res = await _api.getFeed(page: 1);
      setState(() {
        _posts   = List<Map<String, dynamic>>.from(res['data'] as List);
        _hasMore = res['has_more'] as bool? ?? false;
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> _loadMorePosts() async {
    if (!_hasMore || _loadMore) return;
    setState(() => _loadMore = true);
    try {
      final res = await _api.getFeed(page: _page + 1);
      final newPosts = List<Map<String, dynamic>>.from(res['data'] as List);
      setState(() {
        _page++;
        _posts.addAll(newPosts);
        _hasMore  = res['has_more'] as bool? ?? false;
        _loadMore = false;
      });
    } catch (_) {
      setState(() => _loadMore = false);
    }
  }

  Future<void> _toggleLike(int postId) async {
    try {
      final res = await _api.toggleLike(postId);
      setState(() {
        final idx = _posts.indexWhere((p) => p['id'] == postId);
        if (idx != -1) {
          _posts[idx]['is_liked']    = res['liked'];
          _posts[idx]['likes_count'] = res['likes_count'];
        }
      });
    } catch (_) {}
  }

  void _openComments(Map<String, dynamic> post) {
    showModalBottomSheet(
      context:            context,
      isScrollControlled: true,
      backgroundColor:    Colors.transparent,
      builder: (_) => _CommentsSheet(
        post:   post,
        postApi: _api,
        onCommentAdded: () => setState(() {
          final idx = _posts.indexWhere((p) => p['id'] == post['id']);
          if (idx != -1) {
            _posts[idx]['comments_count'] =
                (_posts[idx]['comments_count'] as int) + 1;
          }
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0A1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F0A1A),
        elevation:       0,
        title: const Text('Discover',
            style: TextStyle(
                color:      Colors.white,
                fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon:      const Icon(Icons.add_box_outlined, color: Color(0xFFFFD700)),
            tooltip:   'Create Post',
            onPressed: () async {
              final created = await context.push<bool>('/newsfeed/create');
              if (created == true) _load();
            },
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFFFFD700)))
          : RefreshIndicator(
              color:           const Color(0xFFFFD700),
              backgroundColor: const Color(0xFF1A0A2E),
              onRefresh:       _load,
              child: ListView.builder(
                controller: _scroll,
                padding:    const EdgeInsets.only(bottom: 20),
                itemCount:  _posts.length + (_loadMore ? 1 : 0),
                itemBuilder: (_, i) {
                  if (i == _posts.length) {
                    return const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(
                        child: CircularProgressIndicator(
                            color: Color(0xFFFFD700), strokeWidth: 2),
                      ),
                    );
                  }
                  return _PostCard(
                    post:       _posts[i],
                    onLike:     () => _toggleLike(_posts[i]['id'] as int),
                    onComment:  () => _openComments(_posts[i]),
                    onUserTap:  (uid) => ShortProfileSheet.show(context, uid),
                  );
                },
              ),
            ),
    );
  }
}

// ── Post Card ─────────────────────────────────────────────────────────────────

class _PostCard extends StatelessWidget {
  final Map<String, dynamic> post;
  final VoidCallback         onLike;
  final VoidCallback         onComment;
  final ValueChanged<String> onUserTap;

  const _PostCard({
    required this.post,
    required this.onLike,
    required this.onComment,
    required this.onUserTap,
  });

  @override
  Widget build(BuildContext context) {
    final user    = post['user']    as Map<String, dynamic>?;
    final media   = post['media']   as List? ?? [];
    final caption = post['caption'] as String?;
    final isLiked = post['is_liked'] as bool? ?? false;
    final likes   = post['likes_count']    as int? ?? 0;
    final comments = post['comments_count'] as int? ?? 0;
    final preview = post['preview_comments'] as List? ?? [];
    final time    = post['created_at'] as String? ?? '';

    return Container(
      margin: const EdgeInsets.fromLTRB(0, 0, 0, 8),
      color:  const Color(0xFF120820),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => onUserTap('${user?['id']}'),
                  child: CircleAvatar(
                    radius:          20,
                    backgroundColor: const Color(0xFF2D1B4E),
                    backgroundImage: user?['avatar_url'] != null
                        ? CachedNetworkImageProvider(
                            user!['avatar_url'] as String)
                        : null,
                    child: user?['avatar_url'] == null
                        ? Text(
                            (user?['username'] as String? ?? '?')
                                .substring(0, 1)
                                .toUpperCase(),
                            style: const TextStyle(
                                color: Colors.white, fontSize: 14))
                        : null,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: () => onUserTap('${user?['id']}'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              user?['display_name'] as String? ??
                                  user?['username'] as String? ?? '',
                              style: const TextStyle(
                                  color:      Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize:   14),
                            ),
                            if (user?['is_verified'] == true) ...[
                              const SizedBox(width: 4),
                              const Icon(Icons.verified,
                                  color: Color(0xFFFFD700), size: 14),
                            ],
                          ],
                        ),
                        Text(time,
                            style: const TextStyle(
                                color: Colors.white38, fontSize: 11)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Caption
          if (caption != null && caption.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: Text(caption,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 14, height: 1.4)),
            ),

          // Media grid
          if (media.isNotEmpty)
            _MediaGrid(media: media),

          // Actions
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 2),
            child: Row(
              children: [
                // Like
                GestureDetector(
                  onTap: onLike,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 6),
                    child: Row(
                      children: [
                        Icon(
                          isLiked ? Icons.favorite : Icons.favorite_border,
                          color: isLiked
                              ? const Color(0xFFE74C3C)
                              : Colors.white54,
                          size: 22,
                        ),
                        const SizedBox(width: 5),
                        Text('$likes',
                            style: const TextStyle(
                                color: Colors.white54, fontSize: 13)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Comment
                GestureDetector(
                  onTap: onComment,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 6),
                    child: Row(
                      children: [
                        const Icon(Icons.chat_bubble_outline,
                            color: Colors.white54, size: 20),
                        const SizedBox(width: 5),
                        Text('$comments',
                            style: const TextStyle(
                                color: Colors.white54, fontSize: 13)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Preview comments
          if (preview.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: preview.take(2).map((c) {
                  final cm = c as Map<String, dynamic>;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: RichText(
                      text: TextSpan(
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12),
                        children: [
                          TextSpan(
                            text: '${cm['username']} ',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color:      Colors.white),
                          ),
                          TextSpan(text: cm['body'] as String? ?? ''),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),

          const Divider(color: Color(0xFF1A1035), height: 1),
        ],
      ),
    );
  }
}

// ── Media Grid ────────────────────────────────────────────────────────────────

class _MediaGrid extends StatelessWidget {
  final List media;
  const _MediaGrid({required this.media});

  void _openFullScreen(BuildContext context, int startIndex) {
    final urls = media.map((m) => (m as Map)['url'] as String).toList();
    Navigator.of(context).push(PageRouteBuilder(
      opaque:           false,
      barrierColor:     Colors.black87,
      pageBuilder: (_, __, ___) => _FullScreenGallery(
        urls:       urls,
        startIndex: startIndex,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (media.length == 1) {
      return GestureDetector(
        onTap: () => _openFullScreen(context, 0),
        child: CachedNetworkImage(
          imageUrl:  (media[0] as Map)['url'] as String,
          fit:       BoxFit.cover,
          width:     double.infinity,
          height:    280,
        ),
      );
    }

    return GridView.builder(
      shrinkWrap:  true,
      physics:     const NeverScrollableScrollPhysics(),
      padding:     EdgeInsets.zero,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount:   media.length >= 3 ? 3 : 2,
        crossAxisSpacing: 2,
        mainAxisSpacing:  2,
        childAspectRatio: 1,
      ),
      itemCount:   media.length.clamp(0, 6),
      itemBuilder: (_, i) {
        final url = (media[i] as Map)['url'] as String;
        return GestureDetector(
          onTap: () => _openFullScreen(context, i),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CachedNetworkImage(imageUrl: url, fit: BoxFit.cover),
              if (i == 5 && media.length > 6)
                Container(
                  color: Colors.black54,
                  child: Center(
                    child: Text('+${media.length - 6}',
                        style: const TextStyle(
                            color: Colors.white, fontSize: 22,
                            fontWeight: FontWeight.bold)),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

// ── Full Screen Gallery ───────────────────────────────────────────────────────

class _FullScreenGallery extends StatefulWidget {
  final List<String> urls;
  final int          startIndex;
  const _FullScreenGallery({required this.urls, required this.startIndex});

  @override
  State<_FullScreenGallery> createState() => _FullScreenGalleryState();
}

class _FullScreenGalleryState extends State<_FullScreenGallery> {
  late int _current;

  @override
  void initState() {
    super.initState();
    _current = widget.startIndex;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.pop(context),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            // Carousel
            Center(
              child: widget.urls.length == 1
                  ? InteractiveViewer(
                      child: CachedNetworkImage(
                        imageUrl: widget.urls[0],
                        fit:      BoxFit.contain,
                      ),
                    )
                  : CarouselSlider(
                      options: CarouselOptions(
                        height:           MediaQuery.of(context).size.height,
                        viewportFraction: 1.0,
                        initialPage:      widget.startIndex,
                        enableInfiniteScroll: false,
                        onPageChanged: (i, _) =>
                            setState(() => _current = i),
                      ),
                      items: widget.urls.map((url) => InteractiveViewer(
                        child: CachedNetworkImage(
                          imageUrl: url,
                          fit:      BoxFit.contain,
                        ),
                      )).toList(),
                    ),
            ),

            // Close button
            Positioned(
              top:   MediaQuery.of(context).padding.top + 8,
              right: 12,
              child: GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color:  Colors.black54,
                    shape:  BoxShape.circle,
                  ),
                  child: const Icon(Icons.close, color: Colors.white, size: 20),
                ),
              ),
            ),

            // Page indicator
            if (widget.urls.length > 1)
              Positioned(
                bottom: MediaQuery.of(context).padding.bottom + 20,
                left: 0, right: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(widget.urls.length, (i) => Container(
                    width:  _current == i ? 16 : 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color:        _current == i
                          ? Colors.white
                          : Colors.white38,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  )),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Comments Sheet ────────────────────────────────────────────────────────────

class _CommentsSheet extends StatefulWidget {
  final Map<String, dynamic> post;
  final PostApi              postApi;
  final VoidCallback         onCommentAdded;

  const _CommentsSheet({
    required this.post,
    required this.postApi,
    required this.onCommentAdded,
  });

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final _ctrl     = TextEditingController();
  final _scroll   = ScrollController();
  List<Map<String, dynamic>> _comments = [];
  bool _loading  = true;
  bool _posting  = false;
  bool _hasMore  = true;
  int  _page     = 1;

  @override
  void initState() {
    super.initState();
    _load();
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 100
          && !_loading && _hasMore) {
        _loadMore();
      }
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await widget.postApi.getComments(
          widget.post['id'] as int, page: 1);
      final data = res['data'] as List? ?? [];
      setState(() {
        _comments = data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _hasMore  = (res['last_page'] as int? ?? 1) > 1;
        _loading  = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    setState(() => _loading = true);
    try {
      final res = await widget.postApi.getComments(
          widget.post['id'] as int, page: ++_page);
      final data = res['data'] as List? ?? [];
      setState(() {
        _comments.addAll(
            data.map((e) => Map<String, dynamic>.from(e as Map)));
        _hasMore = _page < (res['last_page'] as int? ?? 1);
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> _post() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _posting) return;
    setState(() => _posting = true);
    try {
      final res = await widget.postApi.addComment(
          widget.post['id'] as int, text);
      _ctrl.clear();
      setState(() {
        _comments.insert(0, Map<String, dynamic>.from(res));
        _posting = false;
      });
      widget.onCommentAdded();
    } catch (_) {
      setState(() => _posting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: const BoxDecoration(
        color:        Color(0xFF1A0A2E),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          Container(
            width: 40, height: 4,
            margin: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
                color: Colors.white24, borderRadius: BorderRadius.circular(2)),
          ),
          Text('${widget.post['comments_count']} Comments',
              style: const TextStyle(
                  color:      Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize:   16)),
          const Divider(color: Colors.white12),
          Expanded(
            child: _loading && _comments.isEmpty
                ? const Center(
                    child: CircularProgressIndicator(
                        color: Color(0xFFFFD700)))
                : _comments.isEmpty
                    ? const Center(
                        child: Text('No comments yet',
                            style: TextStyle(color: Colors.white38)))
                    : ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        itemCount: _comments.length,
                        itemBuilder: (_, i) {
                          final c    = _comments[i];
                          final user = c['user'] as Map<String, dynamic>?;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius:          16,
                                  backgroundColor: const Color(0xFF2D1B4E),
                                  backgroundImage: user?['avatar_url'] != null
                                      ? CachedNetworkImageProvider(
                                          user!['avatar_url'] as String)
                                      : null,
                                  child: user?['avatar_url'] == null
                                      ? Text(
                                          (user?['username'] as String? ?? '?')
                                              .substring(0, 1)
                                              .toUpperCase(),
                                          style: const TextStyle(
                                              color:    Colors.white,
                                              fontSize: 11))
                                      : null,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        user?['username'] as String? ?? '',
                                        style: const TextStyle(
                                          color:      Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize:   13,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        c['body'] as String? ?? '',
                                        style: const TextStyle(
                                            color:    Colors.white70,
                                            fontSize: 13),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
          // Input
          SafeArea(
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                left: 12, right: 12, top: 8,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText:      'Write a comment…',
                        hintStyle:     const TextStyle(color: Colors.white38),
                        filled:        true,
                        fillColor:     const Color(0xFF2D1B4E),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                      ),
                      onSubmitted: (_) => _post(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _post,
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: const BoxDecoration(
                        color:  Color(0xFF6C3483),
                        shape:  BoxShape.circle,
                      ),
                      child: _posting
                          ? const SizedBox(
                              width: 18, height: 18,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2))
                          : const Icon(Icons.send,
                              color: Colors.white, size: 18),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}