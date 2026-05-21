import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ── Entry point for the foreground task isolate ───────────────────────────────

@pragma('vm:entry-point')
void startCallback() {
  FlutterForegroundTask.setTaskHandler(_LiveTaskHandler());
}

// ── Task handler ──────────────────────────────────────────────────────────────

class _LiveTaskHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {}

  @override
  Future<void> onRepeatEvent(DateTime timestamp) async {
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
  static bool _initialized        = false;
  static bool _batteryPromptShown = false; // in-memory guard for this session

  static const _batteryPromptKey = 'battery_opt_requested';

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

  /// Request battery optimization exemption ONCE EVER.
  /// Stores a flag in SharedPreferences so we never ask again.
  static Future<void> _requestBatteryOptOnce() async {
    // In-memory check — skip if already requested this session
    if (_batteryPromptShown) return;

    // Check if system already granted
    final alreadyIgnoring =
        await FlutterForegroundTask.isIgnoringBatteryOptimizations;
    if (alreadyIgnoring) {
      _batteryPromptShown = true;
      return;
    }

    // Check persistent flag — only show dialog once ever
    final prefs     = await SharedPreferences.getInstance();
    final requested = prefs.getBool(_batteryPromptKey) ?? false;
    if (requested) {
      _batteryPromptShown = true;
      return;
    }

    // Show dialog for the first and only time
    _batteryPromptShown = true;
    await prefs.setBool(_batteryPromptKey, true);
    await FlutterForegroundTask.requestIgnoreBatteryOptimization();
  }

  /// Call when entering a live room (host or viewer)
  static Future<void> start({
    required String title,
    required String body,
  }) async {
    _init();

    // Request battery exemption only once ever — never shows dialog again
    await _requestBatteryOptOnce();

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