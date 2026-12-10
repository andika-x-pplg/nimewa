import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nimeva/core/theme/app_theme.dart';
import 'package:nimeva/data/models/anime_detail.dart';
import 'package:nimeva/data/models/anime_external_link.dart';
import 'package:nimeva/data/models/schedule_entry.dart';
import 'package:nimeva/data/services/release_notification_repository.dart';
import 'package:nimeva/presentation/screens/notifications_screen.dart';
import 'package:nimeva/presentation/widgets/schedule_timeline_card.dart';
import '../../helpers/fake_reminder_notification_scheduler.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget wrap(Widget child) {
    return MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(body: child),
    );
  }

  testWidgets('opening screen marks notifications read and lists release',
      (tester) async {
    final now = DateTime(2026, 11, 25, 20, 0);
    final repo = ReleaseNotificationRepository(
      disablePersistence: true,
      scheduler: FakeReminderNotificationScheduler(enabled: true),
      clock: () => now,
    );
    await repo.init();
    await repo.addReminder(
      ScheduleEntry(
        scheduleId: 21,
        mediaId: 1003,
        title: 'Solo Leveling',
        episodeNumber: 9,
        airingAt: DateTime(2026, 11, 25, 19, 30),
      ),
    );
    expect(repo.unreadCount, equals(1));

    await tester.pumpWidget(
      wrap(
        NotificationsScreen(
          notificationRepository: repo,
          nowProvider: () => now,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Total notification count banner is shown at the top.
    expect(
      find.byKey(const Key('notifications_total_count')),
      findsOneWidget,
    );
    expect(find.text('1 notifikasi'), findsOneWidget);

    // Card matches the schedule card: title, episode label, release status.
    expect(find.byType(ScheduleTimelineCard), findsWidgets);
    expect(find.text('Solo Leveling'), findsOneWidget);
    expect(find.textContaining('Episode 9'), findsWidgets);
    expect(find.textContaining('Baru rilis'), findsOneWidget);
    expect(repo.unreadCount, equals(0));
  });

  testWidgets('shows empty state when no notifications or reminders',
      (tester) async {
    final repo = ReleaseNotificationRepository(
      disablePersistence: true,
      scheduler: FakeReminderNotificationScheduler(enabled: true),
    );
    await repo.init();

    await tester.pumpWidget(
      wrap(NotificationsScreen(notificationRepository: repo)),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('notifications_empty_state')), findsOneWidget);
    expect(find.text('Belum ada notifikasi'), findsOneWidget);
  });

  AnimeDetail detailWithLinks(List<AnimeExternalLink> links) {
    return AnimeDetail(
      id: '1003',
      title: 'Solo Leveling',
      japaneseTitle: 'Ore dake Level Up na Ken',
      rating: 8.9,
      releaseYear: 2026,
      genres: const ['Action'],
      synopsis: 'Synopsis',
      posterUrl: '',
      backdropUrl: '',
      status: 'Ongoing',
      studio: 'A-1 Pictures',
      totalEpisodes: 12,
      episodes: const [],
      externalLinks: links,
    );
  }

  testWidgets(
      'tapping a notification shows options sheet; detail button opens detail',
      (tester) async {
    final now = DateTime(2026, 11, 25, 20, 0);
    final repo = ReleaseNotificationRepository(
      disablePersistence: true,
      scheduler: FakeReminderNotificationScheduler(enabled: true),
      clock: () => now,
    );
    await repo.init();
    await repo.addReminder(
      ScheduleEntry(
        scheduleId: 21,
        mediaId: 1003,
        title: 'Solo Leveling',
        episodeNumber: 9,
        airingAt: DateTime(2026, 11, 25, 19, 30),
      ),
    );

    int? openedMediaId;
    await tester.pumpWidget(
      wrap(
        NotificationsScreen(
          notificationRepository: repo,
          onNotificationTap: (mediaId) => openedMediaId = mediaId,
          detailLoader: (_) async => detailWithLinks(const [
            AnimeExternalLink(
              id: 1,
              url: 'https://www.crunchyroll.com/series/solo-leveling',
              site: 'Crunchyroll',
              type: 'STREAMING',
            ),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester
        .tap(find.byKey(const Key('notification_item_release:21:1003')));
    await tester.pumpAndSettle();

    // Options sheet appears with the official-platform button (single link
    // shows the site name, same as the detail screen) and a detail button.
    expect(
      find.byKey(const Key('notification_options_sheet')),
      findsOneWidget,
    );
    expect(find.text('Tonton di Platform Resmi (Crunchyroll)'), findsOneWidget);
    expect(openedMediaId, isNull);

    await tester.tap(find.byKey(const Key('notification_open_detail_button')));
    await tester.pumpAndSettle();

    expect(openedMediaId, equals(1003));
  });

  testWidgets('official button with multiple platforms opens chooser sheet',
      (tester) async {
    final now = DateTime(2026, 11, 25, 20, 0);
    final repo = ReleaseNotificationRepository(
      disablePersistence: true,
      scheduler: FakeReminderNotificationScheduler(enabled: true),
      clock: () => now,
    );
    await repo.init();
    await repo.addReminder(
      ScheduleEntry(
        scheduleId: 21,
        mediaId: 1003,
        title: 'Solo Leveling',
        episodeNumber: 9,
        airingAt: DateTime(2026, 11, 25, 19, 30),
      ),
    );

    await tester.pumpWidget(
      wrap(
        NotificationsScreen(
          notificationRepository: repo,
          detailLoader: (_) async => detailWithLinks(const [
            AnimeExternalLink(
              id: 1,
              url: 'https://www.crunchyroll.com/series/solo-leveling',
              site: 'Crunchyroll',
              type: 'STREAMING',
            ),
            AnimeExternalLink(
              id: 2,
              url: 'https://www.netflix.com/title/solo-leveling',
              site: 'Netflix',
              type: 'STREAMING',
            ),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester
        .tap(find.byKey(const Key('notification_item_release:21:1003')));
    await tester.pumpAndSettle();

    expect(find.text('Tonton di Platform Resmi'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('notification_official_streaming_button')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pilih Platform Streaming Resmi'), findsOneWidget);
    expect(find.text('Crunchyroll'), findsWidgets);
    expect(find.text('Netflix'), findsWidgets);
  });

  testWidgets('official button is disabled when no streaming platform exists',
      (tester) async {
    final now = DateTime(2026, 11, 25, 20, 0);
    final repo = ReleaseNotificationRepository(
      disablePersistence: true,
      scheduler: FakeReminderNotificationScheduler(enabled: true),
      clock: () => now,
    );
    await repo.init();
    await repo.addReminder(
      ScheduleEntry(
        scheduleId: 21,
        mediaId: 1003,
        title: 'Solo Leveling',
        episodeNumber: 9,
        airingAt: DateTime(2026, 11, 25, 19, 30),
      ),
    );

    await tester.pumpWidget(
      wrap(
        NotificationsScreen(
          notificationRepository: repo,
          detailLoader: (_) async => detailWithLinks(const []),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester
        .tap(find.byKey(const Key('notification_item_release:21:1003')));
    await tester.pumpAndSettle();

    expect(find.text('Platform resmi tidak tersedia'), findsOneWidget);
    final button = tester.widget<OutlinedButton>(
      find.byKey(const Key('notification_official_streaming_button')),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('long-press active reminder asks confirmation before deleting',
      (tester) async {
    final now = DateTime(2026, 11, 25, 7, 0);
    final scheduler = FakeReminderNotificationScheduler(enabled: true);
    final repo = ReleaseNotificationRepository(
      disablePersistence: true,
      scheduler: scheduler,
      clock: () => now,
    );
    await repo.init();
    await repo.refreshPermissionStatus();
    await repo.addReminder(
      ScheduleEntry(
        scheduleId: 21,
        mediaId: 1003,
        title: 'Solo Leveling',
        episodeNumber: 9,
        airingAt: DateTime(2026, 11, 25, 19, 30),
      ),
    );
    expect(repo.isReminded('21:1003'), isTrue);

    await tester.pumpWidget(
      wrap(
        NotificationsScreen(
          notificationRepository: repo,
          nowProvider: () => now,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Active reminder renders as a schedule card with an active blue bell.
    expect(find.byType(ScheduleTimelineCard), findsOneWidget);
    expect(find.byIcon(Icons.notifications_active_rounded), findsWidgets);

    // Long-press shows the confirmation dialog naming the anime.
    await tester.longPress(find.byKey(const Key('active_reminder_21:1003')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('delete_notification_confirm_dialog')),
      findsOneWidget,
    );
    expect(
      find.textContaining('Apakah yakin menghapus notifikasi'),
      findsOneWidget,
    );
    expect(find.textContaining('Solo Leveling'), findsWidgets);

    // Batalkan keeps the reminder.
    await tester
        .tap(find.byKey(const Key('delete_notification_cancel_button')));
    await tester.pumpAndSettle();
    expect(repo.isReminded('21:1003'), isTrue);
    expect(repo.reminders.length, equals(1));

    // Long-press again and confirm Hapus: reminder removed, OS
    // notification cancelled, schedule bell state back to normal.
    await tester.longPress(find.byKey(const Key('active_reminder_21:1003')));
    await tester.pumpAndSettle();
    await tester
        .tap(find.byKey(const Key('delete_notification_confirm_button')));
    await tester.pumpAndSettle();

    expect(repo.isReminded('21:1003'), isFalse);
    expect(repo.reminders, isEmpty);
    expect(scheduler.cancelledIds, isNotEmpty);
    expect(find.byKey(const Key('active_reminder_21:1003')), findsNothing);
  });

  testWidgets('long-press inbox notification deletes it after confirmation',
      (tester) async {
    final now = DateTime(2026, 11, 25, 20, 0);
    final repo = ReleaseNotificationRepository(
      disablePersistence: true,
      scheduler: FakeReminderNotificationScheduler(enabled: true),
      clock: () => now,
    );
    await repo.init();
    await repo.addReminder(
      ScheduleEntry(
        scheduleId: 21,
        mediaId: 1003,
        title: 'Solo Leveling',
        episodeNumber: 9,
        airingAt: DateTime(2026, 11, 25, 19, 30),
      ),
    );
    expect(repo.notifications.length, equals(1));

    await tester.pumpWidget(
      wrap(
        NotificationsScreen(
          notificationRepository: repo,
          nowProvider: () => now,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.longPress(
      find.byKey(const Key('notification_item_release:21:1003')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('delete_notification_confirm_dialog')),
      findsOneWidget,
    );

    await tester
        .tap(find.byKey(const Key('delete_notification_confirm_button')));
    await tester.pumpAndSettle();

    expect(repo.notifications, isEmpty);
    expect(
      find.byKey(const Key('notification_item_release:21:1003')),
      findsNothing,
    );
  });
}
