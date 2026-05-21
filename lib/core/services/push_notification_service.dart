import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../api/auth_api.dart';
import '../router/app_router.dart';
import '../di/injection.dart';

/// Background message handler — must be top-level
@pragma('vm:entry-point')
Future<void> _firebaseBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

class PushNotificationService {
  static final _messaging = FirebaseMessaging.instance;

  static Future<void> initialize() async {
    await Firebase.initializeApp();

    await _messaging.requestPermission(
      alert:       true,
      badge:       true,
      sound:       true,
      provisional: false,
    );

    FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundHandler);

    // Save FCM token to server
    await _saveToken();
    _messaging.onTokenRefresh.listen(_uploadToken);

    // App opened from terminated state via notification tap
    final initial = await _messaging.getInitialMessage();
    if (initial != null) _handleTap(initial);

    // App in background — user taps notification
    FirebaseMessaging.onMessageOpenedApp.listen(_handleTap);

    // App in foreground — show in-app banner
    FirebaseMessaging.onMessage.listen(_showInAppBanner);
  }

  // ── Token management ──────────────────────────────────────────────────────

  static Future<void> _saveToken() async {
    try {
      final token = await _messaging.getToken();
      if (token != null) await _uploadToken(token);
    } catch (_) {}
  }

  static Future<void> _uploadToken(String token) async {
    try {
      await getIt<AuthApi>().updateDeviceToken(token);
    } catch (_) {}
  }

  // ── Navigation on tap ─────────────────────────────────────────────────────

  static void _handleTap(RemoteMessage message) {
    final data    = message.data;
    final type    = data['type'] as String?;
    final context = AppRouter.navigatorKey.currentContext;
    if (context == null) return;

    switch (type) {
      case 'host_live':
        final roomId = data['room_id'] as String?;
        if (roomId != null) context.push('/live/$roomId');

      case 'dm_message':
        final convId = data['conversation_id'] as String?;
        if (convId != null) {
          context.push('/chat/$convId');
        } else {
          context.push('/conversations');
        }

      default:
        context.push('/notifications');
    }
  }

  // ── In-app banner (WhatsApp style) ────────────────────────────────────────

  static void _showInAppBanner(RemoteMessage message) {
    final context = AppRouter.navigatorKey.currentContext;
    if (context == null) return;

    final notification = message.notification;
    final title = notification?.title ?? message.data['title'] as String? ?? '';
    final body  = notification?.body  ?? message.data['body']  as String? ?? '';
    if (title.isEmpty && body.isEmpty) return;

    final overlay = Overlay.of(context);
    late OverlayEntry entry;

    entry = OverlayEntry(
      builder: (_) => _InAppBanner(
        title:   title,
        body:    body,
        data:    message.data,
        onTap:   () {
          entry.remove();
          _handleTap(message);
        },
        onDismiss: () => entry.remove(),
      ),
    );

    overlay.insert(entry);

    // Auto-dismiss after 4 seconds
    Future.delayed(const Duration(seconds: 4), () {
      try { entry.remove(); } catch (_) {}
    });
  }
}

// ── In-app banner widget ──────────────────────────────────────────────────────

class _InAppBanner extends StatefulWidget {
  final String   title;
  final String   body;
  final Map<String, dynamic> data;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  const _InAppBanner({
    required this.title,
    required this.body,
    required this.data,
    required this.onTap,
    required this.onDismiss,
  });

  @override
  State<_InAppBanner> createState() => _InAppBannerState();
}

class _InAppBannerState extends State<_InAppBanner>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<Offset>   _slide;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 350));
    _slide = Tween<Offset>(
      begin: const Offset(0, -1),
      end:   Offset.zero,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));
    _ctrl.forward();
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  String get _icon {
    final type = widget.data['type'] as String? ?? '';
    switch (type) {
      case 'host_live':   return '🔴';
      case 'dm_message':  return '💬';
      default:            return '🔔';
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;

    return Positioned(
      top:   topPad + 8,
      left:  12,
      right: 12,
      child: SlideTransition(
        position: _slide,
        child: Material(
          color:        Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: GestureDetector(
            onTap:             widget.onTap,
            onVerticalDragEnd: (d) {
              if (d.primaryVelocity != null && d.primaryVelocity! < 0) {
                widget.onDismiss();
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color:        const Color(0xFF1A0A2E).withOpacity(0.97),
                borderRadius: BorderRadius.circular(16),
                border:       Border.all(
                    color: const Color(0xFF9B59B6).withOpacity(0.4)),
                boxShadow: [
                  BoxShadow(
                    color:      Colors.black.withOpacity(0.4),
                    blurRadius: 16,
                    offset:     const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(children: [
                // Icon
                Container(
                  width: 42, height: 42,
                  decoration: BoxDecoration(
                    color:  const Color(0xFF9B59B6).withOpacity(0.15),
                    shape:  BoxShape.circle,
                    border: Border.all(
                        color: const Color(0xFF9B59B6).withOpacity(0.3)),
                  ),
                  child: Center(
                    child: Text(_icon,
                        style: const TextStyle(fontSize: 20)),
                  ),
                ),
                const SizedBox(width: 12),

                // Text
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize:       MainAxisSize.min,
                  children: [
                    Text(widget.title,
                        style: const TextStyle(
                            color:      Colors.white,
                            fontSize:   13,
                            fontWeight: FontWeight.bold),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text(widget.body,
                        style: const TextStyle(
                            color:   Colors.white70,
                            fontSize: 12),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                  ],
                )),

                // Dismiss
                GestureDetector(
                  onTap: widget.onDismiss,
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.close,
                        color: Colors.white38, size: 16),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}