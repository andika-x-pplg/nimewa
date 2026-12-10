import 'package:nimeva/data/models/release_reminder.dart';
import 'package:nimeva/data/services/reminder_notification_scheduler.dart';

/// Records OS notification calls for tests.
class FakeReminderNotificationScheduler
    implements ReminderNotificationScheduler {
  bool enabled;
  bool? requestResult;

  int initializeCalls = 0;
  int requestPermissionCalls = 0;
  final List<ReleaseReminder> scheduledReminders = [];
  final List<int> cancelledIds = [];

  FakeReminderNotificationScheduler({
    this.enabled = true,
    this.requestResult,
  });

  @override
  Future<void> initialize({
    void Function(String? payload)? onNotificationTap,
  }) async {
    initializeCalls++;
  }

  @override
  Future<bool> areNotificationsEnabled() async => enabled;

  @override
  Future<bool?> requestNotificationPermission() async {
    requestPermissionCalls++;
    final result = requestResult ?? enabled;
    enabled = result;
    return result;
  }

  @override
  Future<void> scheduleReminder(ReleaseReminder reminder) async {
    scheduledReminders.add(reminder);
  }

  @override
  Future<void> cancelReminder(int notificationId) async {
    cancelledIds.add(notificationId);
  }
}
