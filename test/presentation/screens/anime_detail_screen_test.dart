import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';
import 'package:nimeva/core/theme/app_theme.dart';
import 'package:nimeva/data/models/anime_detail.dart';
import 'package:nimeva/data/models/episode_item.dart';
import 'package:nimeva/data/services/anime_stream_service.dart';
import 'package:nimeva/data/services/user_profile_repository.dart';
import 'package:nimeva/presentation/widgets/episode_progress_border.dart';
import 'package:nimeva/presentation/screens/anime_detail_screen.dart';
import 'package:nimeva/presentation/screens/anime_watch_screen.dart';
import '../../helpers/fake_video_player_platform.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    VideoPlayerPlatform.instance = FakeVideoPlayerPlatform();
  });
  group('AnimeDetailScreen Tests', () {
    testWidgets('renders header, metadata, synopsis, and episode list',
        (tester) async {
      EpisodeItem? selectedEpisode;

      tester.view.physicalSize = const Size(400, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: AnimeDetailScreen(
            animeId: 'solo-leveling-s2',
            onEpisodeTap: (ep) => selectedEpisode = ep,
          ),
        ),
      );

      // Initial pump & settle for async service
      await tester.pumpAndSettle();

      // Verify title and metadata
      expect(find.textContaining('Solo Leveling'), findsWidgets);
      expect(find.text('Mulai Nonton'), findsOneWidget);
      expect(find.text('Sinopsis'), findsOneWidget);
      expect(find.text('Daftar Episode'), findsOneWidget);

      // Tap "Mulai Nonton" button which triggers first episode
      await tester.tap(find.text('Mulai Nonton'));
      await tester.pumpAndSettle();

      expect(selectedEpisode, isNotNull);
      expect(selectedEpisode?.episodeNumber, equals(1));
    });

    testWidgets('tapping Mulai Nonton pushes AnimeWatchScreen with episode 1',
        (tester) async {
      tester.view.physicalSize = const Size(400, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const AnimeDetailScreen(
            animeId: 'solo-leveling-s2',
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Mulai Nonton'), findsOneWidget);
      await tester.tap(find.text('Mulai Nonton'));
      await tester.pumpAndSettle();

      // Verify AnimeWatchScreen is pushed and displaying Ep 1
      expect(find.byType(AnimeWatchScreen), findsOneWidget);
      expect(find.textContaining('Ep 1'), findsWidgets);
    });

    testWidgets(
        'tapping an episode item in list pushes AnimeWatchScreen with selected episode',
        (tester) async {
      tester.view.physicalSize = const Size(400, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const AnimeDetailScreen(
            animeId: 'solo-leveling-s2',
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Scroll to find episode 2
      final ep2Finder = find.textContaining('Episode 2');
      await tester.ensureVisible(ep2Finder);
      await tester.tap(ep2Finder);
      await tester.pumpAndSettle();

      // Verify AnimeWatchScreen is pushed and displaying Ep 2
      expect(find.byType(AnimeWatchScreen), findsOneWidget);
      expect(find.textContaining('Ep 2'), findsWidgets);
    });

    testWidgets(
        'renders franchise relations carousel when relations are present',
        (tester) async {
      tester.view.physicalSize = const Size(400, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const AnimeDetailScreen(
            animeId: 'tokyo-revengers-s3',
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Relasi Franchise'), findsOneWidget);
      expect(find.text('Prequel / Sequel'), findsOneWidget);
      expect(find.text('PREQUEL'), findsWidgets);
      expect(find.text('SEQUEL'), findsWidgets);
    });

    testWidgets(
        'displays Video Belum Tersedia and hides unplayable episodes when hasVideoAvailable is false',
        (tester) async {
      tester.view.physicalSize = const Size(400, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const AnimeDetailScreen(
            animeId: 'unreleased-anime',
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Video Belum Tersedia'), findsOneWidget);
      expect(find.text('Episode video belum tersedia untuk judul ini.'),
          findsOneWidget);
      expect(find.text('Tidak Tersedia'), findsOneWidget);
    });

    testWidgets(
        'episode list shows blue progress border and Diputar badge for watched episode',
        (tester) async {
      tester.view.physicalSize = const Size(400, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final detail = AnimeDetail(
        id: 'solo-leveling',
        title: 'Solo Leveling',
        japaneseTitle: 'Ore dake Level Up na Ken',
        rating: 8.9,
        releaseYear: 2024,
        genres: const ['Action', 'Fantasy'],
        synopsis: 'Sung Jinwoo menjadi Hunter terkuat.',
        posterUrl: 'https://example.com/poster.jpg',
        backdropUrl: 'https://example.com/backdrop.jpg',
        status: 'Ongoing',
        studio: 'A-1 Pictures',
        totalEpisodes: 2,
        episodes: const [
          EpisodeItem(
            id: 'solo-eps-1',
            episodeNumber: 1,
            title: 'Episode 1: Aku Terbiasa',
            releaseDate: '2024-01-01',
            streamUrl: 'https://example.com/1.mp4',
          ),
          EpisodeItem(
            id: 'solo-eps-2',
            episodeNumber: 2,
            title: 'Episode 2: Jika Punya Kesempatan Lain',
            releaseDate: '2024-01-02',
            streamUrl: 'https://example.com/2.mp4',
          ),
        ],
      );

      final profileRepo = UserProfileRepository(disablePersistence: true);
      await profileRepo.init();
      // Episode 1 watched halfway (12:00 of 24:00); episode 2 never watched.
      await profileRepo.recordWatchHistory(
        detail: detail,
        episodeNumber: 1,
        episodeTitle: 'Episode 1: Aku Terbiasa',
        positionSeconds: 720,
        durationSeconds: 1440,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: AnimeDetailScreen(
            animeId: 'solo-leveling',
            service: _FakeDetailService(detail),
            profileRepository: profileRepo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Episode list is below the fold actions; scroll episode 1 into view.
      final ep1Progress = find.byKey(const Key('detail_episode_progress_1'));
      await tester.ensureVisible(ep1Progress);
      await tester.pumpAndSettle();

      expect(find.byType(EpisodeProgressBorder), findsWidgets);
      final border1 = tester.widget<EpisodeProgressBorder>(ep1Progress);
      expect(border1.progress, closeTo(0.5, 0.001));

      final ep2Progress = find.byKey(const Key('detail_episode_progress_2'));
      await tester.ensureVisible(ep2Progress);
      await tester.pumpAndSettle();
      final border2 = tester.widget<EpisodeProgressBorder>(ep2Progress);
      expect(border2.progress, equals(0.0));

      // Watched episode shows the Diputar badge and last-position label.
      expect(find.text('Diputar'), findsOneWidget);
      expect(find.textContaining('Terakhir ditonton 12:00'), findsOneWidget);
    });
  });
}

class _FakeDetailService extends AnimeStreamService {
  final AnimeDetail detail;

  const _FakeDetailService(this.detail);

  @override
  Future<AnimeDetail> getAnimeDetail(String animeId) async {
    return detail;
  }
}
