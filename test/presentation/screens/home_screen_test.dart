import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';
import 'package:nimeva/main.dart';
import 'package:nimeva/presentation/screens/anime_detail_screen.dart';
import 'package:nimeva/presentation/screens/anime_watch_screen.dart';
import 'package:nimeva/presentation/screens/home_screen.dart';
import 'package:nimeva/presentation/widgets/anime_grid_card.dart';
import 'package:nimeva/presentation/widgets/custom_bottom_nav.dart';
import 'package:nimeva/presentation/widgets/empty_continue_watching.dart';
import 'package:nimeva/presentation/widgets/home_header.dart';
import 'package:nimeva/presentation/widgets/spotlight_carousel.dart';
import 'package:nimeva/data/services/release_notification_repository.dart';
import '../../helpers/fake_reminder_notification_scheduler.dart';
import '../../helpers/fake_video_player_platform.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    VideoPlayerPlatform.instance = FakeVideoPlayerPlatform();
  });
  group('HomeScreen & NimevaApp Integration Tests', () {
    testWidgets(
        'NimevaApp initializes and renders HomeScreen with all core components',
        (tester) async {
      await tester.pumpWidget(const NimevaApp());
      await tester.pumpAndSettle();

      // Verify HomeScreen is present
      expect(find.byType(HomeScreen), findsOneWidget);

      // Verify Header and user profile elements
      expect(find.byType(HomeHeader), findsOneWidget);
      expect(find.text('dikzzz'), findsOneWidget);
      expect(find.text('D'), findsOneWidget);

      // Verify Spotlight Carousel and first popular anime item (2026 Popular Anime)
      expect(find.byType(SpotlightCarousel), findsOneWidget);
      expect(find.textContaining('Solo Leveling'), findsAtLeastNWidgets(1));
      expect(find.text('Tonton Sekarang'), findsOneWidget);
      expect(find.byIcon(Icons.add_rounded), findsOneWidget);

      // Verify Continue Watching empty state
      expect(find.byType(EmptyContinueWatching), findsOneWidget);
      expect(find.text('Continue watching'), findsOneWidget);
      expect(find.text('Anime Tamat'), findsOneWidget);
      expect(find.text('Tidak ada riwayat tonton saat ini.'), findsOneWidget);

      // Verify CustomBottomNavBar and all 5 tabs
      expect(find.byType(CustomBottomNavBar), findsOneWidget);
      expect(find.text('Beranda'), findsOneWidget);
      expect(find.text('Jelajahi'), findsOneWidget);
      expect(find.text('Jadwal'), findsOneWidget);
      expect(find.text('Daftarku'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);
    });

    testWidgets('tapping navigation tabs updates the active selected index',
        (tester) async {
      await tester.pumpWidget(const NimevaApp());
      await tester.pumpAndSettle();

      final navBarFinder = find.byType(CustomBottomNavBar);
      expect(navBarFinder, findsOneWidget);

      CustomBottomNavBar navBar =
          tester.widget<CustomBottomNavBar>(navBarFinder);
      expect(navBar.currentIndex, equals(0));

      // Tap Jelajahi tab (index 1)
      await tester.tap(find.text('Jelajahi'));
      await tester.pumpAndSettle();

      navBar = tester.widget<CustomBottomNavBar>(navBarFinder);
      expect(navBar.currentIndex, equals(1));

      // Tap Jadwal tab (index 2)
      await tester.tap(find.text('Jadwal'));
      await tester.pumpAndSettle();

      navBar = tester.widget<CustomBottomNavBar>(navBarFinder);
      expect(navBar.currentIndex, equals(2));

      // Tap Daftarku tab (index 3)
      await tester.tap(find.text('Daftarku'));
      await tester.pumpAndSettle();

      navBar = tester.widget<CustomBottomNavBar>(navBarFinder);
      expect(navBar.currentIndex, equals(3));

      // Tap Profile tab (index 4)
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();

      navBar = tester.widget<CustomBottomNavBar>(navBarFinder);
      expect(navBar.currentIndex, equals(4));

      // Tap Beranda tab (index 0)
      await tester.tap(find.text('Beranda'));
      await tester.pumpAndSettle();

      navBar = tester.widget<CustomBottomNavBar>(navBarFinder);
      expect(navBar.currentIndex, equals(0));
    });

    testWidgets(
        'HomeScreen body is scrollable and displays content without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const NimevaApp());
      await tester.pumpAndSettle();

      // Verify SingleChildScrollView exists
      expect(find.byKey(const Key('home_screen_scroll_view')), findsOneWidget);

      // Scroll down
      await tester.drag(find.byKey(const Key('home_screen_scroll_view')),
          const Offset(0, -300));
      await tester.pumpAndSettle();

      // EmptyContinueWatching should remain visible/accessible
      expect(find.byType(EmptyContinueWatching), findsOneWidget);
      expect(find.text('Tidak ada riwayat tonton saat ini.'), findsOneWidget);
    });

    testWidgets(
        'tapping Explore tab transitions view to ExploreScreen with 2-column grid',
        (tester) async {
      await tester.pumpWidget(const NimevaApp());
      await tester.pumpAndSettle();

      // Initially on Home
      expect(find.text('dikzzz'), findsOneWidget);
      expect(find.text('Jelajah'), findsNothing);

      // Tap Explore
      await tester.tap(find.text('Jelajahi'));
      await tester.pumpAndSettle();

      // Now ExploreScreen is rendered with anime cards
      expect(find.text('Jelajah'), findsOneWidget);
      expect(find.text('Temukan anime favoritmu'), findsOneWidget);
      expect(find.byType(AnimeGridCard), findsWidgets);

      // Tap Home again
      await tester.tap(find.text('Beranda'));
      await tester.pumpAndSettle();

      expect(find.text('dikzzz'), findsOneWidget);
      expect(find.text('Jelajah'), findsNothing);
    });

    testWidgets(
        'tapping Tonton Sekarang in SpotlightCarousel navigates to Detail and then Watch Screen',
        (tester) async {
      tester.view.physicalSize = const Size(400, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const NimevaApp());
      await tester.pumpAndSettle();

      // Tap "Tonton Sekarang" in SpotlightCarousel
      expect(find.text('Tonton Sekarang'), findsOneWidget);
      await tester.tap(find.text('Tonton Sekarang'));
      await tester.pumpAndSettle();

      // Should be on AnimeDetailScreen
      expect(find.byType(AnimeDetailScreen), findsOneWidget);

      // Now tap "Mulai Nonton" in AnimeDetailScreen
      expect(find.text('Mulai Nonton'), findsOneWidget);
      await tester.tap(find.text('Mulai Nonton'));
      await tester.pumpAndSettle();

      // Should now be on AnimeWatchScreen
      expect(find.byType(AnimeWatchScreen), findsOneWidget);
      expect(find.byKey(const Key('video_play_pause_button')), findsOneWidget);
    });

    testWidgets('first launch permission prompt requests permission on accept',
        (tester) async {
      final scheduler = FakeReminderNotificationScheduler(
        enabled: false,
        requestResult: true,
      );
      final repo = ReleaseNotificationRepository(
        disablePersistence: true,
        scheduler: scheduler,
      );
      await repo.init();

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            notificationRepository: repo,
            enableFirstLaunchNotificationPrompt: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('notification_permission_dialog')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const Key('notification_permission_allow_button')),
      );
      await tester.pumpAndSettle();

      expect(scheduler.requestPermissionCalls, equals(1));
      expect(repo.isPermissionGranted, isTrue);
      expect(repo.hasPromptedForPermission, isTrue);
    });

    testWidgets(
        'home bell has no blue badge when there are no unread notifications',
        (tester) async {
      final repo = ReleaseNotificationRepository(
        disablePersistence: true,
        scheduler: FakeReminderNotificationScheduler(enabled: true),
      );
      await repo.init();

      await tester.pumpWidget(
        MaterialApp(home: HomeScreen(notificationRepository: repo)),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('notification_badge')), findsNothing);

      // Tapping the bell opens the notifications screen.
      await tester.tap(find.byIcon(Icons.notifications_outlined));
      await tester.pumpAndSettle();

      expect(
          find.byKey(const Key('notifications_empty_state')), findsOneWidget);
    });
  });
}
