import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nimeva/data/models/schedule_entry.dart';
import 'package:nimeva/data/services/release_notification_repository.dart';
import '../helpers/fake_reminder_notification_scheduler.dart';

void main() {
  group('ReleaseNotificationRepository', () {
    ScheduleEntry entryAt(DateTime airingAt) {
      return ScheduleEntry(
        scheduleId: 21,
        mediaId: 1003,
        title: 'Solo Leveling',
        episodeNumber: 9,
        airingAt: airingAt,
      );
    }

    test('addReminder schedules OS notification for future episode', () async {
      final scheduler = FakeReminderNotificationScheduler(enabled: true);
      var now = DateTime(2026, 11, 25, 7, 0);
      final repo = ReleaseNotificationRepository(
        disablePersistence: true,
        scheduler: scheduler,
        clock: () => now,
      );
      await repo.init();
      await repo.refreshPermissionStatus();

      await repo.addReminder(entryAt(DateTime(2026, 11, 25, 19, 30)));

      expect(repo.reminders.length, equals(1));
      expect(repo.reminders.first.title, equals('Solo Leveling'));
      expect(scheduler.scheduledReminders.length, equals(1));
      expect(repo.notifications, isEmpty);
    });

    test('evaluateDueReminders converts aired reminder to unread inbox item',
        () async {
      final scheduler = FakeReminderNotificationScheduler(enabled: true);
      var now = DateTime(2026, 11, 25, 7, 0);
      final repo = ReleaseNotificationRepository(
        disablePersistence: true,
        scheduler: scheduler,
        clock: () => now,
      );
      await repo.init();
      await repo.refreshPermissionStatus();
      await repo.addReminder(entryAt(DateTime(2026, 11, 25, 19, 30)));

      now = DateTime(2026, 11, 25, 20, 0);
      final delivered = repo.evaluateDueReminders();

      expect(delivered, equals(1));
      expect(repo.reminders, isEmpty);
      expect(repo.notifications.length, equals(1));
      expect(repo.notifications.first.title, equals('Solo Leveling'));
      expect(repo.notifications.first.episodeNumber, equals(9));
      expect(repo.hasUnread, isTrue);
      expect(repo.unreadCount, equals(1));

      await repo.markAllRead();
      expect(repo.hasUnread, isFalse);
      expect(repo.unreadCount, equals(0));
    });

    test(
        'addReminder for already aired episode delivers inbox item immediately',
        () async {
      final scheduler = FakeReminderNotificationScheduler(enabled: true);
      final now = DateTime(2026, 11, 25, 20, 0);
      final repo = ReleaseNotificationRepository(
        disablePersistence: true,
        scheduler: scheduler,
        clock: () => now,
      );
      await repo.init();

      await repo.addReminder(entryAt(DateTime(2026, 11, 25, 19, 30)));

      expect(repo.reminders, isEmpty);
      expect(repo.notifications.length, equals(1));
      expect(scheduler.scheduledReminders, isEmpty);
    });

    test('removeReminder cancels the scheduled OS notification', () async {
      final scheduler = FakeReminderNotificationScheduler(enabled: true);
      final now = DateTime(2026, 11, 25, 7, 0);
      final repo = ReleaseNotificationRepository(
        disablePersistence: true,
        scheduler: scheduler,
        clock: () => now,
      );
      await repo.init();
      await repo.refreshPermissionStatus();
      await repo.addReminder(entryAt(DateTime(2026, 11, 25, 19, 30)));
      final notificationId = repo.reminders.first.notificationId;

      await repo.removeReminder('21:1003');

      expect(repo.reminders, isEmpty);
      expect(scheduler.cancelledIds, contains(notificationId));
    });

    test('requestPermission updates granted state and prompt flag', () async {
      final scheduler = FakeReminderNotificationScheduler(
        enabled: false,
        requestResult: true,
      );
      final repo = ReleaseNotificationRepository(
        disablePersistence: true,
        scheduler: scheduler,
      );
      await repo.init();

      expect(repo.hasPromptedForPermission, isFalse);
      final granted = await repo.requestPermission();

      expect(granted, isTrue);
      expect(repo.isPermissionGranted, isTrue);
      expect(repo.hasPromptedForPermission, isTrue);
      expect(scheduler.requestPermissionCalls, equals(1));
    });

    test('reminders and inbox persist to storage file', () async {
      final dir = Directory.systemTemp.createTempSync('nimeva_notif_test');
      addTearDown(() {
        try {
          if (dir.existsSync()) dir.deleteSync(recursive: true);
        } catch (_) {
          // Temp cleanup is best-effort on Windows (file may still flush).
        }
      });
      final file = File('${dir.path}/notifications.json');
      var now = DateTime(2026, 11, 25, 7, 0);

      final first = ReleaseNotificationRepository(
        storageFile: file,
        scheduler: FakeReminderNotificationScheduler(enabled: true),
        clock: () => now,
      );
      await first.init();
      await first.refreshPermissionStatus();
      await first.addReminder(entryAt(DateTime(2026, 11, 25, 19, 30)));

      now = DateTime(2026, 11, 25, 21, 0);
      final second = ReleaseNotificationRepository(
        storageFile: file,
        scheduler: FakeReminderNotificationScheduler(enabled: true),
        clock: () => now,
      );
      await second.init();

      expect(second.reminders, isEmpty);
      expect(second.notifications.length, equals(1));
      expect(second.hasUnread, isTrue);
    });
  });
}
