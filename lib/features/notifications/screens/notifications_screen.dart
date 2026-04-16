import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:timeago/timeago.dart' as timeago;

import '../../../core/models/notification_item.dart';
import '../bloc/notification_bloc.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    // Reload from server every time screen opens
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final bloc = context.read<NotificationBloc>();
      bloc.add(LoadNotificationsEvent());   // fetch latest from server
      bloc.add(MarkAllReadEvent());          // clear badge
    });
  }

  @override
  Widget build(BuildContext context) => const _Body();
}

class _Body extends StatelessWidget {
  const _Body();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0515),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A0A2E),
        title: const Text('Notifications',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          BlocBuilder<NotificationBloc, NotificationState>(
            builder: (ctx, state) {
              if (state.unreadCount == 0) return const SizedBox.shrink();
              return TextButton(
                onPressed: () =>
                    ctx.read<NotificationBloc>().add(MarkAllReadEvent()),
                child: const Text('Mark all read',
                    style: TextStyle(color: Color(0xFFFFD700), fontSize: 13)),
              );
            },
          ),
        ],
      ),
      body: BlocBuilder<NotificationBloc, NotificationState>(
        builder: (ctx, state) {
          if (state.isLoading) {
            return const Center(
                child: CircularProgressIndicator(color: Color(0xFFFFD700)));
          }

          if (state.items.isEmpty) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.notifications_none,
                      color: Colors.white24, size: 72),
                  SizedBox(height: 12),
                  Text('No notifications yet',
                      style: TextStyle(color: Colors.white38, fontSize: 15)),
                ],
              ),
            );
          }

          return ListView.builder(
            padding:     const EdgeInsets.symmetric(vertical: 8),
            itemCount:   state.items.length,
            itemBuilder: (_, i) => _NotifTile(item: state.items[i]),
          );
        },
      ),
    );
  }
}

class _NotifTile extends StatelessWidget {
  final NotificationItem item;
  const _NotifTile({required this.item});

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key:        Key(item.id),
      direction:  DismissDirection.endToStart,
      background: Container(
        color:     const Color(0xFFE74C3C),
        alignment: Alignment.centerRight,
        padding:   const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      onDismissed: (_) => context.read<NotificationBloc>()
          .add(DeleteNotificationEvent(item.id)),
      child: GestureDetector(
        onTap: () {
          if (!item.isRead) {
            context.read<NotificationBloc>().add(MarkReadEvent(item.id));
          }
          _handleTap(context);
        },
        child: Container(
          margin:  const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color:        item.isRead
                ? const Color(0xFF120820)
                : const Color(0xFF1A0A2E),
            borderRadius: BorderRadius.circular(12),
            border:       Border.all(
              color: item.isRead
                  ? const Color(0xFF2D1B4E)
                  : const Color(0xFF6C3483),
            ),
          ),
          child: Row(
            children: [
              // Avatar
              CircleAvatar(
                radius: 24,
                backgroundImage: item.challengerAvatar != null
                    ? CachedNetworkImageProvider(item.challengerAvatar!)
                    : null,
                backgroundColor: const Color(0xFF2D1B4E),
                child: item.challengerAvatar == null
                    ? const Icon(Icons.sports_kabaddi,
                        color: Color(0xFFFFD700), size: 22)
                    : null,
              ),
              const SizedBox(width: 12),

              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title,
                        style: const TextStyle(
                          color:      Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize:   13,
                        )),
                    const SizedBox(height: 3),
                    Text(item.body,
                        style: const TextStyle(
                            color: Colors.white60, fontSize: 12)),
                    const SizedBox(height: 4),
                    Text(
                      timeago.format(item.createdAt),
                      style: const TextStyle(
                          color: Colors.white38, fontSize: 11),
                    ),
                  ],
                ),
              ),

              // PK action buttons (if pk invite and unread)
              if (item.isPkInvite && !item.isRead)
                _PkButtons(item: item)
              else if (!item.isRead)
                Container(
                  width:  8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Color(0xFF6C3483),
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleTap(BuildContext context) {
    if (item.isPkInvite && item.challengerRoomId != null) {
      context.push('/live/${item.challengerRoomId}');
    }
  }
}

class _PkButtons extends StatelessWidget {
  final NotificationItem item;
  const _PkButtons({required this.item});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: () => _respond(context, true),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color:        const Color(0xFF27AE60),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text('Accept',
                style: TextStyle(
                    color:      Colors.white,
                    fontSize:   12,
                    fontWeight: FontWeight.bold)),
          ),
        ),
        const SizedBox(width: 6),
        GestureDetector(
          onTap: () => _respond(context, false),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color:        Colors.white10,
              borderRadius: BorderRadius.circular(8),
              border:       Border.all(color: Colors.white24),
            ),
            child: const Text('Decline',
                style: TextStyle(color: Colors.white54, fontSize: 12)),
          ),
        ),
      ],
    );
  }

  void _respond(BuildContext context, bool accepted) {
    context.read<NotificationBloc>().add(MarkReadEvent(item.id));
    if (accepted && item.challengerRoomId != null) {
      context.push('/live/${item.challengerRoomId}');
    }
  }
}
