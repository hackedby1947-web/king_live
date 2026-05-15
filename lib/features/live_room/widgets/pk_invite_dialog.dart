import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/api/notification_api.dart';
import '../../../core/di/injection.dart';
import '../../../core/services/realtime_service.dart';
import '../bloc/live_room_bloc.dart';

/// PK Panel — invite followers OR enable random search.
/// No more ID search (removed as per requirement).
class PkInviteDialog extends StatefulWidget {
  final String roomId;
  const PkInviteDialog({super.key, required this.roomId});

  @override
  State<PkInviteDialog> createState() => _PkInviteDialogState();
}

class _PkInviteDialogState extends State<PkInviteDialog> {
  final _realtime  = getIt<RealtimeService>();
  final _notifApi  = getIt<NotificationApi>();

  List<Map<String, dynamic>> _followers       = [];
  bool                       _loadingFollowers = false;
  String?                    _sentTo;

  @override
  void initState() {
    super.initState();
    _loadFollowers();
  }

  Future<void> _loadFollowers() async {
    setState(() => _loadingFollowers = true);
    try {
      final list = await _notifApi.getFollowers();
      setState(() => _followers = list);
    } catch (_) {}
    setState(() => _loadingFollowers = false);
  }

  void _sendToFollower(Map<String, dynamic> follower) {
    final userId = follower['id'] as int;
    _realtime.sendPkInviteToUser(widget.roomId, userId);
    setState(() => _sentTo = follower['username'] as String?);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('⚔ PK invite sent to ${follower['username']}!'),
      backgroundColor: const Color(0xFF6C3483),
    ));
  }

  void _sendToAllFollowers() {
    _realtime.sendPkInviteToFollowers(widget.roomId);
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('⚔ PK invite sent to all followers!'),
      backgroundColor: Color(0xFF6C3483),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LiveRoomBloc, LiveRoomState>(
      builder: (ctx, state) {
        final isRandomOn   = state.isRandomPkEnabled;
        final isPkRunning  = state.pkSession != null;

        return DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize:     0.4,
          maxChildSize:     0.85,
          expand:           false,
          builder: (_, scroll) => Column(children: [
            // Handle
            Container(
              width: 40, height: 4,
              margin: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                  color: Colors.white24, borderRadius: BorderRadius.circular(2)),
            ),

            // Title
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Row(children: [
                Text('⚔️ PK Battle', style: TextStyle(
                    color: Colors.white, fontSize: 17,
                    fontWeight: FontWeight.bold)),
              ]),
            ),
            const SizedBox(height: 16),

            // ── Random PK toggle ─────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A0A2E),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isRandomOn
                        ? const Color(0xFFE74C3C).withOpacity(0.6)
                        : const Color(0xFF9B59B6).withOpacity(0.4),
                  ),
                ),
                child: Row(children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: (isRandomOn
                              ? const Color(0xFFE74C3C)
                              : const Color(0xFF9B59B6))
                          .withOpacity(0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.shuffle_rounded,
                      color: isRandomOn
                          ? const Color(0xFFE74C3C)
                          : const Color(0xFF9B59B6),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Random PK Search',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14)),
                      Text(
                        isRandomOn
                            ? 'Searching for a match...'
                            : 'Find random live hosts to PK with',
                        style: const TextStyle(
                            color: Colors.white38, fontSize: 11),
                      ),
                    ],
                  )),
                  // Toggle switch
                  GestureDetector(
                    onTap: isPkRunning ? null : () {
                      if (isRandomOn) {
                        ctx.read<LiveRoomBloc>().add(StopRandomPkSearchEvent());
                      } else {
                        ctx.read<LiveRoomBloc>().add(StartRandomPkSearchEvent());
                        Navigator.pop(context);
                      }
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      width:  48, height: 26,
                      decoration: BoxDecoration(
                        color: isRandomOn
                            ? const Color(0xFFE74C3C)
                            : Colors.white12,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      padding: const EdgeInsets.all(3),
                      child: AnimatedAlign(
                        duration: const Duration(milliseconds: 250),
                        alignment: isRandomOn
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          width: 20, height: 20,
                          decoration: const BoxDecoration(
                              color: Colors.white, shape: BoxShape.circle),
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
            ),

            // Divider
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
              child: Row(children: [
                Expanded(child: Container(height: 1, color: Colors.white10)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    isRandomOn ? '— Random search is ON —' : '— OR invite followers —',
                    style: const TextStyle(color: Colors.white24, fontSize: 11),
                  ),
                ),
                Expanded(child: Container(height: 1, color: Colors.white10)),
              ]),
            ),

            // ── Followers list (disabled when random is on or PK running) ──
            if (isRandomOn || isPkRunning)
              Expanded(child: Center(child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isPkRunning ? Icons.sports_kabaddi : Icons.search,
                    color: Colors.white24, size: 40,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isPkRunning
                        ? 'PK battle is already running'
                        : 'Random search is active\nTurn off to invite followers manually',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white38, fontSize: 13),
                  ),
                ],
              )))
            else
              Expanded(child: _followers.isEmpty
                ? Center(child: _loadingFollowers
                    ? const CircularProgressIndicator(color: Color(0xFF9B59B6))
                    : const Text('No followers to invite',
                        style: TextStyle(color: Colors.white38)))
                : Column(children: [
                    // Invite all button
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _sendToAllFollowers,
                          icon: const Icon(Icons.group, size: 16),
                          label: const Text('Invite All Followers'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF9B59B6),
                            side: const BorderSide(color: Color(0xFF9B59B6)),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Follower list
                    Expanded(child: ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: _followers.length,
                      itemBuilder: (_, i) {
                        final f        = _followers[i];
                        final username = f['username'] as String? ?? '';
                        final avatar   = f['avatar_url'] as String?;
                        final isSent   = _sentTo == username;
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              vertical: 4, horizontal: 0),
                          leading: CircleAvatar(
                            radius: 20,
                            backgroundImage:
                                avatar != null ? NetworkImage(avatar) : null,
                            backgroundColor: const Color(0xFF2D1B4E),
                            child: avatar == null
                                ? Text(username.isNotEmpty
                                    ? username[0].toUpperCase()
                                    : '?',
                                  style: const TextStyle(color: Colors.white))
                                : null,
                          ),
                          title: Text(username,
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 14)),
                          trailing: isSent
                              ? const Text('Sent ✓',
                                  style: TextStyle(
                                      color: Color(0xFF27AE60), fontSize: 12))
                              : ElevatedButton(
                                  onPressed: () => _sendToFollower(f),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF9B59B6),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 6),
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8)),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: const Text('Invite',
                                      style: TextStyle(
                                          color: Colors.white, fontSize: 12)),
                                ),
                        );
                      },
                    )),
                  ]),
        )]),
        );
      },
    );
  }
}