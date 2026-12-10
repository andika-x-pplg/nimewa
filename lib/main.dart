import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'data/services/local_notification_service.dart';
import 'data/services/release_notification_repository.dart';
import 'presentation/screens/anime_detail_screen.dart';
import 'presentation/screens/splash_launch_screen.dart';

/// Global navigator key so OS notification taps can navigate to an anime
/// detail page even when the app was launched from the notification.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final notificationRepo = ReleaseNotificationRepository.instance;
  await notificationRepo.init();
  final notificationService = LocalNotificationService();
  await notificationService.initialize(
    onNotificationTap: (payload) {
      final mediaId = int.tryParse(payload ?? '');
      final context = navigatorKey.currentContext;
      if (mediaId == null || context == null) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => AnimeDetailScreen(animeId: mediaId.toString()),
        ),
      );
    },
  );
  await notificationRepo.refreshPermissionStatus();
  notificationRepo.evaluateDueReminders();

  runApp(const NimevaApp());
}

/// Root widget for the Nimeva anime streaming application.
/// Configured with Obsidian & Crimson dark theme.
class NimevaApp extends StatelessWidget {
  const NimevaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Nimeva',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const SplashLaunchScreen(),
    );
  }
}
