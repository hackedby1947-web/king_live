import 'dart:isolate';
import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

// ── Entry point for the foreground task isolate ───────────────────────────────
// Must be a top-level function annotated with @pragma('vm:entry-point')

@pragma('vm:entry-point')
void startCallback() {
  FlutterForegroundTask.setTaskHandler(_LiveTaskHandler());
}

// ── Task handler — runs in background isolate ─────────────────────────────────

class _LiveTaskHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {}

  @override
  Future<void> onRepeatEvent(DateTime timestamp) async {
    // Ping every 5 seconds to keep the process alive
    FlutterForegroundTask.sendDataToMain('ping');
  }

  @override
  Future<void> onDestroy(DateTime timestamp) async {}

  @override
  void onReceiveData(Object data) {}

  @override
  void onNotificationButtonPressed(String id) {
    if (id == 'stop') FlutterForegroundTask.stopService();
  }

  @override
  void onNotificationPressed() {}

  @override
  void onNotificationDismissed() {}
}

// ── Public API ────────────────────────────────────────────────────────────────

class LiveForegroundService {
  static bool _initialized = false;

  static void _init() {
    if (_initialized) return;
    _initialized = true;

    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId:          'king_live_channel',
        channelName:        'King Live Pro',
        channelDescription: 'Keeps your live stream active in background',
        channelImportance:  NotificationChannelImportance.LOW,
        priority:           NotificationPriority.LOW,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: true,
        playSound:        false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction:   ForegroundTaskEventAction.repeat(5000),
        autoRunOnBoot: false,
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
  }

  /// Call when entering a live room (host or viewer)
  static Future<void> start({
    required String title,
    required String body,
  }) async {
    _init();

    // Request battery optimization exemption on Android
    if (!await FlutterForegroundTask.isIgnoringBatteryOptimizations) {
      await FlutterForegroundTask.requestIgnoreBatteryOptimization();
    }

    final isRunning = await FlutterForegroundTask.isRunningService;
    if (isRunning) {
      await FlutterForegroundTask.updateService(
        notificationTitle: title,
        notificationText:  body,
      );
    } else {
      await FlutterForegroundTask.startService(
        serviceId:         1001,
        notificationTitle: title,
        notificationText:  body,
        callback:          startCallback,
      );
    }
  }

  /// Call when leaving a live room
  static Future<void> stop() async {
    if (await FlutterForegroundTask.isRunningService) {
      await FlutterForegroundTask.stopService();
    }
  }
}