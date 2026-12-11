import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nimeva/core/theme/app_theme.dart';
import 'package:nimeva/data/models/anime_item.dart';
import 'package:nimeva/presentation/widgets/completed_anime_section.dart';
import 'package:nimeva/presentation/widgets/playable_anime_section.dart';

AnimeItem _anime({
  required String id,
  required String title,
  bool hasVideoAvailable = true,
}) {
  return AnimeItem(
    id: id,
    title: title,
    japaneseTitle: title,
    rating: 8.5,
    releaseYear: 2024,
    genres: const ['Action'],
    description: 'Poster subtitle test.',
    posterUrl: 'https://example.com/poster.jpg',
    backdropUrl: 'https://example.com/backdrop.jpg',
    episodeInfo: 'SUB · 11 EP',
    statusLabel: 'Tamat',
    aniListId: int.tryParse(id) ?? 0,
    hasVideoAvailable: hasVideoAvailable,
  );
}

Widget _wrap(Widget child, {double width = 110}) {
  return MaterialApp(
    theme: AppTheme.darkTheme,
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: width,
          height: width / 0.54,
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'CompletedAnimeCard shows Subtitle Indonesia in Video Tersedia context',
    (tester) async {
      final anime = _anime(id: '142329', title: 'Demon Slayer Season 2');

      await tester.pumpWidget(
        _wrap(
          CompletedAnimeCard(
            anime: anime,
            onTap: () {},
            showSubtitleBadge: true,
          ),
        ),
      );

      expect(find.text('Subtitle Indonesia'), findsOneWidget);
      expect(find.text('11 EP'), findsOneWidget);
      expect(find.byIcon(Icons.subtitles_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'CompletedAnimeCard shows Subtitle Inggris for English-default titles',
    (tester) async {
      final anime = _anime(id: '16498', title: 'Attack on Titan');

      await tester.pumpWidget(
        _wrap(
          CompletedAnimeCard(
            anime: anime,
            onTap: () {},
            showSubtitleBadge: true,
          ),
        ),
      );

      expect(find.text('Subtitle Inggris'), findsOneWidget);
      expect(find.text('Subtitle Indonesia'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'CompletedAnimeCard hides subtitle label outside Video Tersedia context',
    (tester) async {
      final anime = _anime(id: '142329', title: 'Demon Slayer Season 2');

      await tester.pumpWidget(
        _wrap(CompletedAnimeCard(anime: anime, onTap: () {})),
      );

      expect(find.text('Subtitle Indonesia'), findsNothing);
      expect(find.text('Subtitle Inggris'), findsNothing);
      expect(find.byIcon(Icons.subtitles_rounded), findsNothing);
    },
  );

  testWidgets(
    'CompletedAnimeCard hides subtitle label when no video is available',
    (tester) async {
      final anime = _anime(
        id: '142329',
        title: 'Demon Slayer Season 2',
        hasVideoAvailable: false,
      );

      await tester.pumpWidget(
        _wrap(
          CompletedAnimeCard(
            anime: anime,
            onTap: () {},
            showSubtitleBadge: true,
          ),
        ),
      );

      expect(find.text('Subtitle Indonesia'), findsNothing);
      expect(find.text('Subtitle Inggris'), findsNothing);
    },
  );

  testWidgets('CompletedAnimeCard subtitle pill fits a narrow poster', (
    tester,
  ) async {
    final anime = _anime(id: '142329', title: 'Demon Slayer Season 2');

    await tester.pumpWidget(
      _wrap(
        CompletedAnimeCard(
          anime: anime,
          onTap: () {},
          showSubtitleBadge: true,
        ),
        width: 92,
      ),
    );

    expect(find.text('Subtitle Indonesia'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('PlayableAnimeSection shows per-anime subtitle labels', (
    tester,
  ) async {
    final items = [
      _anime(id: '142329', title: 'Demon Slayer Season 2'),
      _anime(id: '16498', title: 'Attack on Titan'),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: PlayableAnimeSection(
              items: items,
              onAnimeTap: (_) {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('Video Tersedia'), findsOneWidget);
    expect(find.text('Subtitle Indonesia'), findsOneWidget);
    expect(find.text('Subtitle Inggris'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
