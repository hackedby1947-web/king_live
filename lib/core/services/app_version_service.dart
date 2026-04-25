import 'dart:io';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api_client.dart';

class AppVersionService {
  final ApiClient _client;

  AppVersionService({required ApiClient client}) : _client = client;

  Future<AppVersionResult> check() async {
    try {
      final info     = await PackageInfo.fromPlatform();
      final version  = info.version;
      final platform = Platform.isIOS ? 'ios' : 'android';

      final data = await _client.get(
        '/app/version',
        params: {
          'v': version,
          'p': platform,
        },
      ) as Map<String, dynamic>;

      return AppVersionResult.fromJson(data);
    } catch (_) {
      return AppVersionResult.ok();
    }
  }
}

class AppVersionResult {
  final bool   forceUpdate;
  final bool   updateAvailable;
  final bool   maintenance;
  final String updateUrl;
  final String updateTitle;
  final String updateMessage;
  final String maintenanceMessage;
  final String latestVersion;

  const AppVersionResult({
    required this.forceUpdate,
    required this.updateAvailable,
    required this.maintenance,
    required this.updateUrl,
    required this.updateTitle,
    required this.updateMessage,
    required this.maintenanceMessage,
    required this.latestVersion,
  });

  factory AppVersionResult.ok() => const AppVersionResult(
    forceUpdate:         false,
    updateAvailable:     false,
    maintenance:         false,
    updateUrl:           '',
    updateTitle:         '',
    updateMessage:       '',
    maintenanceMessage:  '',
    latestVersion:       '',
  );

  factory AppVersionResult.fromJson(Map<String, dynamic> j) => AppVersionResult(
    forceUpdate:         j['force_update']      as bool?   ?? false,
    updateAvailable:     j['update_available']   as bool?   ?? false,
    maintenance:         j['maintenance']        as bool?   ?? false,
    updateUrl:           j['update_url']         as String? ?? '',
    updateTitle:         j['update_title']       as String? ?? 'Update Available',
    updateMessage:       j['update_message']     as String? ?? '',
    maintenanceMessage:  j['maintenance_message'] as String? ?? 'Under maintenance.',
    latestVersion:       j['latest_version']     as String? ?? '',
  );

  bool get needsAction => forceUpdate || updateAvailable || maintenance;
}

/// Shows update/maintenance dialog. Returns false if user cannot proceed.
Future<bool> handleVersionCheck(BuildContext context, AppVersionResult result) async {
  if (!result.needsAction) return true;

  // Maintenance mode — block all access
  if (result.maintenance) {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => _MaintenanceDialog(message: result.maintenanceMessage),
    );
    return false;
  }

  // Force update — must update, cannot dismiss
  if (result.forceUpdate) {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => _UpdateDialog(
        title:      result.updateTitle,
        message:    result.updateMessage,
        updateUrl:  result.updateUrl,
        isForced:   true,
        version:    result.latestVersion,
      ),
    );
    return false;
  }

  // Optional update — can dismiss
  if (result.updateAvailable) {
    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => _UpdateDialog(
        title:      result.updateTitle,
        message:    result.updateMessage,
        updateUrl:  result.updateUrl,
        isForced:   false,
        version:    result.latestVersion,
      ),
    );
    return true; // allow proceeding even if dismissed
  }

  return true;
}

// ── Update Dialog ─────────────────────────────────────────────────────────────

class _UpdateDialog extends StatelessWidget {
  final String title;
  final String message;
  final String updateUrl;
  final String version;
  final bool   isForced;

  const _UpdateDialog({
    required this.title,
    required this.message,
    required this.updateUrl,
    required this.version,
    required this.isForced,
  });

  Future<void> _openStore() async {
    final uri = Uri.parse(updateUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !isForced,
      child: Dialog(
        backgroundColor:   const Color(0xFF1A0A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Icon
              Container(
                width: 72, height: 72,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF9B59B6), Color(0xFF6C3483)],
                    begin: Alignment.topLeft,
                    end:   Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Center(
                  child: Text('🚀', style: TextStyle(fontSize: 36)),
                ),
              ),
              const SizedBox(height: 20),

              // Title
              Text(
                title.isNotEmpty ? title : 'Update Available',
                style: const TextStyle(
                  color:      Colors.white,
                  fontSize:   20,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),

              // Version badge
              if (version.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 4, bottom: 8),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color:        const Color(0xFF9B59B6).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: const Color(0xFF9B59B6).withOpacity(0.5)),
                  ),
                  child: Text(
                    'Version $version',
                    style: const TextStyle(
                        color: Color(0xFF9B59B6), fontSize: 12),
                  ),
                ),
              const SizedBox(height: 8),

              // Message
              Text(
                message.isNotEmpty
                    ? message
                    : 'A new version is available with improvements and bug fixes.',
                style: const TextStyle(
                    color: Colors.white60, fontSize: 14, height: 1.5),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),

              // Update button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _openStore,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF9B59B6),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Update Now',
                      style: TextStyle(
                          fontSize:   16,
                          fontWeight: FontWeight.bold)),
                ),
              ),

              // Dismiss (optional update only)
              if (!isForced) ...[
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Maybe Later',
                      style: TextStyle(color: Colors.white38, fontSize: 13)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ── Maintenance Dialog ────────────────────────────────────────────────────────

class _MaintenanceDialog extends StatelessWidget {
  final String message;
  const _MaintenanceDialog({required this.message});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor:   const Color(0xFF1A0A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('🔧', style: TextStyle(fontSize: 52)),
              const SizedBox(height: 16),
              const Text(
                'Under Maintenance',
                style: TextStyle(
                  color:      Colors.white,
                  fontSize:   20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                message.isNotEmpty
                    ? message
                    : 'We are performing scheduled maintenance. Please check back shortly.',
                style: const TextStyle(
                    color: Colors.white60, fontSize: 14, height: 1.5),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  color:        Colors.white10,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'Please try again later',
                  style: TextStyle(color: Colors.white54, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}