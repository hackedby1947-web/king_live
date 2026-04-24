import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../core/services/realtime_service.dart';
import '../../../core/di/injection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:timeago/timeago.dart' as timeago;

import '../bloc/chat_bloc.dart';
import '../models/dm_models.dart';
import 'chat_screen.dart';

class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key});

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen>
    with WidgetsBindingObserver {
  StreamSubscription? _wsSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    context.read<ChatBloc>().add(LoadConversationsEvent());
    // Listen for incoming DM messages via WS — refresh conversation list
    _wsSub = getIt<RealtimeService>().events.listen((event) {
      if (event.type == 'dm.message' && mounted) {
        context.read<ChatBloc>().add(LoadConversationsEvent());
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<ChatBloc>().add(LoadConversationsEvent());
    }
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0A1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A0A2E),
        title: const Text('Messages',
            style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold)),
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: BlocBuilder<ChatBloc, ChatState>(
        buildWhen: (p, c) =>
            p.conversations != c.conversations ||
            p.convsLoading != c.convsLoading ||
            p.convsError != c.convsError,
        builder: (context, state) {
          if (state.convsLoading && state.conversations.isEmpty) {
            return const Center(
                child: CircularProgressIndicator(color: Color(0xFF9B59B6)));
          }

          if (state.convsError != null && state.conversations.isEmpty) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.error_outline, color: Colors.white38, size: 48),
                const SizedBox(height: 12),
                const Text('Could not load messages',
                    style: TextStyle(color: Colors.white54)),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () =>
                      context.read<ChatBloc>().add(LoadConversationsEvent()),
                  child: const Text('Retry'),
                ),
              ]),
            );
          }

          if (state.conversations.isEmpty) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('💬', style: TextStyle(fontSize: 64)),
                const SizedBox(height: 16),
                const Text('No messages yet',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                const Text(
                  'Follow someone and start a conversation\nfrom their profile.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white54, fontSize: 14),
                ),
              ]),
            );
          }

          return RefreshIndicator(
            color: const Color(0xFF9B59B6),
            onRefresh: () async =>
                context.read<ChatBloc>().add(LoadConversationsEvent()),
            child: ListView.separated(
              itemCount: state.conversations.length,
              separatorBuilder: (_, __) =>
                  const Divider(color: Colors.white10, height: 1),
              itemBuilder: (_, i) =>
                  _ConvTile(conv: state.conversations[i]),
            ),
          );
        },
      ),
    );
  }
}

class _ConvTile extends StatelessWidget {
  final DmConversation conv;
  const _ConvTile({required this.conv});

  @override
  Widget build(BuildContext context) {
    final user    = conv.otherUser;
    final last    = conv.lastMessage;
    final unread  = conv.unreadCount;

    return ListTile(
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(otherUser: user),
        ),
      ),
      leading: Stack(
        children: [
          CircleAvatar(
            radius: 26,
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
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold),
                  )
                : null,
          ),
          if (user.isVerified)
            Positioned(
              right: 0, bottom: 0,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                    color: const Color(0xFF0F0A1A),
                    shape: BoxShape.circle),
                child: const Icon(Icons.verified,
                    color: Color(0xFF3498DB), size: 14),
              ),
            ),
        ],
      ),
      title: Text(
        user.username,
        style: TextStyle(
          color:      Colors.white,
          fontSize:   15,
          fontWeight: unread > 0 ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      subtitle: last != null
          ? Text(
              last.body,
              style: TextStyle(
                color:    unread > 0 ? Colors.white70 : Colors.white38,
                fontSize: 13,
                fontWeight:
                    unread > 0 ? FontWeight.w500 : FontWeight.normal,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            )
          : null,
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (last != null)
            Text(
              timeago.format(last.createdAt, locale: 'en_short'),
              style: const TextStyle(color: Colors.white38, fontSize: 11),
            ),
          const SizedBox(height: 4),
          if (unread > 0)
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color:        const Color(0xFF9B59B6),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                unread > 99 ? '99+' : '$unread',
                style: const TextStyle(
                    color:      Colors.white,
                    fontSize:   11,
                    fontWeight: FontWeight.bold),
              ),
            ),
        ],
      ),
    );
  }
}
