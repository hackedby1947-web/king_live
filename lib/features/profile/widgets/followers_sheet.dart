import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/api/auth_api.dart';
import '../../chat/api/chat_api.dart';
import '../../chat/models/dm_models.dart';
import '../../chat/screens/chat_screen.dart';
import '../../../core/di/injection.dart';
import 'short_profile_sheet.dart';

/// Shows followers OR following list for a user.
/// Loads data itself from API. Caller just passes userId and mode.
class FollowersSheet extends StatefulWidget {
  final String userId;
  final bool   isFollowers; // true = followers list, false = following list

  const FollowersSheet({
    super.key,
    required this.userId,
    required this.isFollowers,
  });

  @override
  State<FollowersSheet> createState() => _FollowersSheetState();
}

class _FollowersSheetState extends State<FollowersSheet> {
  final _authApi = getIt<AuthApi>();

  List<Map<String, dynamic>> _users   = [];
  bool                       _loading = true;
  String?                    _error;

  final Map<int, bool> _followState  = {}; // local optimistic follow state
  final Set<int>       _loadingUsers = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final list = widget.isFollowers
          ? await _authApi.getFollowers(widget.userId)
          : await _authApi.getFollowing(widget.userId);
      setState(() {
        _users = list;
        for (final u in list) {
          _followState[u['id'] as int] =
              u['is_following'] as bool? ?? false;
        }
        _loading = false;
      });
    } catch (e) {
      setState(() { _error = e.toString(); _loading = false; });
    }
  }

  int _displayId(int id) => 100000 + id;

  Future<void> _toggleFollow(int targetId, bool currentlyFollowing) async {
    setState(() {
      _loadingUsers.add(targetId);
      _followState[targetId] = !currentlyFollowing; // optimistic
    });
    try {
      if (currentlyFollowing) {
        await _authApi.unfollowUser(targetId.toString());
        // Remove from list instantly on unfollow (Following tab only)
        if (!widget.isFollowers) {
          setState(() => _users.removeWhere((u) => u['id'] == targetId));
        }
      } else {
        await _authApi.followUser(targetId.toString());
      }
    } catch (_) {
      setState(() => _followState[targetId] = currentlyFollowing); // rollback
    }
    setState(() => _loadingUsers.remove(targetId));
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
            width:  40,
            height: 4,
            margin: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color:        Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Text(
            widget.isFollowers ? 'Followers' : 'Following',
            style: const TextStyle(
              color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Divider(color: Colors.white12),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
          child: CircularProgressIndicator(color: Color(0xFFFFD700)));
    }
    if (_error != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.error_outline, color: Colors.white38, size: 40),
          const SizedBox(height: 8),
          Text(_error!, style: const TextStyle(color: Colors.white38)),
          const SizedBox(height: 12),
          TextButton(onPressed: _load, child: const Text('Retry')),
        ]),
      );
    }
    if (_users.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.people_outline, color: Colors.white24, size: 56),
          const SizedBox(height: 12),
          Text(
            widget.isFollowers ? 'No followers yet' : 'Not following anyone',
            style: const TextStyle(color: Colors.white38, fontSize: 14)),
        ]),
      );
    }

    return ListView.separated(
      padding:     const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      itemCount:   _users.length,
      separatorBuilder: (_, __) =>
          const Divider(color: Colors.white10, height: 1),
      itemBuilder: (_, i) {
        final u           = _users[i];
        final id          = u['id']           as int;
        final username    = u['username']     as String? ?? '';
        final displayName = u['display_name'] as String?;
        final avatarUrl   = u['avatar_url']   as String?;
        final isFollowing = _followState[id] ??
            (u['is_following'] as bool? ?? false);
        final isLoading   = _loadingUsers.contains(id);

        final fixedAvatar = (avatarUrl != null && avatarUrl.isNotEmpty)
            ? (avatarUrl.startsWith('http') ? avatarUrl : 'https://$avatarUrl')
            : null;

        return ListTile(
          contentPadding: const EdgeInsets.symmetric(
              horizontal: 4, vertical: 4),
          onTap: () => ShortProfileSheet.show(context, id.toString()),
          leading: CircleAvatar(
            radius:          22,
            backgroundColor: const Color(0xFF2D1B4E),
            backgroundImage: fixedAvatar != null
                ? CachedNetworkImageProvider(fixedAvatar)
                : null,
            child: fixedAvatar == null
                ? Text(username.isNotEmpty ? username[0].toUpperCase() : '?',
                    style: const TextStyle(color: Colors.white))
                : null,
          ),
          title: Text(
            displayName ?? username,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w600,
                fontSize: 14),
          ),
          subtitle: Text(
            'ID: ${_displayId(id)}',
            style: const TextStyle(color: Color(0xFF9B59B6), fontSize: 11)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Chat button
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChatScreen(
                      otherUser: DmUser(
                        id:         id,
                        username:   displayName ?? username,
                        avatarUrl:  fixedAvatar,
                        isVerified: u['is_verified'] as bool? ?? false,
                      ),
                    ),
                  ),
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color:        const Color(0xFF1A0A2E),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: const Icon(Icons.chat_bubble_outline,
                      color: Colors.white70, size: 14),
                ),
              ),
              const SizedBox(width: 8),
              _ActionButton(
                isFollowers: widget.isFollowers,
                isFollowing: isFollowing,
                isLoading:   isLoading,
                onTap:       () => _toggleFollow(id, isFollowing),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ActionButton extends StatelessWidget {
  final bool         isFollowers;
  final bool         isFollowing;
  final bool         isLoading;
  final VoidCallback onTap;
  const _ActionButton({
    required this.isFollowers,
    required this.isFollowing,
    required this.isLoading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const SizedBox(
        width: 80, height: 32,
        child: Center(child: SizedBox(
          width: 18, height: 18,
          child: CircularProgressIndicator(
              strokeWidth: 2, color: Color(0xFFFFD700)),
        )),
      );
    }

    // Following list → always "Unfollow" (red)
    // Followers list → "Follow Back" (purple) if not following, "Following" (dim) if already
    final label = isFollowers
        ? (isFollowing ? 'Following' : 'Follow Back')
        : 'Unfollow';

    final bgColor = !isFollowers
        ? const Color(0xFFE74C3C)           // Unfollow = red
        : isFollowing
            ? Colors.white12                // Following = dim
            : const Color(0xFF6C3483);      // Follow Back = purple

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color:        bgColor,
          borderRadius: BorderRadius.circular(20),
          border: isFollowers && isFollowing
              ? Border.all(color: Colors.white24) : null,
        ),
        child: Text(label,
            style: TextStyle(
              color:      isFollowers && isFollowing
                  ? Colors.white54 : Colors.white,
              fontSize:   12,
              fontWeight: FontWeight.bold,
            )),
      ),
    );
  }
}
