import 'package:flutter_test/flutter_test.dart';
import 'package:nimeva/data/services/anilist_api_client.dart';
import 'package:nimeva/data/services/anime_stream_resolver.dart';

void main() {
  group('DefaultSubtitleLanguage labels', () {
    test('uses full poster labels in Indonesian', () {
      expect(
        DefaultSubtitleLanguage.indonesian.label,
        'Subtitle Indonesia',
      );
      expect(DefaultSubtitleLanguage.english.label, 'Subtitle Inggris');
    });
  });

  group('AnimeStreamResolver.defaultSubtitleLanguageFor', () {
    test('returns Indonesian for explicit Sub Indo titles', () {
      expect(
        AnimeStreamResolver.defaultSubtitleLanguageFor(
          '142329',
          'Demon Slayer Season 2',
        ),
        DefaultSubtitleLanguage.indonesian,
      );
      expect(
        AnimeStreamResolver.defaultSubtitleLanguageFor(
          '129874',
          'Demon Slayer: Mugen Ressha-hen',
        ),
        DefaultSubtitleLanguage.indonesian,
      );
      expect(
        AnimeStreamResolver.defaultSubtitleLanguageFor(
          '153518',
          'Delicious in Dungeon',
        ),
        DefaultSubtitleLanguage.indonesian,
      );
      expect(
        AnimeStreamResolver.defaultSubtitleLanguageFor(
          '20754',
          'School-Live!',
        ),
        DefaultSubtitleLanguage.indonesian,
      );
    });

    test('returns Indonesian for multi-sub titles per Sub Indo priority', () {
      expect(
        AnimeStreamResolver.defaultSubtitleLanguageFor(
          '101922',
          'Demon Slayer',
        ),
        DefaultSubtitleLanguage.indonesian,
      );
      expect(
        AnimeStreamResolver.defaultSubtitleLanguageFor(
          '21087',
          'One Punch Man',
        ),
        DefaultSubtitleLanguage.indonesian,
      );
      expect(
        AnimeStreamResolver.defaultSubtitleLanguageFor(
          '151807',
          'Solo Leveling',
        ),
        DefaultSubtitleLanguage.indonesian,
      );
      expect(
        AnimeStreamResolver.defaultSubtitleLanguageFor(
          '163539',
          'Tokyo Revengers Season 3',
        ),
        DefaultSubtitleLanguage.indonesian,
      );
    });

    test('returns English for explicit English subtitle titles', () {
      expect(
        AnimeStreamResolver.defaultSubtitleLanguageFor(
          '16498',
          'Attack on Titan',
        ),
        DefaultSubtitleLanguage.english,
      );
      expect(
        AnimeStreamResolver.defaultSubtitleLanguageFor('1535', 'Death Note'),
        DefaultSubtitleLanguage.english,
      );
      expect(
        AnimeStreamResolver.defaultSubtitleLanguageFor(
          '199',
          'Spirited Away',
        ),
        DefaultSubtitleLanguage.english,
      );
    });

    test('returns English for titles resolved through owner/spec evidence', () {
      // Owner episode title explicitly says "Eng Sub".
      expect(
        AnimeStreamResolver.defaultSubtitleLanguageFor(
          '131573',
          'Jujutsu Kaisen 0',
        ),
        DefaultSubtitleLanguage.english,
      );
      expect(
        AnimeStreamResolver.defaultSubtitleLanguageFor(
          '120120',
          'Tokyo Revengers',
        ),
        DefaultSubtitleLanguage.english,
      );
      expect(
        AnimeStreamResolver.defaultSubtitleLanguageFor(
          '127720',
          'Chainsaw Man',
        ),
        DefaultSubtitleLanguage.english,
      );
      // Jujutsu Kaisen S1 is flagged unavailable by the resolver, but its
      // registered owner source (KaNNa) is English-subbed per spec.
      expect(
        AnimeStreamResolver.defaultSubtitleLanguageFor(
          '113415',
          'Jujutsu Kaisen',
        ),
        DefaultSubtitleLanguage.english,
      );
    });

    test('returns null for unavailable or unknown titles', () {
      expect(
        AnimeStreamResolver.defaultSubtitleLanguageFor(
          '145139',
          'Demon Slayer Swordsmith Village Arc',
        ),
        isNull,
        reason: 'Swordsmith Village Arc is unavailable per atomicity',
      );
      expect(
        AnimeStreamResolver.defaultSubtitleLanguageFor(
          '999999',
          'Unknown Title XYZ',
        ),
        isNull,
      );
    });

    test('every playable catalog poster resolves a subtitle language', () {
      final playable = AniListApiClient.cachedTrendingAnime
          .where(
            (item) => item.hasVideoAvailable && item.posterUrl.isNotEmpty,
          )
          .toList();
      expect(playable, isNotEmpty);

      final missing = <String>[];
      for (final item in playable) {
        final language = AnimeStreamResolver.defaultSubtitleLanguageFor(
          item.id,
          item.title,
        );
        if (language == null) {
          missing.add('${item.id} (${item.title})');
        }
      }
      expect(missing, isEmpty, reason: 'Posters without a subtitle label');
    });

    test('resolves slug ids used by catalog items', () {
      expect(
        AnimeStreamResolver.defaultSubtitleLanguageFor(
          'demon-slayer-s2',
          'Demon Slayer Season 2',
        ),
        DefaultSubtitleLanguage.indonesian,
      );
      expect(
        AnimeStreamResolver.defaultSubtitleLanguageFor(
          'attack-on-titan',
          'Attack on Titan',
        ),
        DefaultSubtitleLanguage.english,
      );
    });
  });
}
