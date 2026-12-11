import 'consumet_api_client.dart';
import 'owner_video_repository.dart';
import 'stream_audit_logger.dart';
import 'stream_filter_validator.dart';

/// Bahasa subtitle bawaan (hardsub atau track default) pada video yang
/// tersedia untuk satu judul anime.
enum DefaultSubtitleLanguage {
  indonesian,
  english;

  /// Label lengkap yang ditampilkan pada poster video tersedia.
  String get label =>
      this == DefaultSubtitleLanguage.indonesian
          ? 'Subtitle Indonesia'
          : 'Subtitle Inggris';
}

/// Resolver that maps anime IDs, titles, and episode numbers to real, authentic
/// anime video streams across available servers, strictly adhering to canonical
/// anime seasons and sequential episode progression.
class AnimeStreamResolver {
  const AnimeStreamResolver();

  /// Shared instance of ConsumetApiClient for online stream lookup.
  static ConsumetApiClient consumetClient = ConsumetApiClient();

  /// Map of AniList IDs to canonical anime keys
  static const Map<String, String> _aniListIdMap = {
    '120120': 'tokyo-revengers',
    '142853': 'tokyo-revengers-s2',
    '163539': 'tokyo-revengers-s3',
    '178945': 'tokyo-revengers-s4',
    '101922': 'demon-slayer',
    '142329': 'demon-slayer-s2',
    '145139': 'demon-slayer-s3',
    '166240': 'demon-slayer-s4',
    '112151': 'demon-slayer-movie',
    '129874': 'demon-slayer-mugen-tv',
    '178788': 'demon-slayer-infinity-castle',
    '171018': 'dandadan',
    '178526': 'dandadan-s2',
    '16498': 'attack-on-titan',
    '20958': 'attack-on-titan-s2',
    '99147': 'attack-on-titan-s3',
    '104578': 'attack-on-titan-s3-p2',
    '110277': 'attack-on-titan-s4',
    '131681': 'attack-on-titan-s4-p2',
    '146984': 'attack-on-titan-final-1',
    '162314': 'attack-on-titan-final-2',
    '101351': 'happy-sugar-life',
    '199': 'spirited-away',
    '918': 'gintama-s1',
    '9969': 'gintama-s2',
    '15417': 'gintama-s2-p2',
    '20996': 'gintama-s3',
    '97889': 'gintama-s4',
    '99714': 'gintama-s5',
    '100784': 'gintama-s6',
    '101925': 'gintama-s7',
    '162890': 'gintama-ginpachi',
    '190327': 'jojo-sbr-1',
    '210482': 'jojo-sbr-2',
    '161645': 'apothecary-s1',
    '176301': 'apothecary-s2',
    '195516': 'apothecary-s3',
    '1689': '5-cm-per-second',
    '99750': 'eat-your-pancreas',
    '20872': 'plastic-memories',
    '21234': 'erased',
    '21860': 'sukasuka',
    '105333': 'dr-stone-s1',
    '113936': 'dr-stone-s2',
    '142876': 'dr-stone-ryuusui',
    '131518': 'dr-stone-s3',
    '162670': 'dr-stone-s3-p2',
    '172019': 'dr-stone-s4',
    '189117': 'dr-stone-s4-p2',
    '199221': 'dr-stone-s4-p3',
    '21507': 'mob-psycho-s1',
    '101338': 'mob-psycho-s2',
    '140439': 'mob-psycho-s3',
    '153518': 'dungeon-meshi',
    '101348': 'vinland-saga-s1',
    '136430': 'vinland-saga-s2',
    '1': 'cowboy-bebop',
    '19': 'monster',
    '1575': 'code-geass-s1',
    '2904': 'code-geass-s2',
    '20987': 'umaru-s1',
    '98572': 'umaru-s2',
    '143270': 'lycoris-recoil',
    '137822': 'blue-lock-s1',
    '163146': 'blue-lock-s2',
    '10408': 'hotarubi-no-mori-e',
    '9989': 'anohana',
    '18245': 'white-album-2',
    '2167': 'clannad-s1',
    '4181': 'clannad-after-story',
    '16662': 'the-wind-rises',
    '2001': 'gurren-lagann',
    '4107': 'gurren-lagann-movie-1',
    '4565': 'gurren-lagann-movie-2',
    '126546': 'seirei-gensouki',
    '141182': 'seirei-gensouki-s2',
    '217578': 'seirei-gensouki-s3',
    '185407': 'takopii-no-genzai',
    '212539': 'takopii-no-genzai-movie',
    '20754': 'gakkougurashi',
    '100010': 'mahou-shoujo-site',
    '143200': 'summer-pockets',
    '20800': 'yuuki-yuuna',
    '114446': 'higurashi-gou',
    '9756': 'madoka-magica',
    '97986': 'made-in-abyss',
    '177159': 'momentary-lily',
    '108147': 'granbelm',
    '120': 'fruits-basket-2001',
    '105334': 'fruits-basket-s1',
    '111762': 'fruits-basket-s2',
    '124194': 'fruits-basket-s3',
    '136192': 'fruits-basket-prelude',
    '17895': 'golden-time',
    '109020': 'yesterday-wo-utatte',
    '21857': 'masamune-kun',
    '146953': 'masamune-kun-s2',
    '157397': 'yumemiru-danshi',
    '105932': 'araburu-kisetsu',
    '118419': 'kamisama-ni-natta-hi',
    '18119': 'servant-x-service',
    '114232': 'higehiro',
    '98820': 'just-because',
    '437': 'perfect-blue',
    '7724': 'shiki',
    '101759': 'promised-neverland-s1',
    '108725': 'promised-neverland-s2',
    '98460': 'devilman-crybaby',
    '101280': 'tensura-s1',
    '108511': 'tensura-s2',
    '116742': 'tensura-s2-p2',
    '156822': 'tensura-s3',
    '182205': 'tensura-s4',
    '108465': 'mushoku-tensei-s1',
    '127720': 'mushoku-tensei-s1-p2',
    '146065': 'mushoku-tensei-s2',
    '166873': 'mushoku-tensei-s2-p2',
    '178789': 'mushoku-tensei-s3',
    '21686': 'watashi-ga-motete-dousunda',
    '156067': 'campfire-cooking-s1',
    '170577': 'campfire-cooking-s2',
    '98444': 'yuru-camp-s1',
    '104459': 'yuru-camp-s2',
    '155908': 'yuru-camp-s3',
    '17549': 'non-non-biyori-s1',
    '20694': 'non-non-biyori-s2',
    '109403': 'non-non-biyori-s3',
    '20722': 'barakamon',
    '4081': 'natsume-s1',
    '5300': 'natsume-s2',
    '10379': 'natsume-s3',
    '11665': 'natsume-s4',
    '21710': 'natsume-s5',
    '97983': 'natsume-s6',
    '166611': 'natsume-s7',
    '457': 'mushishi-s1',
    '20595': 'mushishi-s2',
    '20751': 'mushishi-s2-p2',
    '130003': 'bocchi-the-rock',
    '5680': 'k-on-s1',
    '7791': 'k-on-s2',
    '21284': 'flying-witch',
    '106286': 'tenki-no-ko',
    '170019': 'otonari-s2',
    '103871': 'zombieland-saga-s1',
    '110733': 'zombieland-saga-s2',
    '158927': 'spy-x-family-s2',
    '177937': 'spy-x-family-s3',
    '152681': 'gimai-seikatsu',
    '20997': 'charlotte',
    '151801': 'mashle-s1',
    '166610': 'mashle-s2',
    '20994': 'gate-s1',
    '21364': 'gate-s2',
    '14131': 'girls-und-panzer',
    '185116': 'gnosia',
    '181444': 'kaoru-hana',
    '163270': 'wind-breaker-s1',
    '178680': 'wind-breaker-s2',
    '196187': 'super-no-ura',
    '166699': 'okitsura',
    '136934': 'mamahaha-no-tsurego',
    '105074': 'tejina-senpai',
    '105989': 'ao-chan',
    '179965': 'takamine-san',
    '178462': 'class-no-daikirai',
    '141949': 'fuufu-ijou',
    '20668': 'nozaki-kun',
    '97766': 'gamers',
    '168138': 'jiisan-baasan',
    '187940': 'kashiwada-san',
    '165855': 'hananoi-kun',
    '165790': 'kekkon-suru',
    '169927': 'hiatari-futsuu',
    '148969': 'kubo-san',
    '98385': 'koi-wa-ameagari',
    '171457': 'make-heroine',
    '174802': 'shiunji-ke',
    '21311': 'bungo-stray-dogs-s1',
    '21679': 'bungo-stray-dogs-s2',
    '103223': 'bungo-stray-dogs-s3',
    '141249': 'bungo-stray-dogs-s4',
    '163263': 'bungo-stray-dogs-s5',
    '21827': 'violet-evergarden',
    '12189': 'hyouka',
    '133965': 'komi-san-s1',
    '142984': 'komi-san-s2',
    '98034': 'saiki-k-s2',
    '151970': 'shangri-la-frontier-s1',
    '176508': 'shangri-la-frontier-s2',
    '130298': 'kage-no-jitsuryokusha',
    '161964': 'kage-no-jitsuryokusha-s2',
    '100922': 'grand-blue-s1',
    '182309': 'grand-blue-s2',
    '18153': 'kyoukai-no-kanata',
    '20447': 'noragami',
    '21613': 'youjo-senki',
    '20923': 'food-wars-s1',
    '20832': 'overlord-s1',
    '98437': 'overlord-s2',
    '101474': 'overlord-s3',
    '133844': 'overlord-s4',
    '20920': 'danmachi-s1',
    '101167': 'danmachi-s2',
    '112124': 'danmachi-s3',
    '129196': 'danmachi-s4-p1',
    '155211': 'danmachi-s4-p2',
    '170732': 'danmachi-s5',
    '125206': 'tsukimichi-s1',
    '139518': 'tsukimichi-s2',
    '100668': 'arifureta-s1',
    '112323': 'arifureta-s2',
    '154473': 'arifureta-s3',
    '106479': 'bofuri-s1',
    '116867': 'bofuri-s2',
    '105156': 'cautious-hero',
    '21428': 'grimgar',
    '103632': 'kumo-desu-ga',
    '129898': 'worlds-finest-assassin',
    '137908': 'wrong-way-healing',
    '143338': 'otonari-s1',
    '131520': 'gotoubun-movie',
    '155963': 'hokkaido-gals',
    '156023': 'archdemon-dilemma',
    '21092': 'rakudai-kishi',
    '131680': 'black-clover-movie',
    '133845': 'overlord-movie',
    '100878': 'youjo-senki-movie',
    '176299': 'uma-musume-rttt-movie',
    '172420': 'uma-musume-new-era-movie',
    '21875': 'ngnl-zero',
    '108260': 'digimon-kizuna',
    '14669': 'aura-movie',
    '101166': 'danmachi-orion',
    '121026': 'healin-precure-movie',
    '107864': 'tagatame-alchemist',
    '127090': 'isekai-meikyuu-harem',
    '113425': 'kaifuku-jutsushi',
    '97767': 'high-school-dxd-hero',
    '21378': 'masou-gakuen-hxh',
    '1535': 'death-note',
    '113415': 'jujutsu-kaisen',
    '131573': 'jujutsu-kaisen-0',
    '127230': 'chainsaw-man',
    '172905': 'chainsaw-man-movie',
    '151807': 'solo-leveling',
    '154587': 'frieren',
    '140960': 'spy-x-family',
    '11061': 'hunter-x-hunter',
    '5114': 'fullmetal-alchemist',
    '21': 'one-piece',
    '20': 'naruto',
    '269': 'bleach',
    '21355': 'rezero',
    '9253': 'steins-gate',
    '153152': 'boku-no-kokoro',
    '166216': 'boku-no-kokoro-s2',
    '21519': 'your-name',
    '152865': 'haikyuu-movie',
    '20954': 'silent-voice',
    '20665': 'shigatsu-wa-kimi',
    '20605': 'tokyo-ghoul',
    '99920': 'tokyo-ghoul-movie',
    '21087': 'one-punch-man',
    '102194': 'one-punch-man-s2',
    '97668': 'one-punch-man-s2',
    '8861': 'yosuga-no-sora',
  };

  /// Set of anime keys verified to have 100% genuine, authentic episode files of that exact show.
  /// Under the Atomicity principle ("semua atau tidak sama sekali"), any anime not in this set
  /// is strictly rejected and never displayed or played.
  static const Set<String> _authenticKeys = {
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
    'kaifuku-jutsushi',
    'high-school-dxd-hero',
    'masou-gakuen-hxh',
  };

  /// Set of anime keys known to be incomplete or lacking authentic episode files.
  /// Under the Atomicity principle ("semua atau tidak sama sekali"), these are never displayed or played.
  static const Set<String> _incompleteBlacklist = {
    'season-2-fallback',
    'season-3-fallback',
    'season-4-fallback',
    'tokyo-revengers-s4',
    'one-punch-man-s2',
    'demon-slayer-movie',
    'demon-slayer-s3',
    'demon-slayer-infinity-castle',
    'bleach',
    'hunter-x-hunter',
    'jujutsu-kaisen',
    'tokyo-ghoul',
    'tokyo-ghoul-movie',
    'fullmetal-alchemist',
    'dandadan',
    'dandadan-s2',
    'spy-x-family',
    'steins-gate',
    'one-piece',
    'yosuga-no-sora',
    'boku-no-kokoro',
    'boku-no-kokoro-s2',
    'attack-on-titan-s2',
    'attack-on-titan-s3',
    'attack-on-titan-s3-p2',
    'attack-on-titan-s4',
    'attack-on-titan-s4-p2',
    'attack-on-titan-final-1',
    'attack-on-titan-final-2',
    'happy-sugar-life',
    'frieren',
    'gintama-s1',
    'gintama-s2',
    'gintama-s2-p2',
    'gintama-s3',
    'gintama-s4',
    'gintama-s5',
    'gintama-s6',
    'gintama-s7',
    'gintama-ginpachi',
    'jojo-sbr-1',
    'jojo-sbr-2',
    'apothecary-s1',
    'apothecary-s2',
    'apothecary-s3',
    'plastic-memories',
    'erased',
    'sukasuka',
    '5-cm-per-second',
    'dr-stone-s1',
    'dr-stone-s2',
    'dr-stone-ryuusui',
    'dr-stone-s3',
    'dr-stone-s3-p2',
    'dr-stone-s4',
    'dr-stone-s4-p2',
    'dr-stone-s4-p3',
    'mob-psycho-s1',
    'mob-psycho-s2',
    'mob-psycho-s3',
    'vinland-saga-s1',
    'vinland-saga-s2',
    'cowboy-bebop',
    'monster',
    'code-geass-s1',
    'code-geass-s2',
    'umaru-s1',
    'umaru-s2',
    'lycoris-recoil',
    'blue-lock-s1',
    'blue-lock-s2',
    'clannad-s1',
    'clannad-after-story',
    'the-wind-rises',
    'hotarubi-no-mori-e',
    'gurren-lagann',
    'gurren-lagann-movie-1',
    'gurren-lagann-movie-2',
    'seirei-gensouki-s3',
    'summer-pockets',
    'yuuki-yuuna',
    'takopii-no-genzai-movie',
    'higurashi-gou',
    'madoka-magica',
    'made-in-abyss',
    'momentary-lily',
    'granbelm',
    'fruits-basket-2001',
    'fruits-basket-s1',
    'fruits-basket-s2',
    'fruits-basket-s3',
    'fruits-basket-prelude',
    'golden-time',
    'yesterday-wo-utatte',
    'masamune-kun',
    'masamune-kun-s2',
    'yumemiru-danshi',
    'araburu-kisetsu',
    'kamisama-ni-natta-hi',
    'servant-x-service',
    'higehiro',
    'just-because',
    'perfect-blue',
    'shiki',
    'promised-neverland-s1',
    'promised-neverland-s2',
    'devilman-crybaby',
    'tensura-s1',
    'tensura-s2',
    'tensura-s2-p2',
    'tensura-s3',
    'tensura-s4',
    'mushoku-tensei-s1',
    'mushoku-tensei-s1-p2',
    'mushoku-tensei-s2',
    'mushoku-tensei-s2-p2',
    'mushoku-tensei-s3',
    'watashi-ga-motete-dousunda',
    'yuru-camp-s1',
    'yuru-camp-s2',
    'yuru-camp-s3',
    'non-non-biyori-s1',
    'non-non-biyori-s2',
    'non-non-biyori-s3',
    'barakamon',
    'natsume-s1',
    'natsume-s2',
    'natsume-s3',
    'natsume-s4',
    'natsume-s5',
    'natsume-s6',
    'natsume-s7',
    'mushishi-s1',
    'mushishi-s2',
    'mushishi-s2-p2',
    'bocchi-the-rock',
    'k-on-s1',
    'k-on-s2',
    'flying-witch',
    'zombieland-saga-s1',
    'zombieland-saga-s2',
    'spy-x-family-s2',
    'spy-x-family-s3',
    'gimai-seikatsu',
    'charlotte',
    'mashle-s1',
    'mashle-s2',
    'gate-s1',
    'gate-s2',
    'girls-und-panzer',
    'gnosia',
    'kaoru-hana',
    'wind-breaker-s1',
    'wind-breaker-s2',
    'super-no-ura',
    'okitsura',
    'mamahaha-no-tsurego',
    'tejina-senpai',
    'ao-chan',
    'takamine-san',
    'class-no-daikirai',
    'fuufu-ijou',
    'nozaki-kun',
    'gamers',
    'jiisan-baasan',
    'kashiwada-san',
    'hananoi-kun',
    'kekkon-suru',
    'hiatari-futsuu',
    'kubo-san',
    'koi-wa-ameagari',
    'make-heroine',
    'shiunji-ke',
    'overlord-movie',
    'danmachi-orion',
    'isekai-meikyuu-harem',
  };

  /// Returns true if and only if the anime or season has a complete, authentic set
  /// of episodes starting from Episode 1 up to its full count without missing episodes.
  static int episodeCountForKey(String key) =>
      _animeEpisodeMap[key]?.length ?? 0;

  static bool hasCompleteEpisodes(String animeId, String animeTitle) {
    final cleanId = animeId.toLowerCase().trim();
    final cleanTitle = animeTitle.toLowerCase().trim();

    // Explicitly unreleased testing ID
    if (cleanId == '999998' || cleanTitle.contains('unreleased')) {
      return false;
    }

    final key = detectAnimeKey(animeId, animeTitle);
    if (_incompleteBlacklist.contains(key)) return false;
    if (_authenticKeys.contains(key)) return true;

    final aniListId = int.tryParse(cleanId);
    if (aniListId != null && aniListId > 0) {
      if (OwnerVideoRepository.instance.hasVideosForAnime(aniListId)) {
        return true;
      }
    }

    final episodes = _animeEpisodeMap[key];
    if (episodes != null && episodes.isNotEmpty) return true;

    return false;
  }

  /// Kunci kanonis yang subtitle bawaannya Bahasa Indonesia.
  ///
  /// Kelompok pertama adalah judul yang komentar buildernya secara eksplisit
  /// menyebut Sub Indo / Indonesian Sub. Kelompok kedua adalah judul
  /// multi-sub (Sub Indo dan Eng Sub tersedia); untuk judul multi-sub,
  /// subtitle bawaan mengikuti prioritas Sub Indo (Tier 1) pada spesifikasi
  /// builtin subtitles.
  static const Set<String> _indonesianSubtitleKeys = {
    'demon-slayer-s2',
    'demon-slayer-mugen-tv',
    'dungeon-meshi',
    'anohana',
    'white-album-2',
    'gakkougurashi',
    'ngnl-zero',
    'digimon-kizuna',
    'aura-movie',
    'healin-precure-movie',
    'tagatame-alchemist',
    'demon-slayer',
    'tokyo-revengers-s3',
    'one-punch-man',
    'solo-leveling',
    'naruto',
  };

  /// Mengembalikan bahasa subtitle bawaan video tersedia untuk satu judul.
  ///
  /// Judul autentik lain memakai subtitle Inggris, sesuai komentar builder,
  /// spesifikasi builtin subtitles, atau pola sumber yang dipakai repo ini
  /// (misalnya AnimePahe dan Hi10/GJM). Untuk kunci autentik yang komentar
  /// buildernya tidak menyebut bahasa secara eksplisit (demon-slayer-s4,
  /// chainsaw-man-movie, rezero, haikyuu-movie, gintama-movie,
  /// eat-your-pancreas, kaifuku-jutsushi, high-school-dxd-hero,
  /// masou-gakuen-hxh), bahasa Inggris dipakai sebagai fallback karena
  /// sumber berbahasa Indonesia di repo ini selalu dilabeli Sub Indo.
  /// Judul blacklist tanpa video pemilik menghasilkan null. Bila judul
  /// terdeteksi sebagai kunci autentik, kunci dari judul dipakai lebih dulu
  /// karena sebagian ID katalog menuju kunci lain pada peta ID. Judul
  /// blacklist dengan video pemilik terdaftar memakai bahasa sumber
  /// pemiliknya (misalnya Jujutsu Kaisen S1: Eng Sub pada sumber KaNNa).
  static DefaultSubtitleLanguage? defaultSubtitleLanguageFor(
    String animeId,
    String animeTitle,
  ) {
    var key = detectAnimeKey(animeId, animeTitle);
    if (animeTitle.trim().isNotEmpty) {
      final titleKey = detectAnimeKey('', animeTitle);
      if (_authenticKeys.contains(titleKey) ||
          _indonesianSubtitleKeys.contains(titleKey)) {
        key = titleKey;
      }
    }
    if (_indonesianSubtitleKeys.contains(key)) {
      return DefaultSubtitleLanguage.indonesian;
    }
    if (_authenticKeys.contains(key)) {
      return DefaultSubtitleLanguage.english;
    }
    final aniListId = int.tryParse(animeId.trim());
    if (aniListId != null && aniListId > 0) {
      final videos =
          OwnerVideoRepository.instance.getVideosForAnime(aniListId);
      if (videos.isNotEmpty) {
        final clue = videos.first.episodeTitle.toLowerCase();
        if (clue.contains('sub indo') || clue.contains('indonesian')) {
          return DefaultSubtitleLanguage.indonesian;
        }
        return DefaultSubtitleLanguage.english;
      }
    }
    return null;
  }

  /// Asynchronously resolves direct stream URL.
  /// Strictly prevents automatic scraping/fetching of unknown videos from internet.
  static Future<String> resolveStreamUrlAsync({
    required String animeId,
    required String animeTitle,
    required String server,
    int episodeNumber = 1,
    String existingStreamUrl = '',
    ConsumetApiClient? client,
  }) async {
    // Under Atomicity rule, incomplete anime/season is never resolved
    if (!hasCompleteEpisodes(animeId, animeTitle)) {
      StreamAuditLogger.instance.log(
        searchedTitle: animeTitle,
        candidateTitle: animeTitle,
        candidateSource: server,
        isAccepted: false,
        reason: 'Anime or season is marked incomplete under Atomicity rules',
        aniListId: int.tryParse(animeId),
      );
      return '';
    }

    final season = extractSeasonNumber(animeId, animeTitle);

    // Only invoke external client if explicitly provided (e.g. in unit test injection),
    // strictly avoiding automatic internet scraping during normal app execution.
    if (client != null) {
      try {
        final onlineUrl = await client.resolveLatestStream(
          title: animeTitle,
          episodeNumber: episodeNumber,
          seasonNumber: season,
        );
        if (onlineUrl != null && onlineUrl.isNotEmpty) {
          final validation = StreamFilterValidator.validate(
            candidateTitle: '$animeTitle - Episode $episodeNumber (Online)',
            candidateUrl: onlineUrl,
          );
          if (validation.isValid) {
            StreamAuditLogger.instance.log(
              searchedTitle: animeTitle,
              candidateTitle: '$animeTitle - Episode $episodeNumber (Online)',
              candidateSource: 'Consumet API',
              isAccepted: true,
              reason: 'Consumet candidate validated successfully',
              aniListId: int.tryParse(animeId),
            );
            return onlineUrl;
          } else {
            StreamAuditLogger.instance.log(
              searchedTitle: animeTitle,
              candidateTitle: '$animeTitle - Episode $episodeNumber (Online)',
              candidateSource: 'Consumet API',
              isAccepted: false,
              reason: validation.reason,
              aniListId: int.tryParse(animeId),
            );
          }
        }
      } catch (_) {
        // Fall through to owner/verified local streams
      }
    }

    return resolveStreamUrl(
      animeId: animeId,
      animeTitle: animeTitle,
      server: server,
      episodeNumber: episodeNumber,
      existingStreamUrl: existingStreamUrl,
    );
  }

  /// Resolves direct stream URL based on anime identifier, title, episode number, and server.
  /// Matches video strictly with AniList ID and season number without cross-season fallback.
  static String resolveStreamUrl({
    required String animeId,
    required String animeTitle,
    required String server,
    int episodeNumber = 1,
    String existingStreamUrl = '',
  }) {
    final cleanId = animeId.toLowerCase().trim();
    final aniListId = int.tryParse(cleanId);
    final season = extractSeasonNumber(animeId, animeTitle);

    // 1. Check Owner Video Repository first (Self-uploaded videos matched by AniList ID and Season)
    if (aniListId != null && aniListId > 0 && OwnerVideoRepository.instance.hasVideosForAnime(aniListId)) {
      final uploadedVideo = OwnerVideoRepository.instance.getVideo(aniListId, season, episodeNumber);
      if (uploadedVideo != null) {
        final validation = StreamFilterValidator.validate(
          candidateTitle: uploadedVideo.episodeTitle,
          candidateUrl: uploadedVideo.videoUrl,
        );
        if (!validation.isValid) {
          StreamAuditLogger.instance.log(
            searchedTitle: animeTitle,
            candidateTitle: uploadedVideo.episodeTitle,
            candidateSource: 'OwnerVideoRepository (${uploadedVideo.uploader})',
            isAccepted: false,
            reason: validation.reason,
            aniListId: aniListId,
          );
          return '';
        }
        StreamAuditLogger.instance.log(
          searchedTitle: animeTitle,
          candidateTitle: uploadedVideo.episodeTitle,
          candidateSource: 'OwnerVideoRepository (${uploadedVideo.uploader})',
          isAccepted: true,
          reason: 'Video pemilik terverifikasi lolos filter untuk AniList ID $aniListId Season $season Episode $episodeNumber',
          aniListId: aniListId,
        );
        return uploadedVideo.getUrlForServer(server);
      } else {
        // Anime has some videos uploaded, but NOT for this requested season
        StreamAuditLogger.instance.log(
          searchedTitle: animeTitle,
          candidateTitle: '$animeTitle - Episode $episodeNumber',
          candidateSource: server,
          isAccepted: false,
          reason: 'Tidak ada video pemilik untuk Season $season (AniList ID $aniListId). Fallback ke season lain dinonaktifkan.',
          aniListId: aniListId,
        );
        return '';
      }
    }

    // 3. Fallback to curated local verified archive keys for Kitsu / legacy IDs
    if (!hasCompleteEpisodes(animeId, animeTitle)) {
      StreamAuditLogger.instance.log(
        searchedTitle: animeTitle,
        candidateTitle: animeTitle,
        candidateSource: server,
        isAccepted: false,
        reason: 'Anime or season is marked incomplete under Atomicity rules',
        aniListId: aniListId,
      );
      return '';
    }

    final key = detectAnimeKey(animeId, animeTitle);

    final episodes = _animeEpisodeMap[key];
    if (episodes == null || episodes.isEmpty) {
      StreamAuditLogger.instance.log(
        searchedTitle: animeTitle,
        candidateTitle: animeTitle,
        candidateSource: server,
        isAccepted: false,
        reason: 'No episode entries found for key: $key',
        aniListId: aniListId,
      );
      return '';
    }

    // Resolve episode index (1-based to list index)
    final epIndex = (episodeNumber - 1).clamp(0, episodes.length - 1);
    final entry = episodes[epIndex];
    final url = entry.getUrlForServer(server);

    // StreamFilterValidator check
    final validation = StreamFilterValidator.validate(
      candidateTitle: '$animeTitle - Episode $episodeNumber',
      candidateUrl: url,
    );

    if (!validation.isValid) {
      StreamAuditLogger.instance.log(
        searchedTitle: animeTitle,
        candidateTitle: '$animeTitle - Episode $episodeNumber',
        candidateSource: server,
        isAccepted: false,
        reason: validation.reason,
        aniListId: aniListId,
      );
      return '';
    }

    StreamAuditLogger.instance.log(
      searchedTitle: animeTitle,
      candidateTitle: '$animeTitle - Episode $episodeNumber',
      candidateSource: server,
      isAccepted: true,
      reason: 'Valid authentic episode stream',
      aniListId: aniListId,
    );

    return url;
  }

  /// Extracts the canonical season number (1, 2, 3, 4, etc.) from id and title.
  static int extractSeasonNumber(String id, String title) {
    final combined = '${id.toLowerCase()} ${title.toLowerCase()}';

    // 1. Movie / Non-season keywords
    if (combined.contains('movie') ||
        combined.contains('film') ||
        combined.contains('gekijuu') ||
        combined.contains('the final')) {
      return 1;
    }

    // 2. Specific franchise arcs that represent seasons
    if (combined.contains('hashira training') ||
        combined.contains('hashira geiko') ||
        combined.contains('final season') ||
        combined.contains('season final') ||
        combined.contains('santen sensou') ||
        combined.contains('three deities') ||
        combined.contains('three titans') ||
        combined.contains('war of the three titans') ||
        combined.contains('zokuhen')) {
      return 4;
    }
    if (combined.contains('culling game') ||
        combined.contains('swordsmith') ||
        combined.contains('katanakaji') ||
        combined.contains('tenjiku') ||
        combined.contains('ultra romantic')) {
      return 3;
    }
    if (combined.contains('entertainment district') ||
        combined.contains('yuukaku') ||
        combined.contains('shibuya') ||
        combined.contains('seiya kessen') ||
        combined.contains('christmas showdown') ||
        combined.contains('arise from the shadow') ||
        combined.contains('missing pieces') ||
        (combined.contains('piece') && !combined.contains('one piece')) ||
        combined.contains('tybw') ||
        combined.contains('sennen kessen') ||
        combined.contains('thousand year blood war')) {
      return 2;
    }

    // 3. Explicit season indicators: "Season 2", "Musim 2", "Part 2", "S2"
    final sMatch = RegExp(r'(?:season|musim|part)\s*(\d+)', caseSensitive: false).firstMatch(combined);
    if (sMatch != null) {
      final num = int.tryParse(sMatch.group(1)!);
      if (num != null && num >= 1 && num <= 20) return num;
    }

    final ordMatch = RegExp(r'(\d+)(?:st|nd|rd|th)\s*season', caseSensitive: false).firstMatch(combined);
    if (ordMatch != null) {
      final num = int.tryParse(ordMatch.group(1)!);
      if (num != null && num >= 1 && num <= 20) return num;
    }

    final idMatch = RegExp(r'[-_]s(\d+)(?:[-_]|$)', caseSensitive: false).firstMatch(id.toLowerCase());
    if (idMatch != null) {
      final num = int.tryParse(idMatch.group(1)!);
      if (num != null && num >= 1 && num <= 20) return num;
    }

    // 4. Standalone s2, s3, etc. in combined title
    final standaloneSMatch = RegExp(r'(?:^|\s)s(\d+)(?:\s|$)', caseSensitive: false).firstMatch(combined);
    if (standaloneSMatch != null) {
      final num = int.tryParse(standaloneSMatch.group(1)!);
      if (num != null && num >= 1 && num <= 20) return num;
    }

    return 1;
  }

  /// Detects the AniList ID for an anime identifier and title.
  static int detectAniListId(String id, String title) {
    final parsed = int.tryParse(id.trim());
    if (parsed != null && parsed > 0) return parsed;
    final combined = '$id $title'.toLowerCase();
    if (combined.contains('punch') || combined.contains('saitama')) {
      final s = extractSeasonNumber(id, title);
      return s == 2 ? 102194 : 21087;
    }
    if (combined.contains('demon') || combined.contains('kimetsu') || combined.contains('tanjiro')) return 41370;
    if (combined.contains('solo') || combined.contains('leveling') || combined.contains('jin-woo') || combined.contains('jinwoo')) return 151807;
    if (combined.contains('titan') || combined.contains('shingeki') || combined.contains('eren')) return 7442;
    if (combined.contains('tokyo ghoul') || combined.contains('kaneki')) return 20605;
    if (combined.contains('tokyo revengers') || combined.contains('takemichi')) return 120120;
    if (combined.contains('chainsaw') || combined.contains('denji')) return 40321;
    if (combined.contains('death note') || combined.contains('light')) return 1376;
    if (combined.contains('naruto')) return 3936;
    if (combined.contains('jujutsu') || combined.contains('itadori')) return 43806;
    return 0;
  }

  /// Detects the canonical anime key based on title, Japanese title, or API ID.
  static String detectAnimeKey(String id, String title) {
    final cleanId = id.trim();
    if (_aniListIdMap.containsKey(cleanId)) {
      return _aniListIdMap[cleanId]!;
    }

    final combined = '${id.toLowerCase()} ${title.toLowerCase()}';
    final season = extractSeasonNumber(id, title);
    final isNumericId = int.tryParse(cleanId) != null;
    final isSpinOffOrExtra = combined.contains('movie') ||
        combined.contains('special') ||
        RegExp(r'\b(ova|ona)\b').hasMatch(combined) ||
        combined.contains('wan!') ||
        combined.contains('mini anime') ||
        combined.contains('reawakened') ||
        combined.contains('lost echoes') ||
        combined.contains('dead apple') ||
        combined.contains('walking alone') ||
        combined.contains('eternity') ||
        combined.contains('what should be had') ||
        combined.contains('dorei kara') ||
        combined.contains('grand blues') ||
        combined.contains('evergarden cm');

    // 1. Movies (Priority matching to avoid general franchise collision)
    // Jujutsu Kaisen 0 Movie
    if (combined.contains('jujutsu kaisen 0') ||
        combined.contains('jjk 0') ||
        id == 'jujutsu-kaisen-0') {
      return 'jujutsu-kaisen-0';
    }

    // Your Name / Kimi no Na wa Movie
    if (combined.contains('your name') ||
        combined.contains('kimi no na wa') ||
        combined.contains('君の名は') ||
        id == 'your-name' ||
        id == 'kimi-no-na-wa') {
      return 'your-name';
    }

    // A Silent Voice / Koe no Katachi Movie
    if (combined.contains('silent voice') ||
        combined.contains('koe no katachi') ||
        combined.contains('聲の形') ||
        id == 'silent-voice' ||
        id == 'koe-no-katachi') {
      return 'silent-voice';
    }

    // Gintama The Final Movie
    if ((combined.contains('gintama') ||
            combined.contains('銀魂') ||
            id.contains('gintama')) &&
        (combined.contains('final') || combined.contains('movie') || combined.contains('film'))) {
      return 'gintama-movie';
    }

    // Haikyuu Dumpster Battle Movie
    if ((combined.contains('haikyuu') ||
            combined.contains('haikyu') ||
            combined.contains('ハイキュー') ||
            id.contains('haikyuu')) &&
        (combined.contains('dumpster') || combined.contains('movie') || combined.contains('film') || combined.contains('gomi'))) {
      return 'haikyuu-movie';
    }

    // Chainsaw Man: Reze Arc Movie
    if ((combined.contains('chainsaw') || id == 'chainsaw-man-movie') &&
        (combined.contains('reze') || combined.contains('movie') || combined.contains('film'))) {
      return 'chainsaw-man-movie';
    }

    // Kimetsu no Yaiba: Infinity Castle Movie (Upcoming / Unreleased)
    if (id == 'kimetsu-no-yaiba-infinity' ||
        id == '178788' ||
        id == 'demon-slayer-infinity-castle' ||
        ((combined.contains('demon slayer') || combined.contains('kimetsu')) &&
            (combined.contains('infinity castle') || combined.contains('mugenjou')))) {
      return 'demon-slayer-infinity-castle';
    }

    // Kimetsu no Yaiba: Mugen Train Movie or TV Arc
    if (id == 'demon-slayer-movie' ||
        id == '112151' ||
        id == '129874' ||
        id == 'demon-slayer-mugen-tv' ||
        ((combined.contains('demon slayer') || combined.contains('kimetsu')) &&
            (combined.contains('mugen train') || combined.contains('mugen ressha')))) {
      if (id == '129874' || id == 'demon-slayer-mugen-tv' || combined.contains(' tv') || combined.contains('arc')) {
        return 'demon-slayer-mugen-tv';
      }
      return 'demon-slayer-movie';
    }

    // Tokyo Ghoul
    if (combined.contains('tokyo ghoul') ||
        combined.contains('東京喰種') ||
        combined.contains('kaneki') ||
        id == 'tokyo-ghoul' ||
        id == '20605') {
      if (combined.contains('movie') || combined.contains('film') || combined.contains('tokyo ghoul s')) {
        return 'tokyo-ghoul-movie';
      }
      return 'tokyo-ghoul';
    }

    // Steins;Gate
    if (combined.contains('steins') ||
        combined.contains('okabe') ||
        id == 'steins-gate') {
      return 'steins-gate';
    }

    // Dan Da Dan
    if (combined.contains('dandadan') ||
        combined.contains('dan da dan') ||
        combined.contains('ダンダダン') ||
        id == 'dandadan' ||
        id.startsWith('dandadan-')) {
      if (season >= 2) return 'dandadan-s2';
      return 'dandadan';
    }

    // Re:Zero
    if (combined.contains('re:zero') ||
        combined.contains('rezero') ||
        combined.contains('kara hajimeru isekai') ||
        combined.contains('リゼロ') ||
        id == 'rezero-s3' ||
        id == 'rezero-s2' ||
        id == 'rezero') {
      if (season == 2) return 'rezero-s2';
      if (season >= 3) return 'rezero-s3';
      return 'rezero';
    }

    // Shigatsu wa Kimi no Uso (Your Lie in April)
    if (combined.contains('shigatsu') ||
        combined.contains('your lie in april') ||
        combined.contains('kimi no uso') ||
        id == 'shigatsu-wa-kimi') {
      return 'shigatsu-wa-kimi';
    }

    // 2. Canonical TV Series
    // Demon Slayer / Kimetsu no Yaiba
    if (combined.contains('demon slayer') ||
        combined.contains('kimetsu') ||
        combined.contains('tanjiro') ||
        combined.contains('nezuko') ||
        combined.contains('鬼滅の刃') ||
        id == '41370' ||
        id == '13745' ||
        id == '42586' ||
        id == '44081' ||
        id == '44389' ||
        id == '42765' ||
        id.startsWith('demon-slayer')) {
      if (season == 2) return 'demon-slayer-s2';
      if (season == 3) return 'demon-slayer-s3';
      if (season >= 4) return 'demon-slayer-s4';
      return 'demon-slayer';
    }

    // Attack on Titan / Shingeki no Kyojin
    if (combined.contains('attack on titan') ||
        combined.contains('shingeki') ||
        combined.contains('titan') ||
        combined.contains('eren yeager') ||
        combined.contains('eren jaeger') ||
        combined.split(RegExp(r'\W+')).contains('eren') ||
        combined.contains('進撃の巨人') ||
        id == '7442' ||
        id == 'attack-on-titan-final' ||
        id.startsWith('attack-on-titan')) {
      if (combined.contains('lost girls') ||
          combined.contains('junior high') ||
          combined.contains('chimi') ||
          combined.contains('ova') ||
          combined.contains('no regrets') ||
          combined.contains('chronicle') ||
          combined.contains('crimson bow') ||
          combined.contains('wings of freedom') ||
          combined.contains('roar of awakening') ||
          combined.contains('picture drama') ||
          combined.contains('last attack') ||
          combined.contains('part i') ||
          combined.contains('movie') ||
          combined.contains('film')) {
        return 'attack-on-titan-spinoff';
      }
      if (combined.contains('final chapters') || combined.contains('kanketsu')) {
        return combined.contains('special 2') || combined.contains('kouhen')
            ? 'attack-on-titan-final-2'
            : 'attack-on-titan-final-1';
      }
      if (combined.contains('final season')) {
        return combined.contains('part 2')
            ? 'attack-on-titan-s4-p2'
            : 'attack-on-titan-s4';
      }
      if (season == 2) return 'attack-on-titan-s2';
      if (season == 3) {
        return combined.contains('part 2')
            ? 'attack-on-titan-s3-p2'
            : 'attack-on-titan-s3';
      }
      if (season >= 4) return 'attack-on-titan-s4';
      return 'attack-on-titan';
    }

    // Happy Sugar Life
    if (combined.contains('happy sugar life') ||
        combined.contains('ハッピーシュガーライフ') ||
        id == '101351' ||
        id == 'happy-sugar-life') {
      return 'happy-sugar-life';
    }

    // Spirited Away (Sen to Chihiro no Kamikakushi)
    if (combined.contains('spirited away') ||
        combined.contains('sen to chihiro') ||
        combined.contains('千と千尋の神隠し') ||
        id == '199' ||
        id == 'spirited-away') {
      return 'spirited-away';
    }

    // 5 Centimeters per Second (Byousoku 5 Centimeter)
    if (combined.contains('5 centimeters per second') ||
        combined.contains('5cm per second') ||
        combined.contains('byousoku 5 centimeter') ||
        combined.contains('秒速５センチメートル') ||
        id == '1689' ||
        id == '5-cm-per-second') {
      return '5-cm-per-second';
    }

    // I Want to Eat Your Pancreas (Kimi no Suizou wo Tabetai)
    if (combined.contains('eat your pancreas') ||
        combined.contains('kimi no suizou') ||
        combined.contains('君の膵臓をたべたい') ||
        id == '99750' ||
        id == 'eat-your-pancreas') {
      return 'eat-your-pancreas';
    }

    // Delicious in Dungeon (Dungeon Meshi)
    if (combined.contains('delicious in dungeon') ||
        combined.contains('dungeon meshi') ||
        combined.contains('ダンジョン飯') ||
        id == '153518' ||
        id == 'dungeon-meshi') {
      return 'dungeon-meshi';
    }

    // Hotarubi no Mori e
    if (combined.contains('hotarubi no mori') ||
        combined.contains('forest of fireflies') ||
        combined.contains('蛍火の杜へ') ||
        id == '10408' ||
        id == 'hotarubi-no-mori-e') {
      return 'hotarubi-no-mori-e';
    }

    // Anohana
    if (combined.contains('anohana') ||
        combined.contains('ano hi mita hana') ||
        combined.contains('あの日見た花の名前') ||
        id == '9989' ||
        id == 'anohana') {
      return 'anohana';
    }

    // White Album 2
    if (combined.contains('white album 2') ||
        id == '18245' ||
        id == 'white-album-2') {
      return 'white-album-2';
    }

    // Seirei Gensouki: Spirit Chronicles (Season 1 & Season 2)
    if (combined.contains('seirei gensouki') ||
        combined.contains('spirit chronicles') ||
        combined.contains('精霊幻想記') ||
        id.startsWith('seirei-gensouki')) {
      if (season >= 3 || id == '217578') return 'seirei-gensouki-s3';
      if (season == 2 || id == '141182' || id == 'seirei-gensouki-s2') {
        return 'seirei-gensouki-s2';
      }
      return 'seirei-gensouki';
    }

    // Takopii no Genzai (Takopi's Original Sin, 6 Episodes)
    if (combined.contains('takopii') ||
        combined.contains('takopi') ||
        combined.contains('タコピー') ||
        id == '185407' ||
        id == '212539' ||
        id.startsWith('takopii-no-genzai')) {
      if (id == '212539' ||
          id == 'takopii-no-genzai-movie' ||
          combined.contains('arigatou, mata ashita') ||
          combined.contains('arigatou mata ashita') ||
          combined.contains('ありがとう、また明日')) {
        return 'takopii-no-genzai-movie';
      }
      return 'takopii-no-genzai';
    }

    // Gakkougurashi! (School-Live!, 12 Episodes)
    if (combined.contains('gakkougurashi') ||
        combined.contains('gakkou gurashi') ||
        combined.contains('gakkou-gurashi') ||
        combined.contains('school-live') ||
        combined.contains('がっこうぐらし') ||
        id == '20754' ||
        id == 'gakkougurashi') {
      return 'gakkougurashi';
    }

    // Mahou Shoujo Site (Magical Girl Site, 12 Episodes)
    if (combined.contains('mahou shoujo site') ||
        combined.contains('magical girl site') ||
        combined.contains('魔法少女サイト') ||
        id == '100010' ||
        id == 'mahou-shoujo-site') {
      return 'mahou-shoujo-site';
    }

    // Summer Pockets (incomplete/unavailable on Archive.org)
    if (combined.contains('summer pockets') ||
        id == '143200' ||
        id == 'summer-pockets') {
      return 'summer-pockets';
    }

    // Yuuki Yuuna wa Yuusha de Aru (incomplete on Archive.org)
    if (combined.contains('yuuki yuuna') ||
        combined.contains('yuki yuna') ||
        combined.contains('結城友奈') ||
        id == '20800' ||
        id == 'yuuki-yuuna') {
      return 'yuuki-yuuna';
    }

    // Higurashi no Naku Koro ni Gou (unavailable on Archive.org)
    if (combined.contains('higurashi') ||
        combined.contains('ひぐらし') ||
        id == '114446' ||
        id == 'higurashi-gou') {
      return 'higurashi-gou';
    }

    // Mahou Shoujo Madoka Magica (unavailable on Archive.org)
    if (combined.contains('madoka') ||
        combined.contains('まどか') ||
        id == '9756' ||
        id == 'madoka-magica') {
      return 'madoka-magica';
    }

    // Made in Abyss (unavailable in Japanese audio + hardsub MP4 on Archive.org)
    if (combined.contains('made in abyss') ||
        combined.contains('メイドインアビス') ||
        id == '97986' ||
        id == 'made-in-abyss') {
      return 'made-in-abyss';
    }

    // Momentary Lily (no burned-in subtitles on Archive.org MP4)
    if (combined.contains('momentary lily') ||
        combined.contains('もめんたりー') ||
        id == '177159' ||
        id == 'momentary-lily') {
      return 'momentary-lily';
    }

    // Granbelm (unavailable on Archive.org)
    if (combined.contains('granbelm') ||
        combined.contains('グランベルム') ||
        id == '108147' ||
        id == 'granbelm') {
      return 'granbelm';
    }

    // Fruits Basket (unavailable in Japanese audio + hardsub MP4 on Archive.org)
    if (combined.contains('fruits basket') ||
        combined.contains('フルーツバスケット') ||
        id.startsWith('fruits-basket')) {
      if (id == '136192' || combined.contains('prelude')) {
        return 'fruits-basket-prelude';
      }
      if (id == '120' || id == 'fruits-basket-2001') {
        return 'fruits-basket-2001';
      }
      if (season == 3 ||
          id == '124194' ||
          id == 'fruits-basket-s3' ||
          combined.contains('the final')) {
        return 'fruits-basket-s3';
      }
      if (season == 2 ||
          id == '111762' ||
          id == 'fruits-basket-s2' ||
          combined.contains('2nd season') ||
          combined.contains('season 2')) {
        return 'fruits-basket-s2';
      }
      return 'fruits-basket-s1';
    }

    // Golden Time (softsub MKV only on Archive.org)
    if (combined.contains('golden time') ||
        combined.contains('ゴールデンタイム') ||
        id == '17895' ||
        id == 'golden-time') {
      return 'golden-time';
    }

    // Yesterday wo Utatte (missing Episode 1 on Archive.org)
    if (combined.contains('yesterday wo utatte') ||
        combined.contains('sing yesterday for me') ||
        combined.contains('sing "yesterday" for me') ||
        combined.contains('イエスタデイをうたって') ||
        id == '109020' ||
        id == 'yesterday-wo-utatte') {
      return 'yesterday-wo-utatte';
    }

    // Masamune-kun no Revenge (unavailable in Japanese audio + hardsub MP4 on Archive.org)
    if (combined.contains('masamune-kun') ||
        combined.contains('masamune kun') ||
        combined.contains('政宗くん') ||
        id == '21857' ||
        id == '146953' ||
        id.startsWith('masamune-kun')) {
      if (season == 2 || id == '146953' || id == 'masamune-kun-s2' || combined.contains('revenge r')) {
        return 'masamune-kun-s2';
      }
      return 'masamune-kun';
    }

    // Yumemiru Danshi wa Genjitsushugisha (Russian dub only on Archive.org)
    if (combined.contains('yumemiru danshi') ||
        combined.contains('dreaming boy is a realist') ||
        combined.contains('夢見る男子') ||
        id == '157397' ||
        id == 'yumemiru-danshi') {
      return 'yumemiru-danshi';
    }

    // Araburu Kisetsu no Otome-domo yo. (missing Episodes 1-2 MP4 on Archive.org)
    if (combined.contains('araburu kisetsu') ||
        combined.contains('o maidens in your savage season') ||
        combined.contains('荒ぶる季節') ||
        id == '105932' ||
        id == 'araburu-kisetsu') {
      return 'araburu-kisetsu';
    }

    // Kamisama ni Natta Hi (incomplete on Archive.org)
    if (combined.contains('kamisama ni natta hi') ||
        combined.contains('the day i became a god') ||
        combined.contains('神様になった日') ||
        id == '118419' ||
        id == 'kamisama-ni-natta-hi') {
      return 'kamisama-ni-natta-hi';
    }

    // Servant x Service (unavailable on Archive.org)
    if (combined.contains('servant x service') ||
        combined.contains('servant × service') ||
        combined.contains('サーバント×サービス') ||
        id == '18119' ||
        id == 'servant-x-service') {
      return 'servant-x-service';
    }

    // Higehiro (unavailable on Archive.org)
    if (combined.contains('higehiro') ||
        combined.contains('hige wo soru') ||
        combined.contains('ひげを剃る') ||
        id == '114232' ||
        id == 'higehiro') {
      return 'higehiro';
    }

    // Just Because! (unavailable on Archive.org)
    if (combined.contains('just because') ||
        id == '98820' ||
        id == 'just-because') {
      return 'just-because';
    }

    // Perfect Blue (unavailable in Japanese audio + hardsub MP4 on Archive.org)
    if (combined.contains('perfect blue') ||
        combined.contains('パーフェクトブルー') ||
        id == '437' ||
        id == 'perfect-blue') {
      return 'perfect-blue';
    }

    // Shiki (unavailable on Archive.org)
    if (id == '7724' ||
        id == 'shiki' ||
        combined == 'shiki' ||
        combined.contains('屍鬼')) {
      return 'shiki';
    }

    // The Promised Neverland (Season 1 & 2, unavailable in Japanese audio + hardsub MP4 on Archive.org)
    if (combined.contains('promised neverland') ||
        combined.contains('yakusoku no neverland') ||
        combined.contains('約束のネバーランド') ||
        id == '101759' ||
        id == '108725' ||
        id.startsWith('promised-neverland')) {
      if (season == 2 || id == '108725' || id == 'promised-neverland-s2') {
        return 'promised-neverland-s2';
      }
      return 'promised-neverland-s1';
    }

    // Devilman Crybaby (unavailable on Archive.org)
    if (combined.contains('devilman crybaby') ||
        combined.contains('devilman: crybaby') ||
        id == '98460' ||
        id == 'devilman-crybaby') {
      return 'devilman-crybaby';
    }

    // That Time I Got Reincarnated as a Slime (Seasons 1-4, unavailable in Japanese audio + hardsub MP4 on Archive.org)
    if (combined.contains('reincarnated as a slime') ||
        combined.contains('tensei shitara slime') ||
        combined.contains('tensura') ||
        combined.contains('転生したらスライム') ||
        id.startsWith('tensura')) {
      if (season == 4 || id == '182205' || combined.contains('4th season') || combined.contains('season 4')) {
        return 'tensura-s4';
      }
      if (season == 3 || id == '156822' || combined.contains('3rd season') || combined.contains('season 3')) {
        return 'tensura-s3';
      }
      if (id == '116742' || (combined.contains('2nd season') && combined.contains('part 2')) || (combined.contains('season 2') && combined.contains('part 2'))) {
        return 'tensura-s2-p2';
      }
      if (season == 2 || id == '108511' || combined.contains('2nd season') || combined.contains('season 2')) {
        return 'tensura-s2';
      }
      return 'tensura-s1';
    }

    // Mushoku Tensei (Seasons 1-3, unavailable in Japanese audio + hardsub MP4 on Archive.org)
    if (combined.contains('mushoku tensei') ||
        combined.contains('jobless reincarnation') ||
        combined.contains('無職転生') ||
        id.startsWith('mushoku-tensei')) {
      if (season == 3 || id == '178789' || combined.contains('mushoku tensei iii') || combined.contains('season 3')) {
        return 'mushoku-tensei-s3';
      }
      if (id == '166873' || (combined.contains('season 2') && combined.contains('part 2')) || (combined.contains('mushoku tensei ii') && combined.contains('part 2'))) {
        return 'mushoku-tensei-s2-p2';
      }
      if (season == 2 || id == '146065' || combined.contains('mushoku tensei ii') || combined.contains('season 2')) {
        return 'mushoku-tensei-s2';
      }
      if (id == '127720' || combined.contains('part 2') || combined.contains('cour 2')) {
        return 'mushoku-tensei-s1-p2';
      }
      return 'mushoku-tensei-s1';
    }

    // Watashi ga Motete Dousunda / Kiss Him, Not Me (unavailable as 12-episode Japanese-audio + sub MP4 set)
    if (combined.contains('watashi ga motete dousunda') ||
        combined.contains('kiss him, not me') ||
        combined.contains('kiss him not me') ||
        combined.contains('kae serinuma') ||
        combined.contains('私がモテてどうすんだ') ||
        id == '21686' ||
        id == 'watashi-ga-motete-dousunda') {
      return 'watashi-ga-motete-dousunda';
    }

    // Campfire Cooking in Another World with My Absurd Skill (S1 & S2, 1080p MP4)
    if (combined.contains('campfire cooking') ||
        combined.contains('tondemo skill') ||
        combined.contains('とんでもスキル') ||
        id == '156067' ||
        id == '170577' ||
        id.startsWith('campfire-cooking')) {
      if (season == 2 || id == '170577' || id == 'campfire-cooking-s2' || combined.contains('hourou meshi 2')) {
        return 'campfire-cooking-s2';
      }
      return 'campfire-cooking-s1';
    }

    // Yuru Camp / Laid-Back Camp (S1-S3, unavailable on Archive.org)
    if (combined.contains('yuru camp') ||
        combined.contains('laid-back camp') ||
        combined.contains('ゆるキャン') ||
        id.startsWith('yuru-camp')) {
      if (season == 3 || id == '155908' || id == 'yuru-camp-s3') return 'yuru-camp-s3';
      if (season == 2 || id == '104459' || id == 'yuru-camp-s2') return 'yuru-camp-s2';
      return 'yuru-camp-s1';
    }

    // Non Non Biyori (S1-S3, unavailable in Japanese audio + hardsub EN/ID MP4)
    if (combined.contains('non non biyori') ||
        combined.contains('のんのんびより') ||
        id.startsWith('non-non-biyori')) {
      if (season == 3 || id == '109403' || id == 'non-non-biyori-s3' || combined.contains('nonstop')) {
        return 'non-non-biyori-s3';
      }
      if (season == 2 || id == '20694' || id == 'non-non-biyori-s2' || combined.contains('repeat')) {
        return 'non-non-biyori-s2';
      }
      return 'non-non-biyori-s1';
    }

    // Barakamon (incomplete on Archive.org)
    if (combined.contains('barakamon') ||
        combined.contains('ばらかもん') ||
        id == '20722' ||
        id == 'barakamon') {
      return 'barakamon';
    }

    // Natsume Yuujinchou (S1-S7, unavailable on Archive.org)
    if (combined.contains('natsume yuujinchou') ||
        combined.contains('natsume\'s book of friends') ||
        combined.contains('夏目友人帳') ||
        id.startsWith('natsume')) {
      if (season == 7 || id == '166611' || combined.contains('shichi')) return 'natsume-s7';
      if (season == 6 || id == '97983' || combined.contains('roku')) return 'natsume-s6';
      if (season == 5 || id == '21710' || combined.contains(' go')) return 'natsume-s5';
      if (season == 4 || id == '11665' || combined.contains(' shi')) return 'natsume-s4';
      if (season == 3 || id == '10379' || combined.contains(' san')) return 'natsume-s3';
      if (season == 2 || id == '5300' || combined.contains('zoku')) return 'natsume-s2';
      return 'natsume-s1';
    }

    // Mushishi (S1-S2, unavailable on Archive.org)
    if (combined.contains('mushishi') ||
        combined.contains('mushi-shi') ||
        combined.contains('蟲師') ||
        id.startsWith('mushishi')) {
      if (id == '20751' || id == 'mushishi-s2-p2' || combined.contains('zoku shou 2')) return 'mushishi-s2-p2';
      if (season == 2 || id == '20595' || id == 'mushishi-s2' || combined.contains('zoku shou')) return 'mushishi-s2';
      return 'mushishi-s1';
    }

    // Bocchi the Rock! (unavailable on Archive.org)
    if (combined.contains('bocchi the rock') ||
        combined.contains('ぼっち・ざ・ろっく') ||
        id == '130003' ||
        id == 'bocchi-the-rock') {
      return 'bocchi-the-rock';
    }

    // K-ON! (S1-S2, unavailable in Japanese audio + hardsub EN/ID MP4)
    if (combined.contains('k-on') ||
        combined.contains('けいおん') ||
        id == '5680' ||
        id == '7791' ||
        id.startsWith('k-on')) {
      if (season == 2 || id == '7791' || id == 'k-on-s2' || combined.contains('k-on!!')) return 'k-on-s2';
      return 'k-on-s1';
    }

    // Flying Witch (unavailable on Archive.org)
    if (combined.contains('flying witch') ||
        combined.contains('ふらいんぐうぃっち') ||
        id == '21284' ||
        id == 'flying-witch') {
      return 'flying-witch';
    }

    // Tenki no Ko / Weathering With You (Movie, Japanese Audio + English Sub)
    if (combined.contains('tenki no ko') ||
        combined.contains('weathering with you') ||
        combined.contains('天気の子') ||
        id == '106286' ||
        id == 'tenki-no-ko') {
      return 'tenki-no-ko';
    }

    // Otonari no Tenshi-sama Season 1 & 2 (12 Episodes each, Japanese Audio + English Sub 1080p)
    if (!isNumericId &&
        !isSpinOffOrExtra &&
        (combined.contains('otonari no tenshi') ||
            combined.contains('angel next door spoils me rotten') ||
            combined.contains('お隣の天使様') ||
            id.startsWith('otonari-'))) {
      if (season == 2 || id == 'otonari-s2' || combined.contains('2nd season') || combined.contains('season 2') || combined.contains('rotten2')) {
        return 'otonari-s2';
      }
      if (season <= 1) return 'otonari-s1';
    }

    // Zombie Land Saga (S1-S2, unavailable in Japanese audio + hardsub EN/ID MP4)
    if (combined.contains('zombie land saga') ||
        combined.contains('zombieland saga') ||
        combined.contains('ゾンビランドサガ') ||
        id.startsWith('zombieland-saga')) {
      if (season == 2 || id == '110733' || combined.contains('revenge')) return 'zombieland-saga-s2';
      return 'zombieland-saga-s1';
    }

    // Gimai Seikatsu (unavailable on Archive.org)
    if (combined.contains('gimai seikatsu') ||
        combined.contains('days with my stepsister') ||
        combined.contains('義妹生活') ||
        id == '152681' ||
        id == 'gimai-seikatsu') {
      return 'gimai-seikatsu';
    }

    // Charlotte (unavailable on Archive.org)
    if (id == '20997' || id == 'charlotte' || combined == 'charlotte') {
      return 'charlotte';
    }

    // MASHLE (S1-S2, unavailable on Archive.org)
    if (combined.contains('mashle') ||
        combined.contains('マッシュル') ||
        id.startsWith('mashle')) {
      if (season == 2 || id == '166610' || combined.contains('shinkakusha') || combined.contains('season 2')) return 'mashle-s2';
      return 'mashle-s1';
    }

    // GATE: Jieitai Kanochi nite, Kaku Tatakaeri (S1-S2, unavailable on Archive.org)
    if (combined.contains('gate: jieitai') ||
        combined.contains('gate jieitai') ||
        combined.contains('自衛隊 彼の地') ||
        id == '20994' ||
        id == '21364' ||
        id.startsWith('gate-s')) {
      if (season == 2 || id == '21364' || id == 'gate-s2' || combined.contains('part 2')) return 'gate-s2';
      return 'gate-s1';
    }

    // Girls und Panzer (unavailable on Archive.org)
    if (combined.contains('girls und panzer') ||
        combined.contains('ガールズ＆パンツァー') ||
        id == '14131' ||
        id == 'girls-und-panzer') {
      return 'girls-und-panzer';
    }

    // Gnosia (incomplete on Archive.org)
    if (combined.contains('gnosia') ||
        combined.contains('グノーシア') ||
        id == '185116' ||
        id == 'gnosia') {
      return 'gnosia';
    }

    // Kaoru Hana wa Rin to Saku / Waguri (unavailable on Archive.org)
    if (combined.contains('kaoru hana') ||
        combined.contains('fragrant flower blooms') ||
        combined.contains('waguri') ||
        combined.contains('薫る花は凛と咲く') ||
        id == '181444' ||
        id == 'kaoru-hana') {
      return 'kaoru-hana';
    }

    // WIND BREAKER (S1-S2, unavailable on Archive.org)
    if (combined.contains('wind breaker') ||
        id == '163270' ||
        id == '178680' ||
        id.startsWith('wind-breaker')) {
      if (season == 2 || id == '178680' || id == 'wind-breaker-s2') return 'wind-breaker-s2';
      return 'wind-breaker-s1';
    }

    // Super no Ura de Yani Suu Futari (unavailable on Archive.org)
    if (combined.contains('super no ura') ||
        combined.contains('smoking behind the supermarket') ||
        combined.contains('スーパーの裏でヤニ') ||
        id == '196187' ||
        id == 'super-no-ura') {
      return 'super-no-ura';
    }

    // 18 Romcom/Slice-of-Life titles (unavailable in Japanese audio + hardsub EN/ID MP4 on Archive.org)
    if (combined.contains('okitsura') || combined.contains('okinawa de suki') || id == '166699' || id == 'okitsura') return 'okitsura';
    if (combined.contains('mamahaha') || combined.contains('stepmom\'s daughter') || id == '136934' || id == 'mamahaha-no-tsurego') return 'mamahaha-no-tsurego';
    if (combined.contains('tejina') || combined.contains('magical sempai') || id == '105074' || id == 'tejina-senpai') return 'tejina-senpai';
    if (combined.contains('midara na ao') || combined.contains('ao-chan') || id == '105989' || id == 'ao-chan') return 'ao-chan';
    if (combined.contains('takamine-san') || combined.contains('haite kudasai') || id == '179965' || id == 'takamine-san') return 'takamine-san';
    if (combined.contains('class no daikirai') || combined.contains('girl i hate in my class') || id == '178462' || id == 'class-no-daikirai') return 'class-no-daikirai';
    if (combined.contains('fuufu ijou') || combined.contains('more than a married couple') || id == '141949' || id == 'fuufu-ijou') return 'fuufu-ijou';
    if (combined.contains('nozaki-kun') || combined.contains('nozaki kun') || id == '20668' || id == 'nozaki-kun') return 'nozaki-kun';
    if (combined == 'gamers!' || combined == 'gamers' || id == '97766' || id == 'gamers') return 'gamers';
    if (combined.contains('jii-san baa-san') || combined.contains('jiisan baasan') || combined.contains('jisan baasan') || combined.contains('grandpa and grandma turn young') || id == '168138' || id == 'jiisan-baasan') return 'jiisan-baasan';
    if (combined.contains('kashiwada-san') || combined.contains('kao ni denai') || id == '187940' || id == 'kashiwada-san') return 'kashiwada-san';
    if (combined.contains('hananoi') || combined.contains('condition called love') || id == '165855' || id == 'hananoi-kun') return 'hananoi-kun';
    if (combined.contains('kekkon suru') || combined.contains('365 days to the wedding') || id == '165790' || id == 'kekkon-suru') return 'kekkon-suru';
    if (combined.contains('hiatari futsuu') || combined.contains('hi atari futsuu') || combined.contains('tenshi-tsuki') || combined.contains('tenshi tsuki') || combined.contains('studio apartment, good lighting') || id == '169927' || id == 'hiatari-futsuu') return 'hiatari-futsuu';
    if (combined.contains('kubo-san') || combined.contains('kubo san') || combined.contains('kubo won\'t let me') || id == '148969' || id == 'kubo-san') return 'kubo-san';
    if (combined.contains('koi wa ameagari') || combined.contains('after the rain') || id == '98385' || id == 'koi-wa-ameagari') return 'koi-wa-ameagari';
    if (combined.contains('make heroine') || combined.contains('makeine') || combined.contains('too many losing heroines') || id == '171457' || id == 'make-heroine') return 'make-heroine';
    if (combined.contains('shiunji') || id == '174802' || id == 'shiunji-ke') return 'shiunji-ke';
    if (!isNumericId && !isSpinOffOrExtra && (combined.contains('bungo stray dogs') || combined.contains('bungou stray dogs') || id.startsWith('bungo-stray-dogs'))) {
      if (season == 5 || id == 'bungo-stray-dogs-s5' || combined.contains('5th season') || combined.contains('season 5')) return 'bungo-stray-dogs-s5';
      if (season == 4 || id == 'bungo-stray-dogs-s4' || combined.contains('4th season') || combined.contains('season 4')) return 'bungo-stray-dogs-s4';
      if (season == 3 || id == 'bungo-stray-dogs-s3' || combined.contains('3rd season') || combined.contains('season 3')) return 'bungo-stray-dogs-s3';
      if (season == 2 || id == 'bungo-stray-dogs-s2' || combined.contains('2nd season') || combined.contains('season 2')) return 'bungo-stray-dogs-s2';
      if (season <= 1) return 'bungo-stray-dogs-s1';
    }
    if (!isNumericId && !isSpinOffOrExtra && (combined.contains('violet evergarden') || id == 'violet-evergarden') && season <= 1) return 'violet-evergarden';
    if (!isNumericId && !isSpinOffOrExtra && (combined.contains('hyouka') || id == 'hyouka') && season <= 1) return 'hyouka';
    if (!isNumericId && !isSpinOffOrExtra && (combined.contains('komi-san') || combined.contains('komi san') || combined.contains('komi can\'t communicate') || combined.contains('komyushou') || id.startsWith('komi-san'))) {
      if (season == 2 || id == 'komi-san-s2' || combined.contains('season 2') || combined.contains('part 2') || combined.contains('desu. 2') || combined.contains('desu 2')) return 'komi-san-s2';
      if (season <= 1) return 'komi-san-s1';
    }
    if (!isNumericId && !isSpinOffOrExtra && (combined.contains('saiki kusuo') || combined.contains('saiki k.') || id == 'saiki-k-s2')) {
      if (season == 2 || id == 'saiki-k-s2' || title.toLowerCase().contains(' 2')) return 'saiki-k-s2';
    }
    if (!isNumericId && !isSpinOffOrExtra && (combined.contains('shangri-la frontier') || combined.contains('shangri la frontier') || id.startsWith('shangri-la-frontier'))) {
      if (season == 2 || id == 'shangri-la-frontier-s2' || combined.contains('2nd season') || combined.contains('season 2')) return 'shangri-la-frontier-s2';
      if (season <= 1) return 'shangri-la-frontier-s1';
    }
    if (!isNumericId && !isSpinOffOrExtra && (combined.contains('grand blue') || id.startsWith('grand-blue'))) {
      if (season == 2 || id == 'grand-blue-s2' || combined.contains('season 2') || combined.contains('2nd season')) return 'grand-blue-s2';
      if (season <= 1) return 'grand-blue-s1';
    }
    if (!isNumericId && !isSpinOffOrExtra && (combined.contains('kyoukai no kanata') || combined.contains('beyond the boundary') || id == 'kyoukai-no-kanata') && season <= 1) return 'kyoukai-no-kanata';
    if (!isNumericId && !isSpinOffOrExtra && (combined.contains('noragami') || id == 'noragami') && !combined.contains('aragoto') && season <= 1) return 'noragami';
    if (!isNumericId && !isSpinOffOrExtra && (combined.contains('youjo senki') || combined.contains('tanya the evil') || id == 'youjo-senki') && season <= 1) return 'youjo-senki';
    if (!isNumericId && !isSpinOffOrExtra && (combined.contains('shokugeki no souma') || combined.contains('food wars') || id == 'food-wars-s1') && season <= 1) return 'food-wars-s1';
    if (!isNumericId && !isSpinOffOrExtra && (combined.contains('dungeon ni deai') || combined.contains('danmachi') || combined.contains('pick up girls in a dungeon') || id.startsWith('danmachi-')) && !combined.contains('sword oratoria') && !combined.contains('orion')) {
      if (season == 5 || id == 'danmachi-s5' || combined.contains('houjou no megami')) return 'danmachi-s5';
      if (id == 'danmachi-s4-p2' || combined.contains('yakusai') || combined.contains('part 2')) return 'danmachi-s4-p2';
      if (season == 4 || id == 'danmachi-s4-p1' || combined.contains('meikyuu') || combined.contains(' iv')) return 'danmachi-s4-p1';
      if (season == 3 || id == 'danmachi-s3' || combined.contains(' iii')) return 'danmachi-s3';
      if (season == 2 || id == 'danmachi-s2' || combined.contains(' ii')) return 'danmachi-s2';
      if (season <= 1) return 'danmachi-s1';
    }
    if (!isNumericId && !isSpinOffOrExtra && (combined.contains('tsuki ga michibiku') || combined.contains('tsukimichi') || combined.contains('moonlit fantasy') || id.startsWith('tsukimichi-'))) {
      if (season == 2 || id == 'tsukimichi-s2' || combined.contains('2nd season') || combined.contains('season 2')) return 'tsukimichi-s2';
      if (season <= 1) return 'tsukimichi-s1';
    }
    if (!isNumericId && !isSpinOffOrExtra && (combined.contains('arifureta') || id.startsWith('arifureta-'))) {
      if (season == 3 || id == 'arifureta-s3' || combined.contains('3rd season') || combined.contains('season 3')) return 'arifureta-s3';
      if (season == 2 || id == 'arifureta-s2' || combined.contains('2nd season') || combined.contains('season 2')) return 'arifureta-s2';
      if (season <= 1) return 'arifureta-s1';
    }
    if (!isNumericId && !isSpinOffOrExtra && (combined.contains('bofuri') || combined.contains('bougyoryoku ni kyokufuri') || id.startsWith('bofuri-'))) {
      if (season == 2 || id == 'bofuri-s2' || combined.contains('season 2') || combined.contains('omoimasu. 2') || combined.contains('omoimasu 2')) return 'bofuri-s2';
      if (season <= 1) return 'bofuri-s1';
    }
    if (!isNumericId && !isSpinOffOrExtra && (combined.contains('shinchou yuusha') || combined.contains('cautious hero') || id == 'cautious-hero') && season <= 1) return 'cautious-hero';
    if (!isNumericId && !isSpinOffOrExtra && (combined.contains('grimgar') || id == 'grimgar') && season <= 1) return 'grimgar';
    if (!isNumericId && !isSpinOffOrExtra && (combined.contains('kumo desu ga') || combined.contains('so i\'m a spider') || id == 'kumo-desu-ga') && season <= 1) return 'kumo-desu-ga';
    if (!isNumericId && !isSpinOffOrExtra && (combined.contains('sekai saikou no ansatsusha') || combined.contains('world\'s finest assassin') || id == 'worlds-finest-assassin') && season <= 1) return 'worlds-finest-assassin';
    if (!isNumericId && !isSpinOffOrExtra && (combined.contains('chiyu mahou') || combined.contains('wrong way to use healing') || id == 'wrong-way-healing') && season <= 1) return 'wrong-way-healing';
    if (!isNumericId && !isSpinOffOrExtra && (combined.contains('dosanko gal') || combined.contains('hokkaido gals') || id == 'hokkaido-gals') && season <= 1) return 'hokkaido-gals';
    if (!isNumericId && !isSpinOffOrExtra && (combined.contains('maou no ore ga dorei elf') || combined.contains('archdemon\'s dilemma') || id == 'archdemon-dilemma') && season <= 1) return 'archdemon-dilemma';
    if (!isNumericId && !isSpinOffOrExtra && (combined.contains('rakudai kishi') || combined.contains('chivalry of a failed knight') || id == 'rakudai-kishi') && season <= 1) return 'rakudai-kishi';
    if (!isNumericId && (id == 'black-clover-movie' || combined.contains('sword of the wizard king') || combined.contains('mahou tei no ken'))) return 'black-clover-movie';
    if (!isNumericId && (id == 'overlord-movie' || combined.contains('sei oukoku-hen') || combined.contains('sacred kingdom'))) return 'overlord-movie';
    if (!isNumericId && (id == 'youjo-senki-movie' || ((combined.contains('youjo senki') || combined.contains('tanya the evil')) && combined.contains('movie') && !combined.contains('pasta')))) return 'youjo-senki-movie';
    if (!isNumericId && (id == 'uma-musume-rttt-movie' || (combined.contains('road to the top') && combined.contains('movie')))) return 'uma-musume-rttt-movie';
    if (!isNumericId && (id == 'uma-musume-new-era-movie' || combined.contains('beginning of a new era') || combined.contains('shinjidai no tobira') || combined.contains('shin jidai no tobira'))) return 'uma-musume-new-era-movie';
    if (!isNumericId && (id == 'ngnl-zero' || combined.contains('no game no life zero') || combined.contains('no game, no life zero'))) return 'ngnl-zero';
    if (!isNumericId && (id == 'digimon-kizuna' || combined.contains('last evolution kizuna'))) return 'digimon-kizuna';
    if (!isNumericId && (id == 'aura-movie' || combined.contains('maryuuinkouga') || combined.contains('maryuuin kouga'))) return 'aura-movie';
    if (!isNumericId && (id == 'danmachi-orion' || combined.contains('orion no ya') || combined.contains('arrow of the orion'))) return 'danmachi-orion';
    if (!isNumericId && (id == 'healin-precure-movie' || (combined.contains('healin') && combined.contains('precure') && combined.contains('movie')))) return 'healin-precure-movie';
    if (!isNumericId && (id == 'tagatame-alchemist' || combined.contains('ta ga tame no alchemist') || combined.contains('for whom the alchemist exists'))) return 'tagatame-alchemist';
    if (!isNumericId && (id == 'isekai-meikyuu-harem' || combined.contains('isekai meikyuu de harem') || combined.contains('harem in the labyrinth'))) return 'isekai-meikyuu-harem';
    if (!isNumericId && (id == 'kaifuku-jutsushi' || combined.contains('kaifuku jutsushi') || combined.contains('redo of healer'))) return 'kaifuku-jutsushi';
    if (!isNumericId && (id == 'high-school-dxd-hero' || combined.contains('high school dxd hero') || combined.contains('highschool dxd hero'))) return 'high-school-dxd-hero';
    if (!isNumericId && (id == 'masou-gakuen-hxh' || combined.contains('masou gakuen') || combined.contains('hybrid x heart'))) return 'masou-gakuen-hxh';

    // Jujutsu Kaisen
    if (combined.contains('jujutsu') ||
        combined.contains('itadori') ||
        combined.contains('sukuna') ||
        combined.contains('gojo') ||
        combined.contains('呪術廻戦') ||
        id == '43806' ||
        id.startsWith('jujutsu-kaisen')) {
      if (season == 2) return 'jujutsu-kaisen-s2';
      if (season >= 3) return 'jujutsu-kaisen-s3';
      return 'jujutsu-kaisen';
    }

    // Boku no Kokoro no Yabai Yatsu / The Dangers in My Heart (TV S1 & S2 only)
    if ((combined.contains('boku no kokoro') ||
            combined.contains('dangers in my heart') ||
            combined.contains('僕の心のヤバイやつ') ||
            id.startsWith('boku-no-kokoro')) &&
        !combined.contains('movie') &&
        !combined.contains('special') &&
        !combined.contains('twi-yaba') &&
        !combined.contains('3rd') &&
        season <= 2) {
      if (season == 2 || id == '166216' || id == 'boku-no-kokoro-s2') {
        return 'boku-no-kokoro-s2';
      }
      return 'boku-no-kokoro';
    }

    // Tokyo Revengers
    if (combined.contains('tokyo revengers') ||
        combined.contains('takemichi') ||
        combined.contains('revengers') ||
        combined.contains('東京リベンジャーズ') ||
        id == '48960' ||
        id == '42249' ||
        id == '43321' ||
        id.startsWith('tokyo-revengers')) {
      if (season == 2) return 'tokyo-revengers-s2';
      if (season == 3) return 'tokyo-revengers-s3';
      if (season >= 4 || id == 'tokyo-revengers-s4' || id == '48960') return 'tokyo-revengers-s4';
      return 'tokyo-revengers';
    }

    // Solo Leveling
    if (combined.contains('solo leveling') ||
        combined.contains('sung jinwoo') ||
        combined.contains('jinwoo') ||
        combined.contains('shadow monarch') ||
        combined.contains('俺だけレベルアップな件') ||
        id == '46231' ||
        id == '46112' ||
        id.startsWith('solo-leveling')) {
      if (season >= 2) return 'solo-leveling-s2';
      return 'solo-leveling';
    }

    // Boku no Hero Academia / My Hero Academia
    if (combined.contains('hero academia') ||
        combined.contains('boku no hero') ||
        combined.contains('my hero academia') ||
        combined.contains('deku') ||
        combined.contains('all might') ||
        combined.contains('僕のヒーローアカデミア') ||
        id == '11469' ||
        id == 'bokuno-hero-s8' ||
        id.startsWith('boku-no-hero') ||
        id.startsWith('my-hero-academia')) {
      if (season >= 8) return 'my-hero-academia-s8';
      if (season >= 2) return 'my-hero-academia-s$season';
      return 'my-hero-academia';
    }

    // Sousou no Frieren
    if (combined.contains('frieren') ||
        combined.contains('sousou') ||
        combined.contains('葬送のフリーレン') ||
        id == '52991' ||
        id == '46569' ||
        id.startsWith('frieren')) {
      if (season >= 2) return 'frieren-s2';
      return 'frieren';
    }

    // Death Note
    if (combined.contains('death note') ||
        combined.contains('light yagami') ||
        combined.contains('ryuk') ||
        combined.contains('デスノート') ||
        id == '1376' ||
        id == 'death-note') {
      return 'death-note';
    }

    // Naruto
    if (combined.contains('naruto') ||
        combined.contains('shippuden') ||
        combined.contains('sasuke') ||
        combined.contains('hokage') ||
        id == '3936' ||
        id == '11' ||
        id == 'naruto') {
      return 'naruto';
    }

    // One Piece
    if (combined.contains('one piece') ||
        combined.contains('luffy') ||
        combined.contains('straw hat') ||
        combined.contains('zoro') ||
        id == '12' ||
        id == 'one-piece') {
      return 'one-piece';
    }

    // Chainsaw Man
    if (combined.contains('chainsaw') ||
        combined.contains('denji') ||
        combined.contains('makima') ||
        combined.contains('チェンソーマン') ||
        id == '40321' ||
        id == 'chainsaw-man') {
      return 'chainsaw-man';
    }

    // Spy x Family
    if (combined.contains('spy x family') ||
        combined.contains('spyxfamily') ||
        combined.contains('anya') ||
        combined.contains('loid') ||
        id == '41992' ||
        id.startsWith('spy-x-family')) {
      if (season == 2 || id == '158927') return 'spy-x-family-s2';
      if (season >= 3 || id == '177937') return 'spy-x-family-s3';
      return 'spy-x-family';
    }

    // Bleach
    if (combined.contains('bleach') ||
        combined.contains('ichigo') ||
        combined.contains('shinigami') ||
        combined.contains('ブリーチ') ||
        id.startsWith('bleach')) {
      if (season >= 2 || combined.contains('tybw') || combined.contains('sennen kessen') || combined.contains('thousand year blood war')) {
        return 'bleach-tybw';
      }
      return 'bleach';
    }

    // Hunter x Hunter
    if (combined.contains('hunter x hunter') ||
        combined.contains('hunterxhunter') ||
        combined.contains('gon freecss') ||
        combined.contains('ハンター×ハンター') ||
        id == 'hunter-x-hunter') {
      return 'hunter-x-hunter';
    }

    // Fullmetal Alchemist
    if (combined.contains('fullmetal') ||
        combined.contains('alchemist') ||
        combined.contains('edward elric') ||
        combined.contains('鋼の錬金術師') ||
        id == 'fullmetal-alchemist') {
      return 'fullmetal-alchemist';
    }

    // Mushoku Tensei
    if (combined.contains('mushoku tensei') ||
        combined.contains('rudeus') ||
        combined.contains('無職転生') ||
        id.startsWith('mushoku-tensei')) {
      if (season == 2) return 'mushoku-tensei-s2';
      if (season >= 3) return 'mushoku-tensei-s3';
      return 'mushoku-tensei';
    }

    // Tensura / That Time I Got Reincarnated as a Slime
    if (combined.contains('tensura') ||
        combined.contains('slime datta ken') ||
        combined.contains('rimuru') ||
        combined.contains('転生したらスライムだった件') ||
        id.startsWith('tensura')) {
      if (season == 2) return 'tensura-s2';
      if (season == 3) return 'tensura-s3';
      if (season >= 4) return 'tensura-s4';
      return 'tensura';
    }

    // Kaiju No. 8
    if (combined.contains('kaiju') ||
        combined.contains('kafka') ||
        combined.contains('怪獣8号') ||
        id.startsWith('kaiju-no-8')) {
      if (season >= 2) return 'kaiju-no-8-s2';
      return 'kaiju-no-8';
    }

    // Oshi no Ko
    if (combined.contains('oshi no ko') ||
        combined.contains('推しの子') ||
        combined.contains('aqua hoshino') ||
        id.startsWith('oshi-no-ko')) {
      if (season == 2) return 'oshi-no-ko-s2';
      if (season >= 3) return 'oshi-no-ko-s3';
      return 'oshi-no-ko';
    }

    // Blue Lock
    if (combined.contains('blue lock') ||
        combined.contains('bluelock') ||
        combined.contains('isagi') ||
        combined.contains('ブルーロック') ||
        id == 'blue-lock-vs-u20' ||
        id == 'blue-lock') {
      return 'blue-lock';
    }

    // Kaguya-sama
    if (combined.contains('kaguya') ||
        combined.contains('かぐや様') ||
        id.startsWith('kaguya-sama')) {
      if (season == 2) return 'kaguya-sama-s2';
      if (season == 3) return 'kaguya-sama-s3';
      if (season >= 4) return 'kaguya-sama-s4';
      return 'kaguya-sama';
    }

    // Horimiya
    if (combined.contains('horimiya') ||
        combined.contains('hori') ||
        combined.contains('miyamura') ||
        id == 'horimiya-piece' ||
        id == 'horimiya') {
      return 'horimiya';
    }

    // 5-toubun no Hanayome (Movie only; S1-S2 are Dual-Audio)
    if (combined.contains('5-toubun') ||
        combined.contains('gotoubun') ||
        combined.contains('quintessential quintuplets') ||
        combined.contains('五等分') ||
        id == 'gotoubun-special' ||
        id == 'gotoubun-movie' ||
        id == 'gotoubun') {
      if (!isNumericId &&
          (id == 'gotoubun-movie' ||
              combined.contains('movie') ||
              combined.contains('film'))) {
        return 'gotoubun-movie';
      }
      return 'gotoubun';
    }

    // Kimi ni Todoke
    if (combined.contains('kimi ni todoke') ||
        combined.contains('sawako') ||
        combined.contains('君に届け') ||
        id.startsWith('kimi-ni-todoke')) {
      if (season == 2) return 'kimi-ni-todoke-s2';
      if (season >= 3) return 'kimi-ni-todoke-s3';
      return 'kimi-ni-todoke';
    }

    // Ao Haru Ride
    if (combined.contains('ao haru ride') ||
        combined.contains('アオハライド') ||
        combined.contains('futaba') ||
        id == 'ao-haru-ride') {
      return 'ao-haru-ride';
    }

    // Code Geass
    if (combined.contains('code geass') ||
        combined.contains('lelouch') ||
        combined.contains('コードギアス') ||
        id == 'code-geass') {
      return 'code-geass';
    }

    // 86 Eighty-Six
    if (combined.contains('eighty six') ||
        combined.contains('eighty-six') ||
        combined.contains('エイティシックス') ||
        combined.contains('lena') ||
        id == 'eighty-six') {
      return 'eighty-six';
    }

    // Erased / Boku dake ga Inai Machi
    if (combined.contains('erased') ||
        combined.contains('僕だけがいない街') ||
        combined.contains('satoru fujinuma') ||
        id == 'erased') {
      return 'erased';
    }

    // Monster
    if (combined.contains('kenzo tenma') ||
        combined.contains('モンスター') ||
        id == 'monster') {
      return 'monster';
    }

    // Parasyte
    if (combined.contains('parasyte') ||
        combined.contains('parasit') ||
        combined.contains('寄生獣') ||
        combined.contains('shinichi') ||
        id == 'parasyte') {
      return 'parasyte';
    }

    // Overlord (S1-S4)
    if (!isNumericId &&
        !isSpinOffOrExtra &&
        !combined.contains('pleiades') &&
        !combined.contains('sacred kingdom') &&
        !combined.contains('undead king') &&
        !combined.contains('dark hero') &&
        (combined.contains('overlord') ||
            combined.contains('ainz') ||
            combined.contains('nazarick') ||
            combined.contains('オーバーロード') ||
            id.startsWith('overlord-'))) {
      if (season == 4 || id == 'overlord-s4' || combined.contains('overlord iv')) return 'overlord-s4';
      if (season == 3 || id == 'overlord-s3' || combined.contains('overlord iii')) return 'overlord-s3';
      if (season == 2 || id == 'overlord-s2' || combined.contains('overlord ii')) return 'overlord-s2';
      if (season <= 1) return 'overlord-s1';
    }

    // Tate no Yuusha
    if (combined.contains('tate no yuusha') ||
        combined.contains('shield hero') ||
        combined.contains('naofumi') ||
        combined.contains('盾の勇者') ||
        id.startsWith('tate-no-yuusha')) {
      if (season == 2) return 'tate-no-yuusha-s2';
      if (season == 3) return 'tate-no-yuusha-s3';
      if (season >= 4) return 'tate-no-yuusha-s4';
      return 'tate-no-yuusha';
    }

    // Kage no Jitsuryokusha / The Eminence in Shadow
    if (!isNumericId &&
        !isSpinOffOrExtra &&
        (combined.contains('kage no jitsuryoku') ||
            combined.contains('eminence in shadow') ||
            combined.contains('shadow master') ||
            combined.contains('cid kage') ||
            combined.contains('陰の実力者') ||
            id.startsWith('kage-no-jitsuryokusha'))) {
      if (season == 2 ||
          id == 'kage-no-jitsuryokusha-s2' ||
          combined.contains('2nd season') ||
          combined.contains('season 2')) {
        return 'kage-no-jitsuryokusha-s2';
      }
      if (season <= 1) return 'kage-no-jitsuryokusha';
    }

    // Kuroko no Basket
    if (combined.contains('kuroko') ||
        combined.contains('黒子のバスケ') ||
        id == 'kuroko-no-basket') {
      return 'kuroko-no-basket';
    }

    // One Punch Man
    if (combined.contains('one punch') ||
        combined.contains('one-punch') ||
        combined.contains('saitama') ||
        combined.contains('ワンパンマン') ||
        id == 'one-punch-man' ||
        id == 'one-punch-man-s2' ||
        id == '21087' ||
        id == '102194' ||
        id == '97668') {
      if (season >= 2 || id == '102194' || id == '97668' || combined.contains('season 2') || combined.contains('2nd season')) {
        return 'one-punch-man-s2';
      }
      return 'one-punch-man';
    }

    // Yosuga no Sora
    if (combined.contains('yosuga no sora') ||
        combined.contains('yosuga') ||
        combined.contains('kasugano') ||
        combined.contains('ヨスガノソラ') ||
        id == '8861' ||
        id == 'yosuga-no-sora') {
      return 'yosuga-no-sora';
    }

    // Fallback for ANY OTHER anime that has a season indicator
    if (season == 2) return 'season-2-fallback';
    if (season == 3) return 'season-3-fallback';
    if (season >= 4) return 'season-4-fallback';

    return 'unknown';
  }

  // --- Demon Slayer Season 1 (26 Episodes, Japanese Audio + Sub Indo / Eng Sub) ---
  static List<_AnimeStreamEntry> _buildKnySeason1() {
    return List.generate(26, (index) {
      final epNum = index + 1;
      final url = 'https://archive.org/download/knys1/KNYS1-E$epNum.mp4';
      final s3Url = 'https://archive.org/cors/knys1/KNYS1-E$epNum.mp4';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    });
  }

  // --- Demon Slayer Season 2 (11 Episodes, Entertainment District Arc, Japanese Audio + Sub Indo) ---
  static List<_AnimeStreamEntry> _buildKnySeason2() {
    return List.generate(11, (index) {
      final epNum = index + 1;
      final epStr = epNum.toString().padLeft(2, '0');
      final fileName = epNum == 11
          ? 'Otakudesu.io_KnY.Yh--11_End_720p.mp4'
          : 'Otakudesu.io_KnY.Yh--${epStr}_720p.mp4';
      final url = 'https://archive.org/download/otakudesu.io-kn-y.-yh-01-720p/$fileName';
      final s3Url = 'https://archive.org/cors/otakudesu.io-kn-y.-yh-01-720p/$fileName';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    });
  }

  // --- Demon Slayer Season 3 (11 Episodes, Swordsmith Village Arc) ---
  static List<_AnimeStreamEntry> _buildKnySeason3() {
    return List.generate(11, (index) {
      final epNum = index + 1;
      final url =
          'https://archive.org/download/knyhgh1243ekrngtfkmrgtihj/knyhgh1243ekrngtfkmrgtihj-hd-$epNum.mp4';
      final s3Url =
          'https://archive.org/cors/knyhgh1243ekrngtfkmrgtihj/knyhgh1243ekrngtfkmrgtihj-hd-$epNum.mp4';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    });
  }

  // --- Demon Slayer Season 4 (8 Episodes, Hashira Training Arc) ---
  static List<_AnimeStreamEntry> _buildKnySeason4() {
    return List.generate(8, (index) {
      final epNum = index + 1;
      final url =
          'https://archive.org/download/knyhgh1243ekrngtfkmrgtihj/knyhgh1243ekrngtfkmrgtihj-hd-$epNum.mp4';
      final s3Url =
          'https://archive.org/cors/knyhgh1243ekrngtfkmrgtihj/knyhgh1243ekrngtfkmrgtihj-hd-$epNum.mp4';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    });
  }

  // --- Boku no Kokoro no Yabai Yatsu Season 1 (12 Episodes, Japanese Audio + Sub Eng) ---
  static List<_AnimeStreamEntry> _buildBokuNoKokoroS1() {
    const itemId =
        'the-dangers-in-my-heart-boku-no-kokoro-no-yabai-yatsu-seasons-1-and-2-ona';
    const folder = 'The Dangers in My Heart  Boku no Kokoro no Yabai Yatsu Season 1';
    const files = [
      'The Dangers in My Heart S01E01_I Was Stolen Away .mp4',
      'The Dangers in My Heart S01E02_I Died .mp4',
      'The Dangers in My Heart S01E03_I Want to Hold You .mp4',
      'The Dangers in My Heart S01E04_I Have a Mental Illness .mp4',
      'The Dangers in My Heart S01E05_We Got Separated .mp4',
      'The Dangers in My Heart S01E06_I Melted .mp4',
      'The Dangers in My Heart S01E07_We Traded Places .mp4',
      'The Dangers in My Heart S01E08_I Had a Dream .mp4',
      'The Dangers in My Heart S01E09_I Hate Yamada .mp4',
      'The Dangers in My Heart S01E10_We Walked Slowly .mp4',
      'The Dangers in My Heart S01E11_We Are a Bit Alike .mp4',
      'The Dangers in My Heart S01E12_I Wanted to Be Seen .mp4',
    ];
    final encodedFolder = Uri.encodeComponent(folder);
    return files.map((file) {
      final encodedFile = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encodedFolder/$encodedFile';
      final s3Url = 'https://archive.org/cors/$itemId/$encodedFolder/$encodedFile';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList(growable: false);
  }

  // --- Boku no Kokoro no Yabai Yatsu Season 2 (13 Episodes, Japanese Audio + Sub Eng) ---
  static List<_AnimeStreamEntry> _buildBokuNoKokoroS2() {
    const itemId =
        'the-dangers-in-my-heart-boku-no-kokoro-no-yabai-yatsu-seasons-1-and-2-ona';
    const folder = 'The Dangers in My Heart  Boku no Kokoro no Yabai Yatsu Season 2';
    const files = [
      'The Dangers in My Heart S02E01_We`re Searching .mp4',
      'The Dangers in My Heart S02E02_I`m Growing Up .mp4',
      'The Dangers in My Heart S02E03_Yamada and I .mp4',
      'The Dangers in My Heart S02E04_Yamada Likes... .mp4',
      'The Dangers in My Heart S02E05_I Want to Know .mp4',
      'The Dangers in My Heart S02E06_I`m Visiting Yamada .mp4',
      'The Dangers in My Heart S02E07_We`re Overflowing .mp4',
      'The Dangers in My Heart S02E08_We Stayed Up Late .mp4',
      'The Dangers in My Heart S02E09_We Promised .mp4',
      'The Dangers in My Heart S02E10_I Want to Love Yamada .mp4',
      'The Dangers in My Heart S02E11_I Don`t Want to Lose .mp4',
      'The Dangers in My Heart S02E12_I Want to Tell Her .mp4',
      'The Dangers in My Heart S02E13_I, We, Fell in Love .mp4',
    ];
    final encodedFolder = Uri.encodeComponent(folder);
    return files.map((file) {
      final encodedFile = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encodedFolder/$encodedFile';
      final s3Url = 'https://archive.org/cors/$itemId/$encodedFolder/$encodedFile';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList(growable: false);
  }

  // --- Demon Slayer: Mugen Ressha-hen TV Arc (7 Episodes, Japanese Audio + Sub Indo 720p) ---
  static List<_AnimeStreamEntry> _buildKnyMugenTv() {
    const files = [
      'Otakudesu.io_KnY.MRh--01_720p.mp4',
      'Otakudesu.io_KnY.MRh--02_720p.mp4',
      'Otakudesu.io_KnY.MRh--03_720p.mp4',
      'Otakudesu.io_KnY.MRh--04_720p.mp4',
      'Otakudesu.io_KnY.MRh--05_720p.mp4',
      'Otakudesu.io_KnY.MRh--06_720p.mp4',
      'Otakudesu.io_KnY.MRh--07_End_720p.mp4',
    ];
    return files.map((f) {
      final encoded = Uri.encodeComponent(f);
      final url =
          'https://archive.org/download/otakudesu.io-kn-y.-mrh-03-720p_202608/$encoded';
      final s3Url =
          'https://archive.org/cors/otakudesu.io-kn-y.-mrh-03-720p_202608/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Demon Slayer Movie / Mugen Train (Feature Film - Unavailable per atomicity) ---
  static List<_AnimeStreamEntry> _buildKnyMovie() {
    return const [];
  }

  // --- Attack on Titan Season 1 (25 Episodes, Japanese Audio + Eng Sub 1080p BluRay) ---
  static List<_AnimeStreamEntry> _buildAotSeason1() {
    return List.generate(25, (index) {
      final titlePart = OwnerVideoRepository.aotS1Titles[index];
      final fileName =
          'Attack on Titan (2013) - $titlePart (1080p BluRay x265 ImE).mp4';
      final encoded = Uri.encodeComponent(
              'Attack on Titan (2013) Season 1 S01 (1080p BluRay x265 HEVC 10bit AAC 5.1 ImE) REPACK/$fileName')
          .replaceAll('%2F', '/');
      final url = 'https://archive.org/download/aot-s-1/$encoded';
      final s3Url = 'https://archive.org/cors/aot-s-1/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    });
  }

  // --- Jujutsu Kaisen Season 1 (24 Episodes, ~24m each, BluRay Japanese Audio) ---
  static List<_AnimeStreamEntry> _buildJjkSeason1() {
    return List.generate(24, (index) {
      final epNum = index + 1;
      final pad = epNum.toString().padLeft(2, '0');
      final fileName =
          'Jujutsu Kaisen (2020) - S01E$pad (1080p BluRay AV1 10bit Opus 2.0 KaNNa).mp4';
      final encoded = Uri.encodeComponent(fileName);
      final url = 'https://archive.org/download/jjk-s01CBT/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: url.replaceAll('/download/', '/cors/'),
        server4Url: url,
      );
    });
  }

  // --- Jujutsu Kaisen 0 Movie (104 Minutes) ---
  static List<_AnimeStreamEntry> _buildJjk0() {
    const url =
        'https://archive.org/download/anime-pahe-jujutsu-kaisen-0-movie-01-bd-804p-vodes/AnimePahe_Jujutsu_Kaisen_0_Movie_-_01_BD_804p_Vodes.mp4';
    const s3Url =
        'https://archive.org/cors/anime-pahe-jujutsu-kaisen-0-movie-01-bd-804p-vodes/AnimePahe_Jujutsu_Kaisen_0_Movie_-_01_BD_804p_Vodes.mp4';
    return [
      const _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      )
    ];
  }

  // --- Death Note Season 1 (37 Episodes, ~23m each, Japanese Audio + English Hardsub) ---
  static List<_AnimeStreamEntry> _buildDeathNoteSeason1() {
    return OwnerVideoRepository.deathNoteFiles.map((f) {
      final encoded = Uri.encodeComponent(f);
      final url = 'https://archive.org/download/death-note-relight-1/$encoded';
      final s3Url = 'https://archive.org/cors/death-note-relight-1/$encoded';
      return _AnimeStreamEntry(server1Url: url, server3Url: s3Url, server4Url: url);
    }).toList();
  }

  // --- Tokyo Revengers Season 1 (24 Episodes, BluRay 1080p Japanese Audio) ---
  static const List<String> _trS1Files = [
    'Tokyo Revengers (2021) - S01e01 - Reborn [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-1.ia.mp4',
    'Tokyo Revengers (2021) - S01e02 - Resist [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-2.ia.mp4',
    'Tokyo Revengers (2021) - S01e03 - Resolve [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-3.ia.mp4',
    'Tokyo Revengers (2021) - S01e04 - Return [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-4.ia.mp4',
    'Tokyo Revengers (2021) - S01e05 - Releap [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-5.ia.mp4',
    'Tokyo Revengers (2021) - S01e06 - Regret [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-6.ia.mp4',
    'Tokyo Revengers (2021) - S01e07 - Revive [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-7.ia.mp4',
    'Tokyo Revengers (2021) - S01e08 - Rechange [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-8.ia.mp4',
    'Tokyo Revengers (2021) - S01e09 - Revolt [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-9.ia.mp4',
    'Tokyo Revengers (2021) - S01e10 - Rerise [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-10.ia.mp4',
    'Tokyo Revengers (2021) - S01e11 - Respect [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-11.ia.mp4',
    'Tokyo Revengers (2021) - S01e12 - Revenge [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-12.ia.mp4',
    'Tokyo Revengers (2021) - S01e13 - Odds And Ends [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-13.ia.mp4',
    'Tokyo Revengers (2021) - S01e14 - Break Up [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-14.ia.mp4',
    'Tokyo Revengers (2021) - S01e15 - No Pain No Gain [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-15.ia.mp4',
    'Tokyo Revengers (2021) - S01e16 - Once Upon A Time [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-16.ia.mp4',
    'Tokyo Revengers (2021) - S01e17 - No Way [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-17.ia.mp4',
    'Tokyo Revengers (2021) - S01e18 - Open Fire [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-18.ia.mp4',
    'Tokyo Revengers (2021) - S01e19 - Turn Around [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-19.ia.mp4',
    'Tokyo Revengers (2021) - S01e20 - Dead Or Alive [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-20.ia.mp4',
    'Tokyo Revengers (2021) - S01e21 - One And Only [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-21.ia.mp4',
    'Tokyo Revengers (2021) - S01e22 - One For All [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-22.ia.mp4',
    'Tokyo Revengers (2021) - S01e23 - End Of War [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-23.ia.mp4',
    'Tokyo Revengers (2021) - S01e24 - A Cry Baby [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-24.ia.mp4',
  ];

  static List<_AnimeStreamEntry> _buildTokyoRevengersSeason1() {
    return _trS1Files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/mgamaangasnasigasheeshhh/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: url.replaceAll('/download/', '/cors/'),
        server4Url: url,
      );
    }).toList();
  }

  // --- Tokyo Revengers Season 2 (13 Episodes, BluRay 1080p Japanese Audio) ---
  static const List<String> _trS2Files = [
    'Tokyo Revengers (2021) - S02e01 - It Is What It Is [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-1.ia.mp4',
    'Tokyo Revengers (2021) - S02e02 - Gotta Go [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-2.ia.mp4',
    'Tokyo Revengers (2021) - S02e03 - Stand Alone [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-3.ia.mp4',
    'Tokyo Revengers (2021) - S02e04 - Family Bonds [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-4.ia.mp4',
    'Tokyo Revengers (2021) - S02e05 - Christmas Eve [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-5.ia.mp4',
    'Tokyo Revengers (2021) - S02e06 - Whip Up Morale [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-6.ia.mp4',
    'Tokyo Revengers (2021) - S02e07 - Sibling Rivalry [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-7.ia.mp4',
    'Tokyo Revengers (2021) - S02e08 - Strive Together [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-8.ia.mp4',
    'Tokyo Revengers (2021) - S02e09 - Dawning Of A New Era [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-9.ia.mp4',
    'Tokyo Revengers (2021) - S02e10 - The Light Of My Life [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-10.ia.mp4',
    'Tokyo Revengers (2021) - S02e11 - On My Way Home [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-11.ia.mp4',
    'Tokyo Revengers (2021) - S02e12 - Last Order [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-12.ia.mp4',
    'Tokyo Revengers (2021) - S02e13 - When It Rains It Pours [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-13.ia.mp4',
  ];

  static List<_AnimeStreamEntry> _buildTokyoRevengersS2() {
    return _trS2Files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/paniskyotoavengershahahasdhaxcf/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: url.replaceAll('/download/', '/cors/'),
        server4Url: url,
      );
    }).toList();
  }

  // --- Tokyo Revengers Season 3 (13 Episodes, Japanese Audio + Sub Indo / Eng Sub) ---
  static const List<String> _trS3EpisodeNames = [
    'The Longest Day',
    'Mortal Enemy',
    'Run Out Of Patience',
    'Come Back To Life',
    'A Bad Hunch',
    'Rise Against',
    'Turn The Tide',
    'I Know In My Head',
    'The Blue Ogre',
    'Brave Heart',
    'Nothing Is Left',
    'Paradise Lost',
    'Meet His Fate',
  ];

  static List<_AnimeStreamEntry> _buildTokyoRevengersS3() {
    return List.generate(13, (index) {
      final epNum = index + 1;
      final pad = epNum.toString().padLeft(2, '0');
      final title = _trS3EpisodeNames[index];
      final fileName =
          'Tokyo Revengers (2021) - S03e$pad - $title [Bluray-1080P][Opus 2.0][Av1]-Blackrabbit-$epNum.ia.mp4';
      final encoded = Uri.encodeComponent(fileName);
      final url =
          'https://archive.org/download/kyotoavenrgesrsamputahahaha/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: url.replaceAll('/download/', '/cors/'),
        server4Url: url,
      );
    });
  }

  // --- Yosuga no Sora (Unavailable per atomicity / raw video without hardsubs) ---
  static List<_AnimeStreamEntry> _buildYosugaNoSora() {
    return const [];
  }

  // --- Solo Leveling Season 1 (12 Episodes, ~24m each, Japanese Audio) ---
  static List<_AnimeStreamEntry> _buildSoloLevelingSeason1() {
    return List.generate(12, (index) {
      final file = OwnerVideoRepository.soloLevelingFiles[index];
      final encoded = Uri.encodeComponent(file);
      final url =
          'https://archive.org/download/sl-bd-s1/$encoded';
      final corsUrl =
          'https://archive.org/cors/sl-bd-s1/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: corsUrl,
        server4Url: url,
      );
    });
  }

  // --- Boku no Hero Academia Season 1 (13 Episodes, ~24m each) ---
  static List<_AnimeStreamEntry> _buildMhaSeason1() {
    return List.generate(13, (index) {
      final epNum = index + 1;
      final pad3 = epNum.toString().padLeft(3, '0');
      final url =
          'https://archive.org/download/mha-s1-full/AnimePahe_Boku_no_Hero_Academia_-_{pad3}_BD_1080p_Nep_Blanc.mp4'
              .replaceAll('{pad3}', pad3);
      return _AnimeStreamEntry(server1Url: url, server3Url: url);
    });
  }

  // --- Chainsaw Man Season 1 (12 Episodes, ~24m each) ---
  static const Map<int, String> _csmHashes = {
    1: '62A0D357',
    2: 'A25323AA',
    3: 'CB67CABE',
    4: '84DC9A75',
    5: 'E3191D55',
    6: '438635DA',
    7: 'C71C1C6B',
    8: 'AB46185D',
    9: 'AA9D08A7',
    10: '17A6694C',
    11: '85DC2EF6',
    12: '805AD605',
  };

  static List<_AnimeStreamEntry> _buildChainsawManSeason1() {
    return List.generate(12, (index) {
      final epNum = index + 1;
      final pad = epNum.toString().padLeft(2, '0');
      final hash = _csmHashes[epNum]!;
      final url =
          'https://archive.org/download/hi-10-chainsaw-man-s-1-1080p/%5BHi10%5D_Chainsaw_Man_S1_%5B1080p%5D%2F(Hi10)_Chainsaw_Man_S1_-_${pad}_(1080p)_(GJM)_($hash).mp4';
      return _AnimeStreamEntry(server1Url: url, server3Url: url);
    });
  }

  // --- Chainsaw Man: Reze Arc Movie (94 Minutes) ---
  static List<_AnimeStreamEntry> _buildCsmMovie() {
    const url = 'https://archive.org/download/rezearc/csmrezearc.mp4';
    const s3 = 'https://archive.org/cors/rezearc/csmrezearc.mp4';
    return [const _AnimeStreamEntry(server1Url: url, server3Url: s3, server4Url: url)];
  }

  // --- Naruto Season 1 (25 Episodes, ~23m each, Japanese Audio) ---
  static List<_AnimeStreamEntry> _buildNarutoSeason1() {
    return List.generate(25, (index) {
      final epNum = index + 1;
      final pad3 = epNum.toString().padLeft(3, '0');
      final url = 'https://archive.org/download/naruto-completo/Naruto%20-%20$pad3.mp4';
      final corsUrl = 'https://archive.org/cors/naruto-completo/Naruto%20-%20$pad3.mp4';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: corsUrl,
        server4Url: url,
      );
    });
  }

  // --- One Piece Season 1 (Unavailable per atomicity / incomplete 4Kids English dub) ---
  static List<_AnimeStreamEntry> _buildOnePieceSeason1() {
    return const [];
  }

  // --- Spy x Family Season 1 (25 Episodes, Japanese Audio + Sub Indo Hardsub BD) ---
  static List<_AnimeStreamEntry> _buildSpyFamilySeason1() {
    return List.generate(25, (index) {
      final epNum = index + 1;
      final epStr = epNum.toString().padLeft(2, '0');
      final fileName = epNum == 25
          ? '%5BKusonime%5D%20Mata2%20x%20Keluarga%20PT1%20BD%20720p%2F%5BKusonime%5D%20Spy%20x%20Family%20BD%20-%2025%20END.mp4'
          : '%5BKusonime%5D%20Mata2%20x%20Keluarga%20PT1%20BD%20720p%2F%5BKusonime%5D%20Spy%20x%20Family%20BD%20-%20$epStr.mp4';
      final url =
          'https://archive.org/download/kusonime-spy-x-family-bd-04/$fileName';
      final s3Url =
          'https://archive.org/cors/kusonime-spy-x-family-bd-04/$fileName';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    });
  }

  // --- Sousou no Frieren Season 1 (5 Episodes, ~24m each) ---
  static List<_AnimeStreamEntry> _buildFrierenSeason1() {
    return List.generate(5, (index) {
      final epNum = index + 1;
      final pad = epNum.toString().padLeft(2, '0');
      final url =
          'https://archive.org/download/anime-pahe-sousou-no-frieren-$pad-bd-1080p-sev/AnimePahe_Sousou_no_Frieren_-_${pad}_BD_1080p_SEV.mp4';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: url.replaceAll('/download/', '/cors/'),
        server4Url: url,
      );
    });
  }

  // --- Bleach Season 1 (Unavailable per user request / no authentic Japanese dub with hardsubs available) ---
  static List<_AnimeStreamEntry> _buildBleach() {
    return const [];
  }

  // --- Hunter x Hunter 2011 (Unavailable per user request / no authentic Japanese dub with hardsubs available) ---
  static List<_AnimeStreamEntry> _buildHxh() {
    return const [];
  }

  // --- Fullmetal Alchemist: Brotherhood (64 Episodes, Japanese Audio BDRip AV1 OPUS) ---
  static List<_AnimeStreamEntry> _buildFmab() {
    return List.generate(64, (index) {
      final epNum = index + 1;
      final epStr = epNum.toString().padLeft(2, '0');
      final folder = Uri.encodeComponent(
          '[MA] FULLMETAL ALCHEMIST (2009) [BDRip 1920x1080 AV1 OPUS]');
      final file = Uri.encodeComponent(
          '[MA] FULLMETAL ALCHEMIST (2009) $epStr [BDRip 1920x1080 AV1 OPUS].mkv');
      final url =
          'https://archive.org/download/ma-fullmetal-alchemist-2009-bdrip-1920x1080-av1-opus/$folder/$file';
      final s3Url =
          'https://archive.org/cors/ma-fullmetal-alchemist-2009-bdrip-1920x1080-av1-opus/$folder/$file';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    });
  }

  // --- Steins;Gate (24 Episodes, ~24m each, Anime Time) ---
  static List<_AnimeStreamEntry> _buildSteinsGate() {
    return List.generate(24, (index) {
      final epNum = index + 1;
      final pad = epNum.toString().padLeft(2, '0');
      final url =
          'https://archive.org/download/anime-time-steins-gate/%5BAnime%20Time%5D%20Steins%3BGate%20-%20$pad.mp4';
      return _AnimeStreamEntry(server1Url: url, server3Url: url);
    });
  }

  // --- Dan Da Dan Season 1 (12 Episodes, ~24m each) ---
  static List<_AnimeStreamEntry> _buildDandadan() {
    return List.generate(12, (index) {
      final epNum = index + 1;
      final pad = epNum.toString().padLeft(2, '0');
      final url =
          'https://archive.org/download/dan-da-dan-seasons-1-2/Dan%20Da%20Dan/dandadan_S01-E$pad.mp4';
      return _AnimeStreamEntry(server1Url: url, server3Url: url);
    });
  }

  // --- Dan Da Dan Season 2 (12 Episodes, ~24m each) ---
  static List<_AnimeStreamEntry> _buildDandadanS2() {
    return List.generate(12, (index) {
      final epNum = index + 1;
      final pad = epNum.toString().padLeft(2, '0');
      final url =
          'https://archive.org/download/dan-da-dan-seasons-1-2/Dan%20Da%20Dan/dandadan_S02-E$pad.mp4';
      return _AnimeStreamEntry(server1Url: url, server3Url: url);
    });
  }

  // --- Re:Zero Season 1 (25 Episodes, ~24-49m each, Authentic Japanese Audio) ---
  static List<_AnimeStreamEntry> _buildReZero() {
    return List.generate(25, (index) {
      final file = OwnerVideoRepository.rezeroS1Files[index];
      final encoded = Uri.encodeComponent(file);
      final url =
          'https://archive.org/download/rezerokarahajimeruisekaiseikatsu_202001/$encoded';
      final s3Url =
          'https://archive.org/cors/rezerokarahajimeruisekaiseikatsu_202001/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    });
  }

  // --- Shigatsu wa Kimi no Uso (22 Episodes, ~23m each) ---
  static List<_AnimeStreamEntry> _buildYourLieInApril() {
    return List.generate(22, (index) {
      final epNum = index + 1;
      final url = 'https://archive.org/download/AY-YourLieInApril/$epNum.mp4';
      return _AnimeStreamEntry(server1Url: url, server3Url: url);
    });
  }

  // --- Your Name / Kimi no Na wa Movie (106 Minutes, Japanese Audio + Hardsub) ---
  static List<_AnimeStreamEntry> _buildYourName() {
    const url =
        'https://archive.org/download/your-name-2/YOUR_NAME_%E3%82%BF%E3%82%A4%E3%83%88%E3%83%AB2%EF%BC%88%E3%83%A1%E3%82%A4%E3%83%B3%EF%BC%89.ia.mp4';
    return [
      const _AnimeStreamEntry(
        server1Url: url,
        server3Url: url,
        server4Url: url,
      )
    ];
  }

  // --- Haikyuu Dumpster Battle Movie (81 Minutes) ---
  static List<_AnimeStreamEntry> _buildHaikyuuMovie() {
    const url =
        'https://archive.org/download/haikyu-the-dumpster-battle-2024/Haikyu%21%21%20The%20Dumpster%20Battle%20%282024%29.mp4';
    const s3Url =
        'https://archive.org/cors/haikyu-the-dumpster-battle-2024/Haikyu%21%21%20The%20Dumpster%20Battle%20%282024%29.mp4';
    return [
      const _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      )
    ];
  }

  // --- Gintama: The Final Movie (100 Minutes) ---
  static List<_AnimeStreamEntry> _buildGintamaMovie() {
    const url =
        'https://archive.org/download/gintama-the-final/Gintama%20-%20The%20FINAL.mp4';
    return [const _AnimeStreamEntry(server1Url: url, server3Url: url)];
  }

  // --- A Silent Voice Movie (130 Minutes) ---
  static List<_AnimeStreamEntry> _buildSilentVoice() {
    const url =
        'https://archive.org/download/koe-no-katachi-1080p/KoeNoKatachi_1080p.mp4';
    const s3Url =
        'https://archive.org/cors/koe-no-katachi-1080p/KoeNoKatachi_1080p.mp4';
    const s4Url =
        'https://archive.org/download/a-silent-voice-subbed/AnimePahe_Koe_no_Katachi_-_01_BD_1036p_Kametsu.mp4';
    return [
      const _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: s4Url,
      )
    ];
  }

  // --- Tokyo Ghoul Season 1 (12 Episodes, ~24m each, Japanese Audio) ---
  static List<_AnimeStreamEntry> _buildTokyoGhoulSeason1() {
    return List.generate(12, (index) {
      final epNum = index + 1;
      final fileName = 'S01E0$epNum.mp4';
      final url = 'https://archive.org/download/tokyo-ghoul-s01-sm/$fileName';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: url.replaceAll('/download/', '/cors/'),
        server4Url: url,
      );
    });
  }

  // --- Tokyo Ghoul Movie (Unavailable per atomicity / live-action only, no anime movie exists) ---
  static List<_AnimeStreamEntry> _buildTokyoGhoulMovie() {
    return const [];
  }

  // --- One Punch Man Season 1 (12 Episodes, Japanese Audio + Sub Indo / Eng Sub) ---
  static List<_AnimeStreamEntry> _buildOnePunchManS1() {
    return List.generate(12, (index) {
      final epNum = (index + 1).toString().padLeft(2, '0');
      final url = 'https://archive.org/download/opm-s1/OPM-BD-$epNum.mp4';
      final s3Url = 'https://archive.org/cors/opm-s1/OPM-BD-$epNum.mp4';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    });
  }

  static final Map<String, List<_AnimeStreamEntry>> _animeEpisodeMap = {
    // Core Season 1 / Single-Season Anime
    'demon-slayer': _buildKnySeason1(),
    'demon-slayer-movie': _buildKnyMovie(),
    'demon-slayer-mugen-tv': _buildKnyMugenTv(),
    'attack-on-titan': _buildAotSeason1(),
    'jujutsu-kaisen': _buildJjkSeason1(),
    'jujutsu-kaisen-0': _buildJjk0(),
    'death-note': _buildDeathNoteSeason1(),
    'tokyo-revengers': _buildTokyoRevengersSeason1(),
    'solo-leveling': _buildSoloLevelingSeason1(),
    'my-hero-academia': _buildMhaSeason1(),
    'chainsaw-man': _buildChainsawManSeason1(),
    'chainsaw-man-movie': _buildCsmMovie(),
    'naruto': _buildNarutoSeason1(),
    'one-piece': _buildOnePieceSeason1(),
    'spy-x-family': _buildSpyFamilySeason1(),
    'frieren': _buildFrierenSeason1(),
    'bleach': _buildBleach(),
    'hunter-x-hunter': _buildHxh(),
    'fullmetal-alchemist': _buildFmab(),
    'steins-gate': _buildSteinsGate(),
    'dandadan': _buildDandadan(),
    'rezero': _buildReZero(),
    'boku-no-kokoro': _buildBokuNoKokoroS1(),
    'boku-no-kokoro-s2': _buildBokuNoKokoroS2(),
    'shigatsu-wa-kimi': _buildYourLieInApril(),
    'your-name': _buildYourName(),
    'haikyuu-movie': _buildHaikyuuMovie(),
    'gintama-movie': _buildGintamaMovie(),
    'silent-voice': _buildSilentVoice(),
    'tokyo-ghoul': _buildTokyoGhoulSeason1(),
    'tokyo-ghoul-movie': _buildTokyoGhoulMovie(),
    'one-punch-man': _buildOnePunchManS1(),
    'yosuga-no-sora': _buildYosugaNoSora(),

    // Season-Specific Verified Entries
    'demon-slayer-s2': _buildKnySeason2(),
    'demon-slayer-s3': _buildKnySeason3(),
    'demon-slayer-s4': _buildKnySeason4(),
    'dandadan-s2': _buildDandadanS2(),
    'tokyo-revengers-s2': _buildTokyoRevengersS2(),
    'tokyo-revengers-s3': _buildTokyoRevengersS3(),
    'happy-sugar-life': _buildHappySugarLife(),
    'spirited-away': _buildSpiritedAway(),
    '5-cm-per-second': _build5CmPerSecond(),
    'eat-your-pancreas': _buildEatYourPancreas(),
    'dungeon-meshi': _buildDungeonMeshi(),
    'hotarubi-no-mori-e': _buildHotarubiNoMoriE(),
    'anohana': _buildAnohana(),
    'white-album-2': _buildWhiteAlbum2(),
    'seirei-gensouki': _buildSeireiGensoukiS1(),
    'seirei-gensouki-s2': _buildSeireiGensoukiS2(),
    'takopii-no-genzai': _buildTakopiiNoGenzai(),
    'gakkougurashi': _buildGakkougurashi(),
    'mahou-shoujo-site': _buildMahouShoujoSite(),
    'campfire-cooking-s1': _buildCampfireCookingS1(),
    'campfire-cooking-s2': _buildCampfireCookingS2(),
    'tenki-no-ko': _buildTenkiNoKo(),
    'otonari-s2': _buildOtonariS2(),
    'bungo-stray-dogs-s1': _buildBungoStrayDogsS1(),
    'bungo-stray-dogs-s2': _buildBungoStrayDogsS2(),
    'bungo-stray-dogs-s3': _buildBungoStrayDogsS3(),
    'bungo-stray-dogs-s4': _buildBungoStrayDogsS4(),
    'bungo-stray-dogs-s5': _buildBungoStrayDogsS5(),
    'violet-evergarden': _buildVioletEvergarden(),
    'hyouka': _buildHyouka(),
    'komi-san-s1': _buildKomiSanS1(),
    'komi-san-s2': _buildKomiSanS2(),
    'saiki-k-s2': _buildSaikiKS2(),
    'shangri-la-frontier-s1': _buildShangriLaFrontierS1(),
    'shangri-la-frontier-s2': _buildShangriLaFrontierS2(),
    'kage-no-jitsuryokusha': _buildEminenceInShadowS1(),
    'kage-no-jitsuryokusha-s2': _buildEminenceInShadowS2(),
    'grand-blue-s1': _buildGrandBlueS1(),
    'grand-blue-s2': _buildGrandBlueS2(),
    'kyoukai-no-kanata': _buildKyoukaiNoKanata(),
    'noragami': _buildNoragami(),
    'youjo-senki': _buildYoujoSenki(),
    'food-wars-s1': _buildFoodWarsS1(),
    'overlord-s1': _buildOverlordS1(),
    'overlord-s2': _buildOverlordS2(),
    'overlord-s3': _buildOverlordS3(),
    'overlord-s4': _buildOverlordS4(),
    'danmachi-s1': _buildDanmachiS1(),
    'danmachi-s2': _buildDanmachiS2(),
    'danmachi-s3': _buildDanmachiS3(),
    'danmachi-s4-p1': _buildDanmachiS4P1(),
    'danmachi-s4-p2': _buildDanmachiS4P2(),
    'danmachi-s5': _buildDanmachiS5(),
    'tsukimichi-s1': _buildTsukimichiS1(),
    'tsukimichi-s2': _buildTsukimichiS2(),
    'arifureta-s1': _buildArifuretaS1(),
    'arifureta-s2': _buildArifuretaS2(),
    'arifureta-s3': _buildArifuretaS3(),
    'bofuri-s1': _buildBofuriS1(),
    'bofuri-s2': _buildBofuriS2(),
    'cautious-hero': _buildCautiousHero(),
    'grimgar': _buildGrimgar(),
    'kumo-desu-ga': _buildKumoDesuGa(),
    'worlds-finest-assassin': _buildWorldsFinestAssassin(),
    'wrong-way-healing': _buildWrongWayHealing(),
    'otonari-s1': _buildOtonariS1(),
    'gotoubun-movie': _buildGotoubunMovie(),
    'hokkaido-gals': _buildHokkaidoGals(),
    'archdemon-dilemma': _buildArchdemonDilemma(),
    'rakudai-kishi': _buildRakudaiKishi(),
    'black-clover-movie': _buildBlackCloverMovie(),
    'overlord-movie': _buildOverlordMovie(),
    'youjo-senki-movie': _buildYoujoSenkiMovie(),
    'uma-musume-rttt-movie': _buildUmaMusumeRtttMovie(),
    'uma-musume-new-era-movie': _buildUmaMusumeNewEraMovie(),
    'ngnl-zero': _buildNgnlZero(),
    'digimon-kizuna': _buildDigimonKizuna(),
    'aura-movie': _buildAuraMovie(),
    'danmachi-orion': _buildDanmachiOrion(),
    'healin-precure-movie': _buildHealinPrecureMovie(),
    'tagatame-alchemist': _buildTagatameAlchemist(),
    'isekai-meikyuu-harem': _buildIsekaiMeikyuuHarem(),
    'kaifuku-jutsushi': _buildKaifukuJutsushi(),
    'high-school-dxd-hero': _buildHighSchoolDxdHero(),
    'masou-gakuen-hxh': _buildMasouGakuenHxh(),
  };

  /// Returns an authentic episode title for the given anime and episode number
  /// without hardcoding language tags such as "Sub Indo".
  static String getEpisodeTitle(
    String animeId,
    String animeTitle,
    int episodeNumber, {
    bool isMovie = false,
  }) {
    final key = detectAnimeKey(animeId, animeTitle);
    final titles = _episodeTitlesByKey[key];
    if (titles != null && episodeNumber >= 1 && episodeNumber <= titles.length) {
      final title = titles[episodeNumber - 1];
      if (isMovie || titles.length == 1) {
        return title;
      }
      return 'Episode $episodeNumber: $title';
    }
    if (isMovie) {
      return animeTitle.trim().isNotEmpty ? animeTitle.trim() : 'Full Movie';
    }
    return 'Episode $episodeNumber';
  }

  static const Map<String, List<String>> _episodeTitlesByKey = {
    'demon-slayer': [
      'Cruelty',
      'Trainer Sakonji Urokodaki',
      'Sabito and Makomo',
      'Final Selection',
      'My Own Steel',
      'Swordsman Accompanying a Demon',
      'Muzan Kibutsuji',
      'The Smell of Enchanting Blood',
      'Temari Demon and Arrow Demon',
      'Together Forever',
      'Tsuzumi Mansion',
      'The Boar Bares Its Fangs, Zenitsu Sleeps',
      'Something More Important Than Life',
      'The House with the Wisteria Family Crest',
      'Mount Natagumo',
      'Letting Someone Else Go First',
      'You Must Master a Single Thing',
      'A Forged Bond',
      'Hinokami',
      'Pretend Family',
      'Against Corps Rules',
      'Master of the Mansion',
      'Hashira Meeting',
      'Rehabilitation Training',
      'Tsuguko, Kanao Tsuyuri',
      'New Mission',
    ],
    'demon-slayer-mugen-tv': [
      'Flame Hashira Kyojuro Rengoku',
      'Deep Sleep',
      'Should Have Been',
      'Insult',
      'Move Forward!',
      'Akaza',
      'Set Your Heart Ablaze',
    ],
    'demon-slayer-s2': [
      'Sound Hashira Tengen Uzui',
      'Infiltrating the Entertainment District',
      'What Are You?',
      'Tonight',
      'Things Are Gonna Get Real Flashy!!',
      'Layered Memories',
      'Transformation',
      'Gathering',
      'Defeating an Upper Rank Demon',
      'Never Give Up',
      'No Matter How Many Lives',
    ],
    'demon-slayer-s4': [
      'To Defeat Muzan Kibutsuji',
      'Water Hashira Giyu Tomioka\'s Pain',
      'Fully Recovered Tanjiro Joins the Hashira Training!!',
      'To Bring a Smile to One\'s Face',
      'I Even Ate Demons...',
      'The Strongest of the Demon Slayer Corps',
      'Stone Hashira Gyomei Himejima',
      'The Hashira Unite',
    ],
    'attack-on-titan': [
      'To You, in 2000 Years: The Fall of Shiganshina, Part 1',
      'That Day: The Fall of Shiganshina, Part 2',
      'A Dim Light Amid Despair: Humanity\'s Comeback, Part 1',
      'The Night of the Closing Ceremony: Humanity\'s Comeback, Part 2',
      'First Battle: The Struggle for Trost, Part 1',
      'The World the Girl Saw: The Struggle for Trost, Part 2',
      'Small Blade: The Struggle for Trost, Part 3',
      'I Can Hear His Heartbeat: The Struggle for Trost, Part 4',
      'Whereabouts of His Left Arm: The Struggle for Trost, Part 5',
      'Response: The Struggle for Trost, Part 6',
      'Idol: The Struggle for Trost, Part 7',
      'Wound: The Struggle for Trost, Part 8',
      'Primal Desire: The Struggle for Trost, Part 9',
      'Can\'t Look into His Eyes Yet: Eve of the Counterattack, Part 1',
      'Special Operations Squad: Eve of the Counterattack, Part 2',
      'What Needs to Be Done Now: Eve of the Counterattack, Part 3',
      'Female Titan: The 57th Exterior Scouting Mission, Part 1',
      'Forest of Giant Trees: The 57th Exterior Scouting Mission, Part 2',
      'Bite: The 57th Exterior Scouting Mission, Part 3',
      'Erwin Smith: The 57th Exterior Scouting Mission, Part 4',
      'Crushing Blow: The 57th Exterior Scouting Mission, Part 5',
      'The Defeated: The 57th Exterior Scouting Mission, Part 6',
      'Smile: Assault on Stohess, Part 1',
      'Mercy: Assault on Stohess, Part 2',
      'Wall: Assault on Stohess, Part 3',
    ],
    'death-note': [
      'Rebirth',
      'Confrontation',
      'Dealings',
      'Pursuit',
      'Tactics',
      'Unraveling',
      'Overcast',
      'Glare',
      'Encounter',
      'Doubt',
      'Assault',
      'Love',
      'Confession',
      'Friend',
      'Wager',
      'Decision',
      'Execution',
      'Ally',
      'Matsuda',
      'Makeshift',
      'Performance',
      'Guidance',
      'Frenzy',
      'Revival',
      'Silence',
      'Renewal',
      'Abduction',
      'Impatience',
      'Father',
      'Justice',
      'Transfer',
      'Selection',
      'Scorn',
      'Vigilance',
      'Malice',
      '1.28',
      'New World',
    ],
    'jujutsu-kaisen-0': [
      'Jujutsu Kaisen 0: The Movie',
    ],
    'tokyo-revengers': [
      'Reborn',
      'Resist',
      'Resolve',
      'Return',
      'Releap',
      'Regret',
      'Revive',
      'Rechange',
      'Revolt',
      'Rerise',
      'Respect',
      'Revenge',
      'Odds and Ends',
      'Break up',
      'No Pain, No Gain',
      'Once upon a Time',
      'No Way',
      'Open Fire',
      'Turn Around',
      'Dead or Alive',
      'One and Only',
      'One for All',
      'End of War',
      'A Cry Baby',
    ],
    'tokyo-revengers-s2': [
      'It Is What It Is',
      'Gotta Go',
      'Stand Alone',
      'Family Ties',
      'Christmas Eve',
      'Whip Up Morale',
      'Sibling Rivalry',
      'Strive Together',
      'Dawning of a New Era',
      'The Light of My Life',
      'On My Way Home',
      'Last Order',
      'When It Rains, It Pours',
    ],
    'tokyo-revengers-s3': [
      'The Longest Day',
      'Mortal Enemy',
      'Run Out of Patience',
      'Come Back to Life',
      'A Bad Hunch',
      'Rise Against',
      'Turn the Tide',
      'I Know in My Head',
      'The Blue Ogre',
      'Brave Heart',
      'Nothing Is Left',
      'Lose Control',
      'Meet His Fate',
    ],
    'chainsaw-man': [
      'Dog & Chainsaw',
      'Arrival in Tokyo',
      'Meowy\'s Whereabouts',
      'Rescue',
      'Gun Devil',
      'Kill Denji',
      'The Taste of a Kiss',
      'Gunfire',
      'From Kyoto',
      'Bruised & Battered',
      'Mission Start',
      'Katana vs. Chainsaw',
    ],
    'chainsaw-man-movie': [
      'Chainsaw Man – The Movie: Reze Arc',
    ],
    'naruto': [
      'Enter: Naruto Uzumaki!',
      'My Name is Konohamaru!',
      'Sasuke and Sakura: Friends or Foes?',
      'Pass or Fail: Survival Test',
      'You Failed! Kakashi\'s Final Decision',
      'A Dangerous Mission! Journey to the Land of Waves!',
      'The Assassin of the Mist!',
      'The Oath of Pain',
      'Kakashi: Sharingan Warrior',
      'The Forest of Chakra',
      'The Land Where a Hero Once Lived',
      'Battle on the Bridge! Zabuza Returns!',
      'Haku\'s Secret Jutsu: Crystal Ice Mirrors',
      'The Number One Hyperactive, Knucklehead Ninja Joins the Fight!',
      'Zero Visibility: The Sharingan Shatters',
      'The Broken Seal',
      'White Past: Hidden Ambition',
      'The Weapons Known as Shinobi',
      'The Demon in the Snow',
      'A New Chapter Begins: The Chunin Exam!',
      'Identify Yourself: Powerful New Rivals',
      'Chunin Challenge: Rock Lee vs. Sasuke!',
      'Genin Takedown! All Nine Rookies Face Off!',
      'Start Your Engines: The Chunin Exam Begins!',
      'The Tenth Question: All or Nothing!',
    ],
    'solo-leveling': [
      'I\'m Used to It',
      'If I Had One More Chance',
      'It\'s Like a Game',
      'I\'ve Gotta Get Stronger',
      'A Pretty Good Deal',
      'The Real Hunt Begins',
      'Let\'s See How Far I Can Go',
      'This Is Frustrating',
      'You\'ve Been Hiding Your Skills',
      'What Is This, a Picnic?',
      'A Knight Who Defends an Empty Throne',
      'Arise',
    ],
    'my-hero-academia': [
      'Izuku Midoriya: Origin',
      'What It Takes to Be a Hero',
      'Roaring Muscles',
      'Start Line',
      'What I Can Do for Now',
      'Rage, You Damned Nerd',
      'Deku vs. Kacchan',
      'Bakugo\'s Start Line',
      'Yeah, Just Do Your Best, Ida!',
      'Encounter with the Unknown',
      'Game Over',
      'All Might',
      'In Each of Our Hearts',
    ],
    'rezero': [
      'The End of the Beginning and the Beginning of the End',
      'Reunion with the Witch',
      'Starting Life from Zero in Another World',
      'The Happy Roswaal Mansion Family',
      'The Morning of Our Promise Is Still Distant',
      'The Sound of Chains',
      'Natsuki Subaru\'s Restart',
      'I Cried, Cried My Lungs Out, and Stopped Crying',
      'The Meaning of Courage',
      'Fanatical Methods Like a Demon',
      'Rem',
      'Return to the Capital',
      'Self-Proclaimed Knight Natsuki Subaru',
      'The Sickness Called Despair',
      'The Outside of Madness',
      'The Greed of a Pig',
      'Disgrace in the Extreme',
      'From Zero',
      'Battle Against the White Whale',
      'Wilhelm van Astrea',
      'A Wager That Defies Despair',
      'A Flash of Sloth',
      'Nefarious Sloth',
      'The Self-Proclaimed Knight and the Greatest Knight',
      'That\'s All This Story Is About',
    ],
    'shigatsu-wa-kimi': [
      'Monotone / Colorful',
      'Friend A',
      'Inside Spring',
      'Departure',
      'Cloudy Skies',
      'On the Way Home',
      'The Shadow Whispers',
      'Let It Ring',
      'Resonance',
      'The Scenery I Shared with You',
      'Light of Life',
      'Twinkle Little Star',
      'Love\'s Sorrow',
      'Footsteps',
      'Liar',
      'Two of a Kind',
      'Twilight',
      'Hearts Come Together',
      'Goodbye, Hero',
      'Hand in Hand',
      'Snow',
      'Spring Wind',
    ],
    'your-name': [
      'Kimi no Na wa (Your Name)',
    ],
    'haikyuu-movie': [
      'Haikyuu!! The Dumpster Battle',
    ],
    'gintama-movie': [
      'Gintama: The Very Final',
    ],
    'silent-voice': [
      'Koe no Katachi (A Silent Voice)',
    ],
    'frieren': [
      'The Journey\'s End',
      'It Didn\'t Have to Be Magic...',
      'Killing Magic',
      'The Land Where Souls Rest',
      'Phantoms of the Dead',
      'The Hero of the Village',
      'Like a Fairy Tale',
      'Frieren the Slayer',
      'Aura the Guillotine',
      'A Powerful Mage',
      'Winter in the Northern Lands',
      'A Real Hero',
      'Aversion to One\'s Own Kind',
      'Privilege of the Young',
      'Smells Like Trouble',
      'Long-Lived Friends',
      'Take Care',
      'First-Class Mage Exam',
      'Well-Laid Plans',
      'Necessary Killing',
      'The World of Magic',
      'Future Enemies',
      'Conquering the Labyrinth',
      'Perfect Replicas',
      'A Fatal Vulnerability',
      'The Height of Magic',
      'An Era of Humans',
      'It Would Be Embarrassing When We Met Again',
    ],
    'one-punch-man': [
      'The Strongest Man',
      'The Lone Cyborg',
      'The Obsessive Scientist',
      'The Modern Ninja',
      'The Ultimate Mentor',
      'The Terrifying City',
      'The Ultimate Disciple',
      'The Deep Sea King',
      'Unyielding Justice',
      'Unmatched Peril',
      'The Dominator of the Universe',
      'The Strongest Hero',
    ],
    'happy-sugar-life': [
      'The Sugar Girl Eats Love',
      'Shio\'s Miniature Garden',
      'A Long Monochromatic Night',
      'The Sugar Girl Doesn\'t Notice',
      'The Taste of Punishment',
      'We Revolve Around the Moon',
      'What the Sugar Girl Is Made Of',
      'Room 1208',
      'Wedding of Atonement',
      'A Proposal Under a Starry Sky',
      'An Eternal Moment with You',
      'Happy Sugar Life',
    ],
    'spirited-away': [
      'Sen to Chihiro no Kamikakushi (Spirited Away)',
    ],
    '5-cm-per-second': [
      'Byousoku 5 Centimeter (5 Centimeters per Second)',
    ],
    'eat-your-pancreas': [
      'Kimi no Suizou wo Tabetai (I Want to Eat Your Pancreas)',
    ],
    'dungeon-meshi': [
      'Hot Pot / Tart',
      'Roast Basilisk / Omelet / Kakiage',
      'Living Armor',
      'Stewed Cabbage / Orcs',
      'Snacks / Sorbet',
      'Court Cuisine / Boiled in Saltwater',
      'Kelpie / Porridge / Broiled with Sauce',
      'Raspberries / Grilled Meat',
      'Tentacles / Stew',
      'Giant Frogs / Aboveground',
      'Red Dragon I',
      'Red Dragon II',
      'Red Dragon III / Good Medicine',
      'Sea Serpent',
      'Dryad / Cockatrice',
      'Cleaners / Mirinboshi',
      'Harpy / Chimera',
      'Shapeshifter',
      'Nightmare / Hag',
      'Ice Golem / Barometz',
      'Egg / Golden Country',
      'Griffin / Familiar',
      'Griffin Soup / Dumplings',
      'Bacon and Eggs / Dumplings II',
    ],
    'hotarubi-no-mori-e': [
      'Hotarubi no Mori e (Into the Forest of Fireflies\' Light)',
    ],
    'anohana': [
      'Super Peace Busters',
      'Menma the Hero',
      'Search for Menma Club',
      'A White Dress with a Ribbon',
      'Tunnel',
      'Forget, Don\'t Forget',
      'True Wish',
      'I Wonder',
      'Everyone and Menma',
      'Fireworks',
      'The Flower That Bloomed That Summer',
    ],
    'white-album-2': [
      'White Album',
      'A Piano and a Guitar, Side by Side',
      'Light Music Club, Reunited',
      'Sound of Silence',
      'Touching Hearts',
      'Before the Festival',
      'The Greatest, Final Day',
      'As Winter Draws Near',
      'Passing Hearts',
      'As the Snow Melts, and Until It Falls Again',
      'Until the Snow Melts',
      'Graduation',
      'A Love That Cannot Reach',
    ],
    'seirei-gensouki': [
      'Memories of a Previous Life',
      'Royal Academy',
      'Kingdom of Lies',
      'Assassin Girl',
      'Forest of Spirits',
      'Festival Night',
      'Land of Promise',
      'Royal Lineage',
      'Each One\'s Decision',
      'Spirit Awakening',
      'Silver Bride',
      'Fated Reunion',
    ],
    'seirei-gensouki-s2': [
      'Before Our Eyes',
      'To the Yagumo Region',
      'Hero of Light',
      'Heroic Descent',
      'Savior',
      'Heroic Party',
      'Ruin and Reunion',
      'Princess Christina',
      'Awakening of the Heart',
      'Battle of the Spirits',
      'A Reason to Fight',
      'Bonds Across Time',
    ],
    'takopii-no-genzai': [
      'To You in 2016',
      'Takopi\'s Salvation',
      'Takopi\'s Confession',
      'Azuma-kun\'s Salvation',
      'To You in 2022',
      'To All of You in 2016',
    ],
    'gakkougurashi': [
      'Beginning',
      'Memories',
      'That Time',
      'Outing',
      'Meeting',
      'Welcome',
      'A Letter',
      'Future',
      'Holiday',
      'Rainy Day',
      'Scar',
      'Graduation',
    ],
    'mahou-shoujo-site': [
      'Magical Girl Site',
      'Tempest',
      'The Princess and the Poisoned Apple',
      'The Successor and the Transfer Student',
      'Revenge and Resolve',
      'Fake',
      'Joint Strategy',
      'Last Summer',
      'God Won\'t Abandon Me',
      'Breaking',
      'The Rebel Girls',
      'We Are...',
    ],
    'campfire-cooking-s1': [
      'My Absurd Skill is Unexpectedly Useful',
      'The Salient Familiar is a Living Legend',
      'My Super Power Is All About Cooking',
      'Cannot Start the Journey Without a Map',
      'The Goddess of Wind Has a Sweet Tooth',
      'Growth Happens Out of Nowhere',
      'The Wolf Dances With Monsters',
      'All of the Boss Monsters Are Tasty',
      'Hunting Quests Are All About Meat and Money',
      'My Two Familiars Are Too Overpowered',
      'Doing Business for the Missus',
      'Adventures Are as Countless as Varieties of Food',
    ],
    'campfire-cooking-s2': [
      'My New Friend Is Absurd',
      'I Will Process the Earth Dragon',
      'Guaranteed Three-Star Earth Dragon Steak',
      'The Dungeon with Ready-Made Food',
      'Is the Enemy Monsters or Hunger?',
      'Online Grocery Levels Up',
      'Street Snacking Heaven',
      'Do Blacksmiths Dream of BBQ?',
      'A Vacation Along with Subjugation',
      'Dinner Starts with One Dish',
      'Fight?! The Great Sea Battle',
      'A New Return',
    ],
    'tenki-no-ko': [
      'Weathering With You',
    ],
    'otonari-s2': [
      'Going to School Together and Making a Debut',
      'The Start of Summer Vacation',
      'Homecoming and Revealing the Relationship',
      'A Stay-at-Home Date with the Angel',
      'A Summer Festival with the Angel',
      'A Once-Desired, Now Undesired Meeting, and a Resolution',
      'The Angel\'s Pleas',
      'Culture Festival, Day One',
      'The Angel\'s Request',
      'An Important Promise with the Angel',
      'First Part-Time Job',
      'The Angel\'s Big Day Arrives',
    ],
    'bungo-stray-dogs-s1': [
      'Fortune Is Unpredictable and Mutable',
      'A Certain Bomb',
      'Yokohama Gangster Paradise',
      'The Tragedy of the Fatalist',
      'Murder on D Street',
      'The Azure Messenger',
      'Love for the Disease Called Ideals',
      'Teaching Them To Kill; Then To Die',
      'The Beauty Is Quiet Like a Stone Statue',
      'Rashoumon and the Tiger',
      'First, an Unsuitable Profession for Her. Second, an Ecstatic Detective Agency.',
      'Borne Back Ceaselessly into the Past',
    ],
    'bungo-stray-dogs-s2': [
      'The Dark Age',
      'Nowhere to Return',
      'A Room Where We Can Someday See the Ocean',
      'Bungo Stray Dogs',
      'Three Companies Conflict',
      'The Strategy of Conflict',
      'Will of Tycoon',
      'Though the Head May Err',
      'Double Black',
      'Poe and Rampo / Moby Dick, Swimming in the Sky',
      'Rashomon, the Tiger and the Last Emperor',
      'If I May Shed Away My Burden Now',
    ],
    'bungo-stray-dogs-s3': [
      'Dazai, Chuuya, Fifteen Years Old',
      'God of Fire',
      'Only a Diamond Can Polish a Diamond',
      'My Ill Deeds Are the Work of God',
      'Slap the Stick & Addict',
      'Herurisu / Portrait of a Father',
      'Fitzgerald Rising',
      'The Masked Assassin',
      'Cannibalism (Part 1)',
      'Cannibalism (Part 2)',
      'Cannibalism (Part 3)',
      'ECHO',
    ],
    'bungo-stray-dogs-s4': [
      'The Lone Swordsman and the Famous Detective',
      'Dusk is a Dream, Night is Present',
      'The Secret Founding of the Detective Agency',
      'A Perfect Murder and Murderer (Part 1)',
      'A Perfect Murder and Murderer (Part 2)',
      'Tragic Sunday',
      'Dogs Hunt Dogs',
      'You, A Child of Sin; I, A Child of Sin',
      'A Dream of Butterflies',
      'In Lament of My Wingless Body',
      'Jailbreak',
      'Bungo Hound Dogs',
      'Skyfall',
    ],
    'bungo-stray-dogs-s5': [
      'The Strongest Man',
      'The Answer to Everything',
      'Hero vs. Criminal',
      'Hero War, Gang War',
      'At the Port in the Sky (Part 1)',
      'At the Port in the Sky (Part 2)',
      'At the Port in the Sky (Part 3)',
      'Land of Inhuman Demons (Part 1)',
      'Land of Inhuman Demons (Part 2)',
      'Land of Inhuman Demons (Part 3)',
      'Twilight Goodbye',
    ],
    'violet-evergarden': [
      '"I Love You" and Auto Memory Dolls',
      'Never Coming Back',
      'May You Be an Exemplary Auto Memory Doll',
      'You Won\'t Be a Tool, But a Person Worthy of That Name',
      'You Write Letters That Bring People Together?',
      'Somewhere, Under a Starry Sky',
      'Full Bloom',
      'Violet Evergarden: Past',
      'Violet Evergarden',
      'A Loved One Will Always Watch Over You',
      'I Don\'t Want Anyone Else to Die',
      'Peace Treaty',
      'Auto Memory Doll and "I Love You"',
    ],
    'hyouka': [
      'The Return of the Time-Honored Classic Lit Club',
      'The Prestigious Classic Lit Club\'s Activities',
      'The Circumstances of the Classic Lit Club\'s Scion',
      'The Classic Lit Club\'s Glorious Days of Yore',
      'The Truth About the Historic Classic Lit Club',
      'Committing a Cardinal Sin',
      'Upon Seeing the True Nature',
      'Let\'s Go To the Screening!',
      'The Case of the Furuoka Deserted Village Murder',
      'Blind Spot to All',
      'Credit Roll of Fools',
      'Those Things Piled Up Endlessly',
      'A Corpse By Evening',
      'Wild Fire',
      'The Jumonji Affair',
      'The Final Target',
      'The Kudryavka Sequence',
      'Is the Mountain Range Clear?',
      'Does Anyone Have Any Idea?',
      'Mishap-py New Year',
      'The Case of the Homemade Chocolates',
      'The Doll That Took the Long Way Around',
    ],
    'komi-san-s1': [
      'It\'s just, I wish I could speak.',
      'It\'s just a childhood friend.',
      'It\'s just stage fright.',
      'It\'s just a physical examination.',
      'It\'s just a fit of physical fitness.',
      'It\'s just the physical fitness test, and...',
      'It\'s just a pool.',
      'It\'s just Obon.',
      'It\'s just a-changing clothes.',
      'It\'s just the sports festival.',
      'It\'s just a feeling.',
      'It\'s just the culture festival.',
    ],
    'komi-san-s2': [
      'It\'s just the arrival of winter.',
      'It\'s just a typhoon.',
      'It\'s just a feeling.',
      'It\'s just a merry Christmas.',
      'It\'s just a snowman.',
      'It\'s just everyone\'s New Year\'s.',
      'It\'s just a misunderstanding.',
      'It\'s just the school field trip.',
      'It\'s just day 2 of the field trip.',
      'It\'s just Valentine\'s Day.',
      'It\'s just ripped tights.',
      'It\'s just White Day.',
    ],
    'saiki-k-s2': [
      'Restarting! Everyday Life, "As Usual"',
      'Firsthand Science Fiction',
      'Midwinter Disaster',
      'The Disastrous Life of Imu Rifuta',
      'Rematch! Rifuta vs Teruhashi',
      'The Saiko Conglomerate\'s Luxurious Cruise',
      'The Shipwreck of Saiki K. (Part 2)',
      'A Totally Bad News Transfer Student Appears!',
      'Psychics Should Exercise Extreme Caution',
      'Preventing a Scam!',
      'An Ugly Bolt Out of the Blue',
      'A Strong Declaration of Friendship',
      'Chisato Mera\'s Reunion',
      'If You\'re Looking For a Boyfriend...',
      'The Saiko Family\'s Greatest Trial',
      'The Loss of Telepathy (Part 2)',
      'Turn Back Time! The Teleportation Secret',
      'Goodbye to My Powers?!',
      'Touma Akechi, The Transfer Student Who Never Shuts Up',
      'The Unseen Hand That Intervenes',
      'The Interrogation Continues',
      'Facing an Unusual Past (Part 4)',
      'Facing an Unusual Past (Part 9)',
      'Trial of the Perfect Beautiful Girl',
    ],
    'shangri-la-frontier-s1': [
      'What Do You Play Games For?',
      'A Peculiar One',
      'Black Wolf Nightslayer',
      'A Trash Game Realignment of Elevated Tastes',
      'Lo, Thou Art Assailed on All Sides',
      'The Writing Tool Knight-Queen',
      'Remnant of the Divinity: The Aberrant Loser',
      'The 300-Limit Pandemonium',
      'A Dazzling Sea of Trees',
      'Let\'s Go Tomb Raiding!!',
      'The Glimmer of Truth',
      'Regrets Always Lie in the Past',
      'Only Resentments About the End of Life Remain',
      'Squish',
      'Putting Feelings Into a Moment (1)',
      'Putting Feelings Into a Moment (2)',
      'Putting Feelings Into a Moment (3)',
      'Putting Feelings Into a Moment (4)',
      'The World Progresses, the Heroes Are Revealed',
      'Current Situations and Next Steps',
      'A World Seen Through a Rabbit\'s Eyes',
      'Overcoming the Flow of Time',
      'Beyond the Frozen Mountains',
      'Rare Items, Worth More Than Life Itself',
      'Those Who Illuminate The World\'s Darkness',
    ],
    'shangri-la-frontier-s2': [
      'Half-Naked Birdman and the Gang in Golem Paradise',
      'The Uncompromising Gatekeeper',
      'Accelerating Meetings, Surging Desire, and the Start of Various Threads',
      'When Humanity Dreams of the Impossible and Takes to the Skies',
      'The Impetus of Hunger; the Persistence of Thirst',
      'After the Fierce Battle, Despair',
      'The Wings in a Draw',
      'The Lion Catches a Rabbit With Its Full Strength',
      'Run, Fueled by Impatience',
      'Track It Like a Bloodhound',
      'Embrace the Lamplight of Ambition, Part 1',
      'Embrace the Lamplight of Ambition, Part 2',
      'Embrace the Lamplight of Ambition, Part 3',
      'Embrace the Lamplight of Ambition, Part 4',
      'Embrace the Lamplight of Ambition, Part 5',
      'What Do You Play Games For? Their Answers',
      'A Straight Flush Mixed With Jokers',
      'The Crimson Whale Meets the Monster Fish',
      'Revive, Broken City, Your Peace At an End',
      'Time to Fillet a Dragon Fish',
      'Venturing Wolves Then From the Seas to the Skyscrapers',
      'The Light Blazes Brightly, But for Just an Instant',
      'Malice at 100 Meters Per Second',
      'Great King of the Deep, I Humbly Seek to Crush You',
      'The Anonymous (Asinine) A-Team and a Crisis',
    ],
    'kage-no-jitsuryokusha': [
      'The Hated Classmate',
      'Shadow Garden is Born',
      'Fencer Ordinaire',
      'Sadism\'s Rewards',
      'I Am...',
      'Pretenders',
      'A Fencing Tournament of Intrigue & Bloodshed',
      'Dark Knight Academy under Attack',
      'The End of a Lie',
      'The Sacred Land, City of Deception',
      'The Goddess\'s Trial',
      'The Truth within the Memories',
      'A Bloody Showdown as an Offering to Annihilation',
      'Your Lie, Your Wish',
      'The Strongest Weakest Man',
      'Unseen Intentions',
      'Moonlight that Pierces the Darkness',
      'Betting on a Moment',
      'Dancing Puppet',
      'Advent of the Demon',
    ],
    'kage-no-jitsuryokusha-s2': [
      'The Lawless City',
      'The Haven',
      'The Hour of Awakening',
      'Mask of Falsehood',
      'He Who Pulls the Strings',
      'John Smith',
      'Something Precious',
      'The Dragon\'s Tears',
      'The Key',
      'Caged Bird',
      'Determination',
      'HIGHEST',
    ],
    'grand-blue-s1': [
      'Deep Blue',
      'Underwater',
      'A New World',
      'Boycon',
      'Too Late!',
      'First Buddy',
      'Doubles',
      'A Man\'s Cocktail',
      'King\'s Game',
      'Okinawa Landing',
      'It\'s a Misunderstanding',
      'Otori',
    ],
    'grand-blue-s2': [
      'Sister',
      'Brother',
      'Image Game',
      'Ticket Scramble',
      'First Time at a Women\'s University',
      'Back to the All-Girls College',
      'The Charpy Impact Exam',
      'Coworkers',
      'Are You In Love?',
      'Movie Date',
      'Let\'s Go to an Uninhabited Island!',
      'Now We\'re Even',
    ],
    'kyoukai-no-kanata': [
      'Carmine',
      'Ultramarine',
      'Moonlight Purple',
      'Bitter Orange',
      'Chartreuse Light',
      'Shocking Pink',
      'Color of Clouds',
      'Calming Gold',
      'Silver Bamboo',
      'White World',
      'Black World',
      'Gray World',
    ],
    'noragami': [
      'A Housecat, a Stray God, and a Tail',
      'Snow-like',
      'Bidden Calamity',
      'Where Happiness Lies',
      'Borderline',
      'Scary Person',
      'Uncertainty and Destiny',
      'Over the Line',
      'Name',
      'Regarded with Hate',
      'Abandoned God',
      'A Scrap of Memory',
    ],
    'youjo-senki': [
      'The Devil of the Rhine',
      'Prologue',
      'Deus Vult',
      'Campus Life',
      'My First Battalion',
      'Beginning of Madness',
      'The Battle of the Fjord',
      'Trial by Fire',
      'Preparations for Advance',
      'The Path to Victory',
      'Resistance',
      'How to Use a Victory',
    ],
    'food-wars-s1': [
      'An Endless Wasteland',
      'God Tongue',
      'That Chef Never Smiles',
      'The Madonna of the Polar Star',
      'The Ice Queen and the Spring Storm',
      'The Meat Invader',
      'A Quiet Don, An Eloquent Don',
      'The Concerto of Inspiration and Imagination',
      'The Breading to Adorn the Mountain',
      'The Supreme Recette',
      'The Magician from the East',
      'The Memory of a Dish',
      'The Eggs Before Dawn',
      'Metamorphose',
      'The Man Who Was Called an "Asura"',
      'The Cook Who Has Traveled Thousands of Miles',
      'Sensual Fried Chicken',
      'The Fried Chicken of Youth',
      'A Selection of Logged Halls',
      'Dragon Etudes',
      'The Unknown Known',
      'The Little Queen',
      'The Individualistic Association',
      'The Banquet of Warriors',
    ],
    'overlord-s1': [
      'End and Beginning',
      'Floor Guardians',
      'Battle at Carne Village',
      'Ruler of Death',
      'Two Venturers',
      'Journey',
      'Wise King of Forest',
      'Twin Swords of Slashing Death',
      'The Dark Warrior',
      'True Vampire',
      'Confusion and Understanding',
      'The Bloody Valkyrie',
      'Player VS Non Player Character',
    ],
    'overlord-s2': [
      'The Dawn of Despair',
      'Departure',
      'Lizard Men, Gathering',
      'Army of Death',
      'The Freezing God',
      'Those Who Pick Up, Those Who Are Picked Up',
      'Blue Roses',
      'A Boy\'s Feeling',
      'Soaring Sparks of Fire',
      'Disturbance Begins in the Royal Capital',
      'Jaldabaoth',
      'The Final Battle of the Disturbance',
      'The Ultimate Trump Card',
    ],
    'overlord-s3': [
      'A Ruler\'s Melancholy',
      'Carne Village Once More',
      'Enri\'s Tumultuous and Busy Days',
      'The Giant of the East, the Demon Snake of the West',
      'The Two Leaders',
      'Invitation to Death',
      'Butterfly Entangled in a Spider\'s Web',
      'A Handful of Hope',
      'War of Words',
      'Preparation for War',
      'Another Battle',
      'Massacre',
      'PV',
    ],
    'overlord-s4': [
      'Sorcerous Nation of Ainz Ooal Gown',
      'Re-Estize Kingdom',
      'Baharuth Empire',
      'The Ruler of Conspiracy',
      'In Pursuit of the Land of Dwarves',
      'The Impending Crisis',
      'Frost Dragon Lord',
      'An Unexpected Move',
      'Countdown to Extinction',
      'The Last King',
      'Well-Prepared Traps',
      'Invasion of the Royal Capital',
      'The Witch of the Falling Kingdom',
    ],
    'danmachi-s1': [
      'Adventurer (Bell Cranel)',
      'Monster Festival (Monsterphilia)',
      'The Blade of a God (Hestia Knife)',
      'The Weak (Supporter)',
      'Magic Book (Grimoire)',
      'Reason (Liliruca Arde)',
      'Sword Princess (Ais Wallenstein)',
      'Wanting To Be A Hero (Argonaut)',
      'Blacksmith (Welf Crozzo)',
      'Procession of Monsters (Pass Parade)',
      'Labyrinth Utopia (Under Resort)',
      'Evil Intentions (Show)',
      'The Story of a Familia (Familia Myth)',
    ],
    'danmachi-s2': [
      'Banquet of the Gods (Party)',
      'Sun God (Apollo)',
      'Gathering (Conversion)',
      'War Game (War Game)',
      'The Hearthfire Mansion (Home)',
      'City of Lust (Ishtar Familia)',
      'Fox Person (Renard)',
      'Killing Stone (Ephemeral Dreams)',
      'War Prostitutes (Berbera)',
      'Longing to Be a Hero (Argonaut)',
      'Army\'s Advance (Rakia)',
      'Goddess and Child (Song of Love)',
    ],
    'danmachi-s3': [
      'Wiene (Dragon\'s Daughter)',
      'Monster (One Wing)',
      'Xenos (Outliers)',
      'Aspiration (Distant Dream)',
      'Ikelos Familia (King of Atrocity)',
      'Knossos (Man-Made Labyrinth)',
      'Dix Perdix (The Dreams of Beasts)',
      'Bell Cranel (The Fool)',
      'Stigma (Downfall)',
      'Invisible (Forced Breakthrough)',
      'Ultra Soul (Decisive Battle)',
      'Argonaut (Hero\'s Return)',
    ],
    'danmachi-s4-p1': [
      'Prelude (Night Before Departure)',
      'The Great Falls',
      'Parasite (Viscum Album)',
      'Mermaid (The Girl of Water City)',
      'Argo Vesta (Heroic Slash of Holy Flame)',
      'Rabbit\'s Foot',
      'Cassandra Ilion (Dream Seer)',
      'Mirabilis (Chaos)',
      'Lambton (Ill Omen)',
      'Juggernaut (The Destroyer)',
      'Endless (Brutal)',
    ],
    'danmachi-s4-p2': [
      'Amphisbaena (A Song of Despair)',
      'Morgue (Victim)',
      'Daphne Lauros (Friend)',
      'Ignis (Flame)',
      'Welf Crozzo (Shikou)',
      'White Palace (White Labyrinth)',
      'Desperate (Dungeon Do-or-Die Time)',
      'Colosseum (Arena)',
      'Astrea Familia (Heroic Death)',
      'Shirthe (Starting Over)',
      'Destin (Home)',
    ],
    'danmachi-s5': [
      'Syr',
      'Hestia',
      'Liliruca Arde',
      'Sanjouno Haruhime',
      'Ais Wallenstein',
      'Freya',
      'Renard',
      'Cat Person',
      'Horn',
      'Field of War',
      'Runaway Goddess',
      'Goddess of Fertility',
      'War Game',
      'Confrontation',
      'Familia Myth',
    ],
    'tsukimichi-s1': [
      'Failed... Hero',
      'Black Spider of Disaster',
      'Human Shock',
      'Too Late',
      'The Greedy Wagon\'s Journey',
      'The Melancholy of Handsome Middle-Aged Men',
      'Wondrous Medicine Production',
      'Demiplane Ranking',
      'Eat or Be Eaten',
      'Hidden Ogre Village',
      'Goodbye',
      'Guided by the Moon...',
    ],
    'tsukimichi-s2': [
      'What? Moon over the Ruined Castle?',
      'The Heroes Are a Couple of Beauties',
      'Stellar Wars',
      'Why Am I a Teacher?!',
      'Student and Teacher',
      'Dissatisfaction and Trouble',
      'Colorless Days and Extracurricular Activities',
      'A Violent Riot in the Academy Town',
      'Evil Lurking in the Capital',
      'A Stormy School Festival',
      'Three Colors',
      'A Monster\'s Flower Blooming in the Wasteland',
      'The Labyrinth and the Dragon',
      'Recollections',
      'A Small Step Forward',
      'A Trap and a Dangerous Gamble',
      'True Intentions and Intentional Truths',
      'The Two Paths',
      'Makoto\'s Relationship with Demons',
      'A Distant Memory',
      'The Demon King\'s True Identity',
      'A Clash of Giants',
      'The Battle of Tsige',
      'A Gathering of Monsters',
      'Moonlit Journey',
    ],
    'arifureta-s1': [
      'The Monster of the Abyss',
      'Pandora\'s Box',
      'The Golden Vampire Princess',
      'Guardian of the Depths',
      'The Maverick\'s Lair',
      'Worthless Rabbit',
      'The Great Reisen Labyrinth',
      'Reunion with the Past',
      'Dragon Slayer',
      'The Shifting Mountain Range',
      'The Monster\'s Day Off',
      'A Looming Shadow',
      'The Best at Being the Worst',
    ],
    'arifureta-s2': [
      'Irregular',
      'Burning Light',
      'Black and White',
      'Reunion',
      'Memories from the Bottom of the Sea',
      'Someone Important',
      'A New Vow',
      'Disturbing Shadow',
      'Invasion of the Royal Capital',
      'God\'s Apostle',
      'Betrayal',
      'A New Journey',
    ],
    'arifureta-s3': [
      'Haulias Assemble',
      'Roar of Revolution',
      'The Princess\'s Ordeal',
      'The Empire VS the Strongest Rabbits',
      'The Hero Returns',
      'Haltina\'s Labyrinth',
      'A Devilish Trial',
      'Grab Hold of Hope',
      'Changing Heart',
      'The Final Labyrinth',
      'Charging Emotions',
      'True Heart',
      'Thank God She\'s Still a Pervert!',
      'The Overpowered Vampire Princess and the Godlike Rabbit\'s Grand Battle',
      'What Makes a Hero',
      'The Key to the World',
    ],
    'bofuri-s1': [
      'Defense and First Battle',
      'Defense and Friends',
      'Defense and Reaching Second Level',
      'Defense and Second Event',
      'Defense and Spoils of War',
      'Defense and Reinforcements',
      'Defense and Upgrades',
      'Defense and Third Event',
      'Defense and Fourth Event',
      'Defense and Attack',
      'Defense and Mighty Foe',
      'Defense and Bonds',
    ],
    'bofuri-s2': [
      'Maxing Defense and Christmas',
      'Maxing Defense, Level 5, and Level 6',
      'Maxing Defense and the Seventh Event',
      'Maxing Defense and Tower Conquest',
      'Maxing Defense and Tentacles',
      'Maxing Defense and Tame Monsters',
      'Maxing Defense and Hunting for Crystals',
      'Maxing Defense and the Eighth Event',
      'Maxing Defense and Setting Up a Base',
      'Maxing Defense and New Teams',
      'Maxing Defense and New Parties',
      'Maxing Defense and the Big Final Battle',
    ],
    'cautious-hero': [
      'This Hero Is Too Arrogant',
      'Too Much For a Novice Goddess to Bear',
      'This Hero Is Too Self-Serving',
      'I So Don\'t Need Any Allies',
      'This Goddess Is Too Spooky',
      'The Great Dragon Mother Is Too Sneaky',
      'This Lady Knight Is Too Doglike',
      'Neat and Tidy but Overly Nymphomaniacal',
      'This Reaper Is Just Too Invincible',
      'This Man Is Too Strong for Being So Old',
      'The Truth Is Too Much to Bear',
      'The Hero Is Overpowered But Overly Cautious',
    ],
    'grimgar': [
      'Whisper, Chant, Prayer, Awaken',
      'Long Day of the Trainee Volunteer Soldier',
      'Are Goblin Pouches Filled with Our Dreams?',
      'Sky Dancing with Ash',
      'Crying Doesn\'t Mean You\'re Weak. Enduring Doesn\'t Mean You\'re Strong.',
      'Her Circumstances',
      'They Were Called Goblin Slayers',
      'In My Memories with You',
      'How to Rest',
      'I\'m Not Fit to Be a Leader',
      'Between Life and Death',
      'See You Tomorrow...',
    ],
    'kumo-desu-ga': [
      'Reincarnation, in Another World?',
      'My House, On Fire?',
      'Earth Wyrm (Dragon), Bad News?',
      'Monkey, Wha—?',
      'Does Catfish, Taste Good?',
      'The Hero, and the Demon Lord?',
      'Springtime, for Princes?',
      'Am I, Dead?',
      'I Can\'t Speak, Isekai?',
      'Who Is This, Geezer?',
      'Next Time, Is the Big Battle?',
      'My Battle Has, Only Just Begun?',
      'Yay, The Outside, I\'m Free?',
      'You\'re Rebelling? I\'m, Self-Deprecating',
      'Did Mother, Send These Annoying Puppet Spiders?',
      'Am I Getting Ahead Of Myself?',
      'What am I doing?',
      'You guys are kind of awful, huh?',
      'I guess this is a class reunion?',
      'This isn\'t my fault, is it?',
      'So, I\'m not in this one, am I?',
      'Be Forever, Me?',
      'My old friend, why...?',
      'So I\'m Still a Spider, So What?',
    ],
    'worlds-finest-assassin': [
      'Quantum of Trust',
      'Deal of Reincarnation',
      'Magic of Bonds',
      'Plan of Goddess',
      'Qualifications of Assassins',
      'Residence of Girls',
      'Life of Falsehood',
      'Rites of Choice',
      'Compensation for Assassination',
      'First of Dates',
      'Choice of Betrayal',
      'Battle of Assassin',
    ],
    'wrong-way-healing': [
      'Dragged into Another World!',
      'The Training from Hell Begins!',
      'Brutal! The Darkness of Llinger!',
      'Rescue Team Member Usato!',
      'Usato, Back in the Forest!',
      'Impending Danger...!',
      'A Night of Decisions!',
      'Battalion Commander Rose',
      'The End and the Beginning',
      'Unhinged?! The Black Knight Appears!',
      'Wham! Ultimate Healing Punch!',
      'The True Face of the Black Knight!',
      'The Journey Begins!',
    ],
    'otonari-s1': [
      'Meet the Angel',
      'Dinner with the Angel',
      'Reward for the Angel',
      'The Angel in the Christmas',
      'Hatsumode with the Angel',
      'A Gift from the Angel',
      'A Promise with the Angel',
      'The Angel in the New Term',
      'Going Out with the Angel',
      'The Angel in the Dream',
      'The Angel Next Door Spoils Me Rotten',
      'Say Goodbye to My Cowardice',
    ],
    'gotoubun-movie': [
      'The Quintessential Quintuplets Movie',
    ],
    'hokkaido-gals': [
      'Hokkaido Gals Are Super Adorable!',
      'It\'s Super Warm Inside the Snow Fort',
      'Akino-san Is Super Unfriendly',
      'Nighttime Calls Are Super Ticklish',
      'Super Bitter, Super Sweet',
      'Natsukawa-Senpai Is Super Good-Looking',
      'Final Exams Are Super Hard',
      'Yakiniku with Friends Is Super Delish',
      'Lake Abashiri Is Super Relaxing',
      'Time Flies Super Fast',
      'Youth Hits Super Hard in the Feels',
      'Life Without You Feels Super Off',
    ],
    'archdemon-dilemma': [
      'First Love Is Like a Nasty Disease That Everyone Catches Once',
      'First Love With Social Anxiety Tastes a Lot Like Moldy Bread',
      'The Quieter They Are, The Devastatingly Scarier They Are When Mad',
      'When An Archdemon Offers You Anything, You\'re Better Off Saying No',
      'Heartbreak Can Be Literally, Physically Painful',
      'If You\'re An Archdemon, You\'re Almost Obligated To Act Outrageously',
      'Even An Archdemon Should Know Better Than To Hit A Child',
      'I Found a Dragon and I Guess She\'s My Daughter Now',
      'The Angelic Knight Situation Sounds Like a Mess I\'d Rather Not Get Involved In',
      'Of Course Parents Panic When Their Daughter Runs Away From Home',
      'It\'s Still Apparently an Angelic Knight\'s Duty To Slay Wicked Beasts',
      'Music At Night Is Lovely, But Maybe Too Much When You\'re Socially Awkward',
    ],
    'rakudai-kishi': [
      'The Worst One I',
      'The Worst One II',
      'The Worst One III',
      'The Worst One IV',
      'The Experience of the Princess',
      'Sword Eater I',
      'Sword Eater II',
      'Sword Eater III',
      'Princess\' Vacation',
      'Witch of the Deep Ocean V.S. Raikiri',
      'Another One: The Uncrowned Sword King I',
      'Another One: The Uncrowned Sword King II',
    ],
    'black-clover-movie': [
      'Black Clover: Sword of the Wizard King',
    ],
    'overlord-movie': [
      'Overlord: The Sacred Kingdom',
    ],
    'youjo-senki-movie': [
      'Saga of Tanya the Evil: The Movie',
    ],
    'uma-musume-rttt-movie': [
      'Uma Musume: Pretty Derby - Road to the Top',
    ],
    'uma-musume-new-era-movie': [
      'Uma Musume: Pretty Derby - Beginning of a New Era',
    ],
    'ngnl-zero': [
      'No Game No Life: Zero',
    ],
    'digimon-kizuna': [
      'Digimon Adventure: Last Evolution Kizuna',
    ],
    'aura-movie': [
      'Aura: Maryuuin Kouga Saigo no Tatakai',
    ],
    'danmachi-orion': [
      'DanMachi: Arrow of the Orion',
    ],
    'healin-precure-movie': [
      'Healin\' Good PreCure: GoGo! Big Transformation!',
    ],
    'tagatame-alchemist': [
      'Ta ga Tame no Alchemist',
    ],
    'isekai-meikyuu-harem': [
      'Episode 1', 'Episode 2', 'Episode 3', 'Episode 4', 'Episode 5', 'Episode 6',
      'Episode 7', 'Episode 8', 'Episode 9', 'Episode 10', 'Episode 11', 'Episode 12',
    ],
    'kaifuku-jutsushi': [
      'Episode 1', 'Episode 2', 'Episode 3', 'Episode 4', 'Episode 5', 'Episode 6',
      'Episode 7', 'Episode 8', 'Episode 9', 'Episode 10', 'Episode 11', 'Episode 12',
    ],
    'high-school-dxd-hero': [
      'Episode 0',
      'Episode 1', 'Episode 2', 'Episode 3', 'Episode 4', 'Episode 5', 'Episode 6',
      'Episode 7', 'Episode 8', 'Episode 9', 'Episode 10', 'Episode 11', 'Episode 12',
    ],
    'masou-gakuen-hxh': [
      'Episode 1', 'Episode 2', 'Episode 3', 'Episode 4', 'Episode 5', 'Episode 6',
      'Episode 7', 'Episode 8', 'Episode 9', 'Episode 10', 'Episode 11', 'Episode 12',
    ],
  };

  static List<_AnimeStreamEntry> _buildIsekaiMeikyuuHarem() {
    return List.generate(12, (i) {
      final ep = i + 1;
      final pad = ep.toString().padLeft(2, '0');
      final url = 'https://archive.org/download/isekai-meikyuu-de-harem-w0-/Isekai%20Meikyuu%20de%20Harem%20wo%20$pad.mp4';
      return _AnimeStreamEntry(server1Url: url, server3Url: url);
    });
  }

  static List<_AnimeStreamEntry> _buildKaifukuJutsushi() {
    return List.generate(12, (i) {
      final ep = i + 1;
      final pad = ep.toString().padLeft(3, '0');
      final url = 'https://archive.org/download/kaifuku-jutsushi-no-yarinaoshi_202605/$pad%20-%20kaifuku-jutsushi-no-yarinaoshi-$ep.mp4';
      return _AnimeStreamEntry(server1Url: url, server3Url: url);
    });
  }

  static List<_AnimeStreamEntry> _buildHighSchoolDxdHero() {
    return List.generate(13, (i) {
      final pad = i.toString().padLeft(2, '0');
      final url = 'https://archive.org/download/high-school-dxd-hero-s4/High%20School%20DxD%20S4%20$pad.mp4';
      return _AnimeStreamEntry(server1Url: url, server3Url: url);
    });
  }

  static List<_AnimeStreamEntry> _buildMasouGakuenHxh() {
    return List.generate(12, (i) {
      final ep = i + 1;
      final pad = ep.toString().padLeft(2, '0');
      final sep = ep == 12 ? '' : '%20';
      final url = 'https://archive.org/download/masou-gakuen-hxh/Masou%20Gakuen%20HxH%20-%20$pad${sep}_BD720p.mp4';
      return _AnimeStreamEntry(server1Url: url, server3Url: url);
    });
  }

  // --- Seirei Gensouki Season 1 (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildSeireiGensoukiS1() {
    const itemId = 'kusathegrass-anime-seirei-gensouki-s1';
    const files = [
      '[SubsPlease] Seirei Gensouki S1 - 01 (1080p) [488.mp4',
      '[SubsPlease] Seirei Gensouki S1 - 02 (1080p) [EDFC5435].mkv.mp4',
      '[SubsPlease] Seirei Gensouki S1 - 03 (1080p) [B897760D].mkv.mp4',
      '[SubsPlease] Seirei Gensouki S1 - 04 (1080p) [A27AA2EF].mkv.mp4',
      '[SubsPlease] Seirei Gensouki S1 - 05 (1080p) [6ABAB137].mkv.mp4',
      '[SubsPlease] Seirei Gensouki S1 - 06 (1080p) [1A7A01F6].mkv.mp4',
      '[SubsPlease] Seirei Gensouki S1 - 07 (1080p) [4B83A3EE].mkv.mp4',
      '[SubsPlease] Seirei Gensouki S1 - 08 (1080p) [7829494B].mkv.mp4',
      '[SubsPlease] Seirei Gensouki S1 - 09 (1080p) [7DE8C9BE].mkv.mp4',
      '[SubsPlease] Seirei Gensouki S1 - 10 (1080p) [770E2E76].mkv.mp4',
      '[SubsPlease] Seirei Gensouki S1 - 11 (1080p) [A2F26758].mkv.mp4',
      '[SubsPlease] Seirei Gensouki S1 - 12 (1080p) [B62856D9].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList(growable: false);
  }

  // --- Seirei Gensouki Season 2 (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildSeireiGensoukiS2() {
    const itemId = 'kusathegrass-anime-seirei-gensouki-s2';
    const files = [
      '[SubsPlease] Seirei Gensouki S2 - 01 (1080p) [B53E2CC5].mkv.mp4',
      '[SubsPlease] Seirei Gensouki S2 - 02 (1080p) [B0AE980D].mkv.mp4',
      '[SubsPlease] Seirei Gensouki S2 - 03 (1080p) [8C8D3863].mkv.mp4',
      '[SubsPlease] Seirei Gensouki S2 - 04 (1080p) [63A982A7].mkv.mp4',
      '[SubsPlease] Seirei Gensouki S2 - 05 (1080p) [B2526589].mkv.mp4',
      '[SubsPlease] Seirei Gensouki S2 - 06 (1080p) [95FA1D8E].mkv.mp4',
      '[SubsPlease] Seirei Gensouki S2 - 07 (1080p) [5A018FED].mkv.mp4',
      '[SubsPlease] Seirei Gensouki S2 - 08 (1080p) [E8B23792].mkv.mp4',
      '[SubsPlease] Seirei Gensouki S2 - 09 (1080p) [D3527F79].mkv.mp4',
      '[SubsPlease] Seirei Gensouki S2 - 10 (1080p) [395E9FF7].mkv.mp4',
      '[SubsPlease] Seirei Gensouki S2 - 11 (1080p) [D5355970].mkv.mp4',
      '[SubsPlease] Seirei Gensouki S2 - 12 (1080p) [F7A9F930].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList(growable: false);
  }

  // --- Hotarubi no Mori e (Movie, Japanese Audio + Sub Indo 1080p) ---
  static List<_AnimeStreamEntry> _buildHotarubiNoMoriE() {
    const url =
        'https://archive.org/download/hotarubi-no-mori-e-anime-coo-l-1080-p/Hotarubi%20no%20Mori%20e%20%5B%20Anime%20Coo%20L%20%5D%201080P.mp4';
    const s3Url =
        'https://archive.org/cors/hotarubi-no-mori-e-anime-coo-l-1080-p/Hotarubi%20no%20Mori%20e%20%5B%20Anime%20Coo%20L%20%5D%201080P.mp4';
    return const [
      _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      ),
    ];
  }

  // --- Anohana: The Flower We Saw That Day (11 Episodes, Japanese Audio + Sub Indo 720p) ---
  static List<_AnimeStreamEntry> _buildAnohana() {
    const itemId = 'ano-hi-mita-hana-no-namae-wo-bokutachi-wa-mada-shiranai-ape99';
    const files = [
      '01 - Chou Heiwa Busters - 720P.mp4',
      '02 - Yuusha Menma - 720P.mp4',
      '03 - Menma wo Sagasou no Kai - 720P.mp4',
      '04 - Shiro no, Ribbon no One-Piece - 720P.mp4',
      '05 - Tunnel - 720P.mp4',
      '06 - Wasurete Wasurenaide - 720P.mp4',
      '07 - Honto no Onegai - 720P.mp4',
      '08 - I Wonder - 720P.mp4',
      '09 - Minna to Menma - 720P.mp4',
      '10 - Hanabi - 720P.mp4',
      '11 - Ano Natsu ni Saku Hana - 720P.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList(growable: false);
  }

  // --- White Album 2 (13 Episodes, Japanese Audio + Sub Indo 480p) ---
  static List<_AnimeStreamEntry> _buildWhiteAlbum2() {
    return List.generate(13, (index) {
      final epNum = index + 1;
      final pad = epNum.toString().padLeft(2, '0');
      final itemId = epNum == 13
          ? '480-white-album-2-13-end'
          : '480-white-album-2-$pad';
      final fileName = epNum == 13
          ? '[480]White Album 2 - 13 END.mp4'
          : '[480]White Album 2 - $pad.mp4';
      final encoded = Uri.encodeComponent(fileName);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    });
  }

  // --- Delicious in Dungeon / Dungeon Meshi (24 Episodes, Japanese Audio + Sub Indo) ---
  static List<_AnimeStreamEntry> _buildDungeonMeshi() {
    const itemId = 'REdNX1dpbnRlciAyMDI0';
    return List.generate(24, (index) {
      final epNum = index + 1;
      final pad = epNum.toString().padLeft(2, '0');
      final fileName = epNum == 24
          ? 'Meownime_DGM--24_End_360p.mp4'
          : 'Meownime_DGM--${pad}_360p.mp4';
      final url = 'https://archive.org/download/$itemId/$fileName';
      final s3Url = 'https://archive.org/cors/$itemId/$fileName';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    });
  }

  // --- Takopii no Genzai (6 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildTakopiiNoGenzai() {
    const files = [
      '%5BErai-raws%5D%20Takopii%20no%20Genzai%20-%2001%20%5B1080p%20CR%20WEB-DL%20AVC%20AAC%5D%5BMultiSub%5D%5B4C910B16%5D.1080.mp4',
      '%5BErai-raws%5D%20Takopii%20no%20Genzai%20-%2002%20%5B1080p%20CR%20WEB-DL%20AVC%20AAC%5D%5BMultiSub%5D%5BF88060E5%5D.1080.mp4',
      '%5BErai-raws%5D%20Takopii%20no%20Genzai%20-%2003%20%5B1080p%20CR%20WEB-DL%20AVC%20AAC%5D%5BMultiSub%5D%5B4CAE1C8F%5D.1080.mp4',
      '%5BErai-raws%5D%20Takopii%20no%20Genzai%20-%2004%20%5B1080p%20CR%20WEB-DL%20AVC%20AAC%5D%5BMultiSub%5D%5B3FDB92B6%5D.1080.mp4',
      '%5BErai-raws%5D%20Takopii%20no%20Genzai%20-%2005%20%5B1080p%20CR%20WEB-DL%20AVC%20AAC%5D%5BMultiSub%5D%5BD245D23E%5D.1080.mp4',
      '%5BErai-raws%5D%20Takopii%20no%20Genzai%20-%2006%20%5B1080p%20CR%20WEB-DL%20AVC%20AAC%5D%5BMultiSub%5D%5B87FFEBE1%5D.1080.mp4',
    ];
    return files.map((file) {
      final url = 'https://archive.org/download/takopiis-original-sin/$file';
      final s3Url = 'https://archive.org/cors/takopiis-original-sin/$file';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Gakkougurashi! (12 Episodes, Japanese Audio + Indonesian Sub) ---
  static List<_AnimeStreamEntry> _buildGakkougurashi() {
    return List.generate(12, (i) {
      final ep = i + 1;
      final n = ep.toString().padLeft(2, '0');
      final String path;
      if (ep == 10) {
        path = '480gg10/%5B480%5DGakkou%20Gurashi%20-%2010.mp4';
      } else if (ep == 12) {
        path = '720gg12/%5B720%5DGakkou%20Gurashi%20-%2012%20END.mp4';
      } else {
        path = '720gg$n/%5B720%5DGakkou%20Gurashi%20-%20$n.mp4';
      }
      final url = 'https://archive.org/download/$path';
      final s3Url = 'https://archive.org/cors/$path';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    });
  }

  // --- Mahou Shoujo Site (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildMahouShoujoSite() {
    const paths = [
      'ytdown.com-you-tube-magical-girl-site-episode-1-magical-girl-media-t-my-2-xq-b-ks-0-001-1080p/YTDown.com_YouTube_Magical-Girl-Site-Episode-1-Magical-Girl_Media_tMy2XQ-bKs0_001_1080p.mp4',
      'ytdown.com-you-tube-magical-girl-site-episode-2-tempest-engl-media-w-usg-7gij-2-ai-001-1080p/YTDown.com_YouTube_Magical-Girl-Site-Episode-2-Tempest-Engl_Media_wUSg7gij2AI_001_1080p.mp4',
      'ytdown.com-you-tube-magical-girl-site-episode-3-the-poisoned-media-okwd-c-1bu-ij-4-001-1080p/YTDown.com_YouTube_Magical-Girl-Site-Episode-3-The-Poisoned_Media_OkwdC1buIJ4_001_1080p.mp4',
      'ytdown.com-you-tube-magical-girl-site-episode-4-the-successo-media-vewhl-rrpmo-001-1080p/YTDown.com_YouTube_Magical-Girl-Site-Episode-4-The-Successo_Media_VEWhl_Rrpmo_001_1080p.mp4',
      'ytdown.com-you-tube-magical-girl-site-episode-5-revenge-and-media-1-zsx-xewg-cs-001-1080p/YTDown.com_YouTube_Magical-Girl-Site-Episode-5-Revenge-and-_Media_1ZsxXewg_cs_001_1080p.mp4',
      'ytdown.com-you-tube-magical-girl-site-episode-6-fake-english-media-l-5-l-4-cc-yqo-4-001-1080p/YTDown.com_YouTube_Magical-Girl-Site-Episode-6-Fake-English_Media_l5L_4CcYqo4_001_1080p.mp4',
      'ytdown.com-you-tube-magical-girl-site-episode-7-joint-strate-media-5-ubn-6-fo-oz-4-001-1080p/YTDown.com_YouTube_Magical-Girl-Site-Episode-7-Joint-Strate_Media_5UBn6Fo-OZ4_001_1080p.mp4',
      'ytdown.com-you-tube-magical-girl-site-episode-8-last-summer-media-ju-bm-gtdb-xcw-001-1080p/YTDown.com_YouTube_Magical-Girl-Site-Episode-8-Last-Summer-_Media_JuBmGTDbXCw_001_1080p.mp4',
      'MGS-ep-9/YTDown.com_YouTube_Magical-Girl-Site-Episode-9-God-Won-t-Ab_Media_pTAC7YaPyDQ_001_1080p.mp4',
      'ytdown.com-you-tube-magical-girl-site-episode-10-breaking-en-media-l-wjknd-3a-9f-q-001-1080p/YTDown.com_YouTube_Magical-Girl-Site-Episode-10-Breaking-En_Media_lWJknd3a9fQ_001_1080p.mp4',
      'the-rebel-girls/YTDown.com_YouTube_Magical-Girl-Site-Episode-11-The-Rebel-G_Media_2GBcHPCBJtc_001_1080p.mp4',
      'ytdown.com-you-tube-magical-girl-site-episode-12-we-are-engl-media-oiep-46-iweas-001-1080p/YTDown.com_YouTube_Magical-Girl-Site-Episode-12-We-Are-Engl_Media_OIEp46IWeas_001_1080p.mp4',
    ];
    return paths.map((path) {
      final url = 'https://archive.org/download/$path';
      final s3Url = 'https://archive.org/cors/$path';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Campfire Cooking in Another World S1 (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildCampfireCookingS1() {
    const files = [
      '%5BSubsPlease%5D%20Tondemo%20Skill%20de%20Isekai%20Hourou%20Meshi%20S1%20-%2001%20%281080p%29%20%5B668E940E%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Tondemo%20Skill%20de%20Isekai%20Hourou%20Meshi%20S1%20-%2002%20%281080p%29%20%5BB326403A%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Tondemo%20Skill%20de%20Isekai%20Hourou%20Meshi%20S1%20-%2003%20%281080p%29%20%5BE6D3EFBC%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Tondemo%20Skill%20de%20Isekai%20Hourou%20Meshi%20S1%20-%2004%20%281080p%29%20%5BAC72E6E2%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Tondemo%20Skill%20de%20Isekai%20Hourou%20Meshi%20S1%20-%2005%20%281080p%29%20%5B11369CE5%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Tondemo%20Skill%20de%20Isekai%20Hourou%20Meshi%20S1%20-%2006%20%281080p%29%20%5B0992E9DA%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Tondemo%20Skill%20de%20Isekai%20Hourou%20Meshi%20S1%20-%2007%20%281080p%29%20%5BC749639C%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Tondemo%20Skill%20de%20Isekai%20Hourou%20Meshi%20S1%20-%2008%20%281080p%29%20%5B066A826A%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Tondemo%20Skill%20de%20Isekai%20Hourou%20Meshi%20S1%20-%2009%20%281080p%29%20%5BD400E54E%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Tondemo%20Skill%20de%20Isekai%20Hourou%20Meshi%20S1%20-%2010%20%281080p%29%20%5B072633FA%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Tondemo%20Skill%20de%20Isekai%20Hourou%20Meshi%20S1%20-%2011%20%281080p%29%20%5BB79B5E9E%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Tondemo%20Skill%20de%20Isekai%20Hourou%20Meshi%20S1%20-%2012%20%281080p%29%20%5BB29F37D7%5D.mkv.mp4',
    ];
    return files.map((file) {
      final url = 'https://archive.org/download/kusathegrass-anime-campfire-cooking-in-another-world-s1/$file';
      final s3Url = 'https://archive.org/cors/kusathegrass-anime-campfire-cooking-in-another-world-s1/$file';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Campfire Cooking in Another World S2 (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildCampfireCookingS2() {
    const files = [
      '%5BSubsPlease%5D%20Tondemo%20Skill%20de%20Isekai%20Hourou%20Meshi%20S2%20-%2001%20%281080p%29%20%5B899DBF4E%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Tondemo%20Skill%20de%20Isekai%20Hourou%20Meshi%20S2%20-%2002%20%281080p%29%20%5B30F1D6EF%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Tondemo%20Skill%20de%20Isekai%20Hourou%20Meshi%20S2%20-%2003%20%281080p%29%20%5B8BBCF76F%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Tondemo%20Skill%20de%20Isekai%20Hourou%20Meshi%20S2%20-%2004%20%281080p%29%20%5B779B1EDA%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Tondemo%20Skill%20de%20Isekai%20Hourou%20Meshi%20S2%20-%2005%20%281080p%29%20%5BAB7D7A1B%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Tondemo%20Skill%20de%20Isekai%20Hourou%20Meshi%20S2%20-%2006%20%281080p%29%20%5B66D5C909%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Tondemo%20Skill%20de%20Isekai%20Hourou%20Meshi%20S2%20-%2007%20%281080p%29%20%5B6C18D719%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Tondemo%20Skill%20de%20Isekai%20Hourou%20Meshi%20S2%20-%2008%20%281080p%29%20%5BC8572B76%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Tondemo%20Skill%20de%20Isekai%20Hourou%20Meshi%20S2%20-%2009%20%281080p%29%20%5B964F76E4%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Tondemo%20Skill%20de%20Isekai%20Hourou%20Meshi%20S2%20-%2010%20%281080p%29%20%5B98FF9D8C%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Tondemo%20Skill%20de%20Isekai%20Hourou%20Meshi%20S2%20-%2011%20%281080p%29%20%5B03BE6629%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Tondemo%20Skill%20de%20Isekai%20Hourou%20Meshi%20S2%20-%2012%20%281080p%29%20%5B0CBC5B3A%5D.mkv.mp4',
    ];
    return files.map((file) {
      final url = 'https://archive.org/download/kusathegrass-anime-campfire-cooking-in-another-world-s2/$file';
      final s3Url = 'https://archive.org/cors/kusathegrass-anime-campfire-cooking-in-another-world-s2/$file';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Tenki no Ko / Weathering With You (Movie, Japanese Audio + English Sub) ---
  static List<_AnimeStreamEntry> _buildTenkiNoKo() {
    const url =
        'https://archive.org/download/weathering-with-you-2019_202406/WeatheringWithYou2019.mp4';
    const s3Url =
        'https://archive.org/cors/weathering-with-you-2019_202406/WeatheringWithYou2019.mp4';
    return const [
      _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      ),
    ];
  }

  // --- Otonari no Tenshi-sama Season 2 (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildOtonariS2() {
    const files = [
      '%5BSubsPlease%5D%20Otonari%20no%20Tenshi-sama%20ni%20Itsunomanika%20Dame%20Ningen%20ni%20Sareteita%20Ken%20S2%20-%2001%20%281080p%29%20%5B6504C9CC%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Otonari%20no%20Tenshi-sama%20ni%20Itsunomanika%20Dame%20Ningen%20ni%20Sareteita%20Ken%20S2%20-%2002%20%281080p%29%20%5BBBCD503D%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Otonari%20no%20Tenshi-sama%20ni%20Itsunomanika%20Dame%20Ningen%20ni%20Sareteita%20Ken%20S2%20-%2003%20%281080p%29%20%5BBBDB2003%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Otonari%20no%20Tenshi-sama%20ni%20Itsunomanika%20Dame%20Ningen%20ni%20Sareteita%20Ken%20S2%20-%2004%20%281080p%29%20%5B656D4C8B%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Otonari%20no%20Tenshi-sama%20ni%20Itsunomanika%20Dame%20Ningen%20ni%20Sareteita%20Ken%20S2%20-%2005%20%281080p%29%20%5B6AA85D5C%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Otonari%20no%20Tenshi-sama%20ni%20Itsunomanika%20Dame%20Ningen%20ni%20Sareteita%20Ken%20S2%20-%2006%20%281080p%29%20%5B2D7D5A9B%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Otonari%20no%20Tenshi-sama%20ni%20Itsunomanika%20Dame%20Ningen%20ni%20Sareteita%20Ken%20S2%20-%2007%20%281080p%29%20%5BA981277C%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Otonari%20no%20Tenshi-sama%20ni%20Itsunomanika%20Dame%20Ningen%20ni%20Sareteita%20Ken%20S2%20-%2008%20%281080p%29%20%5BCDC86D15%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Otonari%20no%20Tenshi-sama%20ni%20Itsunomanika%20Dame%20Ningen%20ni%20Sareteita%20Ken%20S2%20-%2009%20%281080p%29%20%5B567A0B67%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Otonari%20no%20Tenshi-sama%20ni%20Itsunomanika%20Dame%20Ningen%20ni%20Sareteita%20Ken%20S2%20-%2010%20%281080p%29%20%5B1F62C24C%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Otonari%20no%20Tenshi-sama%20ni%20Itsunomanika%20Dame%20Ningen%20ni%20Sareteita%20Ken%20S2%20-%2011%20%281080p%29%20%5BB739A654%5D.mkv.mp4',
      '%5BSubsPlease%5D%20Otonari%20no%20Tenshi-sama%20ni%20Itsunomanika%20Dame%20Ningen%20ni%20Sareteita%20Ken%20S2%20-%2012%20%281080p%29%20%5B1C882FDF%5D.mkv.mp4',
    ];
    return files.map((file) {
      final url = 'https://archive.org/download/kusathegrass-anime-angel-next-door-s2/$file';
      final s3Url = 'https://archive.org/cors/kusathegrass-anime-angel-next-door-s2/$file';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Bungou Stray Dogs (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildBungoStrayDogsS1() {
    const itemId = 'kusathegrass-anime-bungo-stray-dogs-s1';
    const files = [
      '[AH2] Bungo Stray Dogs S1 - 01 (1080p).mkv.mp4',
      '[AH2] Bungo Stray Dogs S1 - 02 (1080p).mkv.mp4',
      '[AH2] Bungo Stray Dogs S1 - 03 (1080p).mkv.mp4',
      '[AH2] Bungo Stray Dogs S1 - 04 (1080p).mkv.mp4',
      '[AH2] Bungo Stray Dogs S1 - 05 (1080p).mkv.mp4',
      '[AH2] Bungo Stray Dogs S1 - 06 (1080p).mkv.mp4',
      '[AH2] Bungo Stray Dogs S1 - 07 (1080p).mkv.mp4',
      '[AH2] Bungo Stray Dogs S1 - 08 (1080p).mkv.mp4',
      '[AH2] Bungo Stray Dogs S1 - 09 (1080p).mkv.mp4',
      '[AH2] Bungo Stray Dogs S1 - 10 (1080p).mkv.mp4',
      '[AH2] Bungo Stray Dogs S1 - 11 (1080p).mkv.mp4',
      '[AH2] Bungo Stray Dogs S1 - 12 (1080p).mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Bungou Stray Dogs 2nd Season (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildBungoStrayDogsS2() {
    const itemId = 'kusathegrass-anime-bungo-stray-dogs-s2';
    const files = [
      '[Erai-raws] Bungou Stray Dogs 2nd Season - 01 (1080p).mkv.mp4',
      '[Erai-raws] Bungou Stray Dogs 2nd Season - 02 (1080p).mkv.mp4',
      '[Erai-raws] Bungou Stray Dogs 2nd Season - 03 (1080p).mkv.mp4',
      '[Erai-raws] Bungou Stray Dogs 2nd Season - 04 (1080p).mkv.mp4',
      '[Erai-raws] Bungou Stray Dogs 2nd Season - 05 (1080p).mkv.mp4',
      '[Erai-raws] Bungou Stray Dogs 2nd Season - 06 (1080p).mkv.mp4',
      '[Erai-raws] Bungou Stray Dogs 2nd Season - 07 (1080p).mkv.mp4',
      '[Erai-raws] Bungou Stray Dogs 2nd Season - 08 (1080p).mkv.mp4',
      '[Erai-raws] Bungou Stray Dogs 2nd Season - 09 (1080p).mkv.mp4',
      '[Erai-raws] Bungou Stray Dogs 2nd Season - 10 (1080p).mkv.mp4',
      '[Erai-raws] Bungou Stray Dogs 2nd Season - 11 (1080p).mkv.mp4',
      '[Erai-raws] Bungou Stray Dogs 2nd Season - 12 (1080p).mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Bungou Stray Dogs 3rd Season (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildBungoStrayDogsS3() {
    const itemId = 'kusathegrass-anime-bungo-stray-dogs-s3';
    const files = [
      '[Erai-raws] Bungou Stray Dogs 3rd Season - 01 [1080p][Multiple Subtitle].mkv.mp4',
      '[Erai-raws] Bungou Stray Dogs 3rd Season - 02 [1080p][Multiple Subtitle].mkv.mp4',
      '[Erai-raws] Bungou Stray Dogs 3rd Season - 03 [1080p][Multiple Subtitle].mkv.mp4',
      '[Erai-raws] Bungou Stray Dogs 3rd Season - 04 [1080p][Multiple Subtitle].mkv.mp4',
      '[Erai-raws] Bungou Stray Dogs 3rd Season - 05 [1080p][Multiple Subtitle].mkv.mp4',
      '[Erai-raws] Bungou Stray Dogs 3rd Season - 06 [1080p][Multiple Subtitle].mkv.mp4',
      '[Erai-raws] Bungou Stray Dogs 3rd Season - 07 [1080p][Multiple Subtitle].mkv.mp4',
      '[Erai-raws] Bungou Stray Dogs 3rd Season - 08 [1080p][Multiple Subtitle].mkv.mp4',
      '[Erai-raws] Bungou Stray Dogs 3rd Season - 09 [1080p][Multiple Subtitle].mkv.mp4',
      '[Erai-raws] Bungou Stray Dogs 3rd Season - 10 [1080p][Multiple Subtitle].mkv.mp4',
      '[Erai-raws] Bungou Stray Dogs 3rd Season - 11 [1080p][Multiple Subtitle].mkv.mp4',
      '[Erai-raws] Bungou Stray Dogs 3rd Season - 12 [1080p][Multiple Subtitle].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Bungou Stray Dogs 4th Season (13 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildBungoStrayDogsS4() {
    const itemId = 'kusathegrass-anime-bungo-stray-dogs-s4';
    const files = [
      '[AH2] Bungou Stray Dogs S4 - 01 (1080p).mkv.mp4',
      '[AH2] Bungou Stray Dogs S4 - 02 (1080p).mkv.mp4',
      '[AH2] Bungou Stray Dogs S4 - 03 (1080p).mkv.mp4',
      '[AH2] Bungou Stray Dogs S4 - 04 (1080p).mkv.mp4',
      '[AH2] Bungou Stray Dogs S4 - 05 (1080p).mkv.mp4',
      '[AH2] Bungou Stray Dogs S4 - 06 (1080p).mkv.mp4',
      '[AH2] Bungou Stray Dogs S4 - 07 (1080p).mkv.mp4',
      '[AH2] Bungou Stray Dogs S4 - 08 (1080p).mkv.mp4',
      '[AH2] Bungou Stray Dogs S4 - 09 (1080p).mkv.mp4',
      '[AH2] Bungou Stray Dogs S4 - 10 (1080p).mkv.mp4',
      '[AH2] Bungou Stray Dogs S4 - 11 (1080p).mkv.mp4',
      '[AH2] Bungou Stray Dogs S4 - 12 (1080p).mkv.mp4',
      '[AH2] Bungou Stray Dogs S4 - 13 (1080p).mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Bungou Stray Dogs 5th Season (11 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildBungoStrayDogsS5() {
    const itemId = 'kusathegrass-anime-bungo-stray-dogs-s5';
    const files = [
      '[SubsPlease] Bungou Stray Dogs - 51 (1080p) [0F36D6D2].mkv.mp4',
      '[SubsPlease] Bungou Stray Dogs - 52 (1080p) [3FF951C9].mkv.mp4',
      '[SubsPlease] Bungou Stray Dogs - 53 (1080p) [C0892A35].mkv.mp4',
      '[SubsPlease] Bungou Stray Dogs - 54 (1080p) [C0E0BCEB].mkv.mp4',
      '[SubsPlease] Bungou Stray Dogs - 55 (1080p) [F73FE535].mkv.mp4',
      '[SubsPlease] Bungou Stray Dogs - 56 (1080p) [7331FDFD].mkv.mp4',
      '[SubsPlease] Bungou Stray Dogs - 57 (1080p) [F2810040].mkv.mp4',
      '[SubsPlease] Bungou Stray Dogs - 58 (1080p) [9841918F].mkv.mp4',
      '[SubsPlease] Bungou Stray Dogs - 59 (1080p) [5DD04AFD].mkv.mp4',
      '[SubsPlease] Bungou Stray Dogs - 60 (1080p) [B152455E].mkv.mp4',
      '[SubsPlease] Bungou Stray Dogs - 61 (1080p) [F609B947].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Violet Evergarden (13 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildVioletEvergarden() {
    const itemId = 'kusathegrass-anime-violet-evergarden-s1_202607';
    const files = [
      '[SCY] Violet Evergarden - 01 (BD 1080p Hi10 FLAC) [BF6483AF].mkv.mp4',
      '[SCY] Violet Evergarden - 02 (BD 1080p Hi10 FLAC) [2464820F].mkv.mp4',
      '[SCY] Violet Evergarden - 03 (BD 1080p Hi10 FLAC) [486BFF12].mkv.mp4',
      '[SCY] Violet Evergarden - 04 (BD 1080p Hi10 FLAC) [7BF5B9B5].mkv.mp4',
      '[SCY] Violet Evergarden - 05 (BD 1080p Hi10 FLAC) [61386B3C].mkv.mkv.mp4',
      '[SCY] Violet Evergarden - 06 (BD 1080p Hi10 FLAC) [16ED50B2].mkv.mkv.mp4',
      '[SCY] Violet Evergarden - 07 (BD 1080p Hi10 FLAC) [F1115F0F].mkv.mkv.mp4',
      '[SCY] Violet Evergarden - 08 (BD 1080p Hi10 FLAC) [5DE49A4E].mkv.mkv.mp4',
      '[SCY] Violet Evergarden - 09 (BD 1080p Hi10 FLAC) [F78A51FC].mkv.mkv.mp4',
      '[SCY] Violet Evergarden - 10 (BD 1080p Hi10 FLAC) [6A499A16].mkv.mkv.mp4',
      '[SCY] Violet Evergarden - 11 (BD 1080p Hi10 FLAC) [16D06D3B].mkv.mkv.mp4',
      '[SCY] Violet Evergarden - 12 (BD 1080p Hi10 FLAC) [BB1087AD].mkv.mkv.mp4',
      '[SCY] Violet Evergarden - 13 (BD 1080p Hi10 FLAC) [6F7FF4E2].mkv.mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Hyouka (22 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildHyouka() {
    const itemId = 'kusathegrass-anime-hyouka-s1';
    const files = [
      '[MTBB] Hyouka - 01 (BD 1080p) [3718BABC].mkv.mp4',
      '[MTBB] Hyouka - 02 (BD 1080p) [42B334F4].mkv.mp4',
      '[MTBB] Hyouka - 03 (BD 1080p) [1D5C89CA].mkv.mp4',
      '[MTBB] Hyouka - 04 (BD 1080p) [0D6F689F].mkv.mp4',
      '[MTBB] Hyouka - 05 (BD 1080p) [49929D79].mkv.mp4',
      '[MTBB] Hyouka - 06 (BD 1080p) [15DE02BC].mkv.mp4',
      '[MTBB] Hyouka - 07 (BD 1080p) [5D12F17E].mkv.mp4',
      '[MTBB] Hyouka - 08 (BD 1080p) [A1A985B0].mkv.mp4',
      '[MTBB] Hyouka - 09 (BD 1080p) [71F8E114].mkv.mp4',
      '[MTBB] Hyouka - 10 (BD 1080p) [25C3C509].mkv.mp4',
      '[MTBB] Hyouka - 11 (BD 1080p) [0483B9EA].mkv.mp4',
      '[MTBB] Hyouka - 12 (BD 1080p) [5214D3C5].mkv.mp4',
      '[MTBB] Hyouka - 13 (BD 1080p) [6C079751].mkv.mp4',
      '[MTBB] Hyouka - 14 (BD 1080p) [3093C990].mkv.mp4',
      '[MTBB] Hyouka - 15 (BD 1080p) [6468F1ED].mkv.mp4',
      '[MTBB] Hyouka - 16 (BD 1080p) [E413118F].mkv.mp4',
      '[MTBB] Hyouka - 17 (BD 1080p) [3D809ACD].mkv.mp4',
      '[MTBB] Hyouka - 18 (BD 1080p) [5BB6A86C].mkv.mp4',
      '[MTBB] Hyouka - 19 (BD 1080p) [6CDF797C].mkv.mp4',
      '[MTBB] Hyouka - 20 (BD 1080p) [445EBBF2].mkv.mp4',
      '[MTBB] Hyouka - 21 (BD 1080p) [22964C5E].mkv.mp4',
      '[MTBB] Hyouka - 22 (BD 1080p) [B83D1A1F].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Komi-san wa, Komyushou desu. (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildKomiSanS1() {
    const itemId = 'kusathegrass-anime-komi-cant-communicate-s1';
    const files = [
      '[AH2] Komi-san wa Comyushou desu - 01 (1080p).mkv.mp4',
      '[AH2] Komi-san wa Comyushou desu - 02 (1080p).mkv.mp4',
      '[AH2] Komi-san wa Comyushou desu - 03 (1080p).mkv.mp4',
      '[AH2] Komi-san wa Comyushou desu - 04 (1080p).mkv.mp4',
      '[AH2] Komi-san wa Comyushou desu - 05 (1080p).mkv.mp4',
      '[AH2] Komi-san wa Comyushou desu - 06 (1080p).mkv.mp4',
      '[AH2] Komi-san wa Comyushou desu - 07 (1080p).mkv.mp4',
      '[AH2] Komi-san wa Comyushou desu - 08 (1080p).mkv.mp4',
      '[AH2] Komi-san wa Comyushou desu - 09 (1080p).mkv.mp4',
      '[AH2] Komi-san wa Comyushou desu - 10 (1080p).mkv.mp4',
      '[AH2] Komi-san wa Comyushou desu - 11 (1080p).mkv.mp4',
      '[AH2] Komi-san wa Comyushou desu - 12 (1080p).mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Komi-san wa, Komyushou desu. 2 (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildKomiSanS2() {
    const itemId = 'kusathegrass-anime-komi-cant-communicate-s2';
    const files = [
      '[AH2] Komi-san wa Comyushou desu S2 - 01 (1080p).mkv.mp4',
      '[AH2] Komi-san wa Comyushou desu S2 - 02 (1080p).mkv.mp4',
      '[AH2] Komi-san wa Comyushou desu S2 - 03 (1080p).mkv.mp4',
      '[AH2] Komi-san wa Comyushou desu S2 - 04 (1080p).mkv.mp4',
      '[AH2] Komi-san wa Comyushou desu S2 - 05 (1080p).mkv.mp4',
      '[AH2] Komi-san wa Comyushou desu S2 - 06 (1080p).mkv.mp4',
      '[AH2] Komi-san wa Comyushou desu S2 - 07 (1080p).mkv.mp4',
      '[AH2] Komi-san wa Comyushou desu S2 - 08 (1080p).mkv.mp4',
      '[AH2] Komi-san wa Comyushou desu S2 - 09 (1080p).mkv.mp4',
      '[AH2] Komi-san wa Comyushou desu S2 - 10 (1080p).mkv.mp4',
      '[AH2] Komi-san wa Comyushou desu S2 - 11 (1080p).mkv.mp4',
      '[AH2] Komi-san wa Comyushou desu S2 - 12 (1080p).mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Saiki Kusuo no Ψ-nan 2 (24 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildSaikiKS2() {
    const itemId = 'kusathegrass-anime-the-disastrous-life-of-saiki-k-s2';
    const files = [
      '[Davinci] Saiki Kusuo no Psi-nan 2 - 01 [BD 1080p qAAC][17F3C807].mkv.mp4',
      '[Davinci] Saiki Kusuo no Psi-nan 2 - 02 [BD 1080p qAAC][62D350F4].mkv.mp4',
      '[Davinci] Saiki Kusuo no Psi-nan 2 - 03 [BD 1080p qAAC][542D1379].mkv.mp4',
      '[Davinci] Saiki Kusuo no Psi-nan 2 - 04 [BD 1080p qAAC][DF8849F4].mkv.mp4',
      '[Davinci] Saiki Kusuo no Psi-nan 2 - 05 [BD 1080p qAAC][A670E98A].mkv.mp4',
      '[Davinci] Saiki Kusuo no Psi-nan 2 - 06 [BD 1080p qAAC][DBB23F33].mkv.mp4',
      '[Davinci] Saiki Kusuo no Psi-nan 2 - 07 [BD 1080p qAAC][A3F1B7EA].mkv.mp4',
      '[Davinci] Saiki Kusuo no Psi-nan 2 - 08 [BD 1080p qAAC][AA926449].mkv.mp4',
      '[Davinci] Saiki Kusuo no Psi-nan 2 - 09 [BD 1080p qAAC][EA82A938].mkv.mp4',
      '[Davinci] Saiki Kusuo no Psi-nan 2 - 10 [BD 1080p qAAC][A200E6BF].mkv.mp4',
      '[Davinci] Saiki Kusuo no Psi-nan 2 - 11 [BD 1080p qAAC][5FF30A7C].mkv.mp4',
      '[Davinci] Saiki Kusuo no Psi-nan 2 - 12 [BD 1080p qAAC][3700DD5F].mkv.mp4',
      '[Davinci] Saiki Kusuo no Psi-nan 2 - 13 [BD 1080p qAAC][2C7A7A2B].mkv.mp4',
      '[Davinci] Saiki Kusuo no Psi-nan 2 - 14 [BD 1080p qAAC][E284C22C].mkv.mp4',
      '[Davinci] Saiki Kusuo no Psi-nan 2 - 15 [BD 1080p qAAC][4BE53DC7].mkv.mp4',
      '[Davinci] Saiki Kusuo no Psi-nan 2 - 16 [BD 1080p qAAC][A3E81556].mkv.mp4',
      '[Davinci] Saiki Kusuo no Psi-nan 2 - 17 [BD 1080p qAAC][26F4A011].mkv.mp4',
      '[Davinci] Saiki Kusuo no Psi-nan 2 - 18 [BD 1080p qAAC][56BB2F1F].mkv.mp4',
      '[Davinci] Saiki Kusuo no Psi-nan 2 - 19 [BD 1080p qAAC][2481D84D].mkv.mp4',
      '[Davinci] Saiki Kusuo no Psi-nan 2 - 20 [BD 1080p qAAC][95D4BA0A].mkv.mp4',
      '[Davinci] Saiki Kusuo no Psi-nan 2 - 21 [BD 1080p qAAC][760A4038].mkv.mp4',
      '[Davinci] Saiki Kusuo no Psi-nan 2 - 22 [BD 1080p qAAC][ACC09C34].mkv.mp4',
      '[Davinci] Saiki Kusuo no Psi-nan 2 - 23 [BD 1080p qAAC][76ECCD38].mkv.mp4',
      '[Davinci] Saiki Kusuo no Psi-nan 2 - 24 [BD 1080p qAAC][893BC9AB].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Shangri-La Frontier (25 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildShangriLaFrontierS1() {
    const itemId = 'kusathegrass-anime-shangri-la-s1';
    const files = [
      '[SubsPlease] Shangri-La Frontier S1 - 01 (1080p) [8601ACEB].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier S1 - 02 (1080p) [A53D228B].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier S1 - 03 (1080p) [C0438FAE].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier S1 - 04 (1080p) [456B8EA3].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier S1 - 05 (1080p) [A3096532].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier S1 - 06 (1080p) [919FD8C6].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier S1 - 07 (1080p) [FC412C51].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier S1 - 08 (1080p) [424177E2].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier S1 - 09 (1080p) [678A3CA5].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier S1 - 10 (1080p) [F1C769C6].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier S1 - 11 (1080p) [3B2D411B].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier S1 - 12 (1080p) [DD3A8A5A].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier S1 - 13 (1080p) [26B75840].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier S1 - 14 (1080p) [24162B65].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier S1 - 15 (1080p) [B0CB73A6].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier S1 - 16 (1080p) [6E78BA6E].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier S1 - 17 (1080p) [00C0A115].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier S1 - 18 (1080p) [684A8C9D].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier S1 - 19 (1080p) [7F0307E9].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier S1 - 20 (1080p) [AF8AE360].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier S1 - 21 (1080p) [4EA64D0E].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier S1 - 22 (1080p) [841BED2C].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier S1 - 23 (1080p) [ECD81383].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier S1 - 24 (1080p) [F1A63BC3].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier S1 - 25 (1080p) [342DBE67].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Shangri-La Frontier 2nd Season (25 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildShangriLaFrontierS2() {
    const itemId = 'kusathegrass-anime-shangri-la-s2';
    const files = [
      '[SubsPlease] Shangri-La Frontier - 26 (1080p) [A8163FFD].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier - 27 (1080p) [F6E6E90F].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier - 28 (1080p) [99C8CEE6].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier - 29 (1080p) [C83CAD1D].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier - 30 (1080p) [E204C5D1].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier - 31 (1080p) [CF5C2790].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier - 32 (1080p) [F6E01386].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier - 33 (1080p) [71E957F0].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier - 34 (1080p) [BCFB832A].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier - 35 (1080p) [9750F610].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier - 36 (1080p) [A29D4869].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier - 37 (1080p) [E9D832D7].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier - 38 (1080p) [9078D4C1].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier - 39 (1080p) [6C18078F].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier - 40 (1080p) [59400145].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier - 41 (1080p) [8DD0D329].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier - 42 (1080p) [909687C1].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier - 43 (1080p) [41BA3805].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier - 44 (1080p) [D65A97C8].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier - 45 (1080p) [9ED09BA5].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier - 46 (1080p) [9067CEB2].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier - 47 (1080p) [C9B2AF58].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier - 48 (1080p) [B7F266E5].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier - 49 (1080p) [02F813CE].mkv.mp4',
      '[SubsPlease] Shangri-La Frontier - 50 (1080p) [3410AE93].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Kage no Jitsuryokusha ni Naritakute! (20 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildEminenceInShadowS1() {
    const itemId = 'kusathegrass-anime-eminence-in-shadow-s1';
    const files = [
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S1 - 01 (1080p) [8819B368].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S1 - 02 (1080p) [DF6CA137].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S1 - 03 (1080p) [F9B903AD].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S1 - 04 (1080p) [3CF581B7].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S1 - 05 (1080p) [0FF4B53A].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S1 - 06 (1080p) [9E88E130].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S1 - 07 (1080p) [FF351E01].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S1 - 08 (1080p) [62FA1293].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S1 - 09 (1080p) [14C9B83B].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S1 - 10 (1080p) [B1D5EAF6].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S1 - 11 (1080p) [5D359B3B].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S1 - 12 (1080p) [085A31CB].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S1 - 13 (1080p) [96BCE78A].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S1 - 14 (1080p) [EB7F1F5E].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S1 - 15 (1080p) [702D5CC9].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S1 - 16 (1080p) [D06C0226].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S1 - 17 (1080p) [EE37B7A9].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S1 - 18 (1080p) [61C032B4].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S1 - 19 (1080p) [B6A57801].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S1 - 20 (1080p) [AA39193D].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Kage no Jitsuryokusha ni Naritakute! 2nd season (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildEminenceInShadowS2() {
    const itemId = 'kusathegrass-anime-eminence-in-shadow-s2';
    const files = [
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S2 - 01 (1080p) [A54D79F2].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S2 - 02 (1080p) [B11EAA51].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S2 - 03 (1080p) [35E9387D].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S2 - 04 (1080p) [DE5C1FAB].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S2 - 05 (1080p) [A29B06F0].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S2 - 06 (1080p) [986249AA].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S2 - 07 (1080p) [649381F7].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S2 - 08 (1080p) [9B7E7DA7].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S2 - 09 (1080p) [570292AD].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S2 - 10 (1080p) [761085EA].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S2 - 11 (1080p) [BC5CD5C6].mkv.mp4',
      '[SubsPlease] Kage no Jitsuryokusha ni Naritakute! S2 - 12 (1080p) [9834A5A6].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Grand Blue (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildGrandBlueS1() {
    const itemId = 'kusathegrass-anime-grand-blue-s1';
    const files = [
      '[YURASUKA] Grand Blue S1 - 01 (1080p).mkv.mp4',
      '[YURASUKA] Grand Blue S1 - 02 (1080p).mkv.mp4',
      '[YURASUKA] Grand Blue S1 - 03 (1080p).mkv.mp4',
      '[YURASUKA] Grand Blue S1 - 04 (1080p).mkv.mp4',
      '[YURASUKA] Grand Blue S1 - 05 (1080p).mkv.mp4',
      '[YURASUKA] Grand Blue S1 - 06 (1080p).mkv.mp4',
      '[YURASUKA] Grand Blue S1 - 07 (1080p).mkv.mp4',
      '[YURASUKA] Grand Blue S1 - 08 (1080p).mkv.mp4',
      '[YURASUKA] Grand Blue S1 - 09 (1080p).mkv.mp4',
      '[YURASUKA] Grand Blue S1 - 10 (1080p).mkv.mp4',
      '[YURASUKA] Grand Blue S1 - 11 (1080p).mkv.mp4',
      '[YURASUKA] Grand Blue S1 - 12 (1080p).mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Grand Blue Season 2 (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildGrandBlueS2() {
    const itemId = 'kusathegrass-anime-grand-blue-s2';
    const files = [
      '[SubsPlease] Grand Blue S2 - 01 (1080p) [77A4D9B8].mkv.mp4',
      '[SubsPlease] Grand Blue S2 - 02 (1080p) [380D2ABA].mkv.mp4',
      '[SubsPlease] Grand Blue S2 - 03 (1080p) [D5C90081].mkv.mp4',
      '[SubsPlease] Grand Blue S2 - 04 (1080p) [E819ED6B].mkv.mp4',
      '[SubsPlease] Grand Blue S2 - 05 (1080p) [72F0211E].mkv.mp4',
      '[SubsPlease] Grand Blue S2 - 06 (1080p) [71694CAD].mkv.mp4',
      '[SubsPlease] Grand Blue S2 - 07 (1080p) [10708553].mkv.mp4',
      '[SubsPlease] Grand Blue S2 - 08 (1080p) [8275BC20].mkv.mp4',
      '[SubsPlease] Grand Blue S2 - 09 (1080p) [ABCE4B89].mkv.mp4',
      '[SubsPlease] Grand Blue S2 - 10 (1080p) [F99A1B39].mkv.mp4',
      '[SubsPlease] Grand Blue S2 - 11 (1080p) [4E0D256B].mkv.mp4',
      '[SubsPlease] Grand Blue S2 - 12 (1080p) [D95E8906].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Kyoukai no Kanata (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildKyoukaiNoKanata() {
    const itemId = 'kusathegrass-anime-kyoukai-no-kanata-s1';
    const files = [
      '[MTBB] Kyoukai no Kanata - 01 [1C23619E].mkv.mp4',
      '[MTBB] Kyoukai no Kanata - 02 [A3BC829A].mkv.mp4',
      '[MTBB] Kyoukai no Kanata - 03 [F1616D1D].mkv.mp4',
      '[MTBB] Kyoukai no Kanata - 04 [3D9F1E66].mkv.mp4',
      '[MTBB] Kyoukai no Kanata - 05 [E72091FA].mkv.mp4',
      '[MTBB] Kyoukai no Kanata - 06 [F8A7A5E0].mkv.mp4',
      '[MTBB] Kyoukai no Kanata - 07 [F76E6162].mkv.mp4',
      '[MTBB] Kyoukai no Kanata - 08 [2CBA5942].mkv.mp4',
      '[MTBB] Kyoukai no Kanata - 09 [31F0D1BE].mkv.mp4',
      '[MTBB] Kyoukai no Kanata - 10 [8D039BD9].mkv.mp4',
      '[MTBB] Kyoukai no Kanata - 11 [36A23413].mkv.mp4',
      '[MTBB] Kyoukai no Kanata - 12 [DD73A5E5].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Noragami (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildNoragami() {
    const itemId = 'kusathegrass-anime-noragami-s1';
    const files = [
      '[AH] Noragami - 01 (1080p).mkv.mp4',
      '[AH] Noragami - 02 (1080p).mkv.mp4',
      '[AH] Noragami - 03 (1080p).mkv.mp4',
      '[AH] Noragami - 04 (1080p).mkv.mp4',
      '[AH] Noragami - 05 (1080p).mkv.mp4',
      '[AH] Noragami - 06 (1080p).mkv.mp4',
      '[AH] Noragami - 07 (1080p).mkv.mp4',
      '[AH] Noragami - 08 (1080p).mkv.mp4',
      '[AH] Noragami - 09 (1080p).mkv.mp4',
      '[AH] Noragami - 10 (1080p).mkv.mp4',
      '[AH] Noragami - 11 (1080p).mkv.mp4',
      '[AH] Noragami - 12 (1080p).mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Youjo Senki (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildYoujoSenki() {
    const itemId = 'kusathegrass-anime-youjo-senki-s1';
    const files = [
      '[AH2] Youjo Senki - 01 (1080p).mkv.mp4',
      '[AH2] Youjo Senki - 02 (1080p).mkv.mp4',
      '[AH2] Youjo Senki - 03 (1080p).mkv.mp4',
      '[AH2] Youjo Senki - 04 (1080p).mkv.mp4',
      '[AH2] Youjo Senki - 05 (1080p).mkv.mp4',
      '[AH2] Youjo Senki - 06 (1080p).mkv.mp4',
      '[AH2] Youjo Senki - 07 (1080p).mkv.mp4',
      '[AH2] Youjo Senki - 08 (1080p).mkv.mp4',
      '[AH2] Youjo Senki - 09 (1080p).mkv.mp4',
      '[AH2] Youjo Senki - 10 (1080p).mkv.mp4',
      '[AH2] Youjo Senki - 11 (1080p).mkv.mp4',
      '[AH2] Youjo Senki - 12 (1080p).mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Shokugeki no Souma (24 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildFoodWarsS1() {
    const itemId = 'kusathegrass-anime-food-wars-s1';
    const files = [
      '[AH] Food Wars - 01 (1080p).mkv.mp4',
      '[AH] Food Wars - 02 (1080p).mkv.mp4',
      '[AH] Food Wars - 03 (1080p).mkv.mp4',
      '[AH] Food Wars - 04 (1080p).mkv.mp4',
      '[AH] Food Wars - 05 (1080p).mkv.mp4',
      '[AH] Food Wars - 06 (1080p).mkv.mp4',
      '[AH] Food Wars - 07 (1080p).mkv.mp4',
      '[AH] Food Wars - 08 (1080p).mkv.mp4',
      '[AH] Food Wars - 09 (1080p).mkv.mp4',
      '[AH] Food Wars - 10 (1080p).mkv.mp4',
      '[AH] Food Wars - 11 (1080p).mkv.mp4',
      '[AH] Food Wars - 12 (1080p).mkv.mp4',
      '[AH] Food Wars - 13 (1080p).mkv.mp4',
      '[AH] Food Wars - 14 (1080p).mkv.mp4',
      '[AH] Food Wars - 15 (1080p).mkv.mp4',
      '[AH] Food Wars - 16 (1080p).mkv.mp4',
      '[AH] Food Wars - 17 (1080p).mkv.mp4',
      '[AH] Food Wars - 18 (1080p).mkv.mp4',
      '[AH] Food Wars - 19 (1080p).mkv.mp4',
      '[AH] Food Wars - 20 (1080p).mkv.mp4',
      '[AH] Food Wars - 21 (1080p).mkv.mp4',
      '[AH] Food Wars - 22 (1080p).mkv.mp4',
      '[AH] Food Wars - 23 (1080p).mkv.mp4',
      '[AH] Food Wars - 24 (1080p).mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }



  // --- Overlord (13 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildOverlordS1() {
    const itemId = 'kusathegrass-anime-overlord-s1';
    const files = [
      '[AH] Overlord S1 - 01 (1080p).mkv.mp4',
      '[AH] Overlord S1 - 02 (1080p).mkv.mp4',
      '[AH] Overlord S1 - 03 (1080p).mkv.mp4',
      '[AH] Overlord S1 - 04 (1080p).mkv.mp4',
      '[AH] Overlord S1 - 05 (1080p).mkv.mp4',
      '[AH] Overlord S1 - 06 (1080p).mkv.mp4',
      '[AH] Overlord S1 - 07 (1080p).mkv.mp4',
      '[AH] Overlord S1 - 08 (1080p).mkv.mp4',
      '[AH] Overlord S1 - 09 (1080p).mkv.mp4',
      '[AH] Overlord S1 - 10 (1080p).mkv.mp4',
      '[AH] Overlord S1 - 11 (1080p).mkv.mp4',
      '[AH] Overlord S1 - 12 (1080p).mkv.mp4',
      '[AH] Overlord S1 - 13 (1080p).mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Overlord II (13 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildOverlordS2() {
    const itemId = 'kusathegrass-anime-overlord-s2';
    const files = [
      '[AH] Overlord S2 - 01 (1080p).mkv.mp4',
      '[AH] Overlord S2 - 02 (1080p).mkv.mp4',
      '[AH] Overlord S2 - 03 (1080p).mkv.mp4',
      '[AH] Overlord S2 - 04 (1080p).mkv.mp4',
      '[AH] Overlord S2 - 05 (1080p).mkv.mp4',
      '[AH] Overlord S2 - 06 (1080p).mkv.mp4',
      '[AH] Overlord S2 - 07 (1080p).mkv.mp4',
      '[AH] Overlord S2 - 08 (1080p).mkv.mp4',
      '[AH] Overlord S2 - 09 (1080p).mkv.mp4',
      '[AH] Overlord S2 - 10 (1080p).mkv.mp4',
      '[AH] Overlord S2 - 11 (1080p).mkv.mp4',
      '[AH] Overlord S2 - 12 (1080p).mkv.mp4',
      '[AH] Overlord S2 - 13 (1080p).mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Overlord III (13 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildOverlordS3() {
    const itemId = 'kusathegrass-anime-overlord-s3';
    const files = [
      '[AH] Overlord S3 - 01 (1080p).mkv.mp4',
      '[AH] Overlord S3 - 02 (1080p).mkv.mp4',
      '[AH] Overlord S3 - 03 (1080p).mkv.mp4',
      '[AH] Overlord S3 - 04 (1080p).mkv.mp4',
      '[AH] Overlord S3 - 05 (1080p).mkv.mp4',
      '[AH] Overlord S3 - 06 (1080p).mkv.mp4',
      '[AH] Overlord S3 - 07 (1080p).mkv.mp4',
      '[AH] Overlord S3 - 08 (1080p).mkv.mp4',
      '[AH] Overlord S3 - 09 (1080p).mkv.mp4',
      '[AH] Overlord S3 - 10 (1080p).mkv.mp4',
      '[AH] Overlord S3 - 11 (1080p).mkv.mp4',
      '[AH] Overlord S3 - 12 (1080p).mkv.mp4',
      '[AH] Overlord S3 - 13 (1080p).mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Overlord IV (13 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildOverlordS4() {
    const itemId = 'kusathegrass-anime-overlord-s4';
    const files = [
      '[SubsPlease] Overlord IV - 01 (1080p) [75B1432B].mkv.mp4',
      '[SubsPlease] Overlord IV - 02 (1080p) [2D800FBA].mkv.mp4',
      '[SubsPlease] Overlord IV - 03 (1080p) [075402CC].mkv.mp4',
      '[SubsPlease] Overlord IV - 04 (1080p) [A82EA4CE].mkv.mp4',
      '[SubsPlease] Overlord IV - 05 (1080p) [7F44AF47].mkv.mp4',
      '[SubsPlease] Overlord IV - 06 (1080p) [C5CC5C98].mkv.mp4',
      '[SubsPlease] Overlord IV - 07 (1080p) [BE9A3616].mkv.mp4',
      '[SubsPlease] Overlord IV - 08 (1080p) [0B85E935].mkv.mp4',
      '[SubsPlease] Overlord IV - 09 (1080p) [C846626C].mkv.mp4',
      '[SubsPlease] Overlord IV - 10 (1080p) [1583FDEF].mkv.mp4',
      '[SubsPlease] Overlord IV - 11 (1080p) [CA13A42A].mkv.mp4',
      '[SubsPlease] Overlord IV - 12 (1080p) [BB73CD10].mkv.mp4',
      '[SubsPlease] Overlord IV - 13 (1080p) [85B0A2E0].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka (13 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildDanmachiS1() {
    const itemId = 'kusathegrass-anime-danmachi-s1';
    const files = [
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka - 01 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka - 02 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka - 03 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka - 04 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka - 05 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka - 06 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka - 07 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka - 08 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka - 09 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka - 10 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka - 11 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka - 12 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka - 13 (1080p).mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka II (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildDanmachiS2() {
    const itemId = 'kusathegrass-anime-danmachi-s2';
    const files = [
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S2 - 01 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S2 - 02 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S2 - 03 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S2 - 04 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S2 - 05 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S2 - 06 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S2 - 07 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S2 - 08 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S2 - 09 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S2 - 10 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S2 - 11 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S2 - 12 (1080p).mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka III (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildDanmachiS3() {
    const itemId = 'kusathegrass-anime-danmachi-s3';
    const files = [
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S3 - 01 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S3 - 02 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S3 - 03 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S3 - 04 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S3 - 05 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S3 - 06 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S3 - 07 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S3 - 08 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S3 - 09 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S3 - 10 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S3 - 11 (1080p).mkv.mp4',
      '[AH] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S3 - 12 (1080p).mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka IV: Shin Shou Meikyuu-hen (11 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildDanmachiS4P1() {
    const itemId = 'kusathegrass-anime-danmachi-s4-p1';
    const files = [
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S4v - 01 (1080p) [1EFD929B].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S4v - 02 (1080p) [8CB7E839].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S4v - 03 (1080p) [25F38A7A].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S4v - 04 (1080p) [AFB7DB06].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S4v - 05 (1080p) [074A7C5D].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S4v - 06 (1080p) [3F91E160].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S4v - 07 (1080p) [36067480].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S4v - 08 (1080p) [E70EAB12].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S4v - 09 (1080p) [583F8F47].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S4v - 10 (1080p) [237F7F6C].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S4v - 11 (1080p) [B850B307].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka IV: Shin Shou Yakusai-hen (11 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildDanmachiS4P2() {
    const itemId = 'kusathegrass-anime-danmachi-s4-p2';
    const files = [
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S4 - 12 (1080p) [8D8395C0].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S4 - 13 (1080p) [1726DF3D].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S4 - 14 (1080p) [451BC405].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S4 - 15 (1080p) [6F383A1C].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S4 - 16 (1080p) [000072E6].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S4 - 17 (1080p) [8F789CBF].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S4 - 18 (1080p) [CCDBA9B3].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S4 - 19 (1080p) [704264B5].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S4 - 20 (1080p) [60447DFB].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S4 - 21 (1080p) [67E11B7F].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S4 - 22 (1080p) [0A69F0D3].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka V: Houjou no Megami-hen (15 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildDanmachiS5() {
    const itemId = 'kusathegrass-anime-danmachi-s5';
    const files = [
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S5 - 01 (1080p) [FBDB99BE].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S5 - 02 (1080p) [2FB39225].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S5 - 03 (1080p) [56A71442].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S5 - 04 (1080p) [438BBBF0].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S5 - 05 (1080p) [8BFA3786].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S5 - 06 (1080p) [69015C75].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S5 - 07 (1080p) [BCDB81EB].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S5 - 08 (1080p) [03B3F84C].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S5 - 09 (720p) [B8F57A33].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S5 - 10 (1080p) [4A7776D8].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S5 - 11 (1080p) [1F8D5F39].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S5 - 12 (1080p) [1FBDB8D4].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S5 - 13 (1080p) [E6A41492].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S5 - 14 (1080p) [4B1E0E67].mkv.mp4',
      '[SubsPlease] Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka S5 - 15 (1080p) [3950A44E].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Tsuki ga Michibiku Isekai Douchuu (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildTsukimichiS1() {
    const itemId = 'kusathegrass-anime-tsuki-ga-michibiku-isekai-douchuu-s1_202607';
    const files = [
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu - 01 (1080p) [01C7CBAB].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu - 02 (1080p) [FB517EDF].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu - 03 (1080p) [DE742947].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu - 04 (1080p) [AFD16B72].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu - 05 (1080p) [B51A884C].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu - 06 (1080p) [071AB9CF].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu - 07 (1080p) [FC3FEE93].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu - 08 (1080p) [5E9289FD].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu - 09 (1080p) [25924ADF].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu - 10 (1080p) [F2D69B07].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu - 11 (1080p) [06625EC3].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu - 12 (1080p) [58D71B40].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Tsuki ga Michibiku Isekai Douchuu 2nd Season (25 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildTsukimichiS2() {
    const itemId = 'kusathegrass-anime-tsuki-ga-michibiku-isekai-douchuu-s1';
    const files = [
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 01 (1080p) [0316510F].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 02 (1080p) [E5D6061E].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 03 (1080p) [889DF30C].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 04 (1080p) [42701197].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 05 (1080p) [7CD6B404].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 06 (1080p) [605EA3E8].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 07 (1080p) [E03897F1].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 08 (1080p) [38847B3D].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 09 (1080p) [D2488616].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 10 (1080p) [33E6233B].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 11 (1080p) [95EB7602].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 12 (1080p) [93968474].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 13 (1080p) [4D86F9F7].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 14 (1080p) [70820FE7].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 15 (1080p) [9322E76F].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 16 (1080p) [288D1E99].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 17 (1080p) [8923E2AB].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 18 (1080p) [44A88C4D].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 19 (1080p) [872E7758].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 20 (1080p) [AB625995].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 21 (1080p) [10DBF1A6].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 22 (1080p) [9E6EE6EA].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 23 (1080p) [1A27D7F0].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 24 (1080p) [6D100C4E].mkv.mp4',
      '[SubsPlease] Tsuki ga Michibiku Isekai Douchuu S2 - 25 (1080p) [DBAA737D].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Arifureta Shokugyou de Sekai Saikyou (13 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildArifuretaS1() {
    const itemId = 'kusathegrass-anime-arifureta-s1';
    const files = [
      '[AH2] Arifureta Shokugyou de Sekai Saikyou - 01 (1080p).mkv.mp4',
      '[AH2] Arifureta Shokugyou de Sekai Saikyou - 02 (1080p).mkv.mp4',
      '[AH2] Arifureta Shokugyou de Sekai Saikyou - 03 (1080p).mkv.mp4',
      '[AH2] Arifureta Shokugyou de Sekai Saikyou - 04 (1080p).mkv.mp4',
      '[AH2] Arifureta Shokugyou de Sekai Saikyou - 05 (1080p).mkv.mp4',
      '[AH2] Arifureta Shokugyou de Sekai Saikyou - 06 (1080p).mkv.mp4',
      '[AH2] Arifureta Shokugyou de Sekai Saikyou - 07 (1080p).mkv.mp4',
      '[AH2] Arifureta Shokugyou de Sekai Saikyou - 08 (1080p).mkv.mp4',
      '[AH2] Arifureta Shokugyou de Sekai Saikyou - 09 (1080p).mkv.mp4',
      '[AH2] Arifureta Shokugyou de Sekai Saikyou - 10 (1080p).mkv.mp4',
      '[AH2] Arifureta Shokugyou de Sekai Saikyou - 11 (1080p).mkv.mp4',
      '[AH2] Arifureta Shokugyou de Sekai Saikyou - 12 (1080p).mkv.mp4',
      '[AH2] Arifureta Shokugyou de Sekai Saikyou - 13 (1080p).mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Arifureta Shokugyou de Sekai Saikyou 2nd season (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildArifuretaS2() {
    const itemId = 'kusathegrass-anime-arifureta-s2';
    const files = [
      '[AH] Arifureta Shokugyou de Sekai Saikyou S2 - 01 (1080p).mkv.mp4',
      '[AH] Arifureta Shokugyou de Sekai Saikyou S2 - 02 (1080p).mkv.mp4',
      '[AH] Arifureta Shokugyou de Sekai Saikyou S2 - 03 (1080p).mkv.mp4',
      '[AH] Arifureta Shokugyou de Sekai Saikyou S2 - 04 (1080p).mkv.mp4',
      '[AH] Arifureta Shokugyou de Sekai Saikyou S2 - 05 (1080p).mkv.mp4',
      '[AH] Arifureta Shokugyou de Sekai Saikyou S2 - 06 (1080p).mkv.mp4',
      '[AH] Arifureta Shokugyou de Sekai Saikyou S2 - 07 (1080p).mkv.mp4',
      '[AH] Arifureta Shokugyou de Sekai Saikyou S2 - 08 (1080p).mkv.mp4',
      '[AH] Arifureta Shokugyou de Sekai Saikyou S2 - 09 (1080p).mkv.mp4',
      '[AH] Arifureta Shokugyou de Sekai Saikyou S2 - 10 (1080p).mkv.mp4',
      '[AH] Arifureta Shokugyou de Sekai Saikyou S2 - 11 (1080p).mkv.mp4',
      '[AH] Arifureta Shokugyou de Sekai Saikyou S2 - 12 (1080p).mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Arifureta Shokugyou de Sekai Saikyou 3rd season (16 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildArifuretaS3() {
    const itemId = 'kusathegrass-anime-arifureta-s3';
    const files = [
      '[SubsPlease] Arifureta Shokugyou de Sekai Saikyou S3 - 01 (1080p) [86E44066].mkv.mp4',
      '[SubsPlease] Arifureta Shokugyou de Sekai Saikyou S3 - 02 (1080p) [72F0C7F8].mkv.mp4',
      '[SubsPlease] Arifureta Shokugyou de Sekai Saikyou S3 - 03 (1080p) [D46EF284].mkv.mp4',
      '[SubsPlease] Arifureta Shokugyou de Sekai Saikyou S3 - 04 (1080p) [F12B90FB].mkv.mp4',
      '[SubsPlease] Arifureta Shokugyou de Sekai Saikyou S3 - 05 (1080p) [04F304B0].mkv.mp4',
      '[SubsPlease] Arifureta Shokugyou de Sekai Saikyou S3 - 06 (1080p) [871AE482].mkv.mp4',
      '[SubsPlease] Arifureta Shokugyou de Sekai Saikyou S3 - 07 (1080p) [1502E15F].mkv.mp4',
      '[SubsPlease] Arifureta Shokugyou de Sekai Saikyou S3 - 08 (1080p) [AA01E6B2].mkv.mp4',
      '[SubsPlease] Arifureta Shokugyou de Sekai Saikyou S3 - 09 (1080p) [EC7D7C29].mkv.mp4',
      '[SubsPlease] Arifureta Shokugyou de Sekai Saikyou S3 - 10 (1080p) [C2F24866].mkv.mp4',
      '[SubsPlease] Arifureta Shokugyou de Sekai Saikyou S3 - 11 (1080p) [95166ECE].mkv.mp4',
      '[SubsPlease] Arifureta Shokugyou de Sekai Saikyou S3 - 12 (1080p) [259D44E9].mkv.mp4',
      '[SubsPlease] Arifureta Shokugyou de Sekai Saikyou S3 - 13 (1080p) [ACAB43BC].mkv.mp4',
      '[SubsPlease] Arifureta Shokugyou de Sekai Saikyou S3 - 14 (1080p) [C8EEE8EC].mkv.mp4',
      '[SubsPlease] Arifureta Shokugyou de Sekai Saikyou S3 - 15 (1080p) [E3BF6091].mkv.mp4',
      '[SubsPlease] Arifureta Shokugyou de Sekai Saikyou S3 - 16 (1080p) [5A24432B].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Itai no wa Iya nano de Bougyoryoku ni Kyokufuri Shitai to Omoimasu. (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildBofuriS1() {
    const itemId = 'kusathegrass-anime-bofuri-s1';
    const files = [
      '[AH] Bofuri - 01 (1080p).mkv.mp4',
      '[AH] Bofuri - 02 (1080p).mkv.mp4',
      '[AH] Bofuri - 03 (1080p).mkv.mp4',
      '[AH] Bofuri - 04 (1080p).mkv.mp4',
      '[AH] Bofuri - 05 (1080p).mkv.mp4',
      '[AH] Bofuri - 06 (1080p).mkv.mp4',
      '[AH] Bofuri - 07 (1080p).mkv.mp4',
      '[AH] Bofuri - 08 (1080p).mkv.mp4',
      '[AH] Bofuri - 09 (1080p).mkv.mp4',
      '[AH] Bofuri - 10 (1080p).mkv.mp4',
      '[AH] Bofuri - 11 (1080p).mkv.mp4',
      '[AH] Bofuri - 12 (1080p).mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Itai no wa Iya nano de Bougyoryoku ni Kyokufuri Shitai to Omoimasu. 2 (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildBofuriS2() {
    const itemId = 'kusathegrass-anime-bofuri-s2';
    const files = [
      '[SubsPlease] Bofuri S2 - 01 (1080p) [36DF7258].mkv.mp4',
      '[SubsPlease] Bofuri S2 - 02 (1080p) [2B4A4CFB].mkv.mp4',
      '[SubsPlease] Bofuri S2 - 03 (1080p) [0E991D75].mkv.mp4',
      '[SubsPlease] Bofuri S2 - 04 (1080p) [2E47312C].mkv.mp4',
      '[SubsPlease] Bofuri S2 - 05 (1080p) [BC20844B].mkv.mp4',
      '[SubsPlease] Bofuri S2 - 06 (1080p) [EE509722].mkv.mp4',
      '[SubsPlease] Bofuri S2 - 07 (1080p) [98CB30F1].mkv.mp4',
      '[SubsPlease] Bofuri S2 - 08 (1080p) [D6309B7A].mkv.mp4',
      '[SubsPlease] Bofuri S2 - 09 (1080p) [D7817D4E].mkv.mp4',
      '[SubsPlease] Bofuri S2 - 10 (1080p) [F7B8229C].mkv.mp4',
      '[SubsPlease] Bofuri S2 - 11 (1080p) [84DAFBD9].mkv.mp4',
      '[SubsPlease] Bofuri S2 - 12 (1080p) [246CE135].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Shinchou Yuusha: Kono Yuusha ga Ore TUEEE Kuse ni Shinchou Sugiru (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildCautiousHero() {
    const itemId = 'kusathegrass-anime-cautious-hero-s1';
    const files = [
      '[AH2] Cautious Hero - 01 (1080p).mkv.mp4',
      '[AH2] Cautious Hero - 02 (1080p).mkv.mp4',
      '[AH2] Cautious Hero - 03 (1080p).mkv.mp4',
      '[AH2] Cautious Hero - 04 (1080p).mkv.mp4',
      '[AH2] Cautious Hero - 05 (1080p).mkv.mp4',
      '[AH2] Cautious Hero - 06 (1080p).mkv.mp4',
      '[AH2] Cautious Hero - 07 (1080p).mkv.mp4',
      '[AH2] Cautious Hero - 08 (1080p).mkv.mp4',
      '[AH2] Cautious Hero - 09 (1080p).mkv.mp4',
      '[AH2] Cautious Hero - 10 (1080p).mkv.mp4',
      '[AH2] Cautious Hero - 11 (1080p).mkv.mp4',
      '[AH2] Cautious Hero - 12 (1080p).mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Hai to Gensou no Grimgar (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildGrimgar() {
    const itemId = 'kusathegrass-anime-grimgar-of-fantasy-and-ash-s1';
    const files = [
      '[AH] Grimgar of Fantasy and Ash - 01 (1080p).mkv.mp4',
      '[AH] Grimgar of Fantasy and Ash - 02 (1080p).mkv.mp4',
      '[AH] Grimgar of Fantasy and Ash - 03 (1080p).mkv.mp4',
      '[AH] Grimgar of Fantasy and Ash - 04 (1080p).mkv.mp4',
      '[AH] Grimgar of Fantasy and Ash - 05 (1080p).mkv.mp4',
      '[AH] Grimgar of Fantasy and Ash - 06 (1080p).mkv.mp4',
      '[AH] Grimgar of Fantasy and Ash - 07 (1080p).mkv.mp4',
      '[AH] Grimgar of Fantasy and Ash - 08 (1080p).mkv.mp4',
      '[AH] Grimgar of Fantasy and Ash - 09 (1080p).mkv.mp4',
      '[AH] Grimgar of Fantasy and Ash - 10 (1080p).mkv.mp4',
      '[AH] Grimgar of Fantasy and Ash - 11 (1080p).mkv.mp4',
      '[AH] Grimgar of Fantasy and Ash - 12 (1080p).mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Kumo desu ga, Nani ka? (24 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildKumoDesuGa() {
    const itemId = 'kusathegrass-anime-kumo-desu-ga-nanika-s1';
    const files = [
      '[AH] Kumo Desu ga Nanika - 01 (1080p).mkv.mp4',
      '[AH] Kumo Desu ga Nanika - 02 (1080p).mkv.mp4',
      '[AH] Kumo Desu ga Nanika - 03 (1080p).mkv.mp4',
      '[AH] Kumo Desu ga Nanika - 04 (1080p).mkv.mp4',
      '[AH] Kumo Desu ga Nanika - 05 (1080p).mkv.mp4',
      '[AH] Kumo Desu ga Nanika - 06 (1080p).mkv.mp4',
      '[AH] Kumo Desu ga Nanika - 07 (1080p).mkv.mp4',
      '[AH] Kumo Desu ga Nanika - 08 (1080p).mkv.mp4',
      '[AH] Kumo Desu ga Nanika - 09 (1080p).mkv.mp4',
      '[AH] Kumo Desu ga Nanika - 10 (1080p).mkv.mp4',
      '[AH] Kumo Desu ga Nanika - 11 (1080p).mkv.mp4',
      '[AH] Kumo Desu ga Nanika - 12 (1080p).mkv.mp4',
      '[AH] Kumo Desu ga Nanika - 13 (1080p).mkv.mp4',
      '[AH] Kumo Desu ga Nanika - 14 (1080p).mkv.mp4',
      '[AH] Kumo Desu ga Nanika - 15 (1080p).mkv.mp4',
      '[AH] Kumo Desu ga Nanika - 16 (1080p).mkv.mp4',
      '[AH] Kumo Desu ga Nanika - 17 (1080p).mkv.mp4',
      '[AH] Kumo Desu ga Nanika - 18 (1080p).mkv.mp4',
      '[AH] Kumo Desu ga Nanika - 19 (1080p).mkv.mp4',
      '[AH] Kumo Desu ga Nanika - 20 (1080p).mkv.mp4',
      '[AH] Kumo Desu ga Nanika - 21 (1080p).mkv.mp4',
      '[AH] Kumo Desu ga Nanika - 22 (1080p).mkv.mp4',
      '[AH] Kumo Desu ga Nanika - 23 (1080p).mkv.mp4',
      '[AH] Kumo Desu ga Nanika - 24 (1080p).mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Sekai Saikou no Ansatsusha, Isekai Kizoku ni Tensei suru (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildWorldsFinestAssassin() {
    const itemId = 'kusathegrass-anime-the-world-finest-assassin-gets-reincarnated-s1';
    const files = [
      '[Legion] Ansatsu Kizokun - 01 (1080p).mkv.mp4',
      '[Legion] Ansatsu Kizokun - 02 (1080p).mkv.mp4',
      '[Legion] Ansatsu Kizokun - 03 (1080p).mkv.mp4',
      '[Legion] Ansatsu Kizokun - 04 (1080p).mkv.mp4',
      '[Legion] Ansatsu Kizokun - 05 (1080p).mkv.mp4',
      '[Legion] Ansatsu Kizokun - 06 (1080p).mkv.mp4',
      '[Legion] Ansatsu Kizokun - 07 (1080p).mkv.mp4',
      '[Legion] Ansatsu Kizokun - 08 (1080p).mkv.mp4',
      '[Legion] Ansatsu Kizokun - 09 (1080p).mkv.mp4',
      '[Legion] Ansatsu Kizokun - 10 (1080p).mkv.mp4',
      '[Legion] Ansatsu Kizokun - 11 (1080p).mkv.mp4',
      '[Legion] Ansatsu Kizokun - 12 (1080p).mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Chiyu Mahou no Machigatta Tsukaikata (13 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildWrongWayHealing() {
    const itemId = 'kusathegrass-anime-the-wrong-way-to-use-healing-magic-s1';
    const files = [
      '[SubsPlease] Chiyu Mahou no Machigatta Tsukaikata - 01 (1080p) [C3E96C7A].mkv.mp4',
      '[SubsPlease] Chiyu Mahou no Machigatta Tsukaikata - 02 (1080p) [E1610EB6].mkv.mp4',
      '[SubsPlease] Chiyu Mahou no Machigatta Tsukaikata - 03 (1080p) [2D53325C].mkv.mp4',
      '[SubsPlease] Chiyu Mahou no Machigatta Tsukaikata - 04 (1080p) [AA1570A5].mkv.mp4',
      '[SubsPlease] Chiyu Mahou no Machigatta Tsukaikata - 05 (1080p) [B7DA24B6].mkv.mp4',
      '[SubsPlease] Chiyu Mahou no Machigatta Tsukaikata - 06 (1080p) [75429391].mkv.mp4',
      '[SubsPlease] Chiyu Mahou no Machigatta Tsukaikata - 07 (1080p) [408E5C23].mkv.mp4',
      '[SubsPlease] Chiyu Mahou no Machigatta Tsukaikata - 08 (1080p) [9C091E10].mkv.mp4',
      '[SubsPlease] Chiyu Mahou no Machigatta Tsukaikata - 09 (1080p) [CEAAB443].mkv.mp4',
      '[SubsPlease] Chiyu Mahou no Machigatta Tsukaikata - 10 (1080p) [9622EEFC].mkv.mp4',
      '[SubsPlease] Chiyu Mahou no Machigatta Tsukaikata - 11 (1080p) [E81B4468].mkv.mp4',
      '[SubsPlease] Chiyu Mahou no Machigatta Tsukaikata - 12 (1080p) [3432FA84].mkv.mp4',
      '[SubsPlease] Chiyu Mahou no Machigatta Tsukaikata - 13 (1080p) [DA85F4F0].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Otonari no Tenshi-sama ni Itsunomanika Dame Ningen ni Sareteita Ken (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildOtonariS1() {
    const itemId = 'kusathegrass-anime-angel-next-door-s1';
    const files = [
      '[SubsPlease] Otonari no Tenshi-sama ni Itsunomanika Dame Ningen ni Sareteita Ken - 01 (1080p) [9330289F].mkv.mp4',
      '[SubsPlease] Otonari no Tenshi-sama ni Itsunomanika Dame Ningen ni Sareteita Ken - 02 (1080p) [78E62FBE].mkv.mp4',
      '[SubsPlease] Otonari no Tenshi-sama ni Itsunomanika Dame Ningen ni Sareteita Ken - 03 (1080p) [68F34BA7].mkv.mp4',
      '[SubsPlease] Otonari no Tenshi-sama ni Itsunomanika Dame Ningen ni Sareteita Ken - 04 (1080p) [D3313D61].mkv.mp4',
      '[SubsPlease] Otonari no Tenshi-sama ni Itsunomanika Dame Ningen ni Sareteita Ken - 05 (1080p) [62FD89D1].mkv.mp4',
      '[SubsPlease] Otonari no Tenshi-sama ni Itsunomanika Dame Ningen ni Sareteita Ken - 06 (1080p) [08532B62].mkv.mp4',
      '[SubsPlease] Otonari no Tenshi-sama ni Itsunomanika Dame Ningen ni Sareteita Ken - 07 (1080p) [360C964D].mkv.mp4',
      '[SubsPlease] Otonari no Tenshi-sama ni Itsunomanika Dame Ningen ni Sareteita Ken - 08 (1080p) [0E6F1BE0].mkv.mp4',
      '[SubsPlease] Otonari no Tenshi-sama ni Itsunomanika Dame Ningen ni Sareteita Ken - 09 (1080p) [B977DAEE].mkv.mp4',
      '[SubsPlease] Otonari no Tenshi-sama ni Itsunomanika Dame Ningen ni Sareteita Ken - 10 (1080p) [FCA78CB5].mkv.mp4',
      '[SubsPlease] Otonari no Tenshi-sama ni Itsunomanika Dame Ningen ni Sareteita Ken - 11 (1080p) [836E84C0].mkv.mp4',
      '[SubsPlease] Otonari no Tenshi-sama ni Itsunomanika Dame Ningen ni Sareteita Ken - 12 (1080p) [E7C9118B].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Go-toubun no Hanayome Movie (1 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildGotoubunMovie() {
    const itemId = 'kusathegrass-anime-the-quintessential-quintuplets-movie';
    const files = [
      '[SubsPlease] Gotoubun no Hanayome Movie - 01 (1080p) [ED26AA42].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Dosanko Gal wa Namara Menkoi (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildHokkaidoGals() {
    const itemId = 'kusathegrass-anime-hokkaido-gals-s1';
    const files = [
      '[SubsPlease] Dosanko Gal wa Namara Menkoi - 01 (1080p) [868DFFDA].mkv.mp4',
      '[SubsPlease] Dosanko Gal wa Namara Menkoi - 02 (1080p) [5E4490F2].mkv.mp4',
      '[SubsPlease] Dosanko Gal wa Namara Menkoi - 03 (1080p) [E4219369].mkv.mp4',
      '[SubsPlease] Dosanko Gal wa Namara Menkoi - 04 (1080p) [A2870855].mkv.mp4',
      '[SubsPlease] Dosanko Gal wa Namara Menkoi - 05 (1080p) [D4F76931].mkv.mp4',
      '[SubsPlease] Dosanko Gal wa Namara Menkoi - 06 (1080p) [299EA388].mkv.mp4',
      '[SubsPlease] Dosanko Gal wa Namara Menkoi - 07 (1080p) [4A664C4E].mkv.mp4',
      '[SubsPlease] Dosanko Gal wa Namara Menkoi - 08 (1080p) [6D09AE94].mkv.mp4',
      '[SubsPlease] Dosanko Gal wa Namara Menkoi - 09 (1080p) [2DA6686A].mkv.mp4',
      '[SubsPlease] Dosanko Gal wa Namara Menkoi - 10 (1080p) [499D5232].mkv.mp4',
      '[SubsPlease] Dosanko Gal wa Namara Menkoi - 11 (1080p) [BA748831].mkv.mp4',
      '[SubsPlease] Dosanko Gal wa Namara Menkoi - 12 (1080p) [8ECA6907].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Maou no Ore ga Dorei Elf wo Yome ni Shitanda ga, Dou Medereba Ii? (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildArchdemonDilemma() {
    const itemId = 'kusathegrass-anime-an-archdemon-dilemma-s1';
    const files = [
      '[SubsPlease] Madome - 01 (1080p) [D6790A70].mkv.mp4',
      '[SubsPlease] Madome - 02 (1080p) [E7465C94].mkv.mp4',
      '[SubsPlease] Madome - 03 (1080p) [A74B516D].mkv.mp4',
      '[SubsPlease] Madome - 04 (1080p) [79B256AE].mkv.mp4',
      '[SubsPlease] Madome - 05 (1080p) [62908C68].mkv.mp4',
      '[SubsPlease] Madome - 06 (1080p) [5975D959].mkv.mp4',
      '[SubsPlease] Madome - 07 (1080p) [69836138].mkv.mp4',
      '[SubsPlease] Madome - 08 (1080p) [8231E4B0].mkv.mp4',
      '[SubsPlease] Madome - 09 (1080p) [34EA7FEA].mkv.mp4',
      '[SubsPlease] Madome - 10 (1080p) [4631D051].mkv.mp4',
      '[SubsPlease] Madome - 11 (1080p) [5963B8DA].mkv.mp4',
      '[SubsPlease] Madome - 12 (1080p) [3BEC896D].mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }

  // --- Rakudai Kishi no Cavalry (12 Episodes, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildRakudaiKishi() {
    const itemId = 'kusathegrass-anime-chivalry-of-a-failed-knight-s1';
    const files = [
      '[CRUCiBLE] Chivalry of a Failed Knight S1 - 01 (1080p).mkv.mp4',
      '[CRUCiBLE] Chivalry of a Failed Knight S1 - 02 (1080p).mkv.mp4',
      '[CRUCiBLE] Chivalry of a Failed Knight S1 - 03 (1080p).mkv.mp4',
      '[CRUCiBLE] Chivalry of a Failed Knight S1 - 04 (1080p).mkv.mp4',
      '[CRUCiBLE] Chivalry of a Failed Knight S1 - 05 (1080p).mkv.mp4',
      '[CRUCiBLE] Chivalry of a Failed Knight S1 - 06 (1080p).mkv.mp4',
      '[CRUCiBLE] Chivalry of a Failed Knight S1 - 07 (1080p).mkv.mp4',
      '[CRUCiBLE] Chivalry of a Failed Knight S1 - 08 (1080p).mkv.mp4',
      '[CRUCiBLE] Chivalry of a Failed Knight S1 - 09 (1080p).mkv.mp4',
      '[CRUCiBLE] Chivalry of a Failed Knight S1 - 10 (1080p).mkv.mp4',
      '[CRUCiBLE] Chivalry of a Failed Knight S1 - 11 (1080p).mkv.mp4',
      '[CRUCiBLE] Chivalry of a Failed Knight S1 - 12 (1080p).mkv.mp4',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList();
  }



  // --- Black Clover: Sword of the Wizard King (Movie, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildBlackCloverMovie() {
    const itemId = 'kusathegrass-anime-black-clover-movie';
    const file = '[AH] Black Clover Sword of the Wizard King - 01 (1080p).mkv.mp4';
    final encoded = Uri.encodeComponent(file);
    final url = 'https://archive.org/download/$itemId/$encoded';
    final s3Url = 'https://archive.org/cors/$itemId/$encoded';
    return [
      _AnimeStreamEntry(server1Url: url, server3Url: s3Url, server4Url: url),
    ];
  }

  // --- Overlord: The Sacred Kingdom (Movie, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildOverlordMovie() {
    const itemId = 'kusathegrass-anime-overlord-movie';
    const file = '[SubsPlease] Overlord Movie - Sei Oukoku-hen - 01 (1080p) [6F88022D].mkv.mp4';
    final encoded = Uri.encodeComponent(file);
    final url = 'https://archive.org/download/$itemId/$encoded';
    final s3Url = 'https://archive.org/cors/$itemId/$encoded';
    return [
      _AnimeStreamEntry(server1Url: url, server3Url: s3Url, server4Url: url),
    ];
  }

  // --- Youjo Senki: The Movie (Movie, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildYoujoSenkiMovie() {
    const itemId = 'kusathegrass-anime-youjo-senki-movie';
    const file = '[AH2] Youjo Senki - Movie - 01 (1080p).mkv.mp4';
    final encoded = Uri.encodeComponent(file);
    final url = 'https://archive.org/download/$itemId/$encoded';
    final s3Url = 'https://archive.org/cors/$itemId/$encoded';
    return [
      _AnimeStreamEntry(server1Url: url, server3Url: s3Url, server4Url: url),
    ];
  }

  // --- Uma Musume: Pretty Derby - Road to the Top Movie (Movie, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildUmaMusumeRtttMovie() {
    const itemId = 'kusathegrass-anime-umamusume-movies';
    const file = '[Okay-Subs] Uma Musume Pretty Derby Road to the Top - 01 (2024) (BD 1080p)[28B885B4].mkv.mp4';
    final encoded = Uri.encodeComponent(file);
    final url = 'https://archive.org/download/$itemId/$encoded';
    final s3Url = 'https://archive.org/cors/$itemId/$encoded';
    return [
      _AnimeStreamEntry(server1Url: url, server3Url: s3Url, server4Url: url),
    ];
  }

  // --- Uma Musume: Pretty Derby - Beginning of a New Era (Movie, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _buildUmaMusumeNewEraMovie() {
    const itemId = 'kusathegrass-anime-umamusume-movies';
    const file = '[tracen] Movie Umamusume Pretty Derby - Beginning of a New Era - 01 [1080p].mkv.mp4';
    final encoded = Uri.encodeComponent(file);
    final url = 'https://archive.org/download/$itemId/$encoded';
    final s3Url = 'https://archive.org/cors/$itemId/$encoded';
    return [
      _AnimeStreamEntry(server1Url: url, server3Url: s3Url, server4Url: url),
    ];
  }

  // --- No Game No Life: Zero (Movie, Japanese Audio + Indonesian Sub) ---
  static List<_AnimeStreamEntry> _buildNgnlZero() {
    const itemId = 'no-game-no-life-zero';
    const file = 'No Game No Life - Zero.mp4';
    final encoded = Uri.encodeComponent(file);
    final url = 'https://archive.org/download/$itemId/$encoded';
    final s3Url = 'https://archive.org/cors/$itemId/$encoded';
    return [
      _AnimeStreamEntry(server1Url: url, server3Url: s3Url, server4Url: url),
    ];
  }

  // --- Digimon Adventure: Last Evolution Kizuna (Movie, Japanese Audio + Indonesian Sub) ---
  static List<_AnimeStreamEntry> _buildDigimonKizuna() {
    const itemId = 'digimon-adventure-last-evolution-kizuna-sub-indo';
    const file = 'Digimon Adventure - Last Evolution Kizuna.mp4';
    final encoded = Uri.encodeComponent(file);
    final url = 'https://archive.org/download/$itemId/$encoded';
    final s3Url = 'https://archive.org/cors/$itemId/$encoded';
    return [
      _AnimeStreamEntry(server1Url: url, server3Url: s3Url, server4Url: url),
    ];
  }

  // --- Aura: Maryuuin Kouga Saigo no Tatakai (Movie, Japanese Audio + Indonesian Sub) ---
  static List<_AnimeStreamEntry> _buildAuraMovie() {
    const itemId = 'aura-maryuuin-kouga-saigo-no-tatakai-bd-episode-01-subtitle-indonesia-720p';
    const file = 'Aura Maryuuin Kouga Saigo no Tatakai BD Episode 01 Subtitle Indonesia-720p.mp4';
    final encoded = Uri.encodeComponent(file);
    final url = 'https://archive.org/download/$itemId/$encoded';
    final s3Url = 'https://archive.org/cors/$itemId/$encoded';
    return [
      _AnimeStreamEntry(server1Url: url, server3Url: s3Url, server4Url: url),
    ];
  }

  // --- DanMachi: Arrow of the Orion (Movie, Japanese Audio + Indonesian Sub) ---
  static List<_AnimeStreamEntry> _buildDanmachiOrion() {
    const itemId = 'yukisubsgekijoubandungeonnideaiwomotomerunowamachigatteirudaroukaorionnoyabd480pzxcfiles';
    const file = 'Yukisubs_Gekijouban_Dungeon_ni_Deai_wo_Motomeru_no_wa_Machigatteiru_Darou_ka-Orion_no_Ya_BD_480p_ZxcFiles.mp4';
    final encoded = Uri.encodeComponent(file);
    final url = 'https://archive.org/download/$itemId/$encoded';
    final s3Url = 'https://archive.org/cors/$itemId/$encoded';
    return [
      _AnimeStreamEntry(server1Url: url, server3Url: s3Url, server4Url: url),
    ];
  }

  // --- Healin' Good PreCure the Movie (Movie, Japanese Audio + Indonesian Sub) ---
  static List<_AnimeStreamEntry> _buildHealinPrecureMovie() {
    const itemId = 'gatsunime.com-healin-precure-mov-bd-1080p';
    const file = '[Gatsunime.com] HealinPrecure_Mov_BD_1080p.mp4';
    final encoded = Uri.encodeComponent(file);
    final url = 'https://archive.org/download/$itemId/$encoded';
    final s3Url = 'https://archive.org/cors/$itemId/$encoded';
    return [
      _AnimeStreamEntry(server1Url: url, server3Url: s3Url, server4Url: url),
    ];
  }

  // --- Ta ga Tame no Alchemist (Movie, Japanese Audio + Indonesian Sub) ---
  static List<_AnimeStreamEntry> _buildTagatameAlchemist() {
    const itemId = 'mitefansub-ta-ga-tame-no-alchemist';
    const file = '[MiteFansub] Ta ga Tame no Alchemist [1080p].mp4';
    final encoded = Uri.encodeComponent(file);
    final url = 'https://archive.org/download/$itemId/$encoded';
    final s3Url = 'https://archive.org/cors/$itemId/$encoded';
    return [
      _AnimeStreamEntry(server1Url: url, server3Url: s3Url, server4Url: url),
    ];
  }

  // --- 5 Centimeters per Second (Movie, Japanese Audio + English Sub 1080p) ---
  static List<_AnimeStreamEntry> _build5CmPerSecond() {
    const url =
        'https://archive.org/download/KudoSubsByousoku5CentimeterBD1080p4D6298E9/%5BKudo-subs%5D%20Byousoku%205%20Centimeter%20%5BBD-1080p%5D%20%5B4D6298E9%5D.mp4';
    const s3Url =
        'https://archive.org/cors/KudoSubsByousoku5CentimeterBD1080p4D6298E9/%5BKudo-subs%5D%20Byousoku%205%20Centimeter%20%5BBD-1080p%5D%20%5B4D6298E9%5D.mp4';
    return const [
      _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      ),
    ];
  }

  // --- I Want to Eat Your Pancreas (Movie, Japanese Audio + Sub) ---
  static List<_AnimeStreamEntry> _buildEatYourPancreas() {
    const url =
        'https://archive.org/download/kimi-no-suizou-wo-tabetai_202204/kimi-no-suizou-wo-tabetai-episode-1.mp4';
    const s3Url =
        'https://archive.org/cors/kimi-no-suizou-wo-tabetai_202204/kimi-no-suizou-wo-tabetai-episode-1.mp4';
    return const [
      _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      ),
    ];
  }

  // --- Spirited Away (Movie, Japanese Audio + English Hardsub 1080p BD) ---
  static List<_AnimeStreamEntry> _buildSpiritedAway() {
    const url =
        'https://archive.org/download/spirited-away-sub_202609/AnimePahe_Sen_to_Chihiro_no_Kamikakushi_-_01_BD_1038p_Arid.mp4';
    const s3Url =
        'https://archive.org/cors/spirited-away-sub_202609/AnimePahe_Sen_to_Chihiro_no_Kamikakushi_-_01_BD_1038p_Arid.mp4';
    return const [
      _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      ),
    ];
  }

  // --- Happy Sugar Life (12 Episodes, Japanese Audio + English Sub) ---
  static List<_AnimeStreamEntry> _buildHappySugarLife() {
    const itemId = 'shimatta-happy-sugar-life-bd-1080p-flac';
    const files = [
      '[Shimatta] Happy Sugar Life - 01 [BD 1080p FLAC][58C23731].mkv',
      '[Shimatta] Happy Sugar Life - 02 [BD 1080p FLAC][0AA94D32].mkv',
      '[Shimatta] Happy Sugar Life - 03 [BD 1080p FLAC][652C6807].mkv',
      '[Shimatta] Happy Sugar Life - 04 [BD 1080p FLAC][E2437895].mkv',
      '[Shimatta] Happy Sugar Life - 05 [BD 1080p FLAC][EB8B49D5].mkv',
      '[Shimatta] Happy Sugar Life - 06 [BD 1080p FLAC][96E0B0B8].mkv',
      '[Shimatta] Happy Sugar Life - 07 [BD 1080p FLAC][F227C265].mkv',
      '[Shimatta] Happy Sugar Life - 08 [BD 1080p FLAC][31B14098].mkv',
      '[Shimatta] Happy Sugar Life - 09 [BD 1080p FLAC][ADE54846].mkv',
      '[Shimatta] Happy Sugar Life - 10 [BD 1080p FLAC][76EDE1B8].mkv',
      '[Shimatta] Happy Sugar Life - 11 [BD 1080p FLAC][E26A3A75].mkv',
      '[Shimatta] Happy Sugar Life - 12 [BD 1080p FLAC][2EA25C7B].mkv',
    ];
    return files.map((file) {
      final encoded = Uri.encodeComponent(file);
      final url = 'https://archive.org/download/$itemId/$encoded';
      final s3Url = 'https://archive.org/cors/$itemId/$encoded';
      return _AnimeStreamEntry(
        server1Url: url,
        server3Url: s3Url,
        server4Url: url,
      );
    }).toList(growable: false);
  }
}

class _AnimeStreamEntry {
  final String server1Url;
  final String server3Url;
  final String server4Url;

  const _AnimeStreamEntry({
    required this.server1Url,
    required this.server3Url,
    String? server4Url,
  }) : server4Url = server4Url ?? server3Url;

  String getUrlForServer(String server) {
    if (server.contains('Server 3') || server.toLowerCase().contains('otaku')) {
      if (server3Url.isNotEmpty &&
          !server3Url.contains('dn72') &&
          !server3Url.contains('.ca.archive') &&
          !server3Url.contains('ia820602') &&
          !server3Url.contains('ia800505') &&
          !server3Url.contains('ia601508')) {
        return server3Url;
      }
      return server1Url.replaceAll('/download/', '/cors/');
    }
    if (server.contains('Server 4') ||
        server.toLowerCase().contains('consumet') ||
        server.toLowerCase().contains('cloud')) {
      if (server4Url.isNotEmpty &&
          !server4Url.contains('dn72') &&
          !server4Url.contains('.ca.archive') &&
          !server4Url.contains('ia820602') &&
          !server4Url.contains('ia800505') &&
          !server4Url.contains('ia601508')) {
        return server4Url;
      }
      return server1Url;
    }
    return server1Url;
  }
}
