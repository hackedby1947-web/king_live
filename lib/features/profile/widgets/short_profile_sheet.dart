import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../live_room/widgets/chat_overlay.dart' show getLevelStyle;
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/auth_api.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../../core/di/injection.dart';
import '../../../core/models/app_user.dart';
import 'followers_sheet.dart';
import '../../chat/bloc/chat_bloc.dart';
import '../../chat/models/dm_models.dart';
import '../../chat/screens/chat_screen.dart';

/// Shows a quick profile sheet for any user.
/// Call [ShortProfileSheet.show] from anywhere.
class ShortProfileSheet extends StatefulWidget {
  final String userId;

  const ShortProfileSheet({super.key, required this.userId});

  static void show(BuildContext context, String userId) {
    showModalBottomSheet(
      context:            context,
      isScrollControlled: true,
      backgroundColor:    Colors.transparent,
      builder: (_) => ShortProfileSheet(userId: userId),
    );
  }

  @override
  State<ShortProfileSheet> createState() => _ShortProfileSheetState();
}

class _ShortProfileSheetState extends State<ShortProfileSheet> {
  final _api     = getIt<AuthApi>();
  AppUser? _user;
  bool     _loading     = true;
  bool     _following   = false;
  bool     _followLoading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await _api.getUser(widget.userId);
      setState(() {
        _user      = data;
        _following = data.isFollowing;
        _loading   = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> _toggleFollow() async {
    if (_followLoading || _user == null) return;
    setState(() => _followLoading = true);
    try {
      if (_following) {
        await _api.unfollowUser(_user!.id.toString());
        setState(() {
          _following = false;
          _user = _user!.copyWith(
            followerCount: (_user!.followerCount - 1).clamp(0, 999999),
          );
        });
      } else {
        await _api.followUser(_user!.id.toString());
        setState(() {
          _following = true;
          _user = _user!.copyWith(
            followerCount: _user!.followerCount + 1,
          );
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Failed: $e'),
          backgroundColor: const Color(0xFFE74C3C),
        ));
      }
    } finally {
      if (mounted) setState(() => _followLoading = false);
    }
  }

  String _fmt(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000)    return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.72,
      decoration: const BoxDecoration(
        color:        Color(0xFF0F0A1A),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: _loading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFFFFD700)))
          : _user == null
              ? const Center(
                  child: Text('Could not load profile',
                      style: TextStyle(color: Colors.white38)))
              : _buildProfile(),
    );
  }

  Widget _buildProfile() {
    final user = _user!;

    return Column(
      children: [
        // ── Cover photo ──────────────────────────────────────────────
        Stack(
          clipBehavior: Clip.none,
          children: [
            // Cover
            Container(
              height: 130,
              width:  double.infinity,
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20)),
                color: const Color(0xFF1A0A2E),
                image: user.coverUrl != null
                    ? DecorationImage(
                        image: CachedNetworkImageProvider(user.coverUrl!),
                        fit:   BoxFit.cover)
                    : null,
              ),
              child: user.coverUrl == null
                  ? Container(
                      decoration: const BoxDecoration(
                        borderRadius: BorderRadius.vertical(
                            top: Radius.circular(20)),
                        gradient: LinearGradient(
                          colors: [Color(0xFF2D1B4E), Color(0xFF1A0A2E)],
                        ),
                      ),
                    )
                  : null,
            ),

            // Handle bar
            Positioned(
              top: 10, left: 0, right: 0,
              child: Center(
                child: Container(
                  width:  40, height: 4,
                  decoration: BoxDecoration(
                    color:        Colors.white38,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),

            // Avatar
            Positioned(
              bottom: -36,
              left:   20,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: const Color(0xFF0F0A1A), width: 3),
                ),
                child: CircleAvatar(
                  radius:          36,
                  backgroundColor: const Color(0xFF2D1B4E),
                  backgroundImage: user.avatarUrl != null
                      ? CachedNetworkImageProvider(user.avatarUrl!)
                      : null,
                  child: user.avatarUrl == null
                      ? Text(
                          user.username.isNotEmpty
                              ? user.username[0].toUpperCase()
                              : '?',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 24))
                      : null,
                ),
              ),
            ),

            // Follow / View Profile buttons
            Positioned(
              bottom: -20,
              right:  16,
              child: Row(
                children: [
                  // Chat button
              if (context.read<AuthBloc>().state is AuthAuthenticated &&
                  user.id != (context.read<AuthBloc>().state as AuthAuthenticated).user.id) ...[
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChatScreen(
                          otherUser: DmUser(
                            id:         user.id,
                            username:   user.displayName ?? user.username ?? '',
                            avatarUrl:  user.avatarUrl,
                            isVerified: user.isVerified,
                          ),
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.chat_bubble_outline, size: 16),
                  label: const Text('Chat'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2D1B4E),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20)),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 8),
                  ),
                ),
                const SizedBox(width: 10),
              ],

              // Follow button
                  GestureDetector(
                    onTap: _toggleFollow,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 8),
                      decoration: BoxDecoration(
                        color:        _following
                            ? Colors.white12
                            : const Color(0xFF6C3483),
                        borderRadius: BorderRadius.circular(20),
                        border: _following
                            ? Border.all(color: Colors.white24)
                            : null,
                      ),
                      child: _followLoading
                          ? const SizedBox(
                              width: 16, height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white))
                          : Text(
                              _following ? 'Following' : 'Follow',
                              style: TextStyle(
                                color:      _following
                                    ? Colors.white54
                                    : Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize:   13,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // View full profile
                  GestureDetector(
                    onTap: () {
                      Navigator.pop(context);
                      context.push('/profile/${user.id}');
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color:        Colors.white10,
                        borderRadius: BorderRadius.circular(20),
                        border:       Border.all(color: Colors.white24),
                      ),
                      child: const Text('Profile',
                          style: TextStyle(
                              color:    Colors.white70,
                              fontSize: 13)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 48),

        // ── Name & info ──────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      user.displayName ?? user.username,
                      style: const TextStyle(
                        color:      Colors.white,
                        fontSize:   18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (user.isVerified) ...[
                    const SizedBox(width: 5),
                    const Icon(Icons.verified,
                        color: Color(0xFFFFD700), size: 16),
                  ],
                  const SizedBox(width: 8),
                  // Level badge
                  Builder(builder: (_) {
                    final lvlStyle = getLevelStyle(user.level);
                    return Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color:        lvlStyle.badgeBg,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: [
                          BoxShadow(
                            color:      lvlStyle.badgeBg.withOpacity(0.4),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (lvlStyle.emoji != null) ...[
                          Text(lvlStyle.emoji!,
                              style: const TextStyle(fontSize: 10)),
                          const SizedBox(width: 3),
                        ],
                        Text('Lv.${user.level}',
                            style: TextStyle(
                                color:      lvlStyle.badgeText,
                                fontSize:   11,
                                fontWeight: FontWeight.bold)),
                      ]),
                    );
                  }),
                ],
              ),
              const SizedBox(height: 2),
              Text('@${user.username}',
                  style: const TextStyle(
                      color: Colors.white38, fontSize: 12)),

              if (user.bio != null && user.bio!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(user.bio!,
                    style: const TextStyle(
                        color: Colors.white60, fontSize: 13),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
              ],
            ],
          ),
        ),

        const SizedBox(height: 16),
        const Divider(color: Color(0xFF1A1035), height: 1),
        const SizedBox(height: 12),

        // ── Stats row ────────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _StatItem(
                label: 'Followers',
                value: _fmt(user.followerCount),
                onTap: () => showModalBottomSheet(
                  context:            context,
                  isScrollControlled: true,
                  backgroundColor:    Colors.transparent,
                  builder: (_) => FollowersSheet(
                    userId:      user.id.toString(),
                    isFollowers: true,
                  ),
                ),
              ),
              _divider(),
              _StatItem(
                label: 'Following',
                value: _fmt(user.followingCount),
                onTap: () => showModalBottomSheet(
                  context:            context,
                  isScrollControlled: true,
                  backgroundColor:    Colors.transparent,
                  builder: (_) => FollowersSheet(
                    userId:      user.id.toString(),
                    isFollowers: false,
                  ),
                ),
              ),
              _divider(),
              _StatItem(
                label: 'Level',
                value: '${user.level}',
              ),
              _divider(),
              _StatItem(
                label: 'ID',
                value: '${100000 + user.id}',
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),
        const Divider(color: Color(0xFF1A1035), height: 1),
        const SizedBox(height: 12),

        // ── Recent live rooms / posts ─────────────────────────────────
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Recent Streams',
                    style: TextStyle(
                        color:      Colors.white70,
                        fontSize:   13,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Expanded(
                  child: _RecentRooms(userId: user.id.toString()),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _divider() => Container(
        height: 28,
        width:  1,
        color:  Colors.white12,
      );
}

// ── Stat item ─────────────────────────────────────────────────────────────────

class _StatItem extends StatelessWidget {
  final String    label;
  final String    value;
  final VoidCallback? onTap;
  const _StatItem({required this.label, required this.value, this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Column(
          children: [
            Text(value,
                style: const TextStyle(
                    color:      Colors.white,
                    fontSize:   16,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(
                    color: Colors.white38, fontSize: 11)),
          ],
        ),
      );
}

// ── Recent rooms thumbnail strip ──────────────────────────────────────────────

class _RecentRooms extends StatefulWidget {
  final String userId;
  const _RecentRooms({required this.userId});

  @override
  State<_RecentRooms> createState() => _RecentRoomsState();
}

class _RecentRoomsState extends State<_RecentRooms> {
  final _api     = getIt<AuthApi>();
  List<dynamic>  _rooms   = [];
  bool           _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rooms = await _api.getUserRooms(widget.userId);
      setState(() { _rooms = rooms; _loading = false; });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
          child: CircularProgressIndicator(
              color: Color(0xFFFFD700), strokeWidth: 2));
    }
    if (_rooms.isEmpty) {
      return const Center(
          child: Text('No recent streams',
              style: TextStyle(color: Colors.white24, fontSize: 12)));
    }
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount:   3,
        crossAxisSpacing: 6,
        mainAxisSpacing:  6,
        childAspectRatio: 0.72,
      ),
      itemCount:  _rooms.length.clamp(0, 9),
      itemBuilder: (_, i) {
        final r          = _rooms[i] as Map<String, dynamic>;
        final thumb      = r['thumbnail_url'] as String?;
        final viewerCount = r['viewer_count'] as int? ?? 0;
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Stack(
            fit: StackFit.expand,
            children: [
              thumb != null
                  ? CachedNetworkImage(
                      imageUrl: thumb, fit: BoxFit.cover)
                  : Container(color: const Color(0xFF1A1035)),
              Positioned(
                bottom: 0, left: 0, right: 0,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end:   Alignment.bottomCenter,
                      colors: [Colors.transparent,
                               Colors.black.withOpacity(0.7)],
                    ),
                  ),
                  child: Row(children: [
                    const Icon(Icons.remove_red_eye,
                        color: Colors.white70, size: 10),
                    const SizedBox(width: 2),
                    Text('$viewerCount',
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 9)),
                  ]),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}