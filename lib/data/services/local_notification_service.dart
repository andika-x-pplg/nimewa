import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/release_reminder.dart';
import 'reminder_notification_scheduler.dart';

/// Real [ReminderNotificationScheduler] backed by
/// `flutter_local_notifications`.
///
/// All plugin calls are guarded: on unsupported platforms or when the
/// native side is unavailable (e.g. widget tests) calls degrade to no-ops
/// instead of throwing into UI code.
class LocalNotificationService implements ReminderNotificationScheduler {
  LocalNotificationService([FlutterLocalNotificationsPlugin? plugin])
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  bool _timeZoneReady = false;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  IOSFlutterLocalNotificationsPlugin? get _ios =>
      _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();

  MacOSFlutterLocalNotificationsPlugin? get _macos =>
      _plugin.resolvePlatformSpecificImplementation<
          MacOSFlutterLocalNotificationsPlugin>();

  @override
  Future<void> initialize({
    void Function(String? payload)? onNotificationTap,
  }) async {
    if (_initialized) return;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (response) {
          onNotificationTap?.call(response.payload);
        },
      );
      _initialized = true;
    } catch (_) {
      // Plugin unavailable (web/desktop/tests): in-app notifications only.
    }
  }

  Future<void> _ensureTimeZone() async {
    if (_timeZoneReady) return;
    try {
      tz_data.initializeTimeZones();
      final TimezoneInfo info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      try {
        tz_data.initializeTimeZones();
        tz.setLocalLocation(tz.UTC);
      } catch (_) {
        return;
      }
    }
    _timeZoneReady = true;
  }

  @override
  Future<bool> areNotificationsEnabled() async {
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        return await _android?.areNotificationsEnabled() ?? false;
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final granted = await _ios?.checkPermissions();
        return granted?.isEnabled ?? false;
      }
      if (defaultTargetPlatform == TargetPlatform.macOS) {
        final granted = await _macos?.checkPermissions();
        return granted?.isEnabled ?? false;
      }
      // Other platforms have no runtime notification permission: treat as
      // enabled so in-app reminders keep working there.
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool?> requestNotificationPermission() async {
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        return await _android?.requestNotificationsPermission();
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        return await _ios?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
      }
      if (defaultTargetPlatform == TargetPlatform.macOS) {
        return await _macos?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> scheduleReminder(ReleaseReminder reminder) async {
    try {
      await _ensureTimeZone();
      final scheduled = tz.TZDateTime.from(reminder.airingAt, tz.local);
      await _plugin.zonedSchedule(
        id: reminder.notificationId,
        title: reminder.title,
        body:
            'Episode ${reminder.episodeNumber} sudah rilis. Yuk nonton sekarang!',
        payload: reminder.mediaId.toString(),
        scheduledDate: scheduled,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'episode_releases',
            'Rilis Episode Anime',
            channelDescription: 'Notifikasi episode anime yang sudah rilis',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (_) {
      // Scheduling is best-effort; the in-app inbox is derived from the
      // persisted reminders when the app opens.
    }
  }

  @override
  Future<void> cancelReminder(int notificationId) async {
    try {
      await _plugin.cancel(id: notificationId);
    } catch (_) {
      // Best-effort cancellation.
    }
  }
}
