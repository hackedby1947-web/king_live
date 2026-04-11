import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/api/notification_api.dart';
import '../../../core/di/injection.dart';
import '../../../core/services/realtime_service.dart';

/// Bottom sheet dialog for starting a PK battle.
/// Two tabs: send to a follower (list) OR enter a user ID manually.
class PkInviteDialog extends StatefulWidget {
  final String roomId;

  const PkInviteDialog({super.key, required this.roomId});

  @override
  State<PkInviteDialog> createState() => _PkInviteDialogState();
}

class _PkInviteDialogState extends State<PkInviteDialog>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  final _userIdCtrl = TextEditingController();
  final _realtime   = getIt<RealtimeService>();
  final _notifApi   = getIt<NotificationApi>();

  List<Map<String, dynamic>> _followers = [];
  bool _loadingFollowers = false;
  String? _sentTo;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _loadFollowers();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _userIdCtrl.dispose();
    super.dispose();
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
      content: Text(
          '⚔ PK invite sent to ${follower['username']}!'),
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

  void _sendByUserId() {
    final id = int.tryParse(_userIdCtrl.text.trim());
    if (id == null) return;
    _realtime.sendPkInviteToUser(widget.roomId, id);
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('⚔ PK invite sent!'),
      backgroundColor: Color(0xFF6C3483),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      maxChildSize:     0.9,
      expand:           false,
      builder: (_, scrollCtrl) => Container(
        decoration: const BoxDecoration(
          color:        Color(0xFF1A0A2E),
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            // Handle
            Container(
              width:  40,
              height: 4,
              margin: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color:        Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // Title
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Icon(Icons.sports_kabaddi,
                      color: Color(0xFFE74C3C), size: 22),
                  SizedBox(width: 10),
                  Text('Start PK Battle',
                      style: TextStyle(
                        color:      Colors.white,
                        fontSize:   18,
                        fontWeight: FontWeight.bold,
                      )),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Tabs
            TabBar(
              controller:         _tabs,
              indicatorColor:     const Color(0xFFE74C3C),
              labelColor:         Colors.white,
              unselectedLabelColor: Colors.white38,
              tabs: const [
                Tab(text: 'My Followers'),
                Tab(text: 'By User ID'),
              ],
            ),

            // Tab content
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  _FollowersTab(
                    followers:      _followers,
                    loading:        _loadingFollowers,
                    sentTo:         _sentTo,
                    onSendToAll:    _sendToAllFollowers,
                    onSendToUser:   _sendToFollower,
                    scrollCtrl:     scrollCtrl,
                  ),
                  _UserIdTab(
                    ctrl:    _userIdCtrl,
                    onSend:  _sendByUserId,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Followers tab ─────────────────────────────────────────────────────────────

class _FollowersTab extends StatelessWidget {
  final List<Map<String, dynamic>> followers;
  final bool                       loading;
  final String?                    sentTo;
  final VoidCallback               onSendToAll;
  final ValueChanged<Map<String, dynamic>> onSendToUser;
  final ScrollController           scrollCtrl;

  const _FollowersTab({
    required this.followers,
    required this.loading,
    required this.sentTo,
    required this.onSendToAll,
    required this.onSendToUser,
    required this.scrollCtrl,
  });

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(
          child: CircularProgressIndicator(color: Color(0xFFFFD700)));
    }

    if (followers.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.people_outline, color: Colors.white24, size: 56),
            SizedBox(height: 12),
            Text('No followers yet',
                style: TextStyle(color: Colors.white38)),
          ],
        ),
      );
    }

    return Column(
      children: [
        // Send to all button
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: onSendToAll,
              icon:  const Icon(Icons.campaign, size: 18),
              label: const Text('Invite ALL followers'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE74C3C),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        ),
        const Divider(color: Colors.white12),

        Expanded(
          child: ListView.builder(
            controller: scrollCtrl,
            itemCount:  followers.length,
            itemBuilder: (_, i) {
              final f       = followers[i];
              final isSent  = sentTo == f['username'];
              return ListTile(
                leading: CircleAvatar(
                  backgroundImage: f['avatar_url'] != null
                      ? CachedNetworkImageProvider(f['avatar_url'] as String)
                      : null,
                  backgroundColor: const Color(0xFF2D1B4E),
                  child: f['avatar_url'] == null
                      ? Text(
                          (f['username'] as String)[0].toUpperCase(),
                          style: const TextStyle(color: Colors.white),
                        )
                      : null,
                ),
                title: Text(f['username'] as String,
                    style: const TextStyle(color: Colors.white)),
                subtitle: Text('Lv. ${f['level']}',
                    style: const TextStyle(
                        color: Colors.white38, fontSize: 12)),
                trailing: isSent
                    ? const Text('Sent ✓',
                        style: TextStyle(
                            color:      Color(0xFF27AE60),
                            fontSize:   12,
                            fontWeight: FontWeight.bold))
                    : ElevatedButton(
                        onPressed: () => onSendToUser(f),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF6C3483),
                          foregroundColor: Colors.white,
                          minimumSize:     const Size(70, 32),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        child: const Text('Invite ⚔',
                            style: TextStyle(fontSize: 12)),
                      ),
              );
            },
          ),
        ),
      ],
    );
  }
}

// ── User ID tab ───────────────────────────────────────────────────────────────

class _UserIdTab extends StatelessWidget {
  final TextEditingController ctrl;
  final VoidCallback          onSend;

  const _UserIdTab({required this.ctrl, required this.onSend});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left:   20,
        right:  20,
        top:    24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Enter User ID',
              style: TextStyle(
                  color: Colors.white70, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(
              hintText:  'e.g. 42',
              prefixIcon: Icon(Icons.person_search,
                  color: Color(0xFF6C3483)),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'The user will receive a PK invite notification '
            'and a floating popup if they are in a live room.',
            style: TextStyle(color: Colors.white38, fontSize: 12),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: onSend,
              icon:  const Icon(Icons.sports_kabaddi, size: 18),
              label: const Text('Send PK Invite'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE74C3C),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
