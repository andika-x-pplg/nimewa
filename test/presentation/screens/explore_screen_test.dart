import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nimeva/core/theme/app_theme.dart';
import 'package:nimeva/presentation/screens/explore_screen.dart';
import 'package:nimeva/presentation/widgets/anime_grid_card.dart';

void main() {
  testWidgets(
      'ExploreScreen renders header, search, filter tabs, genre chips, and 6 anime cards',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const Scaffold(
          body: ExploreScreen(),
        ),
      ),
    );

    // Verify Header
    expect(find.text('Jelajah'), findsOneWidget);
    expect(find.text('Temukan anime favoritmu'), findsOneWidget);

    // Verify Search Bar
    expect(find.text('Cari nama anime'), findsOneWidget);
    expect(find.byIcon(Icons.search_rounded), findsOneWidget);
    expect(find.byIcon(Icons.tune_rounded), findsOneWidget);

    // Verify Filter Tabs
    expect(find.text('Popular'), findsOneWidget);
    expect(find.text('Latest'), findsOneWidget);
    expect(find.text('Top rated'), findsOneWidget);

    // Verify Genre Chips
    expect(find.text('Semua'), findsOneWidget);
    expect(find.text('Action'), findsOneWidget);
    expect(find.text('Romance'), findsOneWidget);

    // Default section title before searching
    expect(find.text('Popular Saat Ini'), findsOneWidget);
    expect(find.text('Hasil Pencarian'), findsNothing);

    // Verify multiple anime cards are displayed from API/catalog (more than 6, unlimited)
    expect(find.byType(AnimeGridCard), findsWidgets);
    // Verify "6 anime" or counter label is completely removed
    expect(find.text('6 anime'), findsNothing);

    // Tap "Latest" tab and verify dynamic content switch
    await tester.tap(find.text('Latest'));
    await tester.pumpAndSettle();

    expect(find.byType(AnimeGridCard), findsWidgets);
    expect(find.text('Dan Da Dan Season 1'), findsOneWidget);

    // Tap "Romance" genre chip and verify dynamic content switch
    await tester.tap(find.text('Romance'));
    await tester.pumpAndSettle();

    expect(find.byType(AnimeGridCard), findsWidgets);
    expect(find.text('Kimi no Na wa (Your Name)'), findsOneWidget);

    // Search query dynamically filters list
    await tester.enterText(find.byType(TextField), 'Kimi no Na wa');
    await tester.pumpAndSettle();

    expect(find.text('Kimi no Na wa (Your Name)'), findsOneWidget);

    // While searching, the section title switches to the search-results
    // title (the default "Popular Saat Ini" is unchanged when not searching)
    // and a result count is shown.
    expect(find.text('Hasil Pencarian'), findsOneWidget);
    expect(find.text('Popular Saat Ini'), findsNothing);
    expect(
      find.byKey(const Key('explore_search_result_count')),
      findsOneWidget,
    );

    // Search by initials (e.g. 'tr' matches Tokyo Revengers)
    await tester.enterText(find.byType(TextField), 'tr');
    await tester.pumpAndSettle();

    expect(find.text('Tokyo Revengers: Tenjiku Arc'), findsOneWidget);

    // Search query with no match shows empty state gracefully
    await tester.enterText(find.byType(TextField), 'xyznonexistentanime');
    await tester.pumpAndSettle();

    expect(find.text('Tidak ada anime yang cocok.'), findsOneWidget);
    expect(find.byIcon(Icons.search_off_rounded), findsOneWidget);
    expect(find.text('Hasil Pencarian'), findsOneWidget);

    // Clearing the query restores the default section title.
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();

    expect(find.text('Popular Saat Ini'), findsOneWidget);
    expect(find.text('Hasil Pencarian'), findsNothing);
  });

  testWidgets(
      'section title switches to Hasil Pencarian while searching and back when cleared',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: ExploreScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Popular Saat Ini'), findsOneWidget);
    expect(find.text('Hasil Pencarian'), findsNothing);

    await tester.enterText(find.byType(TextField), 'attack');
    await tester.pump();

    expect(find.text('Hasil Pencarian'), findsOneWidget);
    expect(find.text('Popular Saat Ini'), findsNothing);

    // Let the debounce + remote search attempt finish (offline-safe).
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '');
    await tester.pump();

    expect(find.text('Popular Saat Ini'), findsOneWidget);
    expect(find.text('Hasil Pencarian'), findsNothing);

    await tester.pumpAndSettle();
  });

  testWidgets(
      'switching filter tab or genre clears search text and retitles section',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: ExploreScreen()),
      ),
    );
    await tester.pumpAndSettle();

    TextField searchField() => tester.widget<TextField>(find.byType(TextField));

    // Search first: title becomes Hasil Pencarian.
    await tester.enterText(find.byType(TextField), 'attack');
    await tester.pump();
    expect(find.text('Hasil Pencarian'), findsOneWidget);
    expect(searchField().controller!.text, equals('attack'));

    // Switch to Latest: search auto-clears, title follows the tab.
    await tester.tap(find.text('Latest'));
    await tester.pumpAndSettle();

    expect(searchField().controller!.text, isEmpty);
    expect(find.text('Anime Terbaru'), findsOneWidget);
    expect(find.text('Hasil Pencarian'), findsNothing);

    // Search again, then switch genre: clears again, title follows genre.
    await tester.enterText(find.byType(TextField), 'attack');
    await tester.pump();
    expect(find.text('Hasil Pencarian'), findsOneWidget);

    await tester.ensureVisible(find.text('Action'));
    await tester.tap(find.text('Action'));
    await tester.pumpAndSettle();

    expect(searchField().controller!.text, isEmpty);
    expect(find.text('Genre: Action'), findsOneWidget);
    expect(find.text('Hasil Pencarian'), findsNothing);

    // Search again, then tap Semua genre: back to the active filter title.
    await tester.enterText(find.byType(TextField), 'attack');
    await tester.pump();
    expect(find.text('Hasil Pencarian'), findsOneWidget);

    final semuaChip = find.ancestor(
      of: find.text('Semua'),
      matching: find.byType(InkWell),
    );
    await tester.ensureVisible(semuaChip.first);
    await tester.tap(semuaChip.first);
    await tester.pumpAndSettle();

    expect(searchField().controller!.text, isEmpty);
    expect(find.text('Anime Terbaru'), findsOneWidget);
    expect(find.text('Hasil Pencarian'), findsNothing);

    // Search again, then switch to Top rated: title follows the tab.
    await tester.enterText(find.byType(TextField), 'attack');
    await tester.pump();
    expect(find.text('Hasil Pencarian'), findsOneWidget);

    await tester.ensureVisible(find.text('Top rated'));
    await tester.tap(find.text('Top rated'));
    await tester.pumpAndSettle();

    expect(searchField().controller!.text, isEmpty);
    expect(find.text('Rating Tertinggi'), findsOneWidget);
    expect(find.text('Hasil Pencarian'), findsNothing);
  });
}
