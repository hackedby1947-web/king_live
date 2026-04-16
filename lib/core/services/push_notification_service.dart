import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../api/auth_api.dart';
import '../router/app_router.dart';
import '../di/injection.dart';

/// Background message handler — must be top-level function
@pragma('vm:entry-point')
Future<void> _firebaseBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  // Background handling — no UI updates possible here
}

class PushNotificationService {
  static final _messaging = FirebaseMessaging.instance;

  static Future<void> initialize() async {
    await Firebase.initializeApp();

    // Request permission (iOS)
    await _messaging.requestPermission(
      alert:      true,
      badge:      true,
      sound:      true,
      provisional: false,
    );

    // Register background handler
    FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundHandler);

    // Save token to server
    await _saveToken();

    // Token refresh
    _messaging.onTokenRefresh.listen(_uploadToken);

    // App opened from terminated state via notification
    final initial = await _messaging.getInitialMessage();
    if (initial != null) {
      _handleMessage(initial);
    }

    // App in background, user taps notification
    FirebaseMessaging.onMessageOpenedApp.listen(_handleMessage);

    // App in foreground — show in-app banner
    FirebaseMessaging.onMessage.listen(_handleForeground);
  }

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

  /// Navigate based on notification type
  static void _handleMessage(RemoteMessage message) {
    final data = message.data;
    final type = data['type'] as String?;

    final context = AppRouter.navigatorKey.currentContext;
    if (context == null) return;

    switch (type) {
      case 'host_live':
        final roomId = data['room_id'] as String?;
        if (roomId != null) context.push('/live/$roomId');

      case 'pk_invite':
      case 'gift_received':
      case 'withdrawal_update':
      default:
        context.push('/notifications');
    }
  }

  static void _handleForeground(RemoteMessage message) {
    // In-app notification is handled by the NotificationBloc via WS
    // FCM foreground just refreshes badge count
    debugPrint('[FCM] Foreground message: ${message.notification?.title}');
  }
}
