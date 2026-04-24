import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';

import '../bloc/reel_bloc.dart';
import '../models/reel_models.dart';
import 'create_reel_screen.dart';

class ReelsScreen extends StatefulWidget {
  const ReelsScreen({super.key});

  @override
  State<ReelsScreen> createState() => _ReelsScreenState();
}

class _ReelsScreenState extends State<ReelsScreen> {
  final _pageController = PageController();
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    context.read<ReelBloc>().add(LoadReelFeedEvent());
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: BlocBuilder<ReelBloc, ReelState>(
        buildWhen: (p, c) =>
            p.feed != c.feed || p.feedLoading != c.feedLoading,
        builder: (context, state) {
          if (state.feedLoading && state.feed.isEmpty) {
            return const Center(child: CircularProgressIndicator(
                color: Color(0xFF9B59B6)));
          }
          if (state.feed.isEmpty) {
            return Center(child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('🎬', style: TextStyle(fontSize: 64)),
                const SizedBox(height: 16),
                const Text('No reels yet',
                    style: TextStyle(color: Colors.white, fontSize: 18,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                const Text('Be the first to upload!',
                    style: TextStyle(color: Colors.white54)),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => BlocProvider.value(
                        value: context.read<ReelBloc>(),
                        child: const CreateReelScreen(),
                      ))),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Reel'),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF9B59B6)),
                ),
              ],
            ));
          }

          return Stack(children: [
            PageView.builder(
              controller:  _pageController,
              scrollDirection: Axis.vertical,
              itemCount: state.feed.length,
              onPageChanged: (i) {
                setState(() => _currentIndex = i);
                // Load more when near end
                if (i >= state.feed.length - 3) {
                  context.read<ReelBloc>().add(LoadMoreReelsEvent());
                }
              },
              itemBuilder: (_, i) => _ReelPage(
                reel:      state.feed[i],
                isActive:  i == _currentIndex,
              ),
            ),

            // Top bar
            Positioned(
              top: MediaQuery.of(context).padding.top + 8,
              left: 0, right: 0,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: [
                  const Text('Reels',
                      style: TextStyle(color: Colors.white, fontSize: 18,
                          fontWeight: FontWeight.bold)),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => BlocProvider.value(
                          value: context.read<ReelBloc>(),
                          child: const CreateReelScreen(),
                        ))),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                          color: Colors.white12,
                          borderRadius: BorderRadius.circular(20)),
                      child: const Row(children: [
                        Icon(Icons.add, color: Colors.white, size: 18),
                        SizedBox(width: 4),
                        Text('Create', style: TextStyle(color: Colors.white,
                            fontSize: 13)),
                      ]),
                    ),
                  ),
                ]),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

// ── Single Reel Page ──────────────────────────────────────────────────────────

class _ReelPage extends StatefulWidget {
  final Reel reel;
  final bool isActive;

  const _ReelPage({required this.reel, required this.isActive});

  @override
  State<_ReelPage> createState() => _ReelPageState();
}

class _ReelPageState extends State<_ReelPage> {
  VideoPlayerController? _ctrl;
  bool   _initialized = false;
  bool   _viewRecorded = false;
  Timer? _viewTimer;

  @override
  void initState() {
    super.initState();
    if (widget.isActive) _initVideo();
  }

  @override
  void didUpdateWidget(_ReelPage old) {
    super.didUpdateWidget(old);
    if (widget.isActive && !old.isActive) {
      _initVideo();
    } else if (!widget.isActive && old.isActive) {
      _ctrl?.pause();
      _viewTimer?.cancel();
    }
  }

  Future<void> _initVideo() async {
    _ctrl?.dispose();
    _ctrl = VideoPlayerController.networkUrl(
        Uri.parse(widget.reel.videoUrl));
    await _ctrl!.initialize();
    if (!mounted) return;
    setState(() => _initialized = true);
    _ctrl!.setLooping(true);
    _ctrl!.play();

    // Record view after 5 seconds
    _viewTimer = Timer(const Duration(seconds: 5), () {
      if (!_viewRecorded && mounted) {
        _viewRecorded = true;
        context.read<ReelBloc>().add(RecordViewEvent(widget.reel.id));
      }
    });
  }

  @override
  void dispose() {
    _viewTimer?.cancel();
    _ctrl?.dispose();
    super.dispose();
  }

  void _togglePlay() {
    if (_ctrl == null) return;
    setState(() {
      _ctrl!.value.isPlaying ? _ctrl!.pause() : _ctrl!.play();
    });
  }

  void _showComments() {
    context.read<ReelBloc>().add(LoadCommentsEvent(widget.reel.id));
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BlocProvider.value(
        value: context.read<ReelBloc>(),
        child: _CommentsSheet(reelId: widget.reel.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _togglePlay,
      child: Stack(children: [
        // Video or thumbnail
        Positioned.fill(
          child: _initialized && _ctrl != null
              ? FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width:  _ctrl!.value.size.width,
                    height: _ctrl!.value.size.height,
                    child:  VideoPlayer(_ctrl!),
                  ),
                )
              : widget.reel.thumbnailUrl != null
                  ? CachedNetworkImage(
                      imageUrl: widget.reel.thumbnailUrl!,
                      fit: BoxFit.cover,
                    )
                  : Container(color: Colors.black),
        ),

        // Gradient overlay
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end:   Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.transparent,
                  Colors.black.withOpacity(0.7),
                ],
                stops: const [0, 0.5, 1],
              ),
            ),
          ),
        ),

        // Pause icon
        if (_initialized && _ctrl != null && !_ctrl!.value.isPlaying)
          const Center(child: Icon(Icons.play_arrow,
              color: Colors.white54, size: 80)),

        // Right side actions
        Positioned(
          right: 12,
          bottom: 100,
          child: BlocBuilder<ReelBloc, ReelState>(
            buildWhen: (p, c) {
              final pReel = p.feed.where((r) => r.id == widget.reel.id).firstOrNull;
              final cReel = c.feed.where((r) => r.id == widget.reel.id).firstOrNull;
              return pReel?.isLiked != cReel?.isLiked ||
                     pReel?.likeCount != cReel?.likeCount;
            },
            builder: (context, state) {
              final reel = state.feed.where((r) => r.id == widget.reel.id)
                  .firstOrNull ?? widget.reel;
              return Column(children: [
                // Creator avatar
                GestureDetector(
                  onTap: () => context.push('/profile/${reel.user.id}'),
                  child: CircleAvatar(
                    radius: 22,
                    backgroundColor: const Color(0xFF2D1B4E),
                    backgroundImage: reel.user.avatarUrl != null
                        ? CachedNetworkImageProvider(reel.user.avatarUrl!)
                        : null,
                    child: reel.user.avatarUrl == null
                        ? Text(reel.user.username.isNotEmpty
                            ? reel.user.username[0].toUpperCase() : '?',
                            style: const TextStyle(color: Colors.white))
                        : null,
                  ),
                ),
                const SizedBox(height: 20),

                // Like
                _ActionBtn(
                  icon:    reel.isLiked ? Icons.favorite : Icons.favorite_border,
                  color:   reel.isLiked ? Colors.red : Colors.white,
                  label:   _fmt(reel.likeCount),
                  onTap:   () => context.read<ReelBloc>()
                      .add(ToggleLikeEvent(reel.id)),
                ),
                const SizedBox(height: 16),

                // Comment
                _ActionBtn(
                  icon:  Icons.comment_outlined,
                  label: _fmt(reel.commentCount),
                  onTap: _showComments,
                ),
                const SizedBox(height: 16),

                // Views
                _ActionBtn(
                  icon:  Icons.visibility_outlined,
                  label: _fmt(reel.viewCount),
                  onTap: () {},
                ),
              ]);
            },
          ),
        ),

        // Bottom info
        Positioned(
          left: 16, right: 80,
          bottom: MediaQuery.of(context).padding.bottom + 16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: () => context.push('/profile/${widget.reel.user.id}'),
                child: Row(children: [
                  Text('@${widget.reel.user.username}',
                      style: const TextStyle(
                          color: Colors.white, fontSize: 14,
                          fontWeight: FontWeight.bold)),
                  if (widget.reel.user.isVerified) ...[
                    const SizedBox(width: 4),
                    const Icon(Icons.verified,
                        color: Color(0xFF3498DB), size: 14),
                  ],
                ]),
              ),
              if (widget.reel.title?.isNotEmpty == true) ...[
                const SizedBox(height: 4),
                Text(widget.reel.title!,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
              if (widget.reel.musicTitle?.isNotEmpty == true) ...[
                const SizedBox(height: 6),
                Row(children: [
                  const Icon(Icons.music_note, color: Colors.white70, size: 14),
                  const SizedBox(width: 4),
                  Text(widget.reel.musicTitle!,
                      style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ]),
              ],
            ],
          ),
        ),
      ]),
    );
  }

  String _fmt(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000)    return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }
}

// ── Action Button ─────────────────────────────────────────────────────────────

class _ActionBtn extends StatelessWidget {
  final IconData     icon;
  final String       label;
  final VoidCallback onTap;
  final Color?       color;

  const _ActionBtn({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Column(children: [
      Icon(icon, color: color ?? Colors.white, size: 32),
      const SizedBox(height: 2),
      Text(label, style: const TextStyle(
          color: Colors.white, fontSize: 11,
          fontWeight: FontWeight.w500)),
    ]),
  );
}

// ── Comments Sheet ────────────────────────────────────────────────────────────

class _CommentsSheet extends StatefulWidget {
  final int reelId;
  const _CommentsSheet({required this.reelId});

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final _ctrl = TextEditingController();

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.65,
      decoration: const BoxDecoration(
        color: Color(0xFF1A0A2E),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(children: [
        Container(width: 40, height: 4,
            margin: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(color: Colors.white24,
                borderRadius: BorderRadius.circular(2))),
        const Text('Comments', style: TextStyle(
            color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
        const Divider(color: Colors.white12),
        Expanded(
          child: BlocBuilder<ReelBloc, ReelState>(
            buildWhen: (p, c) => p.comments != c.comments || p.commentsLoading != c.commentsLoading,
            builder: (_, state) {
              if (state.commentsLoading) {
                return const Center(child: CircularProgressIndicator(
                    color: Color(0xFF9B59B6)));
              }
              if (state.comments.isEmpty) {
                return const Center(child: Text('No comments yet',
                    style: TextStyle(color: Colors.white38)));
              }
              return ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: state.comments.length,
                itemBuilder: (_, i) {
                  final c = state.comments[i];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: const Color(0xFF2D1B4E),
                        backgroundImage: c.user.avatarUrl != null
                            ? CachedNetworkImageProvider(c.user.avatarUrl!) : null,
                        child: c.user.avatarUrl == null
                            ? Text(c.user.username.isNotEmpty
                                ? c.user.username[0].toUpperCase() : '?',
                                style: const TextStyle(color: Colors.white, fontSize: 10))
                            : null,
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.user.username, style: const TextStyle(
                              color: Colors.white70, fontSize: 12,
                              fontWeight: FontWeight.bold)),
                          Text(c.body, style: const TextStyle(
                              color: Colors.white, fontSize: 13)),
                        ],
                      )),
                    ]),
                  );
                },
              );
            },
          ),
        ),
        Container(
          padding: EdgeInsets.only(
              left: 12, right: 12, top: 8,
              bottom: MediaQuery.of(context).padding.bottom + 8),
          decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Colors.white12))),
          child: Row(children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                    color: const Color(0xFF2D1B4E),
                    borderRadius: BorderRadius.circular(24)),
                child: TextField(
                  controller: _ctrl,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: const InputDecoration(
                    hintText: 'Add a comment...',
                    hintStyle: TextStyle(color: Colors.white38),
                    border: InputBorder.none, isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () {
                final text = _ctrl.text.trim();
                if (text.isEmpty) return;
                context.read<ReelBloc>().add(AddCommentEvent(widget.reelId, text));
                _ctrl.clear();
              },
              child: Container(
                width: 40, height: 40,
                decoration: const BoxDecoration(
                    color: Color(0xFF9B59B6), shape: BoxShape.circle),
                child: const Icon(Icons.send, color: Colors.white, size: 18),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}
