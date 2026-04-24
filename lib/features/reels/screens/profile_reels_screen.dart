import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/reel_bloc.dart';
import '../models/reel_models.dart';
import 'create_reel_screen.dart';
import 'reel_detail_screen.dart';

class ProfileReelsScreen extends StatefulWidget {
  final bool isMyProfile;
  final int? userId;

  const ProfileReelsScreen({
    super.key,
    this.isMyProfile = true,
    this.userId,
  });

  @override
  State<ProfileReelsScreen> createState() => _ProfileReelsScreenState();
}

class _ProfileReelsScreenState extends State<ProfileReelsScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.isMyProfile) {
      context.read<ReelBloc>().add(LoadMyReelsEvent());
    } else if (widget.userId != null) {
      context.read<ReelBloc>().add(LoadUserReelsEvent(widget.userId!));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0A1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A0A2E),
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(widget.isMyProfile ? 'My Reels' : 'Reels',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        actions: widget.isMyProfile
            ? [
                IconButton(
                  icon: const Icon(Icons.add, color: Colors.white),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => BlocProvider.value(
                      value: context.read<ReelBloc>(),
                      child: const CreateReelScreen(),
                    )),
                  ),
                ),
              ]
            : null,
      ),
      body: BlocBuilder<ReelBloc, ReelState>(
        buildWhen: (p, c) =>
            p.myReels != c.myReels || p.myReelsLoading != c.myReelsLoading,
        builder: (context, state) {
          final reels = widget.isMyProfile ? state.myReels : state.feed
              .where((r) => r.user.id == widget.userId).toList();

          if (state.myReelsLoading && reels.isEmpty) {
            return const Center(child: CircularProgressIndicator(
                color: Color(0xFF9B59B6)));
          }
          if (reels.isEmpty) {
            return Center(child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('🎬', style: TextStyle(fontSize: 64)),
                const SizedBox(height: 16),
                const Text('No reels yet',
                    style: TextStyle(color: Colors.white, fontSize: 18,
                        fontWeight: FontWeight.bold)),
                if (widget.isMyProfile) ...[
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => BlocProvider.value(
                          value: context.read<ReelBloc>(),
                          child: const CreateReelScreen(),
                        ))),
                    icon: const Icon(Icons.add),
                    label: const Text('Upload your first reel'),
                    style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF9B59B6)),
                  ),
                ],
              ],
            ));
          }

          return GridView.builder(
            padding: const EdgeInsets.all(2),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount:   3,
              crossAxisSpacing: 2,
              mainAxisSpacing:  2,
              childAspectRatio: 0.65,
            ),
            itemCount: reels.length,
            itemBuilder: (_, i) => _ReelThumbnail(
              reel:          reels[i],
              isMyProfile:   widget.isMyProfile,
              allReels:      reels,
              initialIndex:  i,
            ),
          );
        },
      ),
    );
  }
}

class _ReelThumbnail extends StatelessWidget {
  final Reel         reel;
  final bool         isMyProfile;
  final List<Reel>   allReels;
  final int          initialIndex;

  const _ReelThumbnail({
    required this.reel,
    required this.isMyProfile,
    required this.allReels,
    required this.initialIndex,
  });

  String _fmt(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000)    return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: context.read<ReelBloc>(),
          child: ReelDetailScreen(
            reels:        allReels,
            initialIndex: initialIndex,
          ),
        ),
      )),
      onLongPress: isMyProfile ? () => _showOptions(context) : null,
      child: Stack(fit: StackFit.expand, children: [
        // Thumbnail
        reel.thumbnailUrl != null
            ? CachedNetworkImage(
                imageUrl: reel.thumbnailUrl!,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) =>
                    Container(color: const Color(0xFF1A0A2E),
                        child: const Icon(Icons.movie, color: Colors.white38)))
            : Container(color: const Color(0xFF1A0A2E),
                child: const Icon(Icons.movie, color: Colors.white38, size: 32)),

        // Gradient
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter, end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.black.withOpacity(0.6)],
              ),
            ),
          ),
        ),

        // Stats
        Positioned(bottom: 6, left: 6, child: Row(children: [
          const Icon(Icons.visibility, color: Colors.white70, size: 12),
          const SizedBox(width: 2),
          Text(_fmt(reel.viewCount),
              style: const TextStyle(color: Colors.white70, fontSize: 11)),
          if (isMyProfile) ...[
            const SizedBox(width: 6),
            const Icon(Icons.diamond, color: Color(0xFF9B59B6), size: 12),
            const SizedBox(width: 2),
            Text(_fmt(reel.diamondEarned),
                style: const TextStyle(color: Color(0xFF9B59B6), fontSize: 11)),
          ],
        ])),

        // Play icon
        const Positioned(top: 6, right: 6,
          child: Icon(Icons.play_circle_outline,
              color: Colors.white54, size: 20)),
      ]),
    );
  }

  void _showOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A0A2E),
      builder: (_) => Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 40, height: 4,
            margin: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(color: Colors.white24,
                borderRadius: BorderRadius.circular(2))),
        // Stats
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            _StatChip(Icons.visibility, '${reel.viewCount}', 'Views'),
            _StatChip(Icons.favorite, '${reel.likeCount}', 'Likes'),
            _StatChip(Icons.comment, '${reel.commentCount}', 'Comments'),
            _StatChip(Icons.diamond, '${reel.diamondEarned}', 'Diamonds'),
          ]),
        ),
        const Divider(color: Colors.white12),
        ListTile(
          leading: const Icon(Icons.delete_outline, color: Color(0xFFE74C3C)),
          title: const Text('Delete Reel',
              style: TextStyle(color: Color(0xFFE74C3C))),
          onTap: () {
            Navigator.pop(context);
            showDialog(
              context: context,
              builder: (_) => AlertDialog(
                backgroundColor: const Color(0xFF1A0A2E),
                title: const Text('Delete Reel',
                    style: TextStyle(color: Colors.white)),
                content: const Text(
                    'This reel will be permanently deleted.',
                    style: TextStyle(color: Colors.white54)),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel')),
                  ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      context.read<ReelBloc>().add(DeleteReelEvent(reel.id));
                    },
                    style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFE74C3C)),
                    child: const Text('Delete'),
                  ),
                ],
              ),
            );
          },
        ),
        SizedBox(height: MediaQuery.of(context).padding.bottom + 8),
      ]),
    );
  }
}

class _StatChip extends StatelessWidget {
  final IconData icon;
  final String   value;
  final String   label;
  const _StatChip(this.icon, this.value, this.label);

  @override
  Widget build(BuildContext context) => Column(children: [
    Icon(icon, color: const Color(0xFF9B59B6), size: 24),
    const SizedBox(height: 4),
    Text(value, style: const TextStyle(
        color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
    Text(label, style: const TextStyle(color: Colors.white54, fontSize: 11)),
  ]);
}
