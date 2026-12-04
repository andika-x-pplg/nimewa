import 'package:flutter_test/flutter_test.dart';
import 'package:nimeva/data/services/anilist_api_client.dart';
import 'package:nimeva/data/services/anime_stream_resolver.dart';
import 'package:nimeva/data/services/anime_stream_service.dart';
import 'package:nimeva/data/services/owner_video_repository.dart';

void main() {
  test(
    'audit all authentic playable anime for playback, duplicates, and posters',
    () async {
    const service = AnimeStreamService(networkDelay: Duration.zero);
    final keys = [
      'demon-slayer',
      'demon-slayer-s2',
      'demon-slayer-s4',
      'demon-slayer-mugen-tv',
      'attack-on-titan',
      'death-note',
      'jujutsu-kaisen-0',
      'tokyo-revengers',
      'tokyo-revengers-s2',
      'tokyo-revengers-s3',
      'chainsaw-man',
      'chainsaw-man-movie',
      'naruto',
      'solo-leveling',
      'my-hero-academia',
      'rezero',
      'shigatsu-wa-kimi',
      'your-name',
      'haikyuu-movie',
      'gintama-movie',
      'silent-voice',
      'one-punch-man',
      'spirited-away',
      'eat-your-pancreas',
      'dungeon-meshi',
      'anohana',
      'white-album-2',
      'seirei-gensouki',
      'seirei-gensouki-s2',
      'takopii-no-genzai',
      'gakkougurashi',
      'mahou-shoujo-site',
      'campfire-cooking-s1',
      'campfire-cooking-s2',
      'tenki-no-ko',
      'otonari-s2',
      'bungo-stray-dogs-s1',
      'bungo-stray-dogs-s2',
      'bungo-stray-dogs-s3',
      'bungo-stray-dogs-s4',
      'bungo-stray-dogs-s5',
      'violet-evergarden',
      'hyouka',
      'komi-san-s1',
      'komi-san-s2',
      'saiki-k-s2',
      'shangri-la-frontier-s1',
      'shangri-la-frontier-s2',
      'kage-no-jitsuryokusha',
      'kage-no-jitsuryokusha-s2',
      'grand-blue-s1',
      'grand-blue-s2',
      'kyoukai-no-kanata',
      'noragami',
      'youjo-senki',
      'food-wars-s1',
      'overlord-s1',
      'overlord-s2',
      'overlord-s3',
      'overlord-s4',
      'danmachi-s1',
      'danmachi-s2',
      'danmachi-s3',
      'danmachi-s4-p1',
      'danmachi-s4-p2',
      'danmachi-s5',
      'tsukimichi-s1',
      'tsukimichi-s2',
      'arifureta-s1',
      'arifureta-s2',
      'arifureta-s3',
      'bofuri-s1',
      'bofuri-s2',
      'cautious-hero',
      'grimgar',
      'kumo-desu-ga',
      'worlds-finest-assassin',
      'wrong-way-healing',
      'otonari-s1',
      'gotoubun-movie',
      'hokkaido-gals',
      'archdemon-dilemma',
      'rakudai-kishi',
      'black-clover-movie',
      'youjo-senki-movie',
      'uma-musume-rttt-movie',
      'uma-musume-new-era-movie',
      'ngnl-zero',
      'digimon-kizuna',
      'aura-movie',
      'healin-precure-movie',
      'tagatame-alchemist',
    ];

    final issues = <String>[];
    for (final key in keys) {
      final detail = await service.getAnimeDetail(key);
      final playable = AnimeStreamResolver.hasCompleteEpisodes(detail.id, detail.title);
      if (!playable) {
        issues.add('NOT_PLAYABLE: $key (id=${detail.id}, title=${detail.title})');
      }
      if (detail.episodes.isEmpty) {
        issues.add('NO_EPISODES: $key');
      }
      if (detail.posterUrl.trim().isEmpty) {
        issues.add('EMPTY_POSTER: $key');
      }
      if (detail.backdropUrl.trim().isEmpty) {
        issues.add('EMPTY_BACKDROP: $key');
      }

      final seenNums = <int>{};
      final seenUrls = <String>{};
      for (final ep in detail.episodes) {
        if (!seenNums.add(ep.episodeNumber)) {
          issues.add('DUP_EP_NUM: $key ep ${ep.episodeNumber}');
        }
        final resolved = AnimeStreamResolver.resolveStreamUrl(
          animeId: detail.id,
          animeTitle: detail.title,
          server: 'Server 1 (Fast HD)',
          episodeNumber: ep.episodeNumber,
          existingStreamUrl: ep.streamUrl,
        );
        if (resolved.trim().isEmpty) {
          issues.add('EMPTY_STREAM_URL: $key ep ${ep.episodeNumber}');
        } else if (!seenUrls.add(resolved) && detail.episodes.length > 1) {
          issues.add('DUP_STREAM_URL: $key ep ${ep.episodeNumber} -> $resolved');
        }
      }

      // Also check OwnerVideoRepository if aniListId > 0
      if (detail.aniListId > 0) {
        final ownerEps = OwnerVideoRepository.instance.getVideosForAnime(detail.aniListId);
        if (ownerEps.isNotEmpty) {
          final ownerNums = <int>{};
          for (final o in ownerEps) {
            if (!ownerNums.add(o.episodeNumber)) {
              issues.add('OWNER_DUP_EP: $key (aniList=${detail.aniListId}) ep ${o.episodeNumber}');
            }
          }
        }
      }
    }

    // Print all issues clearly
    // ignore: avoid_print
    print('AUDIT_TOTAL_ISSUES=${issues.length}');
    for (final i in issues) {
      // ignore: avoid_print
      print('ISSUE: $i');
    }
    expect(
      AnimeStreamResolver.hasCompleteEpisodes('145139', 'Demon Slayer Swordsmith Village Arc'),
      isFalse,
    );
    expect(issues, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('Boku no Kokoro S1 & S2 disabled until Japanese-audio subbed source exists, 9 added anime posters/IDs valid, and episode titles have no Sub Indo tag', () async {
    expect(AnimeStreamResolver.hasCompleteEpisodes('153152', 'Boku no Kokoro no Yabai Yatsu'), isFalse);
    expect(AnimeStreamResolver.hasCompleteEpisodes('166216', 'Boku no Kokoro no Yabai Yatsu 2nd Season'), isFalse);
    expect(AnimeStreamResolver.hasCompleteEpisodes('182317', 'Boku no Kokoro no Yabai Yatsu Movie'), isFalse);
    expect(AnimeStreamResolver.hasCompleteEpisodes('170221', 'Boku no Kokoro no Yabai Yatsu: Twi-Yaba'), isFalse);
    expect(AnimeStreamResolver.hasCompleteEpisodes('209247', 'Boku no Kokoro no Yabai Yatsu 3rd Season'), isFalse);

    const service = AnimeStreamService(networkDelay: Duration.zero);
    for (final key in ['demon-slayer', 'attack-on-titan', 'death-note', 'solo-leveling', 'chainsaw-man', 'tokyo-revengers']) {
      final detail = await service.getAnimeDetail(key);
      expect(detail.episodes, isNotEmpty, reason: '$key should have episodes');
      for (final ep in detail.episodes) {
        expect(ep.title.toLowerCase().contains('sub indo'), isFalse, reason: '$key ep ${ep.episodeNumber} title should not contain Sub Indo');
      }
    }
    expect(AnimeStreamResolver.getEpisodeTitle('101922', 'Demon Slayer', 1), 'Episode 1: Cruelty');
    expect(AnimeStreamResolver.getEpisodeTitle('151807', 'Solo Leveling', 1), 'Episode 1: I\'m Used to It');
    expect(AnimeStreamResolver.getEpisodeTitle('21087', 'One Punch Man', 1), 'Episode 1: The Strongest Man');

    const addedIds = {
      '153152',
      '166216',
      '127911',
      '132405',
      '154768',
      '143338',
      '163623',
      '170942',
      '177552',
    };
    final addedItems = AniListApiClient.cachedPopularAnime
        .where((a) => addedIds.contains(a.id))
        .toList();
    expect(addedItems.length, 9);
    expect(addedItems.map((a) => a.posterUrl).toSet().length, 9);
    expect(addedItems.map((a) => a.backdropUrl).toSet().length, 9);
    for (final item in addedItems) {
      expect(item.aniListId, int.parse(item.id));
    }

    const aotSequelIds = {
      '20958',
      '99147',
      '104578',
      '110277',
      '131681',
      '146984',
      '162314',
    };
    final aotItems = AniListApiClient.cachedPopularAnime
        .where((a) => aotSequelIds.contains(a.id))
        .toList();
    expect(aotItems.length, 7);
    expect(aotItems.map((a) => a.posterUrl).toSet().length, 7);
    expect(aotItems.map((a) => a.backdropUrl).toSet().length, 7);
    for (final item in aotItems) {
      expect(item.aniListId, int.parse(item.id));
      expect(
        AnimeStreamResolver.hasCompleteEpisodes(item.id, item.title),
        isFalse,
        reason: '${item.title} should not falsely fall back to AoT S1',
      );
    }

    const aotSpinoffs = [
      'Attack on Titan: Lost Girls',
      'Attack on Titan: Junior High',
      'Attack on Titan Part I: Crimson Bow and Arrow',
      'Attack on Titan Part II: Wings of Freedom',
      'Attack on Titan: The Roar of Awakening',
      'Attack on Titan: No Regrets',
      'Attack on Titan ~Chronicle~',
      'Attack on Titan OVA',
      'Attack on Titan Picture Drama',
      'Shingeki no Kyojin: Chimi Kyara Gekijou',
    ];
    for (final title in aotSpinoffs) {
      expect(
        AnimeStreamResolver.hasCompleteEpisodes('999000', title),
        isFalse,
        reason: '$title should be unavailable, not AoT S1',
      );
    }

    expect(AnimeStreamResolver.hasCompleteEpisodes('101351', 'Happy Sugar Life'), isFalse);
    expect(AnimeStreamResolver.hasCompleteEpisodes('154587', 'Sousou no Frieren'), isFalse);
    expect(
      AnimeStreamResolver.getEpisodeTitle('101351', 'Happy Sugar Life', 1),
      'Episode 1: The Sugar Girl Eats Love',
    );

    const tenBatchIds = {
      '10620',
      '101351',
      '2476',
      '934',
      '20613',
      '15583',
      '20832',
      '21517',
      '101921',
      '20910',
    };
    final tenBatchItems = AniListApiClient.cachedPopularAnime
        .where((a) => tenBatchIds.contains(a.id))
        .toList();
    expect(tenBatchItems.length, 10);
    expect(tenBatchItems.map((a) => a.posterUrl).toSet().length, 10);
    expect(tenBatchItems.map((a) => a.backdropUrl).toSet().length, 10);
    for (final item in tenBatchItems) {
      expect(item.aniListId, int.parse(item.id));
    }

    expect(AnimeStreamResolver.hasCompleteEpisodes('199', 'Spirited Away'), isTrue);
    expect(
      AnimeStreamResolver.resolveStreamUrl(
        animeId: '199',
        animeTitle: 'Spirited Away',
        server: 'Server 1 (Fast HD)',
        episodeNumber: 1,
      ),
      'https://archive.org/download/spirited-away-sub_202609/AnimePahe_Sen_to_Chihiro_no_Kamikakushi_-_01_BD_1038p_Arid.mp4',
    );
    const batch2Ids = {
      '199',
      '918',
      '9969',
      '15417',
      '20996',
      '97889',
      '99714',
      '100784',
      '101925',
      '162890',
      '190327',
      '210482',
      '161645',
      '176301',
      '195516',
    };
    final batch2Items = AniListApiClient.cachedPopularAnime
        .where((a) => batch2Ids.contains(a.id))
        .toList();
    expect(batch2Items.length, 15);
    expect(batch2Items.map((a) => a.posterUrl).toSet().length, 15);
    expect(batch2Items.map((a) => a.backdropUrl).toSet().length, 15);
    for (final item in batch2Items) {
      expect(item.aniListId, int.parse(item.id));
    }

    expect(AnimeStreamResolver.hasCompleteEpisodes('1689', '5 Centimeters per Second'), isFalse);
    expect(AnimeStreamResolver.hasCompleteEpisodes('99750', 'I Want to Eat Your Pancreas'), isTrue);
    expect(AnimeStreamResolver.hasCompleteEpisodes('20872', 'Plastic Memories'), isFalse);
    expect(AnimeStreamResolver.hasCompleteEpisodes('21234', 'Boku dake ga Inai Machi'), isFalse);
    expect(AnimeStreamResolver.hasCompleteEpisodes('21860', 'Shuumatsu Nani Shitemasu ka'), isFalse);

    const batch3Ids = {'1689', '99750', '20872', '21234', '21860'};
    final batch3Items = AniListApiClient.cachedPopularAnime
        .where((a) => batch3Ids.contains(a.id))
        .toList();
    expect(batch3Items.length, 5);
    expect(batch3Items.map((a) => a.posterUrl).toSet().length, 5);
    expect(batch3Items.map((a) => a.backdropUrl).toSet().length, 5);
    for (final item in batch3Items) {
      expect(item.aniListId, int.parse(item.id));
    }

    const drMobIds = {
      '105333',
      '113936',
      '142876',
      '131518',
      '162670',
      '172019',
      '189117',
      '199221',
      '21507',
      '101338',
      '140439',
    };
    final drMobItems = AniListApiClient.cachedPopularAnime
        .where((a) => drMobIds.contains(a.id))
        .toList();
    expect(drMobItems.length, 11);
    expect(drMobItems.map((a) => a.posterUrl).toSet().length, 11);
    expect(drMobItems.map((a) => a.backdropUrl).toSet().length, 11);
    for (final item in drMobItems) {
      expect(item.aniListId, int.parse(item.id));
      expect(AnimeStreamResolver.hasCompleteEpisodes(item.id, item.title), isFalse);
    }

    expect(AnimeStreamResolver.hasCompleteEpisodes('153518', 'Delicious in Dungeon'), isTrue);
    final dgmUrls = List.generate(
      24,
      (i) => AnimeStreamResolver.resolveStreamUrl(
        animeId: '153518',
        animeTitle: 'Delicious in Dungeon',
        server: 'Server 1 (Fast HD)',
        episodeNumber: i + 1,
      ),
    );
    expect(dgmUrls.every((u) => u.startsWith('https://archive.org/')), isTrue);
    expect(dgmUrls.toSet().length, 24);
    expect(
      AnimeStreamResolver.getEpisodeTitle('153518', 'Dungeon Meshi', 1),
      'Episode 1: Hot Pot / Tart',
    );

    expect(
      AnimeStreamResolver.hasCompleteEpisodes('10212', 'Dr. Slump and Arale-chan: N-cha! Wakuwaku Heart no Natsuyasumi'),
      isFalse,
    );
    expect(
      AnimeStreamResolver.hasCompleteEpisodes('999001', 'Supreme Harem'),
      isFalse,
    );
  });

  test('Violet Evergarden 21827 has 13 episodes and spin-offs/movies/other seasons stay unavailable', () {
    expect(AnimeStreamResolver.hasCompleteEpisodes('21827', 'Violet Evergarden'), isTrue);
    expect(AnimeStreamResolver.episodeCountForKey('violet-evergarden'), 13);
    expect(OwnerVideoRepository.instance.getVideosForAnime(21827), isEmpty);
    final veEp1 = AnimeStreamResolver.resolveStreamUrl(
      animeId: '21827',
      animeTitle: 'Violet Evergarden',
      server: 'Server 1 (Fast HD)',
      episodeNumber: 1,
    );
    expect(veEp1, contains('kusathegrass-anime-violet-evergarden-s1_202607'));
    final veEp13 = AnimeStreamResolver.resolveStreamUrl(
      animeId: '21827',
      animeTitle: 'Violet Evergarden',
      server: 'Server 1 (Fast HD)',
      episodeNumber: 13,
    );
    expect(veEp13, contains('kusathegrass-anime-violet-evergarden-s1_202607'));

    expect(AnimeStreamResolver.hasCompleteEpisodes('21519', 'Kimi no Na wa'), isTrue);
    expect(OwnerVideoRepository.instance.getVideosForAnime(21519).length, 1);

    // Valid added seasons stay available
    expect(AnimeStreamResolver.hasCompleteEpisodes('182309', 'Grand Blue Season 2'), isTrue);
    expect(AnimeStreamResolver.hasCompleteEpisodes('98034', 'Saiki Kusuo no Ψ-nan 2'), isTrue);
    expect(AnimeStreamResolver.hasCompleteEpisodes('163263', 'Bungou Stray Dogs 5th Season'), isTrue);
    expect(AnimeStreamResolver.hasCompleteEpisodes('20447', 'Noragami'), isTrue);
    expect(AnimeStreamResolver.hasCompleteEpisodes('21613', 'Youjo Senki'), isTrue);
    expect(AnimeStreamResolver.hasCompleteEpisodes('20923', 'Food Wars!'), isTrue);
    expect(AnimeStreamResolver.hasCompleteEpisodes('18153', 'Beyond the Boundary'), isTrue);
    expect(AnimeStreamResolver.hasCompleteEpisodes('131680', 'Black Clover: Sword of the Wizard King'), isTrue);
    expect(AnimeStreamResolver.hasCompleteEpisodes('100878', 'Saga of Tanya the Evil - the Movie -'), isTrue);
    expect(AnimeStreamResolver.hasCompleteEpisodes('176299', 'Uma Musume: Pretty Derby - ROAD TO THE TOP Movie'), isTrue);
    expect(AnimeStreamResolver.hasCompleteEpisodes('172420', 'Uma Musume: Pretty Derby - Beginning of a New Era'), isTrue);
    expect(AnimeStreamResolver.hasCompleteEpisodes('21875', 'No Game No Life Zero'), isTrue);
    expect(AnimeStreamResolver.hasCompleteEpisodes('108260', 'Digimon Adventure: Last Evolution Kizuna'), isTrue);
    expect(AnimeStreamResolver.hasCompleteEpisodes('14669', 'Aura: Maryuuin Kouga Saigo no Tatakai'), isTrue);
    expect(AnimeStreamResolver.hasCompleteEpisodes('121026', 'Healin\' Good PreCure the Movie'), isTrue);
    expect(AnimeStreamResolver.hasCompleteEpisodes('107864', 'Ta ga Tame no Alchemist'), isTrue);

    // Ensure OwnerVideoRepository does not hijack Ta ga Tame no Alchemist (107864) or Aura (14669)
    OwnerVideoRepository.instance.ensureVideosForAnime(
      aniListId: 107864,
      seasonNumber: 1,
      count: 1,
      seriesTitle: 'Ta ga Tame no Alchemist',
    );
    expect(OwnerVideoRepository.instance.getVideosForAnime(107864), isEmpty);
    expect(
      AnimeStreamResolver.resolveStreamUrl(
        animeId: '107864',
        animeTitle: 'Ta ga Tame no Alchemist',
        server: 'Server 1 (Fast HD)',
        episodeNumber: 1,
      ),
      contains('mitefansub-ta-ga-tame-no-alchemist'),
    );
    expect(
      AnimeStreamResolver.resolveStreamUrl(
        animeId: '14669',
        animeTitle: 'AURA: Maryuuinkouga Saigo no Tatakai',
        server: 'Server 1 (Fast HD)',
        episodeNumber: 1,
      ),
      contains('aura-maryuuin-kouga-saigo-no-tatakai'),
    );

    // Movies, specials, OVAs, spin-offs, and unadded seasons must stay unavailable
    const unavailableCases = [
      ['199999', 'Grand Blue Season 4'],
      ['117086', 'Grand Blues!'],
      ['169274', 'The Eminence in Shadow: Lost Echoes'],
      ['189999', 'Shangri-La Frontier Season 3'],
      ['1705779', 'Shangri-La Frontier Mini Anime'],
      ['21804', 'The Disastrous Life of Saiki K.'],
      ['112625', 'The Disastrous Life of Saiki K.: Reawakened'],
      ['13469', 'Hyouka: What Should Be Had'],
      ['198888', 'Dorei Kara no Kitai to Hyouka...'],
      ['101917', 'Violet Evergarden: Special'],
      ['109190', 'Violet Evergarden: Eternity and the Auto Memory Doll'],
      ['105678', 'Violet Evergarden CM'],
      ['103047', 'Violet Evergarden: the Movie'],
      ['104123', 'Bungo Stray Dogs 2: Walking Alone'],
      ['120029', 'Bungo Stray Dogs WAN!'],
      ['189123', 'Bungo Stray Dogs WAN! 2'],
      ['98384', 'Bungo Stray Dogs: DEAD APPLE'],
      ['133845', 'OVERLORD: The Sacred Kingdom'],
      ['98873', 'Overlord: The Undead King'],
      ['21676', 'Sword Oratoria: Is it Wrong to Try to Pick Up Girls in a Dungeon? On the Side'],
      ['101166', 'Is It Wrong to Try to Pick Up Girls in a Dungeon?: Arrow of the Orion'],
      ['103572', 'The Quintessential Quintuplets'],
      ['109261', 'The Quintessential Quintuplets 2'],
      ['115832', 'Saga of Tanya the Evil: Operation Desert Pasta'],
      ['134869', 'Saga of Tanya the Evil Season 2'],
      ['20792', 'Noragami Aragoto'],
      ['20598', 'Noragami OVA'],
      ['21445', 'Noragami ARAGOTO OVA'],
      ['21518', 'Food Wars! The Second Plate'],
      ['99255', 'Food Wars! The Third Plate'],
      ['109963', 'Food Wars! The Fourth Plate'],
      ['114043', 'Food Wars! The Fifth Plate'],
      ['21656', 'Food Wars! Shokugeki no Soma OVA'],
      ['20822', 'Beyond the Boundary: Daybreak'],
      ['20875', 'Beyond the Boundary -I\'LL BE HERE- Past'],
      ['21024', 'Beyond the Boundary -I\'LL BE HERE- Future'],
      ['20496', 'Beyond the Boundary: Idol Trial!'],
      ['108899', 'Beyond the Boundary: Mini Theater'],
    ];
    for (final c in unavailableCases) {
      expect(
        AnimeStreamResolver.hasCompleteEpisodes(c[0], c[1]),
        isFalse,
        reason: '${c[1]} (${c[0]}) should be unavailable',
      );
    }
  });
}

