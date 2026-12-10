import '../models/release_reminder.dart';

/// Abstraction over the OS local-notification plugin so notification
/// behavior can be faked in tests.
abstract class ReminderNotificationScheduler {
  Future<void> initialize({
    void Function(String? payload)? onNotificationTap,
  });

  /// Whether the OS currently allows this app to post notifications.
  Future<bool> areNotificationsEnabled();

  /// Triggers the system permission prompt. Returns whether notifications
  /// are enabled afterwards (`null` when the platform cannot answer).
  Future<bool?> requestNotificationPermission();

  /// Schedules (or replaces) the OS notification for [reminder].
  Future<void> scheduleReminder(ReleaseReminder reminder);

  /// Cancels a previously scheduled OS notification.
  Future<void> cancelReminder(int notificationId);
}
