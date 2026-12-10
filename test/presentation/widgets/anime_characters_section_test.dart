import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nimeva/core/theme/app_theme.dart';
import 'package:nimeva/data/models/anime_character_item.dart';
import 'package:nimeva/presentation/widgets/anime_characters_section.dart';

void main() {
  Widget wrap(List<AnimeCharacterItem> characters) {
    return MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: AnimeCharactersSection(characters: characters),
      ),
    );
  }

  testWidgets('renders character name, role label, and voice actor',
      (tester) async {
    await tester.pumpWidget(
      wrap(const [
        AnimeCharacterItem(
          id: 183215,
          name: 'Takemichi Hanagaki',
          imageUrl: '',
          role: 'MAIN',
          voiceActorName: 'Yuki Shin',
        ),
        AnimeCharacterItem(
          id: 120120,
          name: 'Manjirou Sano',
          imageUrl: '',
          role: 'SUPPORTING',
        ),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('anime_characters_section')), findsOneWidget);
    expect(find.text('Karakter'), findsOneWidget);
    expect(find.text('Takemichi Hanagaki'), findsOneWidget);
    expect(find.text('Utama'), findsOneWidget);
    expect(find.text('Yuki Shin'), findsOneWidget);
    expect(find.text('Manjirou Sano'), findsOneWidget);
    expect(find.text('Pendukung'), findsOneWidget);
    expect(find.byKey(const ValueKey('character_card_183215')), findsOneWidget);
  });

  testWidgets('renders nothing when characters list is empty', (tester) async {
    await tester.pumpWidget(wrap(const []));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('anime_characters_section')), findsNothing);
    expect(find.text('Karakter'), findsNothing);
  });
}
