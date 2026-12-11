import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nimeva/data/models/anime_detail.dart';
import 'package:nimeva/data/models/episode_item.dart';
import 'package:nimeva/data/services/user_profile_repository.dart';

void main() {
  AnimeDetail makeDetail({String id = '154587', String title = 'Frieren'}) {
    return AnimeDetail(
      id: id,
      aniListId: 154587,
      title: title,
      japaneseTitle: '葬送のフリーレン',
      synopsis: 'Journey.',
      rating: 9.1,
      releaseYear: 2023,
      status: 'Completed',
      genres: const ['Adventure'],
      studio: 'Madhouse',
      posterUrl: '',
      backdropUrl: '',
      totalEpisodes: 28,
      hasVideoAvailable: true,
      episodes: const [
        EpisodeItem(
          id: 'ep-1',
          episodeNumber: 1,
          title: 'Episode 1',
          releaseDate: '2023',
          streamUrl: '',
        ),
      ],
    );
  }

  group('UserProfileRepository', () {
    test('updates username and derives uppercase initial', () async {
      final repo = UserProfileRepository(disablePersistence: true);
      await repo.init();
      expect(repo.username, equals('dikzzz'));
      expect(repo.initial, equals('D'));

      await repo.updateUsername('budi santoso');
      expect(repo.username, equals('budi santoso'));
      expect(repo.initial, equals('B'));
    });

    test(
        'records watch history with exact position and formats MM:SS / HH:MM:SS',
        () async {
      final repo = UserProfileRepository(disablePersistence: true);
      await repo.init();
      final detail = makeDetail();

      await repo.recordWatchHistory(
        detail: detail,
        episodeNumber: 3,
        episodeTitle: 'Episode 3',
        positionSeconds: 3725, // 1:02:05
        durationSeconds: 5400,
      );

      expect(repo.watchHistory.length, equals(1));
      final entry = repo.watchHistory.first;
      expect(entry.formattedPosition, equals('1:02:05'));
      expect(
        repo.getSavedPosition(detail.id, 3,
            aniListId: 154587, title: detail.title),
        equals(const Duration(seconds: 3725)),
      );
      expect(
        repo.getSavedPosition(detail.id, 2,
            aniListId: 154587, title: detail.title),
        isNull,
      );
    });

    test('membership duration uses largest floored unit', () async {
      var now = DateTime(2026, 1, 1, 0, 0, 0);
      final repo = UserProfileRepository(
        disablePersistence: true,
        clock: () => now,
      );
      await repo.init();

      void expectMembership(int value, String unit) {
        expect(repo.membershipValue, equals(value), reason: 'at $now');
        expect(repo.membershipUnit, equals(unit), reason: 'at $now');
      }

      now = now.add(const Duration(seconds: 1));
      expectMembership(1, 'Detik');

      now = now.add(const Duration(seconds: 89)); // 90s total
      expectMembership(1, 'Menit');

      now = now.add(const Duration(minutes: 89)); // 90m total
      expectMembership(1, 'Jam');

      now = now.add(const Duration(hours: 22, minutes: 30)); // 24h total
      expectMembership(1, 'Hari');

      now = now.add(const Duration(hours: 10)); // 1d 10h total
      expectMembership(1, 'Hari');

      now = now.add(const Duration(hours: 14)); // 48h total
      expectMembership(2, 'Hari');

      now = now.add(const Duration(days: 63)); // 65d total
      expectMembership(2, 'Bulan');

      now = now.add(const Duration(days: 735)); // 800d total
      expectMembership(2, 'Tahun');
    });

    test(
        'old economy save (exp 2500, no version) resets EXP to level 1 on load',
        () async {
      final tempDir =
          await Directory.systemTemp.createTemp('nimeva_exp_reset_');
      addTearDown(() {
        try {
          if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
        } catch (_) {}
      });
      final file = File('${tempDir.path}/profile.json');
      await file.writeAsString(
        '{"username":"dikzzz","joinedAt":"2026-01-01T00:00:00.000",'
        '"exp":2500,"history":[],"episodePositions":{}}',
      );

      final repo = UserProfileRepository(storageFile: file);
      await repo.init();

      expect(repo.exp, equals(0));
      expect(repo.level, equals(1));
      expect(repo.currentLevelExp, equals(0));
      expect(repo.expWasResetByMigration, isTrue);

      // The reset is persisted as v2, so new EXP survives the next reload
      // and is not reset again.
      await repo.addWatchExp(watchedSeconds: 0, bonusExp: 25);
      final reloaded = UserProfileRepository(storageFile: file);
      await reloaded.init();
      expect(reloaded.exp, equals(25));
      expect(reloaded.expWasResetByMigration, isFalse);
    });

    test('addWatchExp awards 1 point per watched second at tier 1', () async {
      final repo = UserProfileRepository(disablePersistence: true);
      await repo.init();

      final earned = await repo.addWatchExp(watchedSeconds: 10);

      expect(earned, equals(10));
      expect(repo.exp, equals(10));
      expect(repo.level, equals(1));
    });

    test('persists profile and watch history to JSON and reloads', () async {
      final tempDir =
          await Directory.systemTemp.createTemp('nimeva_profile_test_');
      addTearDown(() => tempDir.deleteSync(recursive: true));
      final file = File('${tempDir.path}/profile.json');

      final repo1 = UserProfileRepository(storageFile: file);
      await repo1.init();
      await repo1.updateUsername('NimevaUser');
      await repo1.recordWatchHistory(
        detail: makeDetail(),
        episodeNumber: 2,
        episodeTitle: 'Episode 2',
        positionSeconds: 185,
        durationSeconds: 1440,
      );

      final repo2 = UserProfileRepository(storageFile: file);
      await repo2.init();
      expect(repo2.username, equals('NimevaUser'));
      expect(repo2.initial, equals('N'));
      expect(repo2.watchHistory.length, equals(1));
      expect(repo2.watchHistory.first.positionSeconds, equals(185));
    });
  });
}
