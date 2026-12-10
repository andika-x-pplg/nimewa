import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/anime_character_item.dart';
import '../models/anime_detail.dart';
import '../models/anime_external_link.dart';
import '../models/anime_item.dart';
import '../models/anime_relation_item.dart';
import '../models/episode_item.dart';
import 'anime_stream_resolver.dart';
import 'owner_video_repository.dart';

/// Client for AniList GraphQL API (https://graphql.anilist.co).
/// Fetches rich catalog metadata, official cover/banner imagery, and franchise relations.
class AniListApiClient {
  static const String graphqlEndpoint = 'https://graphql.anilist.co';

  final Duration timeout;
  final HttpClient? _client;

  const AniListApiClient({
    this.timeout = const Duration(seconds: 6),
    HttpClient? client,
  }) : _client = client;

  HttpClient get _activeClient =>
      _client ?? (_lazyClient ??= HttpClient()..connectionTimeout = timeout);
  static HttpClient? _lazyClient;

  /// Fetches top trending anime from AniList.
  Future<List<AnimeItem>> fetchTrendingAnime({
    int limit = 10,
    int page = 1,
  }) async {
    const query = r'''
query ($page: Int, $perPage: Int) {
  Page(page: $page, perPage: $perPage) {
    media(type: ANIME, sort: [TRENDING_DESC, POPULARITY_DESC]) {
      id
      title {
        romaji
        english
        native
      }
      coverImage {
        extraLarge
        large
        color
      }
      bannerImage
      episodes
      season
      seasonYear
      status
      averageScore
      description
      genres
    }
  }
}
''';
    try {
      final json = await _postGraphQL(query, {'page': page, 'perPage': limit});
      final mediaList = json['data']?['Page']?['media'] as List<dynamic>?;
      if (mediaList != null && mediaList.isNotEmpty) {
        return mediaList
            .whereType<Map<String, dynamic>>()
            .map(parseMediaItem)
            .toList();
      }
    } catch (_) {
      // Fallback to verified local AniList cache
    }
    return cachedTrendingAnime.skip((page - 1) * limit).take(limit).toList();
  }

  /// Fetches most popular anime from AniList.
  Future<List<AnimeItem>> fetchPopularAnime({
    int limit = 20,
    int page = 1,
  }) async {
    const query = r'''
query ($page: Int, $perPage: Int) {
  Page(page: $page, perPage: $perPage) {
    media(type: ANIME, sort: [POPULARITY_DESC]) {
      id
      title {
        romaji
        english
        native
      }
      coverImage {
        extraLarge
        large
        color
      }
      bannerImage
      episodes
      season
      seasonYear
      status
      averageScore
      description
      genres
    }
  }
}
''';
    try {
      final json = await _postGraphQL(query, {'page': page, 'perPage': limit});
      final mediaList = json['data']?['Page']?['media'] as List<dynamic>?;
      if (mediaList != null && mediaList.isNotEmpty) {
        return mediaList
            .whereType<Map<String, dynamic>>()
            .map(parseMediaItem)
            .toList();
      }
    } catch (_) {
      // Fallback
    }
    return cachedPopularAnime.skip((page - 1) * limit).take(limit).toList();
  }

  /// Fetches top rated anime from AniList.
  Future<List<AnimeItem>> fetchTopRatedAnime({
    int limit = 20,
    int page = 1,
  }) async {
    return fetchPopularAnime(limit: limit, page: page);
  }

  /// Alias for fetchAnimeByCategory.
  Future<List<AnimeItem>> fetchAnimeByGenre(
    String genre, {
    int limit = 20,
    int page = 1,
  }) async {
    return fetchAnimeByCategory(genre, limit: limit, page: page);
  }

  /// Fetches latest anime releases sorted by release date.
  Future<List<AnimeItem>> fetchLatestAnime({
    int limit = 20,
    int page = 1,
  }) async {
    const query = r'''
query ($page: Int, $perPage: Int) {
  Page(page: $page, perPage: $perPage) {
    media(type: ANIME, sort: [START_DATE_DESC]) {
      id
      title {
        romaji
        english
        native
      }
      coverImage {
        extraLarge
        large
        color
      }
      bannerImage
      episodes
      season
      seasonYear
      status
      averageScore
      description
      genres
    }
  }
}
''';
    try {
      final json = await _postGraphQL(query, {'page': page, 'perPage': limit});
      final mediaList = json['data']?['Page']?['media'] as List<dynamic>?;
      if (mediaList != null && mediaList.isNotEmpty) {
        return mediaList
            .whereType<Map<String, dynamic>>()
            .map(parseMediaItem)
            .toList();
      }
    } catch (_) {
      // Fallback
    }
    return cachedPopularAnime.skip((page - 1) * limit).take(limit).toList();
  }

  static const Map<String, String> _categoryTagMap = {
    'isekai': 'Isekai',
    'demons': 'Demons',
    'harem': 'Male Harem',
    'game': 'Video Games',
    'historical': 'Historical',
    'josei': 'Josei',
    'magic': 'Magic',
    'martial arts': 'Martial Arts',
    'military': 'Military',
    'parody': 'Parody',
    'police': 'Police',
    'samurai': 'Samurai',
    'school': 'School',
    'shoujo': 'Shoujo',
    'shoujo ai': 'Yuri',
    'super power': 'Super Power',
    'vampire': 'Vampire',
  };

  /// Fetches anime filtered by genre, format (Movie), or AniList tag.
  Future<List<AnimeItem>> fetchAnimeByCategory(
    String genre, {
    int limit = 20,
    int page = 1,
  }) async {
    final normalized = genre.trim().toLowerCase();
    final isMovie = normalized == 'movie';
    final mappedTag = _categoryTagMap[normalized];

    final String query;
    final Map<String, dynamic> variables;

    if (isMovie) {
      query = r'''
query ($page: Int, $perPage: Int) {
  Page(page: $page, perPage: $perPage) {
    media(type: ANIME, format: MOVIE, sort: [POPULARITY_DESC]) {
      id
      title { romaji english native }
      coverImage { extraLarge large color }
      bannerImage
      episodes
      season
      seasonYear
      status
      averageScore
      description
      genres
    }
  }
}
''';
      variables = {'page': page, 'perPage': limit};
    } else if (mappedTag != null) {
      query = r'''
query ($page: Int, $perPage: Int, $tag: String) {
  Page(page: $page, perPage: $perPage) {
    media(type: ANIME, tag: $tag, sort: [POPULARITY_DESC]) {
      id
      title { romaji english native }
      coverImage { extraLarge large color }
      bannerImage
      episodes
      season
      seasonYear
      status
      averageScore
      description
      genres
    }
  }
}
''';
      variables = {'page': page, 'perPage': limit, 'tag': mappedTag};
    } else {
      query = r'''
query ($page: Int, $perPage: Int, $genre: String) {
  Page(page: $page, perPage: $perPage) {
    media(type: ANIME, genre: $genre, sort: [POPULARITY_DESC]) {
      id
      title { romaji english native }
      coverImage { extraLarge large color }
      bannerImage
      episodes
      season
      seasonYear
      status
      averageScore
      description
      genres
    }
  }
}
''';
      variables = {'page': page, 'perPage': limit, 'genre': genre};
    }

    try {
      final json = await _postGraphQL(query, variables);
      final mediaList = json['data']?['Page']?['media'] as List<dynamic>?;
      if (mediaList != null && mediaList.isNotEmpty) {
        return mediaList
            .whereType<Map<String, dynamic>>()
            .map(parseMediaItem)
            .toList();
      }
    } catch (_) {
      // Fallback
    }
    return cachedPopularAnime
        .where(
            (a) => a.genres.any((g) => g.toLowerCase() == genre.toLowerCase()))
        .skip((page - 1) * limit)
        .take(limit)
        .toList();
  }

  /// Searches anime by query keyword.
  Future<List<AnimeItem>> searchAnime(
    String query, {
    int limit = 20,
    int page = 1,
  }) async {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) {
      return fetchPopularAnime(limit: limit, page: page);
    }

    const acronyms = {
      'jjk': 'Jujutsu Kaisen',
      'aot': 'Attack on Titan',
      'snk': 'Shingeki no Kyojin',
      'ds': 'Demon Slayer',
      'kny': 'Kimetsu no Yaiba',
      'tr': 'Tokyo Revengers',
      'sl': 'Solo Leveling',
      'csm': 'Chainsaw Man',
      'dn': 'Death Note',
      'op': 'One Piece',
      'mha': 'My Hero Academia',
      'bnha': 'Boku no Hero Academia',
      'sao': 'Sword Art Online',
      'fma': 'Fullmetal Alchemist',
      'fmab': 'Fullmetal Alchemist',
      'hxh': 'Hunter x Hunter',
      'yns': 'Yosuga no Sora',
      'sg': 'Steins Gate',
      'tg': 'Tokyo Ghoul',
      'ddd': 'Dandadan',
      'opm': 'One Punch Man',
    };
    final searchKeyword = acronyms[cleanQuery.toLowerCase()] ?? cleanQuery;

    const gql = r'''
query ($page: Int, $perPage: Int, $search: String) {
  Page(page: $page, perPage: $perPage) {
    media(type: ANIME, search: $search, sort: [SEARCH_MATCH, POPULARITY_DESC]) {
      id
      title {
        romaji
        english
        native
      }
      coverImage {
        extraLarge
        large
        color
      }
      bannerImage
      episodes
      season
      seasonYear
      status
      averageScore
      description
      genres
    }
  }
}
''';
    try {
      final json = await _postGraphQL(gql, {
        'page': page,
        'perPage': limit,
        'search': searchKeyword,
      });
      final mediaList = json['data']?['Page']?['media'] as List<dynamic>?;
      if (mediaList != null && mediaList.isNotEmpty) {
        return mediaList
            .whereType<Map<String, dynamic>>()
            .map(parseMediaItem)
            .toList();
      }
    } catch (_) {
      // Fallback
    }
    return cachedPopularAnime
        .where((a) => a.matchesSearch(cleanQuery))
        .skip((page - 1) * limit)
        .take(limit)
        .toList();
  }

  /// Fetches detailed anime info including franchise relations.
  Future<AnimeDetail> fetchAnimeDetail(dynamic idOrAniListId) async {
    final aniListId = idOrAniListId is num
        ? idOrAniListId.toInt()
        : int.tryParse(idOrAniListId.toString()) ?? 0;

    const query = r'''
query ($id: Int) {
  Media(id: $id, type: ANIME) {
    id
    title {
      romaji
      english
      native
    }
    coverImage {
      extraLarge
      large
      color
    }
    bannerImage
    episodes
    season
    seasonYear
    status
    averageScore
    description
    genres
    studios(isMain: true) {
      nodes {
        name
      }
    }
    relations {
      edges {
        relationType
        node {
          id
          title {
            romaji
            english
          }
          format
          type
          status
          coverImage {
            large
          }
        }
      }
    }
    externalLinks {
      id
      url
      site
      type
      icon
      color
    }
    characters(perPage: 24, sort: [ROLE, FAVOURITES_DESC]) {
      edges {
        role
        node {
          id
          name {
            full
            native
          }
          image {
            large
            medium
          }
        }
        voiceActors(language: JAPANESE) {
          name {
            full
          }
          image {
            large
          }
        }
      }
    }
  }
}
''';

    if (aniListId > 0) {
      try {
        final json = await _postGraphQL(query, {'id': aniListId});
        final media = json['data']?['Media'] as Map<String, dynamic>?;
        if (media != null) {
          return parseMediaDetail(media);
        }
      } catch (_) {
        // Fallback
      }
    }

    // Try finding in cached
    final cached = cachedPopularAnime.firstWhere(
      (a) => a.id == idOrAniListId.toString() || a.aniListId == aniListId,
      orElse: () => cachedPopularAnime.first,
    );
    return _generateDetailFromItem(cached);
  }

  /// Converts AniList Media JSON into domain [AnimeItem].
  AnimeItem parseMediaItem(Map<String, dynamic> json) {
    final aniListId = json['id'] is num
        ? (json['id'] as num).toInt()
        : int.tryParse(json['id']?.toString() ?? '0') ?? 0;

    final titles = json['title'] as Map<String, dynamic>? ?? {};
    final englishTitle = titles['english']?.toString();
    final romajiTitle = titles['romaji']?.toString() ?? '';
    final nativeTitle = titles['native']?.toString() ?? '';
    final title = (englishTitle != null && englishTitle.isNotEmpty)
        ? englishTitle
        : (romajiTitle.isNotEmpty ? romajiTitle : nativeTitle);

    final covers = json['coverImage'] as Map<String, dynamic>? ?? {};
    final posterUrl = covers['extraLarge']?.toString() ??
        covers['large']?.toString() ??
        covers['medium']?.toString() ??
        '';

    final bannerUrl = json['bannerImage']?.toString();

    final rawScore = json['averageScore'];
    final scoreInt = rawScore is num
        ? rawScore.toInt()
        : int.tryParse(rawScore?.toString() ?? '0') ?? 0;
    final rating = scoreInt > 0 ? (scoreInt / 10.0) : 8.0;

    final rawYear = json['seasonYear'];
    final releaseYear = rawYear is num
        ? rawYear.toInt()
        : int.tryParse(rawYear?.toString() ?? '2024') ?? 2024;

    final rawGenres = json['genres'] as List<dynamic>? ?? [];
    final genres = rawGenres.map((g) => g.toString()).toList();
    if (genres.isEmpty) genres.addAll(['Action', 'Fantasy']);

    final rawDesc = json['description']?.toString() ?? '';
    final cleanDesc = rawDesc.replaceAll(RegExp(r'<[^>]*>'), '');

    final rawStatus = json['status']?.toString();
    final isFinished = rawStatus == 'FINISHED';
    final statusLabel = isFinished ? 'Tamat' : 'Ongoing';

    final rawEpisodes = json['episodes'] as num?;
    final totalEpisodes = rawEpisodes != null ? rawEpisodes.toInt() : 12;
    final episodeInfo = totalEpisodes > 1
        ? 'SUB Â· $totalEpisodes EPS ($statusLabel)'
        : (totalEpisodes == 1 ? 'SUB Â· MOVIE' : 'SUB Â· Ongoing');

    final hasVideo = _computeHasVideoAvailable(aniListId, title);
    if (hasVideo && aniListId > 0) {
      OwnerVideoRepository.instance.ensureVideosForAnime(
        aniListId: aniListId,
        seasonNumber: 1,
        count: totalEpisodes > 0 ? totalEpisodes : 12,
        seriesTitle: title,
      );
    }

    return AnimeItem(
      id: aniListId > 0
          ? aniListId.toString()
          : title.toLowerCase().replaceAll(RegExp(r'\W+'), '-'),
      title: title,
      japaneseTitle: nativeTitle,
      rating: double.parse(rating.toStringAsFixed(1)),
      releaseYear: releaseYear,
      genres: genres,
      description: cleanDesc.isNotEmpty
          ? cleanDesc
          : 'Nonton streaming anime berkualitas HD.',
      posterUrl: posterUrl,
      backdropUrl: bannerUrl ?? posterUrl,
      bannerUrl: bannerUrl,
      episodeInfo: episodeInfo,
      statusLabel: statusLabel,
      aniListId: aniListId,
      hasVideoAvailable: hasVideo,
    );
  }

  /// Converts AniList Media JSON into domain [AnimeDetail].
  AnimeDetail parseMediaDetail(Map<String, dynamic> json) {
    final item = parseMediaItem(json);
    final rawEpisodes = json['episodes'] as num?;
    final count =
        rawEpisodes != null && rawEpisodes > 0 ? rawEpisodes.toInt() : 12;

    // Parse relations
    final relationEdges = json['relations']?['edges'] as List<dynamic>? ?? [];
    final relations = relationEdges
        .whereType<Map<String, dynamic>>()
        .map(AnimeRelationItem.fromJson)
        .toList();

    // Parse characters (name, image, role, Japanese voice actor)
    final characterEdges = json['characters']?['edges'] as List<dynamic>? ?? [];
    final characters = characterEdges
        .whereType<Map<String, dynamic>>()
        .map(AnimeCharacterItem.fromJson)
        .where((c) => c.name.isNotEmpty)
        .toList();

    // Parse externalLinks (official streaming platforms)
    final rawLinks = json['externalLinks'] as List<dynamic>? ?? [];
    final externalLinks = rawLinks
        .whereType<Map<String, dynamic>>()
        .map(AnimeExternalLink.fromJson)
        .toList();

    final studiosNodes = json['studios']?['nodes'] as List<dynamic>? ?? [];
    final studio = studiosNodes.isNotEmpty
        ? studiosNodes.first['name']?.toString() ?? 'Animation Studio'
        : 'Animation Studio';

    // Episode list: only populated if video is available
    var uploadedVideos =
        OwnerVideoRepository.instance.getVideosForAnime(item.aniListId);
    if (uploadedVideos.isEmpty &&
        item.hasVideoAvailable &&
        item.aniListId > 0) {
      OwnerVideoRepository.instance.ensureVideosForAnime(
        aniListId: item.aniListId,
        seasonNumber: 1,
        count: count,
        seriesTitle: item.title,
      );
      uploadedVideos =
          OwnerVideoRepository.instance.getVideosForAnime(item.aniListId);
    }
    final episodeList = item.hasVideoAvailable
        ? (uploadedVideos.isNotEmpty
            ? uploadedVideos
                .map(
                  (uv) => EpisodeItem(
                    id: '${item.id}-eps-${uv.episodeNumber}',
                    episodeNumber: uv.episodeNumber,
                    title: uv.episodeTitle,
                    releaseDate:
                        '2024-01-${uv.episodeNumber.toString().padLeft(2, '0')}',
                    streamUrl: uv.videoUrl,
                  ),
                )
                .toList()
            : List.generate(
                count,
                (i) => EpisodeItem(
                  id: '${item.id}-eps-${i + 1}',
                  episodeNumber: i + 1,
                  title: AnimeStreamResolver.getEpisodeTitle(
                    item.aniListId > 0 ? item.aniListId.toString() : item.id,
                    item.title,
                    i + 1,
                    isMovie: count == 1,
                  ),
                  releaseDate: '2024-01-${(i + 1).toString().padLeft(2, '0')}',
                  streamUrl: AnimeStreamResolver.resolveStreamUrl(
                    animeId: item.aniListId > 0
                        ? item.aniListId.toString()
                        : item.id,
                    animeTitle: item.title,
                    server: 'Server 1 (Fast HD)',
                    episodeNumber: i + 1,
                  ),
                ),
              ))
        : <EpisodeItem>[];

    return AnimeDetail(
      id: item.id,
      title: item.title,
      japaneseTitle: item.japaneseTitle,
      rating: item.rating,
      releaseYear: item.releaseYear,
      genres: item.genres,
      synopsis: item.description,
      posterUrl: item.posterUrl,
      backdropUrl: item.backdropUrl,
      status: item.statusLabel,
      studio: studio,
      totalEpisodes: item.hasVideoAvailable ? episodeList.length : 0,
      episodes: episodeList,
      aniListId: item.aniListId,
      relations: relations,
      externalLinks: externalLinks,
      characters: characters,
      hasVideoAvailable: item.hasVideoAvailable,
      bannerUrl: item.bannerUrl,
    );
  }

  AnimeDetail _generateDetailFromItem(AnimeItem item) {
    final count = item.hasVideoAvailable ? 12 : 0;
    final uploadedVideos =
        OwnerVideoRepository.instance.getVideosForAnime(item.aniListId);
    final episodes = item.hasVideoAvailable
        ? (uploadedVideos.isNotEmpty
            ? uploadedVideos
                .map(
                  (uv) => EpisodeItem(
                    id: '${item.id}-eps-${uv.episodeNumber}',
                    episodeNumber: uv.episodeNumber,
                    title: uv.episodeTitle,
                    releaseDate:
                        '2024-01-${uv.episodeNumber.toString().padLeft(2, '0')}',
                    streamUrl: uv.videoUrl,
                  ),
                )
                .toList()
            : List.generate(
                count,
                (i) => EpisodeItem(
                  id: '${item.id}-eps-${i + 1}',
                  episodeNumber: i + 1,
                  title: AnimeStreamResolver.getEpisodeTitle(
                    item.id,
                    item.title,
                    i + 1,
                  ),
                  releaseDate: '2024-01-${(i + 1).toString().padLeft(2, '0')}',
                  streamUrl: AnimeStreamResolver.resolveStreamUrl(
                    animeId: item.id,
                    animeTitle: item.title,
                    server: 'Server 1 (Fast HD)',
                    episodeNumber: i + 1,
                  ),
                ),
              ))
        : <EpisodeItem>[];

    return AnimeDetail(
      id: item.id,
      title: item.title,
      japaneseTitle: item.japaneseTitle,
      rating: item.rating,
      releaseYear: item.releaseYear,
      genres: item.genres,
      synopsis: item.description,
      posterUrl: item.posterUrl,
      backdropUrl: item.backdropUrl,
      status: item.statusLabel,
      studio: 'Animation Studio',
      totalEpisodes: episodes.length,
      episodes: episodes,
      aniListId: item.aniListId,
      relations: const [],
      externalLinks: const [],
      hasVideoAvailable: item.hasVideoAvailable,
      bannerUrl: item.bannerUrl,
    );
  }

  bool _computeHasVideoAvailable(int aniListId, String title) {
    if (aniListId <= 0 && title.isEmpty) return false;
    if (aniListId == 999998 || title.toLowerCase().contains('unreleased')) {
      return false;
    }
    final idStr = aniListId > 0 ? aniListId.toString() : title;
    return AnimeStreamResolver.hasCompleteEpisodes(idStr, title);
  }

  /// Executes a raw GraphQL query against the AniList endpoint.
  Future<Map<String, dynamic>> executeGraphQL(
    String query,
    Map<String, dynamic> variables,
  ) =>
      _postGraphQL(query, variables);

  Future<Map<String, dynamic>> _postGraphQL(
    String query,
    Map<String, dynamic> variables,
  ) async {
    final uri = Uri.parse(graphqlEndpoint);
    final req = await _activeClient.postUrl(uri).timeout(timeout);
    req.headers.set('Content-Type', 'application/json');
    req.headers.set('Accept', 'application/json');
    req.headers.set('User-Agent', 'NimevaAnime/1.0 (Mobile Client)');

    final body = jsonEncode({'query': query, 'variables': variables});
    req.write(body);

    final resp = await req.close().timeout(timeout);
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      final responseBody =
          await resp.transform(utf8.decoder).join().timeout(timeout);
      final decoded = jsonDecode(responseBody);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    }
    throw HttpException(
        'AniList GraphQL request failed with status: ${resp.statusCode}');
  }

  /// Top authentic anime cached with official AniList IDs and CDN assets.
  static const List<AnimeItem> cachedTrendingAnime = [
    AnimeItem(
      id: '151807',
      title: 'Solo Leveling',
      japaneseTitle: 'ä¿ºã ã‘ãƒ¬ãƒ™ãƒ«ã‚¢ãƒƒãƒ—ãªä»¶',
      rating: 8.4,
      releaseYear: 2024,
      genres: ['Action', 'Fantasy', 'Supernatural'],
      description:
          'Sung Jinwoo bangkit dari Hunter terlemah menjadi satu-satunya yang dapat naik level.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx151807-it355ZgzquUd.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/151807-37yfQA3ym8PA.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/151807-37yfQA3ym8PA.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 151807,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '101922',
      title: 'Demon Slayer: Kimetsu no Yaiba',
      japaneseTitle: 'é¬¼æ»…ã®åˆƒ',
      rating: 8.5,
      releaseYear: 2019,
      genres: ['Action', 'Fantasy', 'Historical'],
      description:
          'Tanjiro Kamado berjuang membasmi iblis demi mengembalikan adiknya Nezuko.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx101922-WBsBl0ClmgYL.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/101922-33MtJGsUSxga.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/101922-33MtJGsUSxga.jpg',
      episodeInfo: 'SUB Â· 26 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 101922,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '16498',
      title: 'Attack on Titan',
      japaneseTitle: 'é€²æ’ƒã®å·¨äºº',
      rating: 8.5,
      releaseYear: 2013,
      genres: ['Action', 'Drama', 'Fantasy', 'Mystery'],
      description:
          'Pertarungan sengit umat manusia melawan para Titan raksasa yang mengancam kepunahan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx16498-buvcRTBx4NSm.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/16498-8jpFCOcDmneX.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/16498-8jpFCOcDmneX.jpg',
      episodeInfo: 'SUB Â· 25 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 16498,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '113415',
      title: 'Jujutsu Kaisen',
      japaneseTitle: 'å‘ªè¡“å»»æˆ¦',
      rating: 8.6,
      releaseYear: 2020,
      genres: ['Action', 'Fantasy', 'Supernatural'],
      description:
          'Yuji Itadori menelan jari kutukan Sukuna dan memasuki dunia pertempuran penyihir Jujutsu.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx113415-LHBAeoZDIsnF.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/113415-jQBSkxWAAk83.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/113415-jQBSkxWAAk83.jpg',
      episodeInfo: 'SUB Â· 24 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 113415,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '120120',
      title: 'Tokyo Revengers',
      japaneseTitle: 'æ±äº¬ãƒªãƒ™ãƒ³ã‚¸ãƒ£ãƒ¼ã‚º',
      rating: 7.9,
      releaseYear: 2021,
      genres: ['Action', 'Drama', 'Supernatural'],
      description:
          'Takemichi Hanagaki returns 12 years to his middle school days.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx120120-cWDmnmeEntSe.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/120120-UDYgoHA69peT.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/120120-UDYgoHA69peT.jpg',
      episodeInfo: 'SUB Â· 24 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 120120,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '163539',
      title: 'Tokyo Revengers: Tenjiku Arc',
      japaneseTitle: 'æ±äº¬ãƒªãƒ™ãƒ³ã‚¸ãƒ£ãƒ¼ã‚º å¤©ç«ºç·¨',
      rating: 7.9,
      releaseYear: 2023,
      genres: ['Action', 'Drama', 'Delinquents'],
      description:
          'Pertarungan besar antara Tokyo Manji Gang dan geng Tenjiku pimpinan Izana Kurokawa.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx163329-lGJRnYV9dcjc.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/163329-SLDIMqtukB7B.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/163329-SLDIMqtukB7B.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 163539,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '166240',
      title: 'Dan Da Dan Season 1',
      japaneseTitle: 'ãƒ€ãƒ³ãƒ€ãƒ€ãƒ³',
      rating: 8.7,
      releaseYear: 2024,
      genres: ['Action', 'Comedy', 'Sci-Fi'],
      description:
          'Pertarungan heboh Momo Ayase dan Okarun menghadapi fenomena kutukan dan alien.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx171018-60q1B6GK2Ghb.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/171018-SpwPNAduszXl.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/171018-SpwPNAduszXl.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 166240,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '153152',
      title: 'Boku no Kokoro no Yabai Yatsu',
      japaneseTitle: 'åƒ•ã®å¿ƒã®ãƒ¤ãƒã‚¤ã‚„ã¤',
      rating: 8.5,
      releaseYear: 2023,
      genres: ['Comedy', 'Romance', 'School'],
      description:
          'Kyotaro Ichikawa yang pendiam dan muram perlahan berubah setelah mengenal Anna Yamada yang ceria.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx153152-Xnwmx7wuoIWV.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/153152-rBoe4ue4EjzI.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/153152-rBoe4ue4EjzI.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 153152,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '166216',
      title: 'Boku no Kokoro no Yabai Yatsu 2nd Season',
      japaneseTitle: 'åƒ•ã®å¿ƒã®ãƒ¤ãƒã‚¤ã‚„ã¤ ç¬¬2æœŸ',
      rating: 8.8,
      releaseYear: 2024,
      genres: ['Comedy', 'Romance', 'School'],
      description:
          'Kelanjutan kisah kedekatan Ichikawa dan Yamada yang semakin manis di tahun ajaran baru.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx166216-vCMkF4e3x5FB.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/166216-mmAL8hAH8Ttc.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/166216-mmAL8hAH8Ttc.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 166216,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '127911',
      title: 'Kawaii dake ja Nai Shikimori-san',
      japaneseTitle: 'å¯æ„›ã„ã ã‘ã˜ã‚ƒãªã„å¼å®ˆã•ã‚“',
      rating: 7.4,
      releaseYear: 2022,
      genres: ['Comedy', 'Romance', 'School'],
      description:
          'Shikimori yang manis bisa berubah menjadi sangat keren saat melindungi pacarnya, Izumi yang selalu sial.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx127911-qfJDzUt0qCna.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/127911-YRSP7vuUy801.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/127911-YRSP7vuUy801.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 127911,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '132405',
      title: 'Sono Bisque Doll wa Koi wo Suru',
      japaneseTitle: 'ãã®ç€ã›æ›¿ãˆäººå½¢ã¯æ‹ã‚’ã™ã‚‹',
      rating: 8.3,
      releaseYear: 2022,
      genres: ['Romance', 'School'],
      description:
          'Wakana Gojo si pembuat boneka hina membantu Marin Kitagawa mewujudkan impian cosplay-nya.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx132405-qP7FQYGmNI3d.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/132405-LnPQaqaksEpN.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/132405-LnPQaqaksEpN.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 132405,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '154768',
      title: 'Sono Bisque Doll wa Koi wo Suru Season 2',
      japaneseTitle: 'ãã®ç€ã›æ›¿ãˆäººå½¢ã¯æ‹ã‚’ã™ã‚‹ ç¬¬2æœŸ',
      rating: 8.4,
      releaseYear: 2025,
      genres: ['Romance', 'School'],
      description:
          'Kelanjutan kisah Gojo dan Marin dengan proyek cosplay baru dan perasaan yang semakin berkembang.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx154768-DHHvNd4MjV1p.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/154768-EuZd63IcqsVq.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/154768-EuZd63IcqsVq.jpg',
      episodeInfo: 'SUB Â· 12 EPS',
      statusLabel: 'Tamat',
      aniListId: 154768,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '143338',
      title:
          'Otonari no Tenshi-sama ni Itsunomanika Dame Ningen ni Sareteita Ken',
      japaneseTitle:
          'ãŠéš£ã®å¤©ä½¿æ§˜ã«ã„ã¤ã®é–“ã«ã‹é§„ç›®äººé–“ã«ã•ã‚Œã¦ã„ãŸä»¶',
      rating: 7.9,
      releaseYear: 2023,
      genres: ['Romance', 'School'],
      description:
          'Amane dan tetangganya yang cantik, Mahiru Shiina, perlahan menjadi dekat lewat makan malam bersama.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx143338-zhyDVYgEzsm5.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/143338-d0AqJzRUQCgk.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/143338-d0AqJzRUQCgk.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 143338,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '163623',
      title: 'Giji Harem',
      japaneseTitle: 'ç–‘ä¼¼ãƒãƒ¼ãƒ¬ãƒ ',
      rating: 7.8,
      releaseYear: 2024,
      genres: ['Comedy', 'Romance', 'School'],
      description:
          'Rin Nanakura memerankan berbagai karakter demi menghibur seniornya di klub drama, Eiji Kitahama.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx163623-pzR6vIHoJh0b.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/163623-A5g41LWbH3WT.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/163623-A5g41LWbH3WT.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 163623,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '170942',
      title: 'Ao no Hako (Blue Box)',
      japaneseTitle: 'ã‚¢ã‚ªã®ãƒã‚³',
      rating: 8.3,
      releaseYear: 2024,
      genres: ['Romance', 'Sports', 'School'],
      description:
          'Taiki Inomata, pemain bulu tangkis, mengagumi seniornya Chinatsu Kano dari tim basket.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx170942-KKcLfQzV57nG.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/170942-v2GO5YNO0Q5I.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/170942-v2GO5YNO0Q5I.jpg',
      episodeInfo: 'SUB Â· 25 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 170942,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '20958',
      title: 'Attack on Titan Season 2',
      japaneseTitle: 'é€²æ’ƒã®å·¨äºº Season 2',
      rating: 8.5,
      releaseYear: 2017,
      genres: ['Action', 'Drama', 'Fantasy', 'Mystery'],
      description:
          'Pasukan Pengintai mengungkap rahasia di balik dinding dan identitas Titan yang menyamar di antara mereka.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20958-HuFJyr54Mmir.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20958-Y7eQdz9VENBD.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20958-Y7eQdz9VENBD.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 20958,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '99147',
      title: 'Attack on Titan Season 3',
      japaneseTitle: 'é€²æ’ƒã®å·¨äºº Season 3',
      rating: 8.6,
      releaseYear: 2018,
      genres: ['Action', 'Drama', 'Fantasy', 'Mystery'],
      description:
          'Konflik politik di dalam tembok memanas saat Historia Reiss dan masa lalu keluarga kerajaan mulai terkuak.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx99147-AiPDD8cwlCfi.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/99147-HACsFVrynFf5.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/99147-HACsFVrynFf5.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 99147,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '104578',
      title: 'Attack on Titan Season 3 Part 2',
      japaneseTitle: 'é€²æ’ƒã®å·¨äºº Season 3 Part 2',
      rating: 9.0,
      releaseYear: 2019,
      genres: ['Action', 'Drama', 'Fantasy', 'Mystery'],
      description:
          'Pertempuran hidup dan mati di Distrik Shiganshina untuk merebut kembali Wall Maria dan mencapai ruang bawah tanah.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx104578-k61nx3LPjvgd.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/104578-z7SadpYEuAsy.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/104578-z7SadpYEuAsy.jpg',
      episodeInfo: 'SUB Â· 10 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 104578,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '110277',
      title: 'Attack on Titan Final Season',
      japaneseTitle: 'é€²æ’ƒã®å·¨äºº The Final Season',
      rating: 8.7,
      releaseYear: 2021,
      genres: ['Action', 'Drama', 'Fantasy', 'Mystery'],
      description:
          'Empat tahun setelah mencapai lautan, perang antara Pulau Paradis dan bangsa Marley memasuki babak baru.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx110277-sKUNXAsWMNFw.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/110277-iuGn6F5bK1U1.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/110277-iuGn6F5bK1U1.jpg',
      episodeInfo: 'SUB Â· 16 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 110277,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '131681',
      title: 'Attack on Titan Final Season Part 2',
      japaneseTitle: 'é€²æ’ƒã®å·¨äºº The Final Season Part 2',
      rating: 8.8,
      releaseYear: 2022,
      genres: ['Action', 'Drama', 'Fantasy', 'Mystery'],
      description:
          'Pertarungan di Shiganshina memuncak saat Eren dan Zeke berusaha mengaktifkan Rumbling.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx131681-5ooUqvqNtee1.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/131681-3tNurPRsqsfz.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/131681-3tNurPRsqsfz.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 131681,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '146984',
      title: 'Attack on Titan Final Season THE FINAL CHAPTERS Special 1',
      japaneseTitle: 'é€²æ’ƒã®å·¨äºº The Final Season å®Œçµç·¨ï¼ˆå‰ç·¨ï¼‰',
      rating: 8.9,
      releaseYear: 2023,
      genres: ['Action', 'Drama', 'Fantasy', 'Mystery'],
      description:
          'Aliansi Paradis dan Marley berpacu dengan waktu untuk menghentikan Rumbling yang menghancurkan dunia.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx146984-GXrLeT6vQqyP.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/146984-yAkTtW2AExVj.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/146984-yAkTtW2AExVj.jpg',
      episodeInfo: 'SUB Â· SPECIAL',
      statusLabel: 'Tamat',
      aniListId: 146984,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '162314',
      title: 'Attack on Titan Final Season THE FINAL CHAPTERS Special 2',
      japaneseTitle: 'é€²æ’ƒã®å·¨äºº The Final Season å®Œçµç·¨ï¼ˆå¾Œç·¨ï¼‰',
      rating: 9.0,
      releaseYear: 2023,
      genres: ['Action', 'Drama', 'Fantasy', 'Mystery'],
      description:
          'Babak penutup epik dari perjalanan Eren Yeager, Mikasa, dan Armin dalam pertempuran terakhir umat manusia.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx162314-qIWdAAFtvY8J.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/162314-N5M4XMz6O1j4.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/162314-N5M4XMz6O1j4.jpg',
      episodeInfo: 'SUB Â· SPECIAL',
      statusLabel: 'Tamat',
      aniListId: 162314,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '10620',
      title: 'Mirai Nikki (Future Diary)',
      japaneseTitle: 'æœªæ¥æ—¥è¨˜',
      rating: 6.9,
      releaseYear: 2011,
      genres: ['Action', 'Horror', 'Mystery', 'Psychological', 'Thriller'],
      description:
          'Yukiteru Amano terjebak dalam permainan bertahan hidup mematikan antar pemilik buku harian masa depan bersama Yuno Gasai.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx10620-dUZeNej0W4QN.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/10620-CsZ2FFSbGpqV.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/10620-CsZ2FFSbGpqV.jpg',
      episodeInfo: 'SUB Â· 26 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 10620,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '101351',
      title: 'Happy Sugar Life',
      japaneseTitle: 'ãƒãƒƒãƒ”ãƒ¼ã‚·ãƒ¥ã‚¬ãƒ¼ãƒ©ã‚¤ãƒ•',
      rating: 6.5,
      releaseYear: 2018,
      genres: ['Drama', 'Horror', 'Mystery', 'Psychological', 'Romance'],
      description:
          'Satou Matsuzaka rela melakukan apa pun demi melindungi kehidupan manisnya bersama gadis kecil bernama Shio.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx101351-TWLbnRdE1tBI.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/101351-gAmnBuRCb1U0.png',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/101351-gAmnBuRCb1U0.png',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 101351,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '2476',
      title: 'School Days',
      japaneseTitle: 'ã‚¹ã‚¯ãƒ¼ãƒ«ãƒ‡ã‚¤ã‚º',
      rating: 5.0,
      releaseYear: 2007,
      genres: ['Drama', 'Psychological', 'Romance', 'School'],
      description:
          'Makoto Ito meminta bantuan Sekai Saionji untuk mendekati Kotonoha Katsura, yang memicu cinta segitiga kelam.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx2476-GSeJUpMGnj40.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/2476-LhCtGB8AbAdB.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/2476-LhCtGB8AbAdB.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 2476,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '934',
      title: 'Higurashi no Naku Koro ni (When They Cry)',
      japaneseTitle: 'ã²ãã‚‰ã—ã®ãªãé ƒã«',
      rating: 7.6,
      releaseYear: 2006,
      genres: [
        'Horror',
        'Mystery',
        'Psychological',
        'Supernatural',
        'Thriller'
      ],
      description:
          'Keiichi Maebara pindah ke desa Hinamizawa yang tampak damai, namun menyimpan misteri kutukan berulang setiap festival.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx934-wjMlVEl4CWwg.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/n934-p227WvkFZ7XX.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/n934-p227WvkFZ7XX.jpg',
      episodeInfo: 'SUB Â· 26 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 934,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '20613',
      title: 'Akame ga Kill!',
      japaneseTitle: 'ã‚¢ã‚«ãƒ¡ãŒæ–¬ã‚‹ï¼',
      rating: 7.3,
      releaseYear: 2014,
      genres: ['Action', 'Adventure', 'Drama', 'Fantasy'],
      description:
          'Tatsumi bergabung dengan kelompok pembunuh bayaran Night Raid untuk menumbangkan kekaisaran yang korup.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20613-HXHpec4bemk5.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20613-CoEQF4qKiWDX.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20613-CoEQF4qKiWDX.jpg',
      episodeInfo: 'SUB Â· 24 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 20613,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '15583',
      title: 'Date A Live',
      japaneseTitle: 'ãƒ‡ãƒ¼ãƒˆãƒ»ã‚¢ãƒ»ãƒ©ã‚¤ãƒ–',
      rating: 6.8,
      releaseYear: 2013,
      genres: ['Action', 'Comedy', 'Harem', 'Romance', 'Sci-Fi'],
      description:
          'Shido Itsuka harus membuat para Spirit jatuh cinta padanya demi menyelamatkan dunia dari kehancuran.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx15583-Sxd2J4RJdRhj.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/15583.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/15583.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 15583,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '20832',
      title: 'Overlord',
      japaneseTitle: 'ã‚ªãƒ¼ãƒãƒ¼ãƒ­ãƒ¼ãƒ‰',
      rating: 7.6,
      releaseYear: 2015,
      genres: ['Action', 'Adventure', 'Fantasy'],
      description:
          'Momonga terjebak di dunia game YGGDRASIL sebagai penguasa Nazarick dan mulai menaklukkan dunia baru.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20832-vUNm5zrYWifc.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20832-NswCiSYMoI2k.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20832-NswCiSYMoI2k.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 20832,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '21517',
      title: 'Renai Boukun (Love Tyrant)',
      japaneseTitle: 'æ‹æ„›æš´å›',
      rating: 6.2,
      releaseYear: 2017,
      genres: ['Comedy', 'Harem', 'Romance', 'Supernatural'],
      description:
          'Seiji Aino mendadak didatangi malaikat Guri yang membawa Kiss Note dan memaksanya mencium gadis lain.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21517-huYdImj17Sr3.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21517-rRAzWHjDBXxM.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21517-rRAzWHjDBXxM.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 21517,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '101921',
      title: 'Kaguya-sama: Love is War',
      japaneseTitle: 'ã‹ãã‚„æ§˜ã¯å‘Šã‚‰ã›ãŸã„',
      rating: 8.3,
      releaseYear: 2019,
      genres: ['Comedy', 'Psychological', 'Romance', 'School'],
      description:
          'Miyuki Shirogane dan Kaguya Shinomiya saling menyukai, namun gengsi membuat mereka beradu strategi agar lawan mengaku duluan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx101921-ufrjLzhSz7L1.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/101921-GgvvFhlNhzlF.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/101921-GgvvFhlNhzlF.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 101921,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '20910',
      title: 'Shimoneta',
      japaneseTitle:
          'ä¸‹ãƒã‚¿ã¨ã„ã†æ¦‚å¿µãŒå­˜åœ¨ã—ãªã„é€€å±ˆãªä¸–ç•Œ',
      rating: 6.9,
      releaseYear: 2015,
      genres: ['Comedy', 'Ecchi', 'School'],
      description:
          'Di Jepang masa depan yang menyensor segala hal tidak senonoh, Tanukichi terseret ke organisasi bawah tanah SOX.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20910-U7txwG3o9gma.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20910-QoDcFgTDAeRE.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20910-QoDcFgTDAeRE.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 20910,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '199',
      title: 'Spirited Away (Sen to Chihiro no Kamikakushi)',
      japaneseTitle: 'åƒã¨åƒå°‹ã®ç¥žéš ã—',
      rating: 8.6,
      releaseYear: 2001,
      genres: ['Adventure', 'Drama', 'Fantasy', 'Movie'],
      description:
          'Chihiro terjebak di dunia para roh dan harus bekerja di pemandian milik penyihir Yubaba untuk menyelamatkan orang tuanya.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx199-sWefXJvXkDOb.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/199-Sm2RU5PSqw7T.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/199-Sm2RU5PSqw7T.jpg',
      episodeInfo: 'SUB Â· MOVIE',
      statusLabel: 'Tamat',
      aniListId: 199,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '918',
      title: 'Gintama',
      japaneseTitle: 'éŠ€é­‚',
      rating: 8.5,
      releaseYear: 2006,
      genres: ['Action', 'Comedy', 'Drama', 'Sci-Fi'],
      description:
          'Di Edo yang dikuasai alien Amanto, samurai eksentrik Gintoki Sakata menjalankan usaha serabutan Yorozuya.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx918-iOaeBVUn4uK7.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/918-bljqHE1PFArH.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/918-bljqHE1PFArH.jpg',
      episodeInfo: 'SUB Â· 201 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 918,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '9969',
      title: 'Gintama\' (Season 2)',
      japaneseTitle: 'éŠ€é­‚â€™',
      rating: 8.9,
      releaseYear: 2011,
      genres: ['Action', 'Comedy', 'Drama', 'Sci-Fi'],
      description:
          'Kelanjutan aksi kocak dan arc serius Gintoki bersama Shinsuke, Shinsengumi, dan warga Kabukicho.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx9969-0GaRABYVdUcH.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/9969-pxE6nSzGGyUB.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/9969-pxE6nSzGGyUB.jpg',
      episodeInfo: 'SUB Â· 51 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 9969,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '15417',
      title: 'Gintama\': Enchousen',
      japaneseTitle: 'éŠ€é­‚â€™å»¶é•·æˆ¦',
      rating: 8.9,
      releaseYear: 2012,
      genres: ['Action', 'Comedy', 'Drama', 'Sci-Fi'],
      description:
          'Arc Courtesan of a Nation dan Beam Saber yang mengguncang sejarah Edo serta rahasia masa lalu Shoyo.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx15417-Uc2uNdWEixwi.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/15417-0T9JCwFZM99Q.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/15417-0T9JCwFZM99Q.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 15417,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '20996',
      title: 'GintamaÂ° (Season 3)',
      japaneseTitle: 'éŠ€é­‚Â°',
      rating: 9.0,
      releaseYear: 2015,
      genres: ['Action', 'Comedy', 'Drama', 'Sci-Fi'],
      description:
          'Dari komedi parodi hingga tragedi Shogun Assassination dan Farewell Shinsengumi yang mengubah segalanya.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20996-kBEGEGdeK1r7.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20996-gaNJKtjmy3Pf.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20996-gaNJKtjmy3Pf.jpg',
      episodeInfo: 'SUB Â· 51 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 20996,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '97889',
      title: 'Gintama. (Season 4)',
      japaneseTitle: 'éŠ€é­‚.',
      rating: 8.9,
      releaseYear: 2017,
      genres: ['Action', 'Comedy', 'Drama', 'Sci-Fi'],
      description:
          'Yorozuya bertempur di Rakuyo untuk menyelamatkan Kagura dan menghadapi aliansi Harusame.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx97889-ytqHdmus9wQi.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/97889-z0Gm66dFW93U.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/97889-z0Gm66dFW93U.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 97889,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '99714',
      title: 'Gintama.: Porori-hen (Slip Arc)',
      japaneseTitle: 'éŠ€é­‚. ãƒãƒ­ãƒªç¯‡',
      rating: 8.2,
      releaseYear: 2017,
      genres: ['Action', 'Comedy', 'Sci-Fi'],
      description:
          'Kumpulan cerita komedi klasik yang belum sempat diadaptasi sebelum pertempuran terakhir.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx99714-0pCKHe4XYIz7.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/99714-mPAF6Pk56mKc.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/99714-mPAF6Pk56mKc.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 99714,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '100784',
      title: 'Gintama.: Shirogane no Tamashii-hen',
      japaneseTitle: 'éŠ€é­‚. éŠ€ãƒŽé­‚ç¯‡',
      rating: 8.6,
      releaseYear: 2018,
      genres: ['Action', 'Comedy', 'Drama', 'Sci-Fi'],
      description:
          'Babak awal Arc Jiwa Perak saat Edo bersatu menghadapi invasi Utsuro dan pasukan Altana.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx100784-7fWdiduBFr95.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/100784-jDLVx9EAO0HF.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/100784-jDLVx9EAO0HF.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 100784,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '101925',
      title: 'Gintama.: Shirogane no Tamashii-hen - Kouhan-sen',
      japaneseTitle: 'éŠ€é­‚. éŠ€ãƒŽé­‚ç¯‡ å¾ŒåŠæˆ¦',
      rating: 8.7,
      releaseYear: 2018,
      genres: ['Action', 'Comedy', 'Drama', 'Sci-Fi'],
      description:
          'Pertarungan klimaks Arc Jiwa Perak dua tahun setelah invasi demi masa depan Edo.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx101925-gcA84dgcSj2w.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/101925-eyVjqcyh4Gsu.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/101925-eyVjqcyh4Gsu.jpg',
      episodeInfo: 'SUB Â· 14 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 101925,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '162890',
      title: '3-nen Z-gumi Ginpachi-sensei',
      japaneseTitle: '3å¹´Zçµ„éŠ€å…«å…ˆç”Ÿ',
      rating: 7.5,
      releaseYear: 2025,
      genres: ['Comedy', 'Parody', 'School'],
      description:
          'Spin-off sekolah Gintama dengan Ginpachi-sensei sebagai wali kelas paling absurd di kelas 3-Z.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx162890-vDRlo1KuRM6W.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/162890-aY5XAN4j9Ph2.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/162890-aY5XAN4j9Ph2.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 162890,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '190327',
      title: 'JoJo\'s Bizarre Adventure: Steel Ball Run - 1st STAGE',
      japaneseTitle:
          'ã‚¹ãƒ†ã‚£ãƒ¼ãƒ«ãƒ»ãƒœãƒ¼ãƒ«ãƒ»ãƒ©ãƒ³ ã‚¸ãƒ§ã‚¸ãƒ§ã®å¥‡å¦™ãªå†’é™º 1st STAGE',
      rating: 8.7,
      releaseYear: 2026,
      genres: ['Action', 'Adventure', 'Mystery', 'Supernatural'],
      description:
          'Johnny Joestar dan Gyro Zeppeli memulai perlombaan pacuan kuda lintas Amerika demi mencari rahasia Spin.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx190327-riJNCFL7w9y4.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/190327-bXr8tFZUdxOw.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/190327-bXr8tFZUdxOw.jpg',
      episodeInfo: 'SUB Â· 1 EP (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 190327,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '210482',
      title: 'JoJo\'s Bizarre Adventure: Steel Ball Run - 2nd & 3rd STAGE',
      japaneseTitle:
          'ã‚¹ãƒ†ã‚£ãƒ¼ãƒ«ãƒ»ãƒœãƒ¼ãƒ«ãƒ»ãƒ©ãƒ³ ã‚¸ãƒ§ã‚¸ãƒ§ã®å¥‡å¦™ãªå†’é™º 2nd & 3rd STAGE',
      rating: 8.6,
      releaseYear: 2026,
      genres: ['Action', 'Adventure', 'Mystery', 'Supernatural'],
      description:
          'Kelanjutan perlombaan Steel Ball Run dengan konspirasi Saint\'s Corpse dan musuh-musuh Stand mematikan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx210482-P1VNKbqdJ6Zj.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/210482-pYAD0IbzNbgS.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/210482-pYAD0IbzNbgS.jpg',
      episodeInfo: 'SUB Â· 11 EPS',
      statusLabel: 'Tamat',
      aniListId: 210482,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '161645',
      title: 'The Apothecary Diaries (Kusuriya no Hitorigoto)',
      japaneseTitle: 'è–¬å±‹ã®ã²ã¨ã‚Šã”ã¨',
      rating: 8.8,
      releaseYear: 2023,
      genres: ['Drama', 'Historical', 'Mystery'],
      description:
          'Maomao si peracik obat yang cerdas memecahkan berbagai misteri dan intrik racun di istana kekaisaran.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx161645-QLbzHXiYRgV2.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/161645-oqzTZYIvviWI.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/161645-oqzTZYIvviWI.jpg',
      episodeInfo: 'SUB Â· 24 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 161645,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '176301',
      title: 'The Apothecary Diaries Season 2',
      japaneseTitle: 'è–¬å±‹ã®ã²ã¨ã‚Šã”ã¨ ç¬¬2æœŸ',
      rating: 8.8,
      releaseYear: 2025,
      genres: ['Drama', 'Historical', 'Mystery'],
      description:
          'Maomao dan Jinshi menghadapi kasus baru yang lebih berbahaya serta konspirasi besar di balik istana.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx176301-TIGmldLffQGX.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/176301-GkuTF1YTT6b2.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/176301-GkuTF1YTT6b2.jpg',
      episodeInfo: 'SUB Â· 24 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 176301,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '195516',
      title: 'The Apothecary Diaries Season 3',
      japaneseTitle: 'è–¬å±‹ã®ã²ã¨ã‚Šã”ã¨ ç¬¬3æœŸ',
      rating: 8.5,
      releaseYear: 2026,
      genres: ['Drama', 'Historical', 'Mystery'],
      description:
          'Babak baru petualangan Maomao mengungkap misteri di luar dinding istana kekaisaran.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx195516-MJpUZlOberqH.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/195516-B5M0cPaQbQXI.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/195516-B5M0cPaQbQXI.jpg',
      episodeInfo: 'SUB Â· 12 EPS',
      statusLabel: 'Ongoing',
      aniListId: 195516,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '1689',
      title: '5 Centimeters per Second (Byousoku 5 Centimeter)',
      japaneseTitle: 'ç§’é€Ÿï¼•ã‚»ãƒ³ãƒãƒ¡ãƒ¼ãƒˆãƒ«',
      rating: 7.1,
      releaseYear: 2007,
      genres: ['Drama', 'Movie', 'Romance', 'Slice of Life'],
      description:
          'Kisah jarak, waktu, dan kenangan antara Takaki Tono dan Akari Shinohara yang perlahan menjauh seiring dewasa.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx1689-rJKhjLEjQHSy.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/1689.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/1689.jpg',
      episodeInfo: 'SUB Â· MOVIE',
      statusLabel: 'Tamat',
      aniListId: 1689,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '99750',
      title: 'I Want to Eat Your Pancreas (Kimi no Suizou wo Tabetai)',
      japaneseTitle: 'å›ã®è†µè‡“ã‚’ãŸã¹ãŸã„',
      rating: 8.4,
      releaseYear: 2018,
      genres: ['Drama', 'Movie', 'Romance', 'Slice of Life'],
      description:
          'Seorang siswa penyendiri menemukan buku harian Sakura Yamauchi dan mengetahui rahasia penyakit pankreas yang dideritanya.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx99750-pNyly9d3MEgV.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/99750-KPFW2Jv03b2B.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/99750-KPFW2Jv03b2B.jpg',
      episodeInfo: 'SUB Â· MOVIE',
      statusLabel: 'Tamat',
      aniListId: 99750,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '20872',
      title: 'Plastic Memories',
      japaneseTitle: 'ãƒ—ãƒ©ã‚¹ãƒ†ã‚£ãƒƒã‚¯ãƒ¡ãƒ¢ãƒªãƒ¼ã‚º',
      rating: 7.7,
      releaseYear: 2015,
      genres: ['Drama', 'Romance', 'Sci-Fi', 'Slice of Life'],
      description:
          'Tsukasa Mizugaki bekerja bersama android bernama Isla untuk mengambil kembali Giftia sebelum masa aktifnya habis.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20872-j5PBzzVtrYDM.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20872-RlrRw6pnwLWK.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20872-RlrRw6pnwLWK.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 20872,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '21234',
      title: 'Boku dake ga Inai Machi (ERASED)',
      japaneseTitle: 'åƒ•ã ã‘ãŒã„ãªã„è¡—',
      rating: 8.1,
      releaseYear: 2016,
      genres: ['Drama', 'Mystery', 'Psychological', 'Supernatural', 'Thriller'],
      description:
          'Satoru Fujinuma terlempar 18 tahun ke masa lalu untuk mencegah penculikan berantai dan menyelamatkan Kayo Hinazuki.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21234-XmqW39aQ9o7O.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21234-7lfSSPoMmwr2.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21234-7lfSSPoMmwr2.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 21234,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '21860',
      title: 'Shuumatsu Nani Shitemasu ka? (WorldEnd)',
      japaneseTitle:
          'çµ‚æœ«ãªã«ã—ã¦ã¾ã™ã‹? å¿™ã—ã„ã§ã™ã‹? æ•‘ã£ã¦ã‚‚ã‚‰ã£ã¦ã„ã„ã§ã™ã‹?',
      rating: 7.5,
      releaseYear: 2017,
      genres: ['Drama', 'Fantasy', 'Mystery', 'Romance', 'Supernatural'],
      description:
          'Willem Kmetsch merawat para gadis Leprechaun termasuk Chtholly yang menjadi senjata terakhir melawan monster Beast.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21860-lSIbYJtEbAXu.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21860-oQ0YAYNOtGTU.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21860-oQ0YAYNOtGTU.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 21860,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '105333',
      title: 'Dr. STONE',
      japaneseTitle: 'Dr.STONE',
      rating: 8.1,
      releaseYear: 2019,
      genres: ['Action', 'Adventure', 'Comedy', 'Sci-Fi'],
      description:
          'Senku Ishigami terbangun ribuan tahun setelah umat manusia membatu dan bertekad membangun kembali peradaban dengan sains.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx105333-GybuoSoOZfpH.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/105333-KWKGvBM8Hyga.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/105333-KWKGvBM8Hyga.jpg',
      episodeInfo: 'SUB Â· 24 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 105333,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '113936',
      title: 'Dr. STONE: STONE WARS',
      japaneseTitle: 'Dr.STONE STONE WARS',
      rating: 8.1,
      releaseYear: 2021,
      genres: ['Action', 'Adventure', 'Comedy', 'Sci-Fi'],
      description:
          'Kerajaan Sains pimpinan Senku berhadapan langsung dengan Kekaisaran Kekuatan pimpinan Tsukasa.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx113936-D4eYd4XwslVI.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/113936-PpMtCY9kCwwV.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/113936-PpMtCY9kCwwV.jpg',
      episodeInfo: 'SUB Â· 11 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 113936,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '142876',
      title: 'Dr. STONE: Ryuusui',
      japaneseTitle: 'Dr.STONE é¾æ°´',
      rating: 8.0,
      releaseYear: 2022,
      genres: ['Action', 'Adventure', 'Comedy', 'Sci-Fi'],
      description:
          'Senku membangkitkan kapten laut jenius Ryusui Nanami untuk membangun kapal dan berlayar melintasi samudra.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx142876-izO35hPP2DZ9.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/142876-4vxyOR19TI7i.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/142876-4vxyOR19TI7i.jpg',
      episodeInfo: 'SUB Â· SPECIAL',
      statusLabel: 'Tamat',
      aniListId: 142876,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '131518',
      title: 'Dr. STONE: NEW WORLD',
      japaneseTitle: 'Dr.STONE NEW WORLD',
      rating: 8.1,
      releaseYear: 2023,
      genres: ['Action', 'Adventure', 'Comedy', 'Sci-Fi'],
      description:
          'Ekspedisi kapal Perseus berlayar menuju Treasure Island untuk mencari sumber cahaya pembatuan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx131518-RU7RoUmGb2sP.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/131518-uENBDjWnMHmN.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/131518-uENBDjWnMHmN.jpg',
      episodeInfo: 'SUB Â· 11 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 131518,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '162670',
      title: 'Dr. STONE: NEW WORLD Part 2',
      japaneseTitle: 'Dr.STONE NEW WORLD ç¬¬2ã‚¯ãƒ¼ãƒ«',
      rating: 8.2,
      releaseYear: 2023,
      genres: ['Action', 'Adventure', 'Comedy', 'Sci-Fi'],
      description:
          'Pertempuran sengit memperebutkan alat pembatuan melawan Ibara dan prajurit Kerajaan Pembatuan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx162670-07XrFq2hreTx.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/162670-usucQbwBz6ES.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/162670-usucQbwBz6ES.jpg',
      episodeInfo: 'SUB Â· 11 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 162670,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '172019',
      title: 'Dr. STONE: SCIENCE FUTURE',
      japaneseTitle: 'Dr.STONE SCIENCE FUTURE',
      rating: 8.2,
      releaseYear: 2025,
      genres: ['Action', 'Adventure', 'Comedy', 'Sci-Fi'],
      description:
          'Kerajaan Sains berlayar ke Amerika untuk mengumpulkan bahan pembuatan roket menuju Bulan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx172019-3cfZbrYBmV23.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/172019-qchFwdk8OM4m.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/172019-qchFwdk8OM4m.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 172019,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '189117',
      title: 'Dr. STONE: SCIENCE FUTURE Part 2',
      japaneseTitle: 'Dr.STONE SCIENCE FUTURE ç¬¬2ã‚¯ãƒ¼ãƒ«',
      rating: 8.5,
      releaseYear: 2025,
      genres: ['Action', 'Adventure', 'Comedy', 'Sci-Fi'],
      description:
          'Pengejaran melintasi Amerika Selatan melawan pasukan Dr. Xeno dan Stanley demi menguak misteri Medusa.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx189117-TLtCXYT7JPoL.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/189117-SEvEg0G0Rcv7.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/189117-SEvEg0G0Rcv7.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 189117,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '199221',
      title: 'Dr. STONE: SCIENCE FUTURE Part 3',
      japaneseTitle: 'Dr.STONE SCIENCE FUTURE ç¬¬3ã‚¯ãƒ¼ãƒ«',
      rating: 8.3,
      releaseYear: 2026,
      genres: ['Action', 'Adventure', 'Comedy', 'Sci-Fi'],
      description:
          'Babak penutup misi luar angkasa Kerajaan Sains untuk menghadapi Why-man di Bulan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx199221-TReDQMNhslHu.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/199221-b3W0FfJd4zMy.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/199221-b3W0FfJd4zMy.jpg',
      episodeInfo: 'SUB Â· 13 EPS',
      statusLabel: 'Ongoing',
      aniListId: 199221,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '21507',
      title: 'Mob Psycho 100',
      japaneseTitle: 'ãƒ¢ãƒ–ã‚µã‚¤ã‚³100',
      rating: 8.4,
      releaseYear: 2016,
      genres: ['Action', 'Comedy', 'Drama', 'Psychological', 'Supernatural'],
      description:
          'Shigeo "Mob" Kageyama adalah siswa SMP berkekuatan esper luar biasa yang bekerja paruh waktu untuk Reigen Arataka.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21507-6YUSbh2m0N1p.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21507-Qx8bGsLXUgLo.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21507-Qx8bGsLXUgLo.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 21507,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '101338',
      title: 'Mob Psycho 100 II',
      japaneseTitle: 'ãƒ¢ãƒ–ã‚µã‚¤ã‚³100 II',
      rating: 8.7,
      releaseYear: 2019,
      genres: ['Action', 'Comedy', 'Drama', 'Psychological', 'Supernatural'],
      description:
          'Mob mulai tumbuh lebih dewasa secara emosional saat menghadapi organisasi esper Claw dan krisis hubungannya dengan Reigen.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx101338-rokVscjRYzdP.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/101338-Rl54Qhx71dUq.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/101338-Rl54Qhx71dUq.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 101338,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '140439',
      title: 'Mob Psycho 100 III',
      japaneseTitle: 'ãƒ¢ãƒ–ã‚µã‚¤ã‚³100 â…¢',
      rating: 8.7,
      releaseYear: 2022,
      genres: ['Action', 'Comedy', 'Drama', 'Psychological', 'Supernatural'],
      description:
          'Babak akhir perjalanan Mob menghadapi Pohon Suci, Dimple, dan menerima sisi sejati dirinya.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx140439-bPKmhe1wNxc9.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/140439-r9SRh0q0UgX1.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/140439-r9SRh0q0UgX1.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 140439,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '153518',
      title: 'Delicious in Dungeon (Dungeon Meshi)',
      japaneseTitle: 'ãƒ€ãƒ³ã‚¸ãƒ§ãƒ³é£¯',
      rating: 8.5,
      releaseYear: 2024,
      genres: ['Adventure', 'Comedy', 'Fantasy'],
      description:
          'Laios dan timnya menjelajahi dungeon sambil memasak monster untuk bertahan hidup demi menyelamatkan adiknya, Falin.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx153518-IVXPDY5ph3kO.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/153518-7uRvV7SLqmHV.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/153518-7uRvV7SLqmHV.jpg',
      episodeInfo: 'SUB Â· 24 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 153518,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '101348',
      title: 'Vinland Saga',
      japaneseTitle: 'ãƒ´ã‚£ãƒ³ãƒ©ãƒ³ãƒ‰ãƒ»ã‚µã‚¬',
      rating: 8.7,
      releaseYear: 2019,
      genres: ['Action', 'Adventure', 'Drama', 'Historical'],
      description:
          'Thorfinn tumbuh di tengah pasukan Viking Askeladd sambil memendam dendam atas kematian ayahnya, Thors.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx101348-2fhDFPCuMNiz.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/101348-pivKKffCAwAY.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/101348-pivKKffCAwAY.jpg',
      episodeInfo: 'SUB Â· 24 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 101348,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '136430',
      title: 'Vinland Saga Season 2',
      japaneseTitle: 'ãƒ´ã‚£ãƒ³ãƒ©ãƒ³ãƒ‰ãƒ»ã‚µã‚¬ SEASON2',
      rating: 8.8,
      releaseYear: 2023,
      genres: ['Action', 'Adventure', 'Drama', 'Historical'],
      description:
          'Kehilangan tujuan hidup, Thorfinn bekerja sebagai budak di ladang Ketil dan mulai menemukan arti sejati dari pejuang.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx136430-gsBsJjA7hGh9.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/136430-ktoFZnyubhHg.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/136430-ktoFZnyubhHg.jpg',
      episodeInfo: 'SUB Â· 24 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 136430,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '1',
      title: 'Cowboy Bebop',
      japaneseTitle: 'ã‚«ã‚¦ãƒœãƒ¼ã‚¤ãƒ“ãƒãƒƒãƒ—',
      rating: 8.6,
      releaseYear: 1998,
      genres: ['Action', 'Adventure', 'Drama', 'Sci-Fi'],
      description:
          'Spike Spiegel dan kru kapal Bebop berburu buronan melintasi tata surya sambil dihantui masa lalu masing-masing.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx1-GCsPm7waJ4kS.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/1-OquNCNB6srGe.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/1-OquNCNB6srGe.jpg',
      episodeInfo: 'SUB Â· 26 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 1,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '19',
      title: 'Monster',
      japaneseTitle: 'MONSTER',
      rating: 8.8,
      releaseYear: 2004,
      genres: ['Drama', 'Horror', 'Mystery', 'Psychological', 'Thriller'],
      description:
          'Dr. Kenzo Tenma mempertaruhkan segalanya untuk memburu Johan Liebert, anak yang pernah ia selamatkan namun tumbuh menjadi pembunuh berantai.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx19-gtMC64182sm4.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/19-kJhwsB0Z97tL.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/19-kJhwsB0Z97tL.jpg',
      episodeInfo: 'SUB Â· 74 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 19,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '1575',
      title: 'Code Geass: Lelouch of the Rebellion',
      japaneseTitle: 'ã‚³ãƒ¼ãƒ‰ã‚®ã‚¢ã‚¹ åé€†ã®ãƒ«ãƒ«ãƒ¼ã‚·ãƒ¥',
      rating: 8.5,
      releaseYear: 2006,
      genres: ['Action', 'Drama', 'Mecha', 'Sci-Fi', 'Thriller'],
      description:
          'Pangeran terbuang Lelouch vi Britannia memperoleh kekuatan Geass dan memimpin pemberontakan melawan Kekaisaran Britannia.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx1575-hsmWM2ydNm1m.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/1575.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/1575.jpg',
      episodeInfo: 'SUB Â· 25 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 1575,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '2904',
      title: 'Code Geass: Lelouch of the Rebellion R2',
      japaneseTitle: 'ã‚³ãƒ¼ãƒ‰ã‚®ã‚¢ã‚¹ åé€†ã®ãƒ«ãƒ«ãƒ¼ã‚·ãƒ¥ R2',
      rating: 8.7,
      releaseYear: 2008,
      genres: ['Action', 'Drama', 'Mecha', 'Sci-Fi', 'Thriller'],
      description:
          'Lelouch kembali sebagai Zero untuk menuntaskan rencana besarnya dan mengubah masa depan dunia.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx2904-Fet9Q33suC7G.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/2904-X71fcvE83n3s.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/2904-X71fcvE83n3s.jpg',
      episodeInfo: 'SUB Â· 25 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 2904,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '20987',
      title: 'Himouto! Umaru-chan',
      japaneseTitle: 'å¹²ç‰©å¦¹ï¼ã†ã¾ã‚‹ã¡ã‚ƒã‚“',
      rating: 6.7,
      releaseYear: 2015,
      genres: ['Comedy', 'School', 'Slice of Life'],
      description:
          'Umaru Doma adalah siswi teladan di sekolah, namun di rumah ia berubah menjadi adik pemalas pecinta game dan cola.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20987-9Tq7kZTeJPMo.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20987-jnbJ4VXW687z.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20987-jnbJ4VXW687z.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 20987,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '98572',
      title: 'Himouto! Umaru-chan R',
      japaneseTitle: 'å¹²ç‰©å¦¹! ã†ã¾ã‚‹ã¡ã‚ƒã‚“ R',
      rating: 7.1,
      releaseYear: 2017,
      genres: ['Comedy', 'School', 'Slice of Life'],
      description:
          'Keseharian kocak Umaru bersama Taihei dan teman-temannya berlanjut dengan lebih banyak kehangatan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx98572-zJQd23nzJips.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/98572-cSJYhHQmQXLY.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/98572-cSJYhHQmQXLY.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 98572,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '143270',
      title: 'Lycoris Recoil',
      japaneseTitle: 'ãƒªã‚³ãƒªã‚¹ãƒ»ãƒªã‚³ã‚¤ãƒ«',
      rating: 8.1,
      releaseYear: 2022,
      genres: ['Action', 'Slice of Life'],
      description:
          'Chisato Nishikigi dan Takina Inoue bekerja di kafe LycoReco sembari menjalankan misi rahasia menjaga kedamaian Jepang.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx143270-rfkyiYXhek5w.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/143270-Ivjs2nVpARtS.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/143270-Ivjs2nVpARtS.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 143270,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '137822',
      title: 'BLUE LOCK',
      japaneseTitle: 'ãƒ–ãƒ«ãƒ¼ãƒ­ãƒƒã‚¯',
      rating: 7.9,
      releaseYear: 2022,
      genres: ['Action', 'Drama', 'Sports'],
      description:
          'Yoichi Isagi mengikuti program latihan ekstrem Blue Lock demi mencetak penyerang terbaik dan paling egois untuk Jepang.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx137822-U8naszP96vzC.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/137822-oevspckMGLuY.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/137822-oevspckMGLuY.jpg',
      episodeInfo: 'SUB Â· 24 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 137822,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '163146',
      title: 'BLUE LOCK Season 2 (VS. U-20 JAPAN)',
      japaneseTitle: 'ãƒ–ãƒ«ãƒ¼ãƒ­ãƒƒã‚¯ VS. U-20 JAPAN',
      rating: 7.5,
      releaseYear: 2024,
      genres: ['Action', 'Drama', 'Sports'],
      description:
          'Tim Blue Lock Eleven bertanding melawan Timnas U-20 Jepang demi mempertahankan kelangsungan proyek Blue Lock.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx163146-BVZPgyzkqi82.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/163146-HIz04v1Or7He.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/163146-HIz04v1Or7He.jpg',
      episodeInfo: 'SUB Â· 14 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 163146,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '2167',
      title: 'Clannad',
      japaneseTitle: 'ï¼£ï¼¬ï¼¡ï¼®ï¼®ï¼¡ï¼¤ -ã‚¯ãƒ©ãƒŠãƒ‰-',
      rating: 7.7,
      releaseYear: 2007,
      genres: ['Comedy', 'Drama', 'Romance', 'School', 'Slice of Life'],
      description:
          'Tomoya Okazaki bertemu Nagisa Furukawa dan berbagai gadis di sekolahnya, mengubah hidupnya yang hampa.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx2167-pSDBcyc0vjej.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/2167.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/2167.jpg',
      episodeInfo: 'SUB Â· 23 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 2167,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '4181',
      title: 'Clannad: After Story',
      japaneseTitle: 'ï¼£ï¼¬ï¼¡ï¼®ï¼®ï¼¡ï¼¤ ~After Story~',
      rating: 8.8,
      releaseYear: 2008,
      genres: ['Drama', 'Romance', 'Slice of Life', 'Supernatural'],
      description:
          'Kelanjutan kisah Tomoya dan Nagisa setelah lulus SMA menghadapi pahit manis kehidupan dewasa dan keluarga.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx4181-zUKE7BZC62OF.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/4181.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/4181.jpg',
      episodeInfo: 'SUB Â· 24 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 4181,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '10408',
      title: 'Hotarubi no Mori e (Into the Forest of Fireflies\' Light)',
      japaneseTitle: 'è›ç«ã®æœã¸',
      rating: 7.9,
      releaseYear: 2011,
      genres: ['Drama', 'Fantasy', 'Movie', 'Romance', 'Supernatural'],
      description:
          'Hotaru Takegawa menjalin persahabatan dan cinta musim panas dengan roh hutan bernama Gin yang tak boleh disentuh manusia.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx10408-PlKJ6DAyvMk2.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/10408-kZhXe0uVrAd2.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/10408-kZhXe0uVrAd2.jpg',
      episodeInfo: 'SUB Â· MOVIE',
      statusLabel: 'Tamat',
      aniListId: 10408,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '9989',
      title: 'Anohana: The Flower We Saw That Day',
      japaneseTitle:
          'ã‚ã®æ—¥è¦‹ãŸèŠ±ã®åå‰ã‚’åƒ•é”ã¯ã¾ã çŸ¥ã‚‰ãªã„ã€‚',
      rating: 8.0,
      releaseYear: 2011,
      genres: ['Drama', 'Romance', 'Slice of Life', 'Supernatural'],
      description:
          'Arwah Menma kembali menemui Jinta untuk mengabulkan satu keinginan terakhir agar teman-teman masa kecilnya bersatu kembali.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx9989-hImMg6kCMm6I.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/9989-pyr6rXlV1oAm.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/9989-pyr6rXlV1oAm.jpg',
      episodeInfo: 'SUB Â· 11 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 9989,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '18245',
      title: 'White Album 2',
      japaneseTitle: 'WHITE ALBUM 2',
      rating: 7.4,
      releaseYear: 2013,
      genres: ['Drama', 'Music', 'Romance', 'Slice of Life'],
      description:
          'Haruki Kitahara membentuk band festival bersama Setsuna Ogiso dan Kazusa Touma yang memicu cinta segitiga penuh luka.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx18245-7eMtaBsi00dl.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/18245-kcqQvFqQmMg2.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/18245-kcqQvFqQmMg2.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 18245,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '16662',
      title: 'The Wind Rises (Kaze Tachinu)',
      japaneseTitle: 'é¢¨ç«‹ã¡ã¬',
      rating: 8.0,
      releaseYear: 2013,
      genres: ['Drama', 'Movie', 'Romance'],
      description:
          'Kisah Jiro Horikoshi yang bermimpi merancang pesawat terbang di tengah gejolak sejarah dan cintanya pada Nahoko.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx16662-HUI8irtoTdOJ.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/16662-XLmadbKVsRW2.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/16662-XLmadbKVsRW2.jpg',
      episodeInfo: 'SUB Â· MOVIE',
      statusLabel: 'Tamat',
      aniListId: 16662,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '2001',
      title: 'Tengen Toppa Gurren Lagann',
      japaneseTitle: 'å¤©å…ƒçªç ´ã‚°ãƒ¬ãƒ³ãƒ©ã‚¬ãƒ³',
      rating: 8.5,
      releaseYear: 2007,
      genres: ['Action', 'Comedy', 'Drama', 'Mecha', 'Sci-Fi'],
      description:
          'Simon dan Kamina menembus permukaan bumi dengan mecha Lagann untuk membebaskan umat manusia dari penindasan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx2001-XwRnjzGeFWRQ.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/2001-3eWhvkau8NV3.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/2001-3eWhvkau8NV3.jpg',
      episodeInfo: 'SUB Â· 27 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 2001,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '4107',
      title: 'Gurren Lagann The Movie: Childhood\'s End',
      japaneseTitle: 'å¤©å…ƒçªç ´ã‚°ãƒ¬ãƒ³ãƒ©ã‚¬ãƒ³ ç´…è“®ç¯‡',
      rating: 7.9,
      releaseYear: 2008,
      genres: ['Action', 'Drama', 'Mecha', 'Movie', 'Sci-Fi'],
      description:
          'Film kompilasi babak pertama Tengen Toppa Gurren Lagann dengan adegan pertarungan baru.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx4107-WaS60WNsKZuu.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/4107-AEaJQo7InYJ1.png',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/4107-AEaJQo7InYJ1.png',
      episodeInfo: 'SUB Â· MOVIE',
      statusLabel: 'Tamat',
      aniListId: 4107,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '4565',
      title: 'Gurren Lagann The Movie: The Lights in the Sky are Stars',
      japaneseTitle: 'å¤©å…ƒçªç ´ã‚°ãƒ¬ãƒ³ãƒ©ã‚¬ãƒ³ èžºå·Œç¯‡',
      rating: 8.5,
      releaseYear: 2009,
      genres: ['Action', 'Drama', 'Mecha', 'Movie', 'Sci-Fi'],
      description:
          'Film kompilasi babak kedua dengan pertarungan klimaks skala galaksi melawan Anti-Spiral.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx4565-FbFYEBTJSPyr.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/4565-Ngb9pZ0nuf8s.png',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/4565-Ngb9pZ0nuf8s.png',
      episodeInfo: 'SUB Â· MOVIE',
      statusLabel: 'Tamat',
      aniListId: 4565,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '126546',
      title: 'Seirei Gensouki: Spirit Chronicles',
      japaneseTitle: 'ç²¾éœŠå¹»æƒ³è¨˜',
      rating: 6.9,
      releaseYear: 2021,
      genres: ['Action', 'Drama', 'Fantasy', 'Romance'],
      description:
          'Rio terbangun dengan ingatan kehidupan sebelumnya sebagai Haruto Amakawa dan memulai perjalanan di dunia fantasi penuh sihir.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx126546-Jujx9OvKxLzA.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/126546-eSjc83C90h24.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/126546-eSjc83C90h24.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 126546,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '141182',
      title: 'Seirei Gensouki: Spirit Chronicles Season 2',
      japaneseTitle: 'ç²¾éœŠå¹»æƒ³è¨˜2',
      rating: 6.9,
      releaseYear: 2024,
      genres: ['Action', 'Drama', 'Fantasy', 'Romance'],
      description:
          'Rio kembali ke wilayah Strahl setelah pengembaraannya di Yagumo dan menghadapi konflik baru para pahlawan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx141182-xNtdR0PenhRR.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/141182-ZHCTx8JhKujK.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/141182-ZHCTx8JhKujK.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 141182,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '185407',
      title: 'Takopii no Genzai (Takopi\'s Original Sin)',
      japaneseTitle: 'ã‚¿ã‚³ãƒ”ãƒ¼ã®åŽŸç½ª',
      rating: 8.6,
      releaseYear: 2025,
      genres: ['Drama', 'Psychological', 'Sci-Fi'],
      description:
          'Alien ceria bernama Takopi datang ke Bumi untuk menyebarkan kebahagiaan, namun pertemuannya dengan Shizuka membawanya ke kenyataan kelam yang tak bisa diselesaikan hanya dengan alat ajaib.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx185407-7uzY4fA3hokP.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/185407-WOKgyadY4Pr1.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/185407-WOKgyadY4Pr1.jpg',
      episodeInfo: 'SUB Â· 6 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 185407,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '20754',
      title: 'Gakkou Gurashi! (School-Live!)',
      japaneseTitle: 'ãŒã£ã“ã†ãã‚‰ã—ï¼',
      rating: 7.4,
      releaseYear: 2015,
      genres: [
        'Horror',
        'Mystery',
        'Psychological',
        'Slice of Life',
        'Supernatural'
      ],
      description:
          'Yuki Takeya dan anggota Klub Kehidupan Sekolah tinggal di sekolah mereka setiap hari, namun di balik keceriaan mereka tersembunyi kenyataan mengerikan tentang dunia luar.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20754-e5JXeLpHoN7w.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20754-Hwnbsm4uaVFD.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20754-Hwnbsm4uaVFD.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 20754,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '100010',
      title: 'Mahou Shoujo Site (Magical Girl Site)',
      japaneseTitle: 'é­”æ³•å°‘å¥³ã‚µã‚¤ãƒˆ',
      rating: 6.1,
      releaseYear: 2018,
      genres: [
        'Action',
        'Drama',
        'Horror',
        'Mahou Shoujo',
        'Psychological',
        'Supernatural'
      ],
      description:
          'Aya Asagiri yang terus dirundung menemukan situs misterius bernama Magical Girl Site yang memberinya tongkat sihir dan menyeretnya ke dalam pertarungan bertahan hidup yang kejam.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx100010-FCSVBvRZ6Ifl.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/100010-WZMK7JXMAi2i.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/100010-WZMK7JXMAi2i.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 100010,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '143200',
      title: 'Summer Pockets',
      japaneseTitle: 'Summer Pockets',
      rating: 7.1,
      releaseYear: 2025,
      genres: ['Drama', 'Romance', 'Slice of Life', 'Supernatural'],
      description:
          'Hairi Takahara pergi ke Pulau Torishirojima di musim panas untuk membereskan barang peninggalan neneknya dan bertemu para gadis misterius yang menyimpan kenangan masa lalu.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx143200-42OaDCS6VEy3.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/143200-R0qpwS1C6b8i.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/143200-R0qpwS1C6b8i.jpg',
      episodeInfo: 'SUB Â· 26 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 143200,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '20800',
      title: 'Yuuki Yuuna wa Yuusha de Aru (Yuki Yuna is a Hero)',
      japaneseTitle: 'çµåŸŽå‹å¥ˆã¯å‹‡è€…ã§ã‚ã‚‹',
      rating: 7.2,
      releaseYear: 2014,
      genres: [
        'Action',
        'Drama',
        'Fantasy',
        'Mahou Shoujo',
        'Psychological',
        'Slice of Life'
      ],
      description:
          'Yuuna Yuuki adalah siswi SMP anggota Klub Pahlawan yang bertugas melindungi dunia dari ancaman makhluk misterius bernama Vertex.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20800-7IAW762FbSFU.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20800-KpoJB6tGnj2V.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20800-KpoJB6tGnj2V.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 20800,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '114446',
      title: 'Higurashi no Naku Koro ni Gou',
      japaneseTitle: 'ã²ãã‚‰ã—ã®ãªãé ƒã«æ¥­',
      rating: 6.9,
      releaseYear: 2020,
      genres: [
        'Drama',
        'Horror',
        'Mystery',
        'Psychological',
        'Supernatural',
        'Thriller'
      ],
      description:
          'Keiichi Maebara pindah ke desa tenang Hinamizawa, namun segera terseret dalam misteri kutukan dan tragedi berulang setiap festival Watanagashi.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx114446-H6uxjVi8wBoo.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/114446-DTd4xfGx7DJB.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/114446-DTd4xfGx7DJB.jpg',
      episodeInfo: 'SUB Â· 24 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 114446,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '9756',
      title: 'Mahou Shoujo Madoka Magica (Puella Magi Madoka Magica)',
      japaneseTitle: 'é­”æ³•å°‘å¥³ã¾ã©ã‹â˜†ãƒžã‚®ã‚«',
      rating: 8.3,
      releaseYear: 2011,
      genres: [
        'Action',
        'Drama',
        'Fantasy',
        'Mahou Shoujo',
        'Psychological',
        'Thriller'
      ],
      description:
          'Madoka Kaname ditawari kontrak menjadi gadis penyihir oleh makhluk misterius bernama Kyubey, namun segera mengetahui kenyataan kelam di balik takdir para penyihir.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx9756-QnUGwlwwnsuN.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/9756-d5M8NffgJJHB.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/9756-d5M8NffgJJHB.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 9756,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '97986',
      title: 'Made in Abyss',
      japaneseTitle: 'ãƒ¡ã‚¤ãƒ‰ã‚¤ãƒ³ã‚¢ãƒ“ã‚¹',
      rating: 8.4,
      releaseYear: 2017,
      genres: ['Adventure', 'Drama', 'Fantasy', 'Horror', 'Mystery', 'Sci-Fi'],
      description:
          'Riko dan robot misterius Reg turun menjelajahi jurang raksasa Abyss yang penuh relik kuno dan makhluk berbahaya demi menemukan ibu Riko.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx97986-TQ7dCgbS3y5s.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/97986-C55UnbJKB7ZF.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/97986-C55UnbJKB7ZF.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 97986,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '177159',
      title: 'Momentary Lily',
      japaneseTitle: 'ã‚‚ã‚ã‚“ãŸã‚Šãƒ¼ãƒ»ãƒªãƒªã‚£',
      rating: 5.4,
      releaseYear: 2025,
      genres: ['Action', 'Adventure', 'Mystery', 'Sci-Fi', 'Slice of Life'],
      description:
          'Di dunia yang terancam oleh mesin misterius, sekelompok gadis bertarung menggunakan senjata khusus sambil mempertahankan kehangatan hidup sehari-hari.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx177159-Yt7VNCVjlnxR.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/177159-gvNAEPFmGAfT.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/177159-gvNAEPFmGAfT.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 177159,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '108147',
      title: 'Granbelm',
      japaneseTitle: 'ã‚°ãƒ©ãƒ³ãƒ™ãƒ«ãƒ ',
      rating: 6.3,
      releaseYear: 2019,
      genres: [
        'Action',
        'Adventure',
        'Drama',
        'Fantasy',
        'Mahou Shoujo',
        'Mecha'
      ],
      description:
          'Mangetsu Kohinata terlempar ke dunia sihir malam purnama dan ikut bertarung menggunakan mecha sihir ARMANOX dalam turnamen Granbelm.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/b108147-pymvfgDxie1b.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/108147-BGaAzTwozw12.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/108147-BGaAzTwozw12.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 108147,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '105334',
      title: 'Fruits Basket: 1st Season',
      japaneseTitle: 'ãƒ•ãƒ«ãƒ¼ãƒ„ãƒã‚¹ã‚±ãƒƒãƒˆ 1st season',
      rating: 8.2,
      releaseYear: 2019,
      genres: ['Comedy', 'Drama', 'Romance', 'Slice of Life', 'Supernatural'],
      description:
          'Setelah kehilangan tempat tinggal, Tohru Honda mulai tinggal bersama keluarga Soma dan mengetahui rahasia kutukan dua belas shio.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx105334-AZwEdMu4KFtV.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/105334-dPfrCyZ8GkOI.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/105334-dPfrCyZ8GkOI.jpg',
      episodeInfo: 'SUB Â· 25 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 105334,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '111762',
      title: 'Fruits Basket: 2nd Season',
      japaneseTitle: 'ãƒ•ãƒ«ãƒ¼ãƒ„ãƒã‚¹ã‚±ãƒƒãƒˆ 2nd season',
      rating: 8.5,
      releaseYear: 2020,
      genres: [
        'Comedy',
        'Drama',
        'Psychological',
        'Romance',
        'Slice of Life',
        'Supernatural'
      ],
      description:
          'Memasuki tahun kedua SMA, Tohru Honda semakin dekat dengan keluarga Soma dan bertekad mencari cara mematahkan kutukan shio.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx111762-C8TNf5uRlVNQ.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/111762-VvlNooo9xZa4.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/111762-VvlNooo9xZa4.jpg',
      episodeInfo: 'SUB Â· 25 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 111762,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '124194',
      title: 'Fruits Basket: The Final (Season 3)',
      japaneseTitle: 'ãƒ•ãƒ«ãƒ¼ãƒ„ãƒã‚¹ã‚±ãƒƒãƒˆ The Final',
      rating: 8.9,
      releaseYear: 2021,
      genres: [
        'Comedy',
        'Drama',
        'Psychological',
        'Romance',
        'Slice of Life',
        'Supernatural'
      ],
      description:
          'Musim penutup kisah Tohru Honda bersama Yuki, Kyo, dan seluruh keluarga Soma saat ikatan kutukan shio akhirnya menghadapi akhir.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx124194-TJlqMMR7BGn9.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/124194-IB2X2IdALUYB.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/124194-IB2X2IdALUYB.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 124194,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '17895',
      title: 'Golden Time',
      japaneseTitle: 'ã‚´ãƒ¼ãƒ«ãƒ‡ãƒ³ã‚¿ã‚¤ãƒ ',
      rating: 7.5,
      releaseYear: 2013,
      genres: ['Drama', 'Romance'],
      description:
          'Banri Tada yang kehilangan ingatannya memulai hidup baru sebagai mahasiswa hukum di Tokyo dan bertemu Kouko Kaga yang penuh semangat.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx17895-M8yjOyMxHf5X.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/17895.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/17895.jpg',
      episodeInfo: 'SUB Â· 24 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 17895,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '109020',
      title: 'Yesterday wo Utatte (Sing "Yesterday" for Me)',
      japaneseTitle: 'ã‚¤ã‚¨ã‚¹ã‚¿ãƒ‡ã‚¤ã‚’ã†ãŸã£ã¦',
      rating: 6.7,
      releaseYear: 2020,
      genres: ['Drama', 'Romance', 'Slice of Life'],
      description:
          'Rikuo Uozumi yang bekerja paruh waktu setelah lulus kuliah bertemu gadis misterius Haru Nonaka dan teman lamanya Shinako Morinome.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx109020-sRBusiVXbsLH.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/109020-TclHkkKtYgcQ.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/109020-TclHkkKtYgcQ.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 109020,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '21857',
      title: 'Masamune-kun no Revenge',
      japaneseTitle: 'æ”¿å®—ãã‚“ã®ãƒªãƒ™ãƒ³ã‚¸',
      rating: 6.6,
      releaseYear: 2017,
      genres: ['Comedy', 'Romance', 'Slice of Life'],
      description:
          'Masamune Makabe mengubah penampilannya menjadi tampan demi membalas dendam kepada Aki Adagaki yang pernah menolaknya saat kecil.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/nx21857-haPDVD7DKDpg.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21857-k7r362xG7420.png',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21857-k7r362xG7420.png',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 21857,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '157397',
      title: 'Yumemiru Danshi wa Genjitsushugisha',
      japaneseTitle: 'å¤¢è¦‹ã‚‹ç”·å­ã¯ç¾å®Ÿä¸»ç¾©è€…',
      rating: 6.5,
      releaseYear: 2023,
      genres: ['Comedy', 'Romance', 'Slice of Life'],
      description:
          'Wataru Sajou yang terus mengejar Aika Natsukawa tiba-tiba sadar diri dan mulai menjaga jarak, membuat Aika justru kebingungan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx157397-L1ZUMTuxf8OK.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/157397-lMf3pt84a0EQ.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/157397-lMf3pt84a0EQ.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 157397,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '105932',
      title: 'Araburu Kisetsu no Otome-domo yo.',
      japaneseTitle: 'è’ã¶ã‚‹å­£ç¯€ã®ä¹™å¥³ã©ã‚‚ã‚ˆã€‚',
      rating: 7.1,
      releaseYear: 2019,
      genres: ['Comedy', 'Drama', 'Romance', 'Slice of Life'],
      description:
          'Lima siswi anggota klub sastra SMA menghadapi gejolak masa remaja, cinta, dan persahabatan yang canggung.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx105932-OCI48MaTvGXT.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/105932-7SlYF8up5W7e.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/105932-7SlYF8up5W7e.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 105932,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '118419',
      title: 'Kamisama ni Natta Hi (The Day I Became a God)',
      japaneseTitle: 'ç¥žæ§˜ã«ãªã£ãŸæ—¥',
      rating: 6.5,
      releaseYear: 2020,
      genres: ['Comedy', 'Drama', 'Romance', 'Sci-Fi', 'Slice of Life'],
      description:
          'Di akhir musim panas SMA, Youta Narukami bertemu gadis misterius bernama Hina yang mengaku sebagai dewa maha tahu dan meramalkan dunia akan berakhir dalam 30 hari.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx118419-li8RpQcLgiKK.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/118419-aNKG9YhLhT9h.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/118419-aNKG9YhLhT9h.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 118419,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '18119',
      title: 'Servant x Service',
      japaneseTitle: 'ã‚µãƒ¼ãƒãƒ³ãƒˆÃ—ã‚µãƒ¼ãƒ“ã‚¹',
      rating: 7.3,
      releaseYear: 2013,
      genres: ['Comedy', 'Romance', 'Slice of Life'],
      description:
          'Lucy Yamagami mulai bekerja sebagai pegawai negeri di kantor pelayanan warga Hokkaido bersama rekan-rekan kerja yang unik dan penuh tingkah kocak.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx18119-L4l1JsqrzATj.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/18119-E1t5vS9XHovZ.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/18119-E1t5vS9XHovZ.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 18119,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '114232',
      title: 'Higehiro (Hige wo Soru. Soshite Joshikousei wo Hirou.)',
      japaneseTitle: 'ã²ã’ã‚’å‰ƒã‚‹ã€‚ãã—ã¦å¥³å­é«˜ç”Ÿã‚’æ‹¾ã†ã€‚',
      rating: 7.0,
      releaseYear: 2021,
      genres: ['Drama', 'Romance', 'Slice of Life'],
      description:
          'Setelah ditolak cintanya, pekerja kantoran Yoshida bertemu siswi SMA bernama Sayu yang kabur dari rumah dan memberinya tempat tinggal sementara.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx114232-2rm50ZD1cQgP.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/114232-lWTVDRDLqAH1.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/114232-lWTVDRDLqAH1.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 114232,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '98820',
      title: 'Just Because!',
      japaneseTitle: 'Just Because!',
      rating: 7.0,
      releaseYear: 2017,
      genres: ['Drama', 'Romance', 'Slice of Life'],
      description:
          'Menjelang kelulusan SMA di musim dingin, kepindahan murid pindahan Eita Izumi mengguncang kembali perasaan teman-teman lamanya.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx98820-EVHeNEUOWkh3.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/98820-K4k7c5Qfnuih.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/98820-K4k7c5Qfnuih.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 98820,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '437',
      title: 'Perfect Blue',
      japaneseTitle: 'PERFECT BLUE',
      rating: 8.5,
      releaseYear: 1998,
      genres: ['Drama', 'Horror', 'Psychological', 'Thriller'],
      description:
          'Mima Kirigoe meninggalkan grup idolnya untuk mengejar karier akting, namun hidupnya mulai hancur oleh penguntit misterius dan delusi yang mengaburkan realitas.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx437-69NMlXKFeuse.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/437-3yMVTyN7gl2A.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/437-3yMVTyN7gl2A.jpg',
      episodeInfo: 'SUB Â· MOVIE',
      statusLabel: 'Tamat',
      aniListId: 437,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '7724',
      title: 'Shiki',
      japaneseTitle: 'å±é¬¼',
      rating: 7.5,
      releaseYear: 2010,
      genres: ['Horror', 'Mystery', 'Supernatural', 'Thriller'],
      description:
          'Kematian misterius mulai melanda desa terpencil Sotoba setelah kedatangan keluarga Kirishiki di puri bergaya Eropa.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx7724-NwNnRsI34eDa.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/7724.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/7724.jpg',
      episodeInfo: 'SUB Â· 22 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 7724,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '101759',
      title: 'Yakusoku no Neverland (The Promised Neverland)',
      japaneseTitle: 'ç´„æŸã®ãƒãƒãƒ¼ãƒ©ãƒ³ãƒ‰',
      rating: 8.3,
      releaseYear: 2019,
      genres: [
        'Drama',
        'Fantasy',
        'Horror',
        'Mystery',
        'Psychological',
        'Thriller'
      ],
      description:
          'Emma, Norman, dan Ray hidup bahagia di Panti Asuhan Grace Field hingga mereka mengetahui rahasia mengerikan di balik dinding panti.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx101759-8UR7r9MNVpz2.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/101759-MhlCoeqnODso.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/101759-MhlCoeqnODso.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 101759,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '108725',
      title: 'Yakusoku no Neverland Season 2 (The Promised Neverland)',
      japaneseTitle: 'ç´„æŸã®ãƒãƒãƒ¼ãƒ©ãƒ³ãƒ‰ 2æœŸ',
      rating: 5.1,
      releaseYear: 2021,
      genres: [
        'Action',
        'Adventure',
        'Drama',
        'Fantasy',
        'Horror',
        'Psychological',
        'Thriller'
      ],
      description:
          'Setelah berhasil kabur dari Grace Field House, Emma dan anak-anak lainnya harus bertahan hidup di dunia luar yang penuh iblis.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx108725-ZKivuyr4Jtc9.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/108725-lg940Urvxzfu.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/108725-lg940Urvxzfu.jpg',
      episodeInfo: 'SUB Â· 11 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 108725,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '98460',
      title: 'DEVILMAN crybaby',
      japaneseTitle: 'DEVILMAN crybaby',
      rating: 7.6,
      releaseYear: 2018,
      genres: ['Action', 'Drama', 'Horror', 'Psychological', 'Supernatural'],
      description:
          'Akira Fudo yang berhati lembut bergabung dengan iblis Amon atas ajakan sahabatnya Ryo Asuka untuk melawan kebangkitan para iblis.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx98460-bLtH2c3jd6sV.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/98460-PwSHquwVu89n.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/98460-PwSHquwVu89n.jpg',
      episodeInfo: 'SUB Â· 10 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 98460,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '101280',
      title: 'Tensei Shitara Slime Datta Ken (Season 1)',
      japaneseTitle: 'è»¢ç”Ÿã—ãŸã‚‰ã‚¹ãƒ©ã‚¤ãƒ ã ã£ãŸä»¶',
      rating: 8.0,
      releaseYear: 2018,
      genres: ['Action', 'Adventure', 'Comedy', 'Fantasy'],
      description:
          'Satoru Mikami bereinkarnasi ke dunia fantasi sebagai slime bernama Rimuru Tempest dan membangun negara bagi para monster.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx101280-tDxCVJm714nt.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/101280-9t7J3774n955.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/101280-9t7J3774n955.jpg',
      episodeInfo: 'SUB Â· 24 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 101280,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '108511',
      title: 'Tensei Shitara Slime Datta Ken Season 2',
      japaneseTitle: 'è»¢ç”Ÿã—ãŸã‚‰ã‚¹ãƒ©ã‚¤ãƒ ã ã£ãŸä»¶ ç¬¬2æœŸ',
      rating: 8.2,
      releaseYear: 2021,
      genres: ['Action', 'Adventure', 'Comedy', 'Fantasy'],
      description:
          'Tempest menghadapi ancaman besar dari Kerajaan Falmuth dan gereja, memaksa Rimuru mengambil keputusan berat demi melindungi warganya.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx108511-PufFordLNyIb.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/108511-lcP2j3XlKERG.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/108511-lcP2j3XlKERG.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 108511,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '116742',
      title: 'Tensei Shitara Slime Datta Ken Season 2 Part 2',
      japaneseTitle: 'è»¢ç”Ÿã—ãŸã‚‰ã‚¹ãƒ©ã‚¤ãƒ ã ã£ãŸä»¶ ç¬¬2æœŸ ç¬¬2éƒ¨',
      rating: 8.2,
      releaseYear: 2021,
      genres: ['Action', 'Adventure', 'Comedy', 'Fantasy'],
      description:
          'Setelah menjadi Demon Lord, Rimuru menghadiri perjamuan Walpurgis untuk menghadapi Clayman secara langsung.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx116742-jn0dW23ftehq.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/116742-yJjsZw2UppWO.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/116742-yJjsZw2UppWO.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 116742,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '156822',
      title: 'Tensei Shitara Slime Datta Ken Season 3',
      japaneseTitle: 'è»¢ç”Ÿã—ãŸã‚‰ã‚¹ãƒ©ã‚¤ãƒ ã ã£ãŸä»¶ ç¬¬3æœŸ',
      rating: 7.8,
      releaseYear: 2024,
      genres: ['Action', 'Adventure', 'Comedy', 'Fantasy'],
      description:
          'Rimuru menghadapi konflik baru dengan Hinata Sakaguchi serta menggelar Festival Pendirian Tempest yang mengundang para pemimpin dunia.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx156822-Jzo2ITWgm4kM.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/156822-y0wPQIl3AHDA.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/156822-y0wPQIl3AHDA.jpg',
      episodeInfo: 'SUB Â· 24 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 156822,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '182205',
      title: 'Tensei Shitara Slime Datta Ken Season 4',
      japaneseTitle: 'è»¢ç”Ÿã—ãŸã‚‰ã‚¹ãƒ©ã‚¤ãƒ ã ã£ãŸä»¶ ç¬¬4æœŸ',
      rating: 8.3,
      releaseYear: 2026,
      genres: ['Action', 'Adventure', 'Comedy', 'Fantasy'],
      description:
          'Rimuru dan Federasi Jura Tempest memasuki babak baru diplomasi dan konflik besar melawan kekuatan baru di dunia.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx182205-q2AeO1owuQbO.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/182205-fRUoKv6f2JAq.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/182205-fRUoKv6f2JAq.jpg',
      episodeInfo: 'SUB Â· 24 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 182205,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '108465',
      title: 'Mushoku Tensei: Jobless Reincarnation (Season 1)',
      japaneseTitle: 'ç„¡è·è»¢ç”Ÿ ï½žç•°ä¸–ç•Œè¡Œã£ãŸã‚‰æœ¬æ°—ã ã™ï½ž',
      rating: 8.1,
      releaseYear: 2021,
      genres: ['Adventure', 'Drama', 'Ecchi', 'Fantasy'],
      description:
          'Seorang pria pengangguran bereinkarnasi ke dunia sihir sebagai Rudeus Greyrat dan bertekad menjalani hidup barunya dengan sungguh-sungguh.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx108465-1ANspF1EWyFx.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/108465-RgsRpTMhP9Sv.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/108465-RgsRpTMhP9Sv.jpg',
      episodeInfo: 'SUB Â· 11 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 108465,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '127720',
      title: 'Mushoku Tensei: Jobless Reincarnation Part 2',
      japaneseTitle:
          'ç„¡è·è»¢ç”Ÿ ï½žç•°ä¸–ç•Œè¡Œã£ãŸã‚‰æœ¬æ°—ã ã™ï½ž ç¬¬2ã‚¯ãƒ¼ãƒ«',
      rating: 8.5,
      releaseYear: 2021,
      genres: ['Adventure', 'Drama', 'Ecchi', 'Fantasy'],
      description:
          'Setelah bencana teleportasi, Rudeus bersama Eris dan Ruijerd menempuh perjalanan berbahaya melintasi Benua Iblis untuk pulang ke kampung halaman.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx127720-ADJgIrUVMdU9.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/127720-oBpHiMWQhFVN.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/127720-oBpHiMWQhFVN.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 127720,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '146065',
      title: 'Mushoku Tensei: Jobless Reincarnation Season 2',
      japaneseTitle: 'ç„¡è·è»¢ç”Ÿ II ï½žç•°ä¸–ç•Œè¡Œã£ãŸã‚‰æœ¬æ°—ã ã™ï½ž',
      rating: 8.1,
      releaseYear: 2023,
      genres: ['Adventure', 'Drama', 'Ecchi', 'Fantasy'],
      description:
          'Rudeus melanjutkan petualangannya ke wilayah utara sebelum akhirnya mendaftar di Universitas Sihir Ranoa.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx146065-IjirxRK26O03.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/146065-33RDijfuxLLk.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/146065-33RDijfuxLLk.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 146065,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '166873',
      title: 'Mushoku Tensei: Jobless Reincarnation Season 2 Part 2',
      japaneseTitle:
          'ç„¡è·è»¢ç”Ÿ II ï½žç•°ä¸–ç•Œè¡Œã£ãŸã‚‰æœ¬æ°—ã ã™ï½ž ç¬¬2ã‚¯ãƒ¼ãƒ«',
      rating: 8.3,
      releaseYear: 2024,
      genres: ['Adventure', 'Drama', 'Ecchi', 'Fantasy'],
      description:
          'Rudeus membangun kehidupan barunya di Ranoa sebelum menerima surat darurat mengenai ibunya di Benua Begaritt.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx166873-xO0BRPkmwFll.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/166873-GTi5imE5skM2.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/166873-GTi5imE5skM2.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 166873,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '178789',
      title: 'Mushoku Tensei: Jobless Reincarnation Season 3',
      japaneseTitle: 'ç„¡è·è»¢ç”Ÿ III ï½žç•°ä¸–ç•Œè¡Œã£ãŸã‚‰æœ¬æ°—ã ã™ï½ž',
      rating: 8.6,
      releaseYear: 2026,
      genres: ['Adventure', 'Drama', 'Ecchi', 'Fantasy'],
      description:
          'Babak ketiga perjalanan Rudeus Greyrat menghadapi ancaman besar dari masa depan serta pertarungan menentukan melawan kekuatan tertinggi dunia.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx178789-hNXjKFzUq7mk.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/178789-9nHWmoRLlcLu.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/178789-9nHWmoRLlcLu.jpg',
      episodeInfo: 'SUB Â· 14 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 178789,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '21686',
      title: 'Watashi ga Motete Dousunda (Kiss Him, Not Me)',
      japaneseTitle: 'ç§ãŒãƒ¢ãƒ†ã¦ã©ã†ã™ã‚“ã ',
      rating: 6.5,
      releaseYear: 2016,
      genres: ['Comedy', 'Romance'],
      description:
          'Kae Serinuma, siswi SMA bertubuh gemuk sekaligus fujoshi berat, mendadak menjadi kurus dan menawan setelah karakter favoritnya mati, lalu diperebutkan empat cowok tampan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21686-N3dWHyKnzoKk.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21686-NNyOPStIdbnL.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21686-NNyOPStIdbnL.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 21686,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '156067',
      title:
          'Tondemo Skill de Isekai Hourou Meshi (Campfire Cooking in Another World)',
      japaneseTitle: 'ã¨ã‚“ã§ã‚‚ã‚¹ã‚­ãƒ«ã§ç•°ä¸–ç•Œæ”¾æµªãƒ¡ã‚·',
      rating: 7.5,
      releaseYear: 2023,
      genres: ['Adventure', 'Comedy', 'Fantasy'],
      description:
          'Tsuyoshi Mukouda yang terpanggil ke dunia lain hanya mendapat skill Belanja Online, namun masakannya menarik perhatian serigala legendaris Fenrir.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx156067-Jovklss4VWIx.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/156067-Fy111KTt2uTr.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/156067-Fy111KTt2uTr.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 156067,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '170577',
      title: 'Tondemo Skill de Isekai Hourou Meshi Season 2 (Campfire Cooking)',
      japaneseTitle: 'ã¨ã‚“ã§ã‚‚ã‚¹ã‚­ãƒ«ã§ç•°ä¸–ç•Œæ”¾æµªãƒ¡ã‚· 2',
      rating: 7.7,
      releaseYear: 2025,
      genres: ['Adventure', 'Comedy', 'Fantasy'],
      description:
          'Mukouda bersama Fel, Sui, dan Dora-chan melanjutkan perjalanan kuliner dan petualangan baru ke kota serta dungeon baru.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx170577-ocYSFAcry7ty.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/170577-vhMpMZGyxdFg.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/170577-vhMpMZGyxdFg.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 170577,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '98444',
      title: 'Yuru Camp (Laid-Back Camp)',
      japaneseTitle: 'ã‚†ã‚‹ã‚­ãƒ£ãƒ³â–³',
      rating: 8.1,
      releaseYear: 2018,
      genres: ['Comedy', 'Slice of Life'],
      description:
          'Rin Shima gemar berkemah sendirian di sekitar Gunung Fuji hingga bertemu Nadeshiko yang ceria dan mulai menikmati berkemah bersama.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx98444-Vzysp1EsrzgD.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/98444-FpH9lzLiafe9.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/98444-FpH9lzLiafe9.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 98444,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '104459',
      title: 'Yuru Camp Season 2 (Laid-Back Camp)',
      japaneseTitle: 'ã‚†ã‚‹ã‚­ãƒ£ãƒ³â–³ SEASON 2',
      rating: 8.4,
      releaseYear: 2021,
      genres: ['Comedy', 'Slice of Life'],
      description:
          'Nadeshiko, Rin, dan anggota Klub Aktivitas Luar Ruangan melanjutkan perjalanan berkemah musim dingin menuju Izu.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx104459-pywEKGQON613.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/104459-5SsUaCzOb3HC.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/104459-5SsUaCzOb3HC.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 104459,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '155908',
      title: 'Yuru Camp Season 3 (Laid-Back Camp)',
      japaneseTitle: 'ã‚†ã‚‹ã‚­ãƒ£ãƒ³â–³ SEASON 3',
      rating: 8.0,
      releaseYear: 2024,
      genres: ['Comedy', 'Slice of Life'],
      description:
          'Rin, Nadeshiko, dan teman-temannya menjelajahi lembah Oigawa serta merencanakan petualangan berkemah baru dengan teman baru.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx155908-2ZOxqbagDxNv.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/155908-K8ZgYWWJj3P4.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/155908-K8ZgYWWJj3P4.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 155908,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '17549',
      title: 'Non Non Biyori',
      japaneseTitle: 'ã®ã‚“ã®ã‚“ã³ã‚ˆã‚Š',
      rating: 7.8,
      releaseYear: 2013,
      genres: ['Slice of Life'],
      description:
          'Hotaru Ichijou pindah dari Tokyo ke desa terpencil Asahigaoka dan menjalani keseharian santai bersama Renge, Natsumi, dan Komari.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx17549-ROdV36u4nWkU.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/17549-J7bDkafpjQ0D.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/17549-J7bDkafpjQ0D.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 17549,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '20694',
      title: 'Non Non Biyori: Repeat (Season 2)',
      japaneseTitle: 'ã®ã‚“ã®ã‚“ã³ã‚ˆã‚Š ã‚Šã´ãƒ¼ã¨',
      rating: 8.1,
      releaseYear: 2015,
      genres: ['Comedy', 'Slice of Life'],
      description:
          'Kisah keseharian hangat di pedesaan Asahigaoka berlanjut dengan musim semi baru bagi Renge dan teman-temannya.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20694-Brxd5Unqa5fP.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20694-LDqiSEBXz784.png',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20694-LDqiSEBXz784.png',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 20694,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '109403',
      title: 'Non Non Biyori: Nonstop (Season 3)',
      japaneseTitle: 'ã®ã‚“ã®ã‚“ã³ã‚ˆã‚Š ã®ã‚“ã™ã¨ã£ã·',
      rating: 8.3,
      releaseYear: 2021,
      genres: ['Comedy', 'Slice of Life'],
      description:
          'Petualangan santai di Desa Asahigaoka kembali hadir dengan tawa, persahabatan, dan kenangan masa kecil yang tak terlupakan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx109403-g6QqMkqV1ayu.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/109403-sitiskO3Ewzj.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/109403-sitiskO3Ewzj.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 109403,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '20722',
      title: 'Barakamon',
      japaneseTitle: 'ã°ã‚‰ã‹ã‚‚ã‚“',
      rating: 8.2,
      releaseYear: 2014,
      genres: ['Slice of Life'],
      description:
          'Kaligrafer muda Seishuu Handa diasingkan ke Pulau Goto untuk menenangkan diri dan menemukan inspirasi baru lewat tingkah polos Naru dan warga desa.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20722-2KAeq72E95dr.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20722-vjD7BMct1l1n.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20722-vjD7BMct1l1n.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 20722,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '4081',
      title: 'Natsume Yuujinchou (Natsume\'s Book of Friends Season 1)',
      japaneseTitle: 'å¤ç›®å‹äººå¸³',
      rating: 8.0,
      releaseYear: 2008,
      genres: ['Drama', 'Fantasy', 'Slice of Life', 'Supernatural'],
      description:
          'Takashi Natsume yang bisa melihat youkai mewarisi Buku Sahabat dari neneknya dan mulai mengembalikan nama para roh bersama Nyanko-sensei.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx4081-xi08naD69tjr.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/4081-dbeE4uMExtgc.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/4081-dbeE4uMExtgc.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 4081,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '5300',
      title: 'Zoku Natsume Yuujinchou (Season 2)',
      japaneseTitle: 'ç¶š å¤ç›®å‹äººå¸³',
      rating: 8.3,
      releaseYear: 2009,
      genres: ['Drama', 'Fantasy', 'Slice of Life', 'Supernatural'],
      description:
          'Natsume terus mengembalikan nama para youkai sambil menjalin persahabatan baru dengan manusia maupun roh.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx5300-t9N4PoOkPAdS.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/5300-sEIrQMgijOo7.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/5300-sEIrQMgijOo7.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 5300,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '10379',
      title: 'Natsume Yuujinchou San (Season 3)',
      japaneseTitle: 'å¤ç›®å‹äººå¸³ å‚',
      rating: 8.4,
      releaseYear: 2011,
      genres: ['Drama', 'Fantasy', 'Slice of Life', 'Supernatural'],
      description:
          'Di musim ketiga, Natsume belajar lebih banyak tentang masa lalu Reiko serta ikatan hangat dengan keluarga Fujiwara.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx10379-lS2Mk6lX4lZr.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/10379-QrQ5hQCZzdN1.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/10379-QrQ5hQCZzdN1.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 10379,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '11665',
      title: 'Natsume Yuujinchou Shi (Season 4)',
      japaneseTitle: 'å¤ç›®å‹äººå¸³ è‚†',
      rating: 8.5,
      releaseYear: 2012,
      genres: ['Drama', 'Fantasy', 'Slice of Life', 'Supernatural'],
      description:
          'Natsume menghadapi kelompok pengusir roh Matoba sekaligus menelusuri kenangan masa kecilnya.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx11665-nfbt94cwKySE.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/11665-JYylw0x1Qi1H.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/11665-JYylw0x1Qi1H.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 11665,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '21710',
      title: 'Natsume Yuujinchou Go (Season 5)',
      japaneseTitle: 'å¤ç›®å‹äººå¸³ ä¼',
      rating: 8.4,
      releaseYear: 2016,
      genres: ['Drama', 'Fantasy', 'Slice of Life', 'Supernatural'],
      description:
          'Kisah pertemuan Natsume dengan berbagai youkai dan rahasia keluarga pengusir roh terus berlanjut.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21710-Y20fKQviC3hL.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21710-t9uyLEVqcBXJ.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21710-t9uyLEVqcBXJ.jpg',
      episodeInfo: 'SUB Â· 11 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 21710,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '97983',
      title: 'Natsume Yuujinchou Roku (Season 6)',
      japaneseTitle: 'å¤ç›®å‹äººå¸³ é™¸',
      rating: 8.5,
      releaseYear: 2017,
      genres: ['Drama', 'Fantasy', 'Slice of Life', 'Supernatural'],
      description:
          'Natsume berusaha melindungi kehidupan damainya sambil membantu para roh menemukan ketenangan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx97983-Uqn04SR6hVW9.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/97983-gnWWi3k6xstM.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/97983-gnWWi3k6xstM.jpg',
      episodeInfo: 'SUB Â· 11 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 97983,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '166611',
      title: 'Natsume Yuujinchou Shichi (Season 7)',
      japaneseTitle: 'å¤ç›®å‹äººå¸³ æ¼†',
      rating: 8.4,
      releaseYear: 2024,
      genres: ['Drama', 'Fantasy', 'Slice of Life', 'Supernatural'],
      description:
          'Musim ketujuh petualangan Takashi Natsume dan Nyanko-sensei bersama Buku Sahabat.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx166611-MXGsOlPv2IKj.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/166611-xCBiQMGZMBhI.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/166611-xCBiQMGZMBhI.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 166611,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '457',
      title: 'Mushishi (Season 1)',
      japaneseTitle: 'èŸ²å¸«',
      rating: 8.5,
      releaseYear: 2005,
      genres: [
        'Adventure',
        'Fantasy',
        'Mystery',
        'Psychological',
        'Slice of Life',
        'Supernatural'
      ],
      description:
          'Ginko berkelana meneliti makhluk primitif bernama Mushi dan membantu manusia yang terkena dampak fenomena misterius mereka.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx457-l6cTtNgI9Bi6.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/n457-sWOJfqYC7s2I.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/n457-sWOJfqYC7s2I.jpg',
      episodeInfo: 'SUB Â· 26 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 457,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '20595',
      title: 'Mushishi Zoku Shou (Season 2)',
      japaneseTitle: 'èŸ²å¸« ç¶šç« ',
      rating: 8.6,
      releaseYear: 2014,
      genres: [
        'Adventure',
        'Fantasy',
        'Mystery',
        'Psychological',
        'Slice of Life',
        'Supernatural'
      ],
      description:
          'Perjalanan sunyi Ginko dalam menyelidiki Mushi dan hubungan rapuh antara alam dan manusia berlanjut.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20595-HcUeaAnvaUhM.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/n20595-y2Snh07wJ00v.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/n20595-y2Snh07wJ00v.jpg',
      episodeInfo: 'SUB Â· 10 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 20595,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '20751',
      title: 'Mushishi Zoku Shou 2 (Season 2 Part 2)',
      japaneseTitle: 'èŸ²å¸« ç¶šç«  å¾ŒåŠ',
      rating: 8.6,
      releaseYear: 2014,
      genres: [
        'Adventure',
        'Fantasy',
        'Mystery',
        'Psychological',
        'Slice of Life',
        'Supernatural'
      ],
      description:
          'Bagian kedua Mushishi Zoku Shou yang menghadirkan kisah-kisah kontemplatif Ginko bersama Mushi.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20751-O3XJ9u30y7Qj.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/n20751-ipj6JyHGCuol.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/n20751-ipj6JyHGCuol.jpg',
      episodeInfo: 'SUB Â· 10 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 20751,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '130003',
      title: 'Bocchi the Rock!',
      japaneseTitle: 'ã¼ã£ã¡ãƒ»ã–ãƒ»ã‚ã£ãï¼',
      rating: 8.7,
      releaseYear: 2022,
      genres: ['Comedy', 'Music', 'Slice of Life'],
      description:
          'Hitori Gotou yang sangat pemalu bermimpi tampil di band hingga akhirnya diajak Nijika Ijichi bergabung dengan Kessoku Band.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx130003-HTDmeL4RGeJ4.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/130003-5F90a7BtsPQN.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/130003-5F90a7BtsPQN.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 130003,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '5680',
      title: 'K-ON! (Season 1)',
      japaneseTitle: 'ã‘ã„ãŠã‚“ï¼',
      rating: 7.8,
      releaseYear: 2009,
      genres: ['Comedy', 'Music', 'Slice of Life'],
      description:
          'Yui Hirasawa bergabung dengan Klub Musik Ringan yang hampir bubar bersama Mio, Ritsu, dan Tsumugi.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx5680-r3AI3Cwfv0Aq.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/5680-Mc9n4eFI4i0Y.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/5680-Mc9n4eFI4i0Y.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 5680,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '7791',
      title: 'K-ON!! (Season 2)',
      japaneseTitle: 'ã‘ã„ãŠã‚“!!',
      rating: 8.2,
      releaseYear: 2010,
      genres: ['Comedy', 'Music', 'Slice of Life'],
      description:
          'Memasuki tahun terakhir SMA, Houkago Tea Time bersama Azusa menikmati waktu minum teh, latihan musik, dan persiapan festival sekolah.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx7791-4tnomla2mMDp.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/7791-XUCEPg0lbD1K.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/7791-XUCEPg0lbD1K.jpg',
      episodeInfo: 'SUB Â· 26 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 7791,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '21284',
      title: 'Flying Witch',
      japaneseTitle: 'ãµã‚‰ã„ã‚“ãã†ãƒã£ã¡',
      rating: 7.3,
      releaseYear: 2016,
      genres: ['Slice of Life', 'Supernatural'],
      description:
          'Penyihir muda Makoto Kowata pindah ke pedesaan Aomori untuk berlatih sihir sambil menikmati kehidupan tenang bersama sepupunya.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21284-vQcCLIWt1o5O.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21284-zGFiawIXPmE8.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21284-zGFiawIXPmE8.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 21284,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '106286',
      title: 'Tenki no Ko (Weathering With You)',
      japaneseTitle: 'å¤©æ°—ã®å­',
      rating: 8.1,
      releaseYear: 2019,
      genres: ['Drama', 'Romance', 'Slice of Life', 'Supernatural'],
      description:
          'Hodaka Morishima yang kabur ke Tokyo bertemu Hina Amano, gadis misterius yang memiliki kemampuan mengendalikan cuaca hujan menjadi cerah.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx106286-5COcpd0J9VbL.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/106286-3oKwiwjd7Wkm.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/106286-3oKwiwjd7Wkm.jpg',
      episodeInfo: 'SUB Â· MOVIE',
      statusLabel: 'Tamat',
      aniListId: 106286,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '170019',
      title:
          'Otonari no Tenshi-sama Season 2 (The Angel Next Door Spoils Me Rotten)',
      japaneseTitle:
          'ãŠéš£ã®å¤©ä½¿æ§˜ã«ã„ã¤ã®é–“ã«ã‹é§„ç›®äººé–“ã«ã•ã‚Œã¦ã„ãŸä»¶ ç¬¬2æœŸ',
      rating: 7.2,
      releaseYear: 2026,
      genres: ['Romance', 'Slice of Life'],
      description:
          'Hubungan Amane Fujimiya dan Mahiru Shiina semakin erat setelah resmi berpacaran, menjalani liburan musim panas hingga festival sekolah bersama.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx170019-djbN0b934MhE.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/170019-A0w3tt6rat1N.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/170019-A0w3tt6rat1N.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 170019,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '103871',
      title: 'Zombie Land Saga',
      japaneseTitle: 'ã‚¾ãƒ³ãƒ“ãƒ©ãƒ³ãƒ‰ã‚µã‚¬',
      rating: 7.4,
      releaseYear: 2018,
      genres: ['Comedy', 'Music', 'Supernatural'],
      description:
          'Sakura Minamoto bangkit sebagai zombie dan direkrut produser eksentrik Kotaro Tatsumi untuk membentuk grup idol Franchouchou demi menyelamatkan Prefektur Saga.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx103871-KEWbn3fkz499.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/n103871-yXAOJi8trgxh.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/n103871-yXAOJi8trgxh.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 103871,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '110733',
      title: 'Zombie Land Saga: Revenge (Season 2)',
      japaneseTitle: 'ã‚¾ãƒ³ãƒ“ãƒ©ãƒ³ãƒ‰ã‚µã‚¬ ãƒªãƒ™ãƒ³ã‚¸',
      rating: 7.9,
      releaseYear: 2021,
      genres: ['Comedy', 'Music', 'Supernatural'],
      description:
          'Setelah konser gagal dan terbelit utang, anggota Franchouchou bekerja paruh waktu sambil berjuang memulihkan nama baik mereka.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx110733-mv2p0VBBD3jz.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/110733-FgQO1ztGrGgQ.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/110733-FgQO1ztGrGgQ.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 110733,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '158927',
      title: 'SPY x FAMILY Season 2',
      japaneseTitle: 'SPYÃ—FAMILY Season 2',
      rating: 8.0,
      releaseYear: 2023,
      genres: ['Action', 'Comedy', 'Slice of Life', 'Supernatural'],
      description:
          'Keluarga palsu Loid, Yor, dan Anya Forger melanjutkan misi rahasia Operasi Strix termasuk petualangan di kapal pesiar mewah.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/b158927-lfO85WVguYgc.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/158927-zXtbXUO5iKzX.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/158927-zXtbXUO5iKzX.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 158927,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '177937',
      title: 'SPY x FAMILY Season 3',
      japaneseTitle: 'SPYÃ—FAMILY Season 3',
      rating: 8.2,
      releaseYear: 2025,
      genres: ['Action', 'Comedy', 'Slice of Life', 'Supernatural'],
      description:
          'Musim ketiga SPY x FAMILY mengisahkan masa lalu Twilight serta tantangan baru Anya di Akademi Eden.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx177937-Tzgg6rAdhCoH.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/177937-jty4x7qBWG5n.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/177937-jty4x7qBWG5n.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 177937,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '152681',
      title: 'Gimai Seikatsu (Days with My Stepsister)',
      japaneseTitle: 'ç¾©å¦¹ç”Ÿæ´»',
      rating: 7.2,
      releaseYear: 2024,
      genres: ['Romance', 'Slice of Life'],
      description:
          'Yuuta Asamura dan Saki Ayase tiba-tiba menjadi saudara tiri dan perlahan membangun hubungan yang penuh rasa hormat dan kehangatan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx152681-xtQiVOYDhr3p.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/152681-kSi8NNobm6QB.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/152681-kSi8NNobm6QB.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 152681,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '20997',
      title: 'Charlotte',
      japaneseTitle: 'Charlotte',
      rating: 7.5,
      releaseYear: 2015,
      genres: ['Comedy', 'Drama', 'Romance', 'Sci-Fi', 'Supernatural'],
      description:
          'Yuu Otosaka yang diam-diam memakai kekuatan super untuk menyontek direkrut oleh Nao Tomori ke Akademi Hoshinoumi untuk melindungi para pemilik kemampuan khusus.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20997-axVYrsIfjtYJ.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20997-nE9VyUa08vS0.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20997-nE9VyUa08vS0.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 20997,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '151801',
      title: 'MASHLE: MAGIC AND MUSCLES',
      japaneseTitle: 'ãƒžãƒƒã‚·ãƒ¥ãƒ«-MASHLE-',
      rating: 7.6,
      releaseYear: 2023,
      genres: ['Action', 'Comedy', 'Fantasy'],
      description:
          'Di dunia tempat sihir adalah segalanya, Mash Burnedead yang tidak bisa menggunakan sihir mengandalkan kekuatan otot luar biasa untuk bertahan di akademi sihir.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx151801-XxVf22Le6C8o.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/151801-zBFaJMIJFWfS.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/151801-zBFaJMIJFWfS.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 151801,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '166610',
      title: 'MASHLE: MAGIC AND MUSCLES Season 2',
      japaneseTitle: 'ãƒžãƒƒã‚·ãƒ¥ãƒ«-MASHLE- ç¥žè¦šè€…å€™è£œé¸æŠœè©¦é¨“ç·¨',
      rating: 7.8,
      releaseYear: 2024,
      genres: ['Action', 'Comedy', 'Fantasy'],
      description:
          'Mash mengikuti ujian seleksi Divine Visionary sembari menghadapi ancaman organisasi Innocent Zero.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx166610-S5q7V2v5zdDK.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/166610-2gA4Vv20MVhv.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/166610-2gA4Vv20MVhv.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 166610,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '20994',
      title: 'GATE: Jieitai Kanochi nite, Kaku Tatakaeri',
      japaneseTitle: 'GATE è‡ªè¡›éšŠ å½¼ã®åœ°ã«ã¦ã€æ–¯ãæˆ¦ãˆã‚Š',
      rating: 7.4,
      releaseYear: 2015,
      genres: ['Action', 'Adventure', 'Fantasy'],
      description:
          'Gerbang misterius muncul di Ginza dan menghubungkan Tokyo dengan dunia fantasi, mendorong Youji Itami bersama JSDF menjelajahi wilayah di baliknya.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20994-pSDk4I58jAK5.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20994-9Vy4mDOFYT7O.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20994-9Vy4mDOFYT7O.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 20994,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '21364',
      title: 'GATE: Jieitai Kanochi nite, Kaku Tatakaeri Part 2',
      japaneseTitle:
          'GATE è‡ªè¡›éšŠ å½¼ã®åœ°ã«ã¦ã€æ–¯ãæˆ¦ãˆã‚Š ç¬¬2ã‚¯ãƒ¼ãƒ«',
      rating: 7.5,
      releaseYear: 2016,
      genres: ['Action', 'Adventure', 'Fantasy'],
      description:
          'Konflik politik dan pertempuran melawan Naga Api di Wilayah Khusus semakin memanas bagi pasukan Youji Itami.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21364-6ikYd5J46dt0.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21364-e2myFtThuuVC.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21364-e2myFtThuuVC.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 21364,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '14131',
      title: 'Girls und Panzer',
      japaneseTitle: 'ã‚¬ãƒ¼ãƒ«ã‚ºï¼†ãƒ‘ãƒ³ãƒ„ã‚¡ãƒ¼',
      rating: 7.4,
      releaseYear: 2012,
      genres: ['Action', 'Comedy', 'Sports'],
      description:
          'Miho Nishizumi bergabung dengan tim Sensha-do Akademi Ooarai demi menyelamatkan sekolahnya melalui turnamen taktik tank nasional.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx14131-EP12xXteLTiF.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/14131-hF210i7NqX0k.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/14131-hF210i7NqX0k.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 14131,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '185116',
      title: 'Gnosia',
      japaneseTitle: 'ã‚°ãƒŽãƒ¼ã‚·ã‚¢',
      rating: 7.7,
      releaseYear: 2025,
      genres: ['Drama', 'Mystery', 'Sci-Fi', 'Thriller'],
      description:
          'Terjebak dalam putaran waktu di pesawat luar angkasa yang terancam penyusup Gnosia, Yuri harus mengungkap siapa pengkhianat di antara kru.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx185116-DIFRjiMgz1IS.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/185116-eQ55D57Wj1oJ.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/185116-eQ55D57Wj1oJ.jpg',
      episodeInfo: 'SUB Â· 21 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 185116,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '181444',
      title:
          'Kaoru Hana wa Rin to Saku (The Fragrant Flower Blooms With Dignity)',
      japaneseTitle: 'è–«ã‚‹èŠ±ã¯å‡›ã¨å’²ã',
      rating: 8.4,
      releaseYear: 2025,
      genres: ['Comedy', 'Drama', 'Romance'],
      description:
          'Rintarou Tsumugi dari SMA Chidori bertemu Kaoruko Waguri dari akademi elit Kikyo di toko kue keluarganya, memulai kisah cinta melampaui batas kedua sekolah.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx181444-Ut9DDUZdfHwg.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/181444-SBhwJNPxjHrr.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/181444-SBhwJNPxjHrr.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 181444,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '163270',
      title: 'WIND BREAKER (Season 1)',
      japaneseTitle: 'WIND BREAKER',
      rating: 7.7,
      releaseYear: 2024,
      genres: ['Action', 'Comedy', 'Drama'],
      description:
          'Haruka Sakura pindah ke SMA Furin untuk menjadi petarung terkuat, namun menemukan bahwa para murid di sana adalah pelindung kota.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx163270-wboZJp0ybwVK.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/163270-fcjrqp3iKWdb.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/163270-fcjrqp3iKWdb.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 163270,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '178680',
      title: 'WIND BREAKER Season 2',
      japaneseTitle: 'WIND BREAKER Season 2',
      rating: 7.7,
      releaseYear: 2025,
      genres: ['Action', 'Comedy', 'Drama'],
      description:
          'Haruka Sakura bersama kelas 1-1 SMA Furin menghadapi geng berbahaya KEEL dan konflik baru di kota Makochi.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx178680-nIAhCizY46ZU.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/178680-9HupCDo647QU.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/178680-9HupCDo647QU.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 178680,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '196187',
      title:
          'Super no Ura de Yani Suu Futari (Smoking Behind the Supermarket with You)',
      japaneseTitle: 'ã‚¹ãƒ¼ãƒ‘ãƒ¼ã®è£ã§ãƒ¤ãƒ‹å¸ã†ãµãŸã‚Š',
      rating: 8.1,
      releaseYear: 2026,
      genres: ['Comedy', 'Romance', 'Slice of Life'],
      description:
          'Sasaki yang kelelahan bekerja menemukan ketenangan lewat senyum kasir supermarket Yamada dan obrolan santai bersama Tayama di area merokok belakang toko.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx196187-0dgFi2CPp3xn.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/196187-Z9dV6uotmKjM.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/196187-Z9dV6uotmKjM.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 196187,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '166699',
      title:
          'OKITSURA (Okinawa de Suki ni Natta Ko ga Hougen Sugite Tsura Sugiru)',
      japaneseTitle:
          'æ²–ç¸„ã§å¥½ãã«ãªã£ãŸå­ãŒæ–¹è¨€ã™ãŽã¦ãƒ„ãƒ©ã™ãŽã‚‹',
      rating: 6.9,
      releaseYear: 2025,
      genres: ['Comedy', 'Romance'],
      description:
          'Teruaki Nakamura pindah ke Okinawa dan jatuh cinta pada Hina, namun ia kesulitan memahami dialek Okinawa hingga dibantu oleh Kana Higa.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx166699-k5hIccoA5XSW.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/166699-VIqDjIhTXkk0.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/166699-VIqDjIhTXkk0.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 166699,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '136934',
      title: 'Mamahaha no Tsurego ga Motokano datta',
      japaneseTitle: 'ç¶™æ¯ã®é€£ã‚Œå­ãŒå…ƒã‚«ãƒŽã ã£ãŸ',
      rating: 6.6,
      releaseYear: 2022,
      genres: ['Comedy', 'Romance'],
      description:
          'Mizuto dan Yume yang baru saja putus di SMP mendadak menjadi saudara tiri saat orang tua mereka menikah lagi.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx136934-BXmmENtggiHr.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/136934-ZMF9QrRuRbPT.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/136934-ZMF9QrRuRbPT.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 136934,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '105074',
      title: 'Tejina Senpai (Magical Sempai)',
      japaneseTitle: 'æ‰‹å“å…ˆè¼©',
      rating: 6.0,
      releaseYear: 2019,
      genres: ['Comedy', 'Ecchi', 'Slice of Life'],
      description:
          'Seorang siswa bergabung dengan Klub Sulap dan mendapati seniornya yang cantik selalu gagal melakukan trik sulap karena demam panggung.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx105074-flcJxKWZ5IZz.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/105074-YNIq1KPPJbNe.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/105074-YNIq1KPPJbNe.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 105074,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '105989',
      title: 'Midara na Ao-chan wa Benkyou ga Dekinai (Ao-chan Can\'t Study!)',
      japaneseTitle: 'æ·«ã‚‰ãªé’ã¡ã‚ƒã‚“ã¯å‹‰å¼·ãŒã§ããªã„',
      rating: 6.4,
      releaseYear: 2019,
      genres: ['Comedy', 'Ecchi', 'Romance'],
      description:
          'Ao Horie berusaha fokus belajar demi masuk universitas elit, namun usahanya terganggu oleh teman sekelasnya Kijima dan ayah penulis erotisnya.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx105989-Jooq6bqkeeiP.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/105989-t9vIfvSf8TkI.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/105989-t9vIfvSf8TkI.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 105989,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '179965',
      title: 'Haite Kudasai, Takamine-san (Please Put Them On, Takamine-san)',
      japaneseTitle: 'å±¥ã„ã¦ãã ã•ã„ã€é·¹å³°ã•ã‚“',
      rating: 5.8,
      releaseYear: 2025,
      genres: ['Comedy', 'Ecchi', 'Romance', 'Slice of Life'],
      description:
          'Koushi Shirota mengetahui rahasia ketua OSIS Takane Takamine yang bisa memutar balik waktu dan terpaksa menjadi asisten pribadinya.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx179965-EwqzG3xSyxwc.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx179965-EwqzG3xSyxwc.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx179965-EwqzG3xSyxwc.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 179965,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '178462',
      title: 'Class no Daikirai na Joshi to Kekkon Suru Koto ni Natta.',
      japaneseTitle:
          'ã‚¯ãƒ©ã‚¹ã®å¤§å«Œã„ãªå¥³å­ã¨çµå©šã™ã‚‹ã“ã¨ã«ãªã£ãŸã€‚',
      rating: 6.7,
      releaseYear: 2025,
      genres: ['Comedy', 'Romance'],
      description:
          'Saito Houjou terpaksa menikah dengan teman sekelas yang paling ia benci, Akane Sakuramori, demi mewarisi perusahaan kakeknya.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx178462-YW6BgSGGP4az.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/178462-Ez3ZwJx9szLY.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/178462-Ez3ZwJx9szLY.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 178462,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '141949',
      title:
          'Fuufu Ijou, Koibito Miman. (More than a Married Couple, but Not Lovers.)',
      japaneseTitle: 'å¤«å©¦ä»¥ä¸Šã€æ‹äººæœªæº€ã€‚',
      rating: 7.6,
      releaseYear: 2022,
      genres: ['Comedy', 'Drama', 'Ecchi', 'Romance'],
      description:
          'Jirou Yakuin dipasangkan dengan gyaru populer Akari Watanabe dalam program praktik pernikahan sekolah demi mendapat izin bertukar pasangan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx141949-tViCIRHPZAyG.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/141949-37BoBF129jLT.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/141949-37BoBF129jLT.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 141949,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '20668',
      title: 'Gekkan Shoujo Nozaki-kun (Monthly Girls\' Nozaki-kun)',
      japaneseTitle: 'æœˆåˆŠå°‘å¥³é‡Žå´Žãã‚“',
      rating: 7.6,
      releaseYear: 2014,
      genres: ['Comedy', 'Romance', 'Slice of Life'],
      description:
          'Chiyo Sakura yang menyatakan cinta kepada Umetarou Nozaki justru direkrut menjadi asisten untuk manga shoujo yang diam-diam ia gambar.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20668-6UslJY5NDYNh.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20668-hmoK9pH09pWT.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20668-hmoK9pH09pWT.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 20668,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '97766',
      title: 'Gamers!',
      japaneseTitle: 'ã‚²ãƒ¼ãƒžãƒ¼ã‚ºï¼',
      rating: 6.5,
      releaseYear: 2017,
      genres: ['Comedy', 'Drama', 'Romance', 'Slice of Life'],
      description:
          'Keita Amano yang gemar bermain game diajak idola sekolah Karen Tendou masuk klub game, memicu rangkaian kesalahpahaman cinta yang kocak.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx97766-AKr0m3uHkKyW.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/97766-lgzaojRYIWSR.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/97766-lgzaojRYIWSR.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 97766,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '168138',
      title: 'Jii-san Baa-san Wakagaeru (Grandpa and Grandma Turn Young Again)',
      japaneseTitle: 'ã˜ã„ã•ã‚“ã°ã‚ã•ã‚“è‹¥è¿”ã‚‹',
      rating: 7.1,
      releaseYear: 2024,
      genres: ['Comedy', 'Fantasy', 'Romance', 'Slice of Life'],
      description:
          'Sepasang kakek-nenek petani apel di Aomori tiba-tiba kembali muda setelah memakan apel misterius dan menikmati masa muda kedua mereka.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx168138-jgMSP1rDkJhs.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/168138-eOsNTWgeiHH7.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/168138-eOsNTWgeiHH7.jpg',
      episodeInfo: 'SUB Â· 11 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 168138,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '187940',
      title: 'Kao ni Denai Kashiwada-san to Kao ni Deru Oota-kun',
      japaneseTitle: 'é¡”ã«å‡ºãªã„æŸç”°ã•ã‚“ã¨é¡”ã«å‡ºã‚‹å¤ªç”°å›',
      rating: 6.9,
      releaseYear: 2025,
      genres: ['Comedy', 'Romance', 'Slice of Life'],
      description:
          'Oota yang sangat ekspresif selalu gagal membuat Kashiwada yang berwajah datar terkejut, padahal keduanya diam-diam saling memperhatikan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx187940-3ugUhO9h0luh.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/187940-BufBLkl64XYB.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/187940-BufBLkl64XYB.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 187940,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '165855',
      title: 'Hananoi-kun to Koi no Yamai (A Condition Called Love)',
      japaneseTitle: 'èŠ±é‡Žäº•ãã‚“ã¨æ‹ã®ç—…',
      rating: 6.6,
      releaseYear: 2024,
      genres: ['Drama', 'Romance'],
      description:
          'Hotaru Hinase yang belum pernah merasakan cinta diajak berkencan percobaan oleh Saki Hananoi yang sangat posesif dan tulus mencintainya.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx165855-uJ0Hq5EFUlz8.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/165855-ay6PFZVPIivw.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/165855-ay6PFZVPIivw.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 165855,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '165790',
      title: 'Kekkon Suru tte, Hontou desu ka (365 Days to the Wedding)',
      japaneseTitle: 'çµå©šã™ã‚‹ã£ã¦ã€æœ¬å½“ã§ã™ã‹',
      rating: 7.0,
      releaseYear: 2024,
      genres: ['Romance', 'Slice of Life'],
      description:
          'Takuya dan Rika yang sama-sama pemalu berpura-pura akan menikah agar tidak dipindahtugaskan ke cabang Siberia.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx165790-OwIZI9ArGR4Q.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/165790-Ght1ChketFbS.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/165790-Ght1ChketFbS.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 165790,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '169927',
      title: 'One Room, Hi Atari Futsuu, Tenshi Tsuki.',
      japaneseTitle: 'ãƒ¯ãƒ³ãƒ«ãƒ¼ãƒ ã€æ—¥å½“ãŸã‚Šæ™®é€šã€å¤©ä½¿ã¤ãã€‚',
      rating: 6.9,
      releaseYear: 2024,
      genres: ['Comedy', 'Romance', 'Slice of Life', 'Supernatural'],
      description:
          'Shintarou Tokumitsu yang tinggal sendiri di apartemen kecil kedatangan seorang malaikat baik hati bernama Towa.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx169927-3FwBuKn4x5LL.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/169927-Z42R2hk0LvjJ.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/169927-Z42R2hk0LvjJ.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 169927,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '148969',
      title: 'Kubo-san wa Mob wo Yurusanai (Kubo Won\'t Let Me Be Invisible)',
      japaneseTitle: 'ä¹…ä¿ã•ã‚“ã¯åƒ•ã‚’è¨±ã•ãªã„',
      rating: 7.4,
      releaseYear: 2023,
      genres: ['Comedy', 'Romance', 'Slice of Life'],
      description:
          'Junta Shiraishi yang nyaris tidak terlihat oleh teman-temannya selalu digoda dan diperhatikan oleh gadis populer Nagisa Kubo.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx148969-3vPgXpMpQvba.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/148969-Ss5qOkasNcnG.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/148969-Ss5qOkasNcnG.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 148969,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '98385',
      title: 'Koi wa Ameagari no You ni (After the Rain)',
      japaneseTitle: 'æ‹ã¯é›¨ä¸ŠãŒã‚Šã®ã‚ˆã†ã«',
      rating: 7.3,
      releaseYear: 2018,
      genres: ['Drama', 'Romance', 'Slice of Life'],
      description:
          'Akira Tachibana, mantan pelari trek yang cedera, diam-diam jatuh cinta kepada manajer restoran tempatnya bekerja paruh waktu, Masami Kondou.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx98385-GYmOoxtwWVhz.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/n98385-fyGWkx3FbZSh.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/n98385-fyGWkx3FbZSh.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 98385,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '171457',
      title: 'Make Heroine ga Oosugiru! (Makeine: Too Many Losing Heroines!)',
      japaneseTitle: 'è² ã‘ãƒ’ãƒ­ã‚¤ãƒ³ãŒå¤šã™ãŽã‚‹ï¼',
      rating: 8.0,
      releaseYear: 2024,
      genres: ['Comedy', 'Romance', 'Slice of Life'],
      description:
          'Kazuhiko Nukumizu tanpa sengaja terlibat dengan para gadis yang cintanya ditolak dan bergabung bersama mereka di klub sastra.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx171457-nmMIk0gNiWsm.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/171457-VBH6gmvCKHwV.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/171457-VBH6gmvCKHwV.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 171457,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '174802',
      title: 'Shiunji-ke no Kodomotachi (The Shiunji Family Children)',
      japaneseTitle: 'ç´«é›²å¯ºå®¶ã®å­ä¾›ãŸã¡',
      rating: 6.9,
      releaseYear: 2025,
      genres: ['Comedy', 'Romance'],
      description:
          'Arata Shiunji mengetahui bahwa dirinya dan keenam saudarinya ternyata bukan saudara kandung, mengubah dinamika keluarga mereka.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx174802-ILahIZlNWN3R.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/174802-Fuvjhv3vKyOR.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/174802-Fuvjhv3vKyOR.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 174802,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '21311',
      title: 'Bungou Stray Dogs',
      japaneseTitle: 'æ–‡è±ªã‚¹ãƒˆãƒ¬ã‚¤ãƒ‰ãƒƒã‚°ã‚¹',
      rating: 7.7,
      releaseYear: 2016,
      genres: ['Action', 'Comedy', 'Mystery', 'Supernatural'],
      description:
          'Atsushi Nakajima yang diusir dari panti asuhan bergabung dengan Agensi Detektif Bersenjata untuk menangani kasus-kasus supranatural di Yokohama.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21311-hAXyT8Yoh6G9.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21311-oVJYXoU38Lm5.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21311-oVJYXoU38Lm5.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 21311,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '21679',
      title: 'Bungou Stray Dogs 2nd Season',
      japaneseTitle: 'æ–‡è±ªã‚¹ãƒˆãƒ¬ã‚¤ãƒ‰ãƒƒã‚°ã‚¹ ç¬¬2ã‚·ãƒ¼ã‚ºãƒ³',
      rating: 8.1,
      releaseYear: 2016,
      genres: ['Action', 'Comedy', 'Mystery', 'Supernatural'],
      description:
          'Konflik tiga arah pecah di Yokohama saat organisasi The Guild dari Amerika Serikat mengincar Agensi Detektif Bersenjata dan Port Mafia.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21679-9MKdz1A7YLV7.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21679-cOXDcrmMGXBy.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21679-cOXDcrmMGXBy.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 21679,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '103223',
      title: 'Bungou Stray Dogs 3rd Season',
      japaneseTitle: 'æ–‡è±ªã‚¹ãƒˆãƒ¬ã‚¤ãƒ‰ãƒƒã‚°ã‚¹ ç¬¬3ã‚·ãƒ¼ã‚ºãƒ³',
      rating: 8.1,
      releaseYear: 2019,
      genres: ['Action', 'Comedy', 'Mystery', 'Supernatural'],
      description:
          'Masa lalu Dazai dan Chuuya terungkap, sementara ancaman baru dari Fyodor Dostoevsky memicu perang antara agensi dan mafia.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx103223-bfdnnKWxE4YE.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/103223-noS5nsDOI1Qu.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/103223-noS5nsDOI1Qu.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 103223,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '141249',
      title: 'Bungou Stray Dogs 4th Season',
      japaneseTitle: 'æ–‡è±ªã‚¹ãƒˆãƒ¬ã‚¤ãƒ‰ãƒƒã‚°ã‚¹ ç¬¬4ã‚·ãƒ¼ã‚ºãƒ³',
      rating: 8.4,
      releaseYear: 2023,
      genres: ['Action', 'Comedy', 'Mystery', 'Supernatural'],
      description:
          'Agensi Detektif Bersenjata dijebak sebagai teroris oleh Decay of the Angel dan harus berjuang membersihkan nama mereka dari kejaran Hunting Dogs.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx141249-8tjavEDHmLoT.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/141249-ssUG44UgGOMK.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/141249-ssUG44UgGOMK.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 141249,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '163263',
      title: 'Bungou Stray Dogs 5th Season',
      japaneseTitle: 'æ–‡è±ªã‚¹ãƒˆãƒ¬ã‚¤ãƒ‰ãƒƒã‚°ã‚¹ ç¬¬5ã‚·ãƒ¼ã‚ºãƒ³',
      rating: 8.5,
      releaseYear: 2023,
      genres: ['Action', 'Comedy', 'Mystery', 'Supernatural'],
      description:
          'Pertarungan klimaks melawan Kamui dan Decay of the Angel berlanjut ketika nasib dunia berada di ujung tanduk.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx163263-uz881pFAyi7P.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/163263-h3BwSskB0qvB.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/163263-h3BwSskB0qvB.jpg',
      episodeInfo: 'SUB Â· 11 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 163263,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '21827',
      title: 'Violet Evergarden',
      japaneseTitle: 'ãƒ´ã‚¡ã‚¤ã‚ªãƒ¬ãƒƒãƒˆãƒ»ã‚¨ãƒ´ã‚¡ãƒ¼ã‚¬ãƒ¼ãƒ‡ãƒ³',
      rating: 8.5,
      releaseYear: 2018,
      genres: ['Drama', 'Fantasy', 'Slice of Life'],
      description:
          'Mantan prajurit Violet Evergarden bekerja sebagai Auto Memory Doll untuk memahami arti kata "aku mencintaimu" yang diucapkan Mayor Gilbert.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21827-ubzq619ZA2E9.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21827-ROucgYiiiSpR.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21827-ROucgYiiiSpR.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 21827,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '12189',
      title: 'Hyouka',
      japaneseTitle: 'æ°·è“',
      rating: 7.8,
      releaseYear: 2012,
      genres: ['Mystery', 'Romance', 'Slice of Life'],
      description:
          'Houtarou Oreki yang hemat energi terseret ke dalam klub sastra klasik dan memecahkan berbagai misteri sekolah bersama Eru Chitanda.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx12189-zj5AWUYO53Fv.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/12189-TG0peUcKFqur.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/12189-TG0peUcKFqur.jpg',
      episodeInfo: 'SUB Â· 22 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 12189,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '133965',
      title: 'Komi-san wa, Komyushou desu.',
      japaneseTitle: 'å¤è¦‹ã•ã‚“ã¯ã€ã‚³ãƒŸãƒ¥ç—‡ã§ã™ã€‚',
      rating: 7.6,
      releaseYear: 2021,
      genres: ['Comedy', 'Romance', 'Slice of Life'],
      description:
          'Shouko Komi yang sangat populer namun menderita gangguan komunikasi ekstrem bertekad mendapatkan seratus teman bersama Tadano.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx133965-9TZBS4m4yvED.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/133965-spTi0WE7jR0r.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/133965-spTi0WE7jR0r.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 133965,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '142984',
      title: 'Komi-san wa, Komyushou desu. 2',
      japaneseTitle: 'å¤è¦‹ã•ã‚“ã¯ã€ã‚³ãƒŸãƒ¥ç—‡ã§ã™ã€‚2',
      rating: 7.8,
      releaseYear: 2022,
      genres: ['Comedy', 'Romance', 'Slice of Life'],
      description:
          'Perjalanan Shouko Komi mendapatkan seratus teman berlanjut di semester baru dengan lebih banyak teman unik dan momen manis bersama Tadano.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx142984-nv2MWVWZ1yYH.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/142984-RwLgGjgBrCsF.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/142984-RwLgGjgBrCsF.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 142984,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '98034',
      title: 'Saiki Kusuo no Î¨-nan 2',
      japaneseTitle: 'æ–‰æœ¨æ¥ é›„ã®Î¨é›£ 2',
      rating: 8.3,
      releaseYear: 2018,
      genres: ['Comedy', 'Slice of Life', 'Supernatural'],
      description:
          'Kusuo Saiki sang esper serba bisa kembali harus menghadapi kelakuan ajaib teman-teman sekolahnya demi menjaga kehidupan damainya.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/nx98034-1eQ4F7SKxVas.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/98034-PiUB6liaekfW.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/98034-PiUB6liaekfW.jpg',
      episodeInfo: 'SUB Â· 24 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 98034,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '151970',
      title: 'Shangri-La Frontier',
      japaneseTitle: 'ã‚·ãƒ£ãƒ³ã‚°ãƒªãƒ©ãƒ»ãƒ•ãƒ­ãƒ³ãƒ†ã‚£ã‚¢',
      rating: 8.0,
      releaseYear: 2023,
      genres: ['Action', 'Adventure', 'Comedy', 'Fantasy', 'Sci-Fi'],
      description:
          'Pemburu game ampas Rakuro Hizutome mencoba game VR populer Shangri-La Frontier sebagai Sunraku dan menghadapi monster-monster legendaris.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx151970-xtIx3VqEk02X.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/151970-Tnnfp0f7NOzj.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/151970-Tnnfp0f7NOzj.jpg',
      episodeInfo: 'SUB Â· 25 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 151970,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '176508',
      title: 'Shangri-La Frontier 2nd Season',
      japaneseTitle: 'ã‚·ãƒ£ãƒ³ã‚°ãƒªãƒ©ãƒ»ãƒ•ãƒ­ãƒ³ãƒ†ã‚£ã‚¢ 2nd season',
      rating: 8.2,
      releaseYear: 2024,
      genres: ['Action', 'Adventure', 'Comedy', 'Fantasy', 'Sci-Fi'],
      description:
          'Sunraku dan kawan-kawan melanjutkan petualangan menaklukkan Unique Monster serta turnamen besar di dunia game VR.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx176508-eFad4szofm8d.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/176508-8AtMjgNkPsFl.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/176508-8AtMjgNkPsFl.jpg',
      episodeInfo: 'SUB Â· 25 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 176508,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '130298',
      title: 'Kage no Jitsuryokusha ni Naritakute!',
      japaneseTitle: 'é™°ã®å®ŸåŠ›è€…ã«ãªã‚ŠãŸãã¦ï¼',
      rating: 8.1,
      releaseYear: 2022,
      genres: ['Action', 'Comedy', 'Fantasy'],
      description:
          'Cid Kagenou bereinkarnasi di dunia sihir dan diam-diam memimpin organisasi Shadow Garden untuk mewujudkan mimpinya menjadi pengendali bayangan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx130298-YMdcKHytpWNH.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/130298-9yxFlFvKMwRk.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/130298-9yxFlFvKMwRk.jpg',
      episodeInfo: 'SUB Â· 20 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 130298,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '161964',
      title: 'Kage no Jitsuryokusha ni Naritakute! 2nd season',
      japaneseTitle: 'é™°ã®å®ŸåŠ›è€…ã«ãªã‚ŠãŸãã¦ï¼ 2nd season',
      rating: 8.2,
      releaseYear: 2023,
      genres: ['Action', 'Comedy', 'Fantasy'],
      description:
          'Shadow Garden menyusup ke Kota Tanpa Hukum yang dikuasai Ratu Darah hingga menghadapi krisis keuangan dan aliansi gelap.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx161964-JpkEbHI8ivaP.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/161964-a3MIPlFGpwbo.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/161964-a3MIPlFGpwbo.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 161964,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '100922',
      title: 'Grand Blue',
      japaneseTitle: 'ãã‚‰ã‚“ã¶ã‚‹',
      rating: 8.2,
      releaseYear: 2018,
      genres: ['Comedy', 'Slice of Life', 'Sports'],
      description:
          'Iori Kitahara memulai kehidupan kuliahnya di kota pesisir dan malah terjebak dalam klub menyelam Peek a Boo yang penuh kekacauan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx100922-uxEhaCsqMMp3.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/100922-ef1bBJCUCfxk.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/100922-ef1bBJCUCfxk.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 100922,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '182309',
      title: 'Grand Blue Season 2',
      japaneseTitle: 'ãã‚‰ã‚“ã¶ã‚‹ Season 2',
      rating: 8.4,
      releaseYear: 2025,
      genres: ['Comedy', 'Slice of Life', 'Sports'],
      description:
          'Iori kembali menghadapi keseharian kampus yang gila bersama teman-teman klub menyelamnya serta kemunculan adik perempuannya.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx182309-IfrR8sgHIczv.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/182309-kvcHexJjshIV.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/182309-kvcHexJjshIV.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 182309,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '18153',
      title: 'Kyoukai no Kanata',
      japaneseTitle: 'å¢ƒç•Œã®å½¼æ–¹',
      rating: 7.4,
      releaseYear: 2013,
      genres: ['Action', 'Drama', 'Fantasy', 'Slice of Life', 'Supernatural'],
      description:
          'Akihito Kanbara yang setengah siluman bertemu Mirai Kuriyama, pemburu arwah dengan kekuatan manipulasi darah yang mengincarnya.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx18153-oDqA9zQzQPOq.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/18153-Pw3uKfv6ZNqP.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/18153-Pw3uKfv6ZNqP.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 18153,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '20447',
      title: 'Noragami',
      japaneseTitle: 'ãƒŽãƒ©ã‚¬ãƒŸ',
      rating: 7.8,
      releaseYear: 2014,
      genres: ['Action', 'Adventure', 'Comedy', 'Supernatural'],
      description:
          'Dewa tak terkenal Yato menerima pekerjaan serabutan demi membangun kuilnya sendiri hingga bertemu Hiyori Iki dan regalia mudanya Yukine.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20447-EoQXeygHaVCK.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20447-nlgQQzcgWbgw.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20447-nlgQQzcgWbgw.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 20447,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '21613',
      title: 'Youjo Senki',
      japaneseTitle: 'å¹¼å¥³æˆ¦è¨˜',
      rating: 7.8,
      releaseYear: 2017,
      genres: ['Action', 'Fantasy'],
      description:
          'Seorang pegawai kantoran bereinkarnasi sebagai gadis kecil bernama Tanya Degurechaff di dunia perang alternatif demi menantang Sang Pencipta.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21613-qT3NiwYP5dYc.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21613-FGAqKSTvfxuA.png',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21613-FGAqKSTvfxuA.png',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 21613,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '20923',
      title: 'Shokugeki no Souma',
      japaneseTitle: 'é£ŸæˆŸã®ã‚½ãƒ¼ãƒž',
      rating: 7.8,
      releaseYear: 2015,
      genres: ['Comedy', 'Ecchi'],
      description:
          'Soma Yukihira masuk ke Akademi Kuliner Totsuki yang super kompetitif dan menantang para koki elit lewat duel memasak Shokugeki.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20923-pNT38pjW3RFH.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20923-9tFdZ5hIrRiF.png',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20923-9tFdZ5hIrRiF.png',
      episodeInfo: 'SUB Â· 24 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 20923,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '98437',
      title: 'Overlord II',
      japaneseTitle: 'ã‚ªãƒ¼ãƒãƒ¼ãƒ­ãƒ¼ãƒ‰â…¡',
      rating: 7.6,
      releaseYear: 2018,
      genres: ['Action', 'Adventure', 'Fantasy'],
      description:
          'Ainz Ooal Gown memperluas pengaruh Nazarick di Dunia Baru sambil menghadapi konspirasi kerajaan dan para Lizardman.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx98437-5q0GWqHhNAgJ.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/98437-yZXtJz59UMAo.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/98437-yZXtJz59UMAo.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 98437,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '101474',
      title: 'Overlord III',
      japaneseTitle: 'ã‚ªãƒ¼ãƒãƒ¼ãƒ­ãƒ¼ãƒ‰â…¢',
      rating: 7.7,
      releaseYear: 2018,
      genres: ['Action', 'Adventure', 'Fantasy'],
      description:
          'Sorcerer Kingdom berdiri dan Ainz menunjukkan kekuatan absolut Nazarick di medan perang menghadapi aliansi manusia.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx101474-tGRyvSAWMjU9.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/101474-n35NKyt9APDw.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/101474-n35NKyt9APDw.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 101474,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '133844',
      title: 'Overlord IV',
      japaneseTitle: 'ã‚ªãƒ¼ãƒãƒ¼ãƒ­ãƒ¼ãƒ‰â…£',
      rating: 8.0,
      releaseYear: 2022,
      genres: ['Action', 'Adventure', 'Fantasy'],
      description:
          'Raja Penyihir Ainz Ooal Gown memperluas diplomasi dan penaklukan ke Kekaisaran Baharuth serta Kerajaan Re-Estize.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx133844-E32FjKZ0XxEs.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/133844-uIaUmh5aJX3M.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/133844-uIaUmh5aJX3M.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 133844,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '20920',
      title: 'Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka',
      japaneseTitle:
          'ãƒ€ãƒ³ã‚¸ãƒ§ãƒ³ã«å‡ºä¼šã„ã‚’æ±‚ã‚ã‚‹ã®ã¯é–“é•ã£ã¦ã„ã‚‹ã ã‚ã†ã‹',
      rating: 7.3,
      releaseYear: 2015,
      genres: ['Action', 'Adventure', 'Comedy', 'Fantasy', 'Romance'],
      description:
          'Petualang pemula Bell Cranel berjuang menjadi pahlawan di labirin Orario bersama dewi pelindungnya, Hestia.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20920-MTREwZOG4BAD.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20920-QZeO1gVTQSUZ.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20920-QZeO1gVTQSUZ.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 20920,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '101167',
      title: 'Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka II',
      japaneseTitle:
          'ãƒ€ãƒ³ã‚¸ãƒ§ãƒ³ã«å‡ºä¼šã„ã‚’æ±‚ã‚ã‚‹ã®ã¯é–“é•ã£ã¦ã„ã‚‹ã ã‚ã†ã‹â…¡',
      rating: 7.1,
      releaseYear: 2019,
      genres: ['Action', 'Adventure', 'Comedy', 'Fantasy', 'Romance'],
      description:
          'Familia Hestia berkembang pesat dan harus menghadapi War Game melawan Apollo serta ancaman dari Ishtar Familia.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx101167-Yasvj97UR9ue.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/101167-VirZ21Z7DGZk.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/101167-VirZ21Z7DGZk.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 101167,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '112124',
      title: 'Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka III',
      japaneseTitle:
          'ãƒ€ãƒ³ã‚¸ãƒ§ãƒ³ã«å‡ºä¼šã„ã‚’æ±‚ã‚ã‚‹ã®ã¯é–“é•ã£ã¦ã„ã‚‹ã ã‚ã†ã‹â…¢',
      rating: 7.4,
      releaseYear: 2020,
      genres: ['Action', 'Adventure', 'Comedy', 'Fantasy', 'Romance'],
      description:
          'Bell bertemu monster cerdas bernama Wiene dan harus memilih antara melindungi Xenos atau mematuhi hukum para petualang.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx112124-ZmoOntBuiSUU.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/112124-l3o8KJMaOCW0.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/112124-l3o8KJMaOCW0.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 112124,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '129196',
      title:
          'Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka IV: Shin Shou Meikyuu-hen',
      japaneseTitle:
          'ãƒ€ãƒ³ã‚¸ãƒ§ãƒ³ã«å‡ºä¼šã„ã‚’æ±‚ã‚ã‚‹ã®ã¯é–“é•ã£ã¦ã„ã‚‹ã ã‚ã†ã‹â…£ æ–°ç«  è¿·å®®ç¯‡',
      rating: 7.7,
      releaseYear: 2022,
      genres: ['Action', 'Adventure', 'Comedy', 'Fantasy', 'Romance'],
      description:
          'Ekspedisi tingkat lanjut Familia Hestia ke lantai dalam Dungeon berubah menjadi perjuangan bertahan hidup melawan monster mengerikan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx129196-eFVs05hMbVSm.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/129196-bs6Z7VXXsyNd.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/129196-bs6Z7VXXsyNd.jpg',
      episodeInfo: 'SUB Â· 11 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 129196,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '155211',
      title:
          'Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka IV: Shin Shou Yakusai-hen',
      japaneseTitle:
          'ãƒ€ãƒ³ã‚¸ãƒ§ãƒ³ã«å‡ºä¼šã„ã‚’æ±‚ã‚ã‚‹ã®ã¯é–“é•ã£ã¦ã„ã‚‹ã ã‚ã†ã‹â…£ æ·±ç«  åŽ„ç½ç¯‡',
      rating: 8.2,
      releaseYear: 2023,
      genres: ['Action', 'Adventure', 'Comedy', 'Fantasy', 'Romance'],
      description:
          'Terjebak di lantai terdalam bersama Ryuu Lion, Bell berjuang keluar hidup-hidup dari tragedi masa lalu Astrea Familia.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx155211-GHT9uzXEkYS7.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/155211-GN42NrLL6lHZ.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/155211-GN42NrLL6lHZ.jpg',
      episodeInfo: 'SUB Â· 11 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 155211,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '170732',
      title:
          'Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka V: Houjou no Megami-hen',
      japaneseTitle:
          'ãƒ€ãƒ³ã‚¸ãƒ§ãƒ³ã«å‡ºä¼šã„ã‚’æ±‚ã‚ã‚‹ã®ã¯é–“é•ã£ã¦ã„ã‚‹ã ã‚ã†ã‹â…¤ è±Šç©£ã®å¥³ç¥žç¯‡',
      rating: 7.9,
      releaseYear: 2024,
      genres: ['Action', 'Adventure', 'Comedy', 'Fantasy', 'Romance'],
      description:
          'Festival Dewi dimulai di Orario, namun perasaan Syr dan ambisi Freya memicu krisis terbesar bagi Bell Cranel.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx170732-PwCMhnnOKdBu.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx170732-PwCMhnnOKdBu.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx170732-PwCMhnnOKdBu.jpg',
      episodeInfo: 'SUB Â· 15 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 170732,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '125206',
      title: 'Tsuki ga Michibiku Isekai Douchuu',
      japaneseTitle: 'æœˆãŒå°Žãç•°ä¸–ç•Œé“ä¸­',
      rating: 7.7,
      releaseYear: 2021,
      genres: ['Action', 'Adventure', 'Comedy', 'Fantasy'],
      description:
          'Makoto Misumi dipanggil ke dunia lain tetapi dibuang oleh sang dewi karena penampilannya, lalu membangun peradaban monster yang kuat.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx125206-O2MsOWdW1lVi.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/125206-UdWijVTgcC5t.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/125206-UdWijVTgcC5t.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 125206,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '139518',
      title: 'Tsuki ga Michibiku Isekai Douchuu 2nd Season',
      japaneseTitle: 'æœˆãŒå°Žãç•°ä¸–ç•Œé“ä¸­ ç¬¬äºŒå¹•',
      rating: 7.8,
      releaseYear: 2024,
      genres: ['Action', 'Adventure', 'Comedy', 'Fantasy'],
      description:
          'Makoto menuju Kota Akademi Rotsgard sebagai pedagang sekaligus guru sambil menghadapi intrik para pahlawan dan iblis.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx139518-GZWYKM8Kg1S2.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/139518-OxLRGjPm9Tms.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/139518-OxLRGjPm9Tms.jpg',
      episodeInfo: 'SUB Â· 25 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 139518,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '100668',
      title: 'Arifureta Shokugyou de Sekai Saikyou',
      japaneseTitle: 'ã‚ã‚Šãµã‚ŒãŸè·æ¥­ã§ä¸–ç•Œæœ€å¼·',
      rating: 6.5,
      releaseYear: 2019,
      genres: ['Action', 'Adventure', 'Fantasy', 'Psychological'],
      description:
          'Hajime Nagumo yang dikhianati di dasar labirin Orcus berubah menjadi penyintas dingin bersama vampir Yue.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx100668-DvOn5bMOt4cy.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/100668-9ZQSB5x5St7c.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/100668-9ZQSB5x5St7c.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 100668,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '112323',
      title: 'Arifureta Shokugyou de Sekai Saikyou 2nd season',
      japaneseTitle: 'ã‚ã‚Šãµã‚ŒãŸè·æ¥­ã§ä¸–ç•Œæœ€å¼· 2nd season',
      rating: 7.0,
      releaseYear: 2022,
      genres: ['Action', 'Adventure', 'Fantasy', 'Psychological'],
      description:
          'Hajime dan rombongannya menaklukkan labirin tersisa sambil menghadapi rencana ras iblis dan rasul tuhan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx112323-C6nlP84x8jH8.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/112323-cj5O5JUAB840.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/112323-cj5O5JUAB840.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 112323,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '154473',
      title: 'Arifureta Shokugyou de Sekai Saikyou 3rd season',
      japaneseTitle: 'ã‚ã‚Šãµã‚ŒãŸè·æ¥­ã§ä¸–ç•Œæœ€å¼· 3rd season',
      rating: 7.0,
      releaseYear: 2024,
      genres: ['Action', 'Adventure', 'Fantasy', 'Psychological'],
      description:
          'Perjalanan Hajime berlanjut ke Kekaisaran Hoelscher dan Labirin Haltina demi menemukan jalan pulang ke Jepang.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx154473-o55309dVGP3G.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/154473-FqSlkZcPMfkU.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/154473-FqSlkZcPMfkU.jpg',
      episodeInfo: 'SUB Â· 16 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 154473,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '106479',
      title:
          'Itai no wa Iya nano de Bougyoryoku ni Kyokufuri Shitai to Omoimasu.',
      japaneseTitle:
          'ç—›ã„ã®ã¯å«Œãªã®ã§é˜²å¾¡åŠ›ã«æ¥µæŒ¯ã‚Šã—ãŸã„ã¨æ€ã„ã¾ã™ã€‚',
      rating: 7.3,
      releaseYear: 2020,
      genres: ['Action', 'Adventure', 'Comedy', 'Fantasy', 'Slice of Life'],
      description:
          'Kaede Honjou bermain game VRMMO sebagai Maple dan menaruh seluruh poinnya ke pertahanan hingga menjadi tak terkalahkan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx106479-JmPk1F5ubMtm.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/106479-G1rExJ4m8Be3.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/106479-G1rExJ4m8Be3.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 106479,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '116867',
      title:
          'Itai no wa Iya nano de Bougyoryoku ni Kyokufuri Shitai to Omoimasu. 2',
      japaneseTitle:
          'ç—›ã„ã®ã¯å«Œãªã®ã§é˜²å¾¡åŠ›ã«æ¥µæŒ¯ã‚Šã—ãŸã„ã¨æ€ã„ã¾ã™ã€‚2',
      rating: 7.1,
      releaseYear: 2023,
      genres: ['Action', 'Adventure', 'Comedy', 'Fantasy', 'Slice of Life'],
      description:
          'Maple bersama guild Maple Tree menjelajahi lantai baru NewWorld Online dan menghadapi event turnamen yang lebih seru.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx116867-bXUSi1BWrd9R.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/116867-fYVvG0PtdupB.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/116867-fYVvG0PtdupB.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 116867,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '105156',
      title:
          'Shinchou Yuusha: Kono Yuusha ga Ore TUEEE Kuse ni Shinchou Sugiru',
      japaneseTitle:
          'æ…Žé‡å‹‡è€…ï½žã“ã®å‹‡è€…ãŒä¿ºï¼´ï¼µï¼¥ï¼¥ï¼¥ãã›ã«æ…Žé‡ã™ãŽã‚‹ï½ž',
      rating: 7.3,
      releaseYear: 2019,
      genres: ['Action', 'Adventure', 'Comedy', 'Fantasy'],
      description:
          'Dewi Ristarte memanggil pahlawan Seiya Ryuuguuin yang super kuat namun luar biasa berhati-hati untuk menyelamatkan dunia Gaeabrande.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx105156-ZVtxISdoUqnY.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/105156-AER446HoeuJZ.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/105156-AER446HoeuJZ.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 105156,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '21428',
      title: 'Hai to Gensou no Grimgar',
      japaneseTitle: 'ç°ã¨å¹»æƒ³ã®ã‚°ãƒªãƒ ã‚¬ãƒ«',
      rating: 7.4,
      releaseYear: 2016,
      genres: ['Action', 'Adventure', 'Drama', 'Fantasy'],
      description:
          'Sekelompok pemuda terbangun di dunia fantasi Grimgar tanpa ingatan dan harus berjuang keras bertahan hidup sebagai petualang pemula.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21428-dFVIHeZ8McBe.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21428-WXeLTDwfmKI5.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21428-WXeLTDwfmKI5.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 21428,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '103632',
      title: 'Kumo desu ga, Nani ka?',
      japaneseTitle: 'èœ˜è››ã§ã™ãŒã€ãªã«ã‹ï¼Ÿ',
      rating: 7.2,
      releaseYear: 2021,
      genres: ['Action', 'Adventure', 'Comedy', 'Fantasy', 'Mystery'],
      description:
          'Seorang siswi SMA bereinkarnasi menjadi laba-laba lemah di labirin penuh monster mematikan dan harus berevolusi demi bertahan hidup.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx103632-2wsy9wFUdm1C.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/103632-N4ssExnvLw74.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/103632-N4ssExnvLw74.jpg',
      episodeInfo: 'SUB Â· 24 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 103632,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '129898',
      title: 'Sekai Saikou no Ansatsusha, Isekai Kizoku ni Tensei suru',
      japaneseTitle:
          'ä¸–ç•Œæœ€é«˜ã®æš—æ®ºè€…ã€ç•°ä¸–ç•Œè²´æ—ã«è»¢ç”Ÿã™ã‚‹',
      rating: 7.2,
      releaseYear: 2021,
      genres: ['Action', 'Adventure', 'Drama', 'Fantasy', 'Mystery', 'Romance'],
      description:
          'Pembunuh bayaran legendaris bereinkarnasi di dunia sihir sebagai Lugh Tuatha De dengan misi membunuh Sang Pahlawan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx129898-FRUzDtPhRigt.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/129898-Qp41lxD3wU9e.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/129898-Qp41lxD3wU9e.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 129898,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '137908',
      title: 'Chiyu Mahou no Machigatta Tsukaikata',
      japaneseTitle: 'æ²»ç™’é­”æ³•ã®é–“é•ã£ãŸä½¿ã„æ–¹',
      rating: 7.5,
      releaseYear: 2024,
      genres: ['Action', 'Fantasy'],
      description:
          'Usato ikut terseret ke dunia lain dan memiliki bakat sihir penyembuhan langka yang dilatih secara ekstrem di garis depan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx137908-50af3lKVbst2.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/137908-ZJ0tMykH623Z.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/137908-ZJ0tMykH623Z.jpg',
      episodeInfo: 'SUB Â· 13 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 137908,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '131520',
      title: 'Go-toubun no Hanayome Movie',
      japaneseTitle: 'æ˜ ç”» äº”ç­‰åˆ†ã®èŠ±å«',
      rating: 7.8,
      releaseYear: 2022,
      genres: ['Comedy', 'Drama', 'Romance', 'Slice of Life'],
      description:
          'Kisah penutup Fuutarou Uesugi bersama kembar lima Nakano menjelang festival sekolah terakhir yang menentukan pilihan hatinya.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx131520-89Qfo8JnGHI3.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/131520-0zIxc7ANJThw.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/131520-0zIxc7ANJThw.jpg',
      episodeInfo: 'SUB Â· MOVIE',
      statusLabel: 'Tamat',
      aniListId: 131520,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '155963',
      title: 'Dosanko Gal wa Namara Menkoi',
      japaneseTitle: 'é“ç”£å­ã‚®ãƒ£ãƒ«ã¯ãªã¾ã‚‰ã‚ã‚“ã“ã„',
      rating: 7.0,
      releaseYear: 2024,
      genres: ['Comedy', 'Romance', 'Slice of Life'],
      description:
          'Tsubasa Shiki pindah dari Tokyo ke Hokkaido yang bersalju dan bertemu Minami Fuyuki, gyaru ceria yang membuat hari-harinya berwarna.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx155963-kOnLUDAEamUe.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/155963-0YBhWU1chFHt.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/155963-0YBhWU1chFHt.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 155963,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '156023',
      title:
          'Maou no Ore ga Dorei Elf wo Yome ni Shitanda ga, Dou Medereba Ii?',
      japaneseTitle:
          'é­”çŽ‹ã®ä¿ºãŒå¥´éš·ã‚¨ãƒ«ãƒ•ã‚’å«ã«ã—ãŸã‚“ã ãŒã€ã©ã†æ„›ã§ã‚Œã°ã„ã„ï¼Ÿ',
      rating: 7.3,
      releaseYear: 2024,
      genres: ['Action', 'Fantasy', 'Romance'],
      description:
          'Penyihir jenius yang canggung Zagan jatuh cinta pada pandangan pertama kepada gadis elf Nephelia dan membelinya di pelelangan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx156023-cY4NC8gCcAg7.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/156023-0LHytkAZy4mL.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/156023-0LHytkAZy4mL.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 156023,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '21092',
      title: 'Rakudai Kishi no Cavalry',
      japaneseTitle: 'è½ç¬¬é¨Žå£«ã®è‹±é›„è­šï¼ˆã‚­ãƒ£ãƒãƒ«ãƒªã‚£ï¼‰',
      rating: 7.2,
      releaseYear: 2015,
      genres: ['Action', 'Ecchi', 'Fantasy', 'Romance'],
      description:
          'Ikki Kurogane sang ksatria sihir peringkat terendah berjuang membuktikan kemampuannya di turnamen bersama putri Stella Vermillion.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/nx21092-1NML6TdngmBq.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/n21092-WTe5Lx5sLQy1.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/n21092-WTe5Lx5sLQy1.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 21092,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '131680',
      title: 'Black Clover: Mahou Tei no Ken',
      japaneseTitle: 'ãƒ–ãƒ©ãƒƒã‚¯ã‚¯ãƒ­ãƒ¼ãƒãƒ¼ é­”æ³•å¸ã®å‰£',
      rating: 8.0,
      releaseYear: 2023,
      genres: ['Action', 'Adventure', 'Fantasy'],
      description:
          'Asta dan para Ksatria Sihir Kerajaan Clover menghadapi mantan Raja Penyihir Conrad Leto yang bangkit bersama tiga Raja Penyihir terdahulu.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx131680-gjs8mMQPmkOQ.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/131680-6jyC01S1Gila.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/131680-6jyC01S1Gila.jpg',
      episodeInfo: 'SUB Â· MOVIE',
      statusLabel: 'Tamat',
      aniListId: 131680,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '133845',
      title: 'Overlord: Sei Oukoku-hen',
      japaneseTitle: 'ã‚ªãƒ¼ãƒãƒ¼ãƒ­ãƒ¼ãƒ‰ è–çŽ‹å›½ç·¨',
      rating: 7.8,
      releaseYear: 2024,
      genres: ['Action', 'Adventure', 'Fantasy'],
      description:
          'Kerajaan Suci Roble meminta bantuan Raja Penyihir Ainz Ooal Gown untuk menghadapi serangan brutal Kaisar Iblis Jaldabaoth.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx133845-InD67nSzCAUr.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/133845-B5ztyViSVCQH.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/133845-B5ztyViSVCQH.jpg',
      episodeInfo: 'SUB Â· MOVIE',
      statusLabel: 'Tamat',
      aniListId: 133845,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '100878',
      title: 'Youjo Senki Movie',
      japaneseTitle: 'åŠ‡å ´ç‰ˆ å¹¼å¥³æˆ¦è¨˜',
      rating: 8.1,
      releaseYear: 2019,
      genres: ['Action', 'Fantasy'],
      description:
          'Tanya Degurechaff bersama batalionnya harus menghadapi pasukan Federasi dan Mary Sue dalam konflik baru di front timur.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx100878-npKVJvggmK6a.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/100878-Lslq3VqoNanU.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/100878-Lslq3VqoNanU.jpg',
      episodeInfo: 'SUB Â· MOVIE',
      statusLabel: 'Tamat',
      aniListId: 100878,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '176299',
      title: 'Uma Musume: Pretty Derby - ROAD TO THE TOP Movie',
      japaneseTitle:
          'ã‚¦ãƒžå¨˜ ãƒ—ãƒªãƒ†ã‚£ãƒ¼ãƒ€ãƒ¼ãƒ“ãƒ¼ ROAD TO THE TOP åŠ‡å ´ç”¨å†ç·¨é›†ç‰ˆ',
      rating: 7.9,
      releaseYear: 2024,
      genres: ['Drama', 'Slice of Life', 'Sports'],
      description:
          'Narita Top Road, Admire Vega, dan T.M. Opera O bersaing ketat memperebutkan gelar puncak di arena balap klasik.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx176299-gh7aI0EkiVLT.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/176299-dtVaXMPJWVrF.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/176299-dtVaXMPJWVrF.jpg',
      episodeInfo: 'SUB Â· MOVIE',
      statusLabel: 'Tamat',
      aniListId: 176299,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '172420',
      title: 'Uma Musume: Pretty Derby - Shin Jidai no Tobira',
      japaneseTitle: 'ã‚¦ãƒžå¨˜ ãƒ—ãƒªãƒ†ã‚£ãƒ¼ãƒ€ãƒ¼ãƒ“ãƒ¼ æ–°æ™‚ä»£ã®æ‰‰',
      rating: 8.6,
      releaseYear: 2024,
      genres: ['Drama', 'Psychological', 'Slice of Life', 'Sports'],
      description:
          'Jungle Pocket yang terinspirasi oleh Fuji Kiseki berjuang menaklukkan Twinkle Series melawan para pelari legendaris di era baru.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx172420-4LjhmwpNMHti.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/172420-QVRFOAha7oy5.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/172420-QVRFOAha7oy5.jpg',
      episodeInfo: 'SUB Â· MOVIE',
      statusLabel: 'Tamat',
      aniListId: 172420,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '21875',
      title: 'No Game No Life Zero',
      japaneseTitle: 'ãƒŽãƒ¼ã‚²ãƒ¼ãƒ ãƒ»ãƒŽãƒ¼ãƒ©ã‚¤ãƒ• ã‚¼ãƒ­',
      rating: 7.9,
      releaseYear: 2017,
      genres: ['Action', 'Adventure', 'Drama', 'Fantasy', 'Romance'],
      description:
          'Kisah masa lalu sebelum dunia Disboard tercipta, ketika Riku dan Schwi berjuang mengakhiri perang abadi para dewa demi masa depan umat manusia.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/nx21875-ybSgx75MgRMM.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21875-WWkiWSnNcdbt.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21875-WWkiWSnNcdbt.jpg',
      episodeInfo: 'SUB Â· MOVIE',
      statusLabel: 'Tamat',
      aniListId: 21875,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '108260',
      title: 'Digimon Adventure: LAST EVOLUTION Kizuna',
      japaneseTitle: 'ãƒ‡ã‚¸ãƒ¢ãƒ³ã‚¢ãƒ‰ãƒ™ãƒ³ãƒãƒ£ãƒ¼ LAST EVOLUTION çµ†',
      rating: 8.0,
      releaseYear: 2020,
      genres: ['Action', 'Adventure', 'Drama', 'Fantasy', 'Sci-Fi'],
      description:
          'Taichi dan Agumon menghadapi perpisahan terakhir saat mereka tumbuh dewasa dan ancaman misterius mulai mencuri kesadaran para Anak Terpilih.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx108260-2TAbERdThOZR.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/108260-TwWiksPp0tft.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/108260-TwWiksPp0tft.jpg',
      episodeInfo: 'SUB Â· MOVIE',
      statusLabel: 'Tamat',
      aniListId: 108260,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '14669',
      title: 'AURA: Maryuuinkouga Saigo no Tatakai',
      japaneseTitle: 'AURAï½žé­”ç«œé™¢å…‰ç‰™æœ€å¾Œã®é—˜ã„ï½ž',
      rating: 7.0,
      releaseYear: 2013,
      genres: ['Comedy', 'Drama', 'Romance'],
      description:
          'Ichirou Satou yang berusaha hidup normal sebagai siswa SMA bertemu Ryouko Satou, gadis chuunibyou yang mengguncang masa lalunya.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx14669-PIkxcol3IZiZ.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx14669-PIkxcol3IZiZ.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx14669-PIkxcol3IZiZ.jpg',
      episodeInfo: 'SUB Â· MOVIE',
      statusLabel: 'Tamat',
      aniListId: 14669,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '101166',
      title:
          'Dungeon ni Deai wo Motomeru no wa Machigatteiru Darou ka: Orion no Ya',
      japaneseTitle:
          'ãƒ€ãƒ³ã‚¸ãƒ§ãƒ³ã«å‡ºä¼šã„ã‚’æ±‚ã‚ã‚‹ã®ã¯é–“é•ã£ã¦ã„ã‚‹ã ã‚ã†ã‹ â”€ ã‚ªãƒªã‚ªãƒ³ã®çŸ¢ â”€',
      rating: 7.3,
      releaseYear: 2019,
      genres: ['Action', 'Adventure', 'Comedy', 'Fantasy', 'Romance'],
      description:
          'Bell Cranel dan Hestia melakukan perjalanan jauh ke luar Orario untuk membantu dewi Artemis menghadapi ancaman kuno.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx101166-aF8tzfuui6Bp.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/101166-PWizjkwXdZGR.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/101166-PWizjkwXdZGR.jpg',
      episodeInfo: 'SUB Â· MOVIE',
      statusLabel: 'Tamat',
      aniListId: 101166,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '121026',
      title:
          'Healin\' Goodâ™¥Precure: Yume no Machi de Kyun! Tto GoGo! Dai Henshin!!',
      japaneseTitle:
          'æ˜ ç”»ãƒ’ãƒ¼ãƒªãƒ³ã‚°ã£ã©â™¥ãƒ—ãƒªã‚­ãƒ¥ã‚¢ ã‚†ã‚ã®ã¾ã¡ã§ã‚­ãƒ¥ãƒ³! ã£ã¨GoGo! å¤§å¤‰èº«!!',
      rating: 7.1,
      releaseYear: 2021,
      genres: ['Action', 'Fantasy', 'Mahou Shoujo'],
      description:
          'Nodoka dan para PreCure mengunjungi Tokyo yang dipenuhi teknologi mimpi, namun harus melindunginya dari serangan musuh baru.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx121026-IdeSxOsJ84HB.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/121026-e3mHDFnLcQoj.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/121026-e3mHDFnLcQoj.jpg',
      episodeInfo: 'SUB Â· MOVIE',
      statusLabel: 'Tamat',
      aniListId: 121026,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '107864',
      title: 'Ta ga Tame no Alchemist',
      japaneseTitle: 'èª°ã‚¬ç‚ºã®ã‚¢ãƒ«ã‚±ãƒŸã‚¹ãƒˆ',
      rating: 6.0,
      releaseYear: 2019,
      genres: ['Fantasy'],
      description:
          'Kasumi terlempar ke dunia Babel dan terseret dalam perjuangan tujuh protagonis melawan kekuatan gelap yang mengancam dunia.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx107864-hDeYfSmoHMI0.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/107864-oV2Blw61yLm1.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/107864-oV2Blw61yLm1.jpg',
      episodeInfo: 'SUB Â· MOVIE',
      statusLabel: 'Tamat',
      aniListId: 107864,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '127090',
      title: 'Isekai Meikyuu de Harem wo',
      japaneseTitle: 'ç•°ä¸–ç•Œè¿·å®®ã§ãƒãƒ¼ãƒ¬ãƒ ã‚’',
      rating: 6.3,
      releaseYear: 2022,
      genres: ['Drama', 'Ecchi', 'Fantasy', 'Romance', 'Harem'],
      description:
          'Michio Kaga terlempar ke dunia fantasi setelah membuka situs web mencurigakan dan membangun harem sambil menjelajahi labirin.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx127090-ftd2rro80kk9.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx127090-ftd2rro80kk9.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx127090-ftd2rro80kk9.jpg',
      episodeInfo: 'SUB Â· 12 EPS',
      statusLabel: 'Tamat',
      aniListId: 127090,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '113425',
      title: 'Kaifuku Jutsushi no Yarinaoshi',
      japaneseTitle: 'å›žå¾©è¡“å£«ã®ã‚„ã‚Šç›´ã—',
      rating: 5.7,
      releaseYear: 2021,
      genres: ['Action', 'Adventure', 'Ecchi', 'Fantasy', 'Harem'],
      description:
          'Keyaru memutar balik waktu empat tahun dengan sihir penyembuhan untuk membalas dendam dan membangun kelompoknya sendiri.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx113425-tYGRUa5pgZje.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx113425-tYGRUa5pgZje.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx113425-tYGRUa5pgZje.jpg',
      episodeInfo: 'SUB Â· 12 EPS',
      statusLabel: 'Tamat',
      aniListId: 113425,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '97767',
      title: 'High School DxD HERO',
      japaneseTitle: 'ãƒã‚¤ã‚¹ã‚¯ãƒ¼ãƒ«DÃ—D HERO',
      rating: 6.9,
      releaseYear: 2018,
      genres: ['Action', 'Comedy', 'Ecchi', 'Fantasy', 'Romance', 'Harem'],
      description:
          'Issei Hyoudou dan Klub Penelitian Okultisme melanjutkan pertarungan melawan fraksi iblis dan dewa di Kyoto.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/nx97767-5PcDorQe0h8w.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/nx97767-5PcDorQe0h8w.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/nx97767-5PcDorQe0h8w.jpg',
      episodeInfo: 'SUB Â· 13 EPS',
      statusLabel: 'Tamat',
      aniListId: 97767,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '21378',
      title: 'Masou Gakuen HxH',
      japaneseTitle: 'é­”è£…å­¦åœ’HÃ—H',
      rating: 5.6,
      releaseYear: 2016,
      genres: [
        'Action',
        'Comedy',
        'Ecchi',
        'Fantasy',
        'Romance',
        'Sci-Fi',
        'Harem'
      ],
      description:
          'Kizuna Hida bergabung dengan akademi pertahanan Ataraxia dan memperkuat armor para gadis melalui teknik Heart Hybrid.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx21378-83u2Jo9aACxx.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx21378-83u2Jo9aACxx.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx21378-83u2Jo9aACxx.jpg',
      episodeInfo: 'SUB Â· 12 EPS',
      statusLabel: 'Tamat',
      aniListId: 21378,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '177552',
      title: 'Kuroiwa Medaka ni Watashi no Kawaii ga Tsuujinai',
      japaneseTitle: 'é»’å²©ãƒ¡ãƒ€ã‚«ã«ç§ã®å¯æ„›ã„ãŒé€šã˜ãªã„',
      rating: 7.2,
      releaseYear: 2025,
      genres: ['Comedy', 'Romance', 'School'],
      description:
          'Mona Kawai berusaha membuat Medaka Kuroiwa jatuh hati padanya, namun Medaka selalu bersikap dingin.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx177552-7XiOf3dGXmNs.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/177552-iLWNEFS7t8HM.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/177552-iLWNEFS7t8HM.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 177552,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '21519',
      title: 'Kimi no Na wa (Your Name)',
      japaneseTitle: 'å›ã®åã¯ã€‚',
      rating: 9.1,
      releaseYear: 2016,
      genres: ['Romance', 'Drama', 'Supernatural'],
      description:
          'Taki dan Mitsuha terhubung oleh benang takdir dan fenomena bertukar tubuh melintasi waktu.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21519-SUo3ZQuCbYhJ.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21519-1ayMXgNlmByb.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21519-1ayMXgNlmByb.jpg',
      episodeInfo: 'SUB Â· MOVIE',
      statusLabel: 'Tamat',
      aniListId: 21519,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '154587',
      title: 'Sousou no Frieren',
      japaneseTitle: 'è‘¬é€ã®ãƒ•ãƒªãƒ¼ãƒ¬ãƒ³',
      rating: 9.3,
      releaseYear: 2023,
      genres: ['Fantasy', 'Adventure', 'Drama'],
      description:
          'Perjalanan panjang sang penyihir elf Frieren memahami arti hidup dan waktu manusia.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx154587-qQTzQnEJJ3oB.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/154587-ivXNJ23SM1xB.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/154587-ivXNJ23SM1xB.jpg',
      episodeInfo: 'SUB Â· 28 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 154587,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '127720',
      title: 'Chainsaw Man',
      japaneseTitle: 'ãƒã‚§ãƒ³ã‚½ãƒ¼ãƒžãƒ³',
      rating: 8.7,
      releaseYear: 2022,
      genres: ['Action', 'Supernatural', 'Horror'],
      description:
          'Denji membuat kontrak dengan iblis gergaji Pochita dan bangkit sebagai Chainsaw Man.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx127230-DdP4vAdssLoz.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/127230-o8IRwCGVr9KW.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/127230-o8IRwCGVr9KW.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 127720,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '1535',
      title: 'Death Note',
      japaneseTitle: 'ãƒ‡ã‚¹ãƒŽãƒ¼ãƒˆ',
      rating: 9.0,
      releaseYear: 2006,
      genres: ['Mystery', 'Psychological', 'Supernatural'],
      description:
          'Light Yagami menggunakan buku catatan kematian untuk menciptakan dunia tanpa kejahatan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx1535-kUgkcrfOrkUM.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/1535.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/1535.jpg',
      episodeInfo: 'SUB Â· 37 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 1535,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '8861',
      title: 'Yosuga no Sora',
      japaneseTitle: 'ãƒ¨ã‚¹ã‚¬ãƒŽã‚½ãƒ©',
      rating: 7.2,
      releaseYear: 2010,
      genres: ['Romance', 'Drama', 'Ecchi'],
      description:
          'Haruka dan Sora Kasugano pindah ke desa terpencil tempat kenangan masa kecil mereka.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx8861-DZKseZpdtBwp.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx8861-DZKseZpdtBwp.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx8861-DZKseZpdtBwp.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 8861,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '21087',
      title: 'One Punch Man',
      japaneseTitle: 'ãƒ¯ãƒ³ãƒ‘ãƒ³ãƒžãƒ³',
      rating: 8.7,
      releaseYear: 2015,
      genres: ['Action', 'Comedy', 'Sci-Fi', 'Supernatural'],
      description:
          'Saitama adalah pahlawan unik yang mampu mengalahkan musuh mana pun hanya dengan satu pukulan.',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21087-B5DHjqZ3kW4b.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21087-sHb9zUZFsHe1.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21087-sHb9zUZFsHe1.jpg',
      episodeInfo: 'SUB Â· 12 EPS (Tamat)',
      statusLabel: 'Tamat',
      aniListId: 21087,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '178945',
      title: 'Tokyo Revengers: Santen Sensou-hen',
      japaneseTitle: 'æ±äº¬ãƒªãƒ™ãƒ³ã‚¸ãƒ£ãƒ¼ã‚º ä¸‰å¤©æˆ¦äº‰ç·¨',
      rating: 8.2,
      releaseYear: 2026,
      genres: ['Action', 'Drama', 'Delinquents'],
      description:
          'Pertarungan tiga dewa besar Tokyo dalam babak Three Deities.',
      posterUrl: '',
      backdropUrl: '',
      bannerUrl: null,
      episodeInfo: 'SUB Â· 1 EPS (Preview)',
      statusLabel: 'Ongoing',
      aniListId: 178945,
      hasVideoAvailable: true,
    ),
    AnimeItem(
      id: '21459',
      title: 'Boku no Hero Academia',
      japaneseTitle: '僕のヒーローアカデミア',
      rating: 7.6,
      releaseYear: 2016,
      genres: ['Action', 'Adventure', 'Comedy'],
      description:
          'What would the world be like if 80 percent of the population manifested extraordinary superpowers called “Quirks” at age four? Heroes and villains would be battling it out every...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx21459-nYh85uj2Fuwr.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21459-yeVkolGKdGUV.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21459-yeVkolGKdGUV.jpg',
      episodeInfo: 'SUB · 13 EPS',
      statusLabel: 'Tamat',
      aniListId: 21459,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '11061',
      title: 'HUNTER×HUNTER (2011)',
      japaneseTitle: 'HUNTER×HUNTER (2011)',
      rating: 8.9,
      releaseYear: 2011,
      genres: ['Action', 'Adventure', 'Fantasy'],
      description:
          'A Hunter is one who travels the world doing all sorts of dangerous tasks. From capturing criminals to searching deep within uncharted lands for any lost treasures. Gon is a youn...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx11061-y5gsT1hoHuHw.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/11061-8WkkTZ6duKpq.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/11061-8WkkTZ6duKpq.jpg',
      episodeInfo: 'SUB · 148 EPS',
      statusLabel: 'Tamat',
      aniListId: 11061,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '20605',
      title: 'Tokyo Ghoul',
      japaneseTitle: '東京喰種 トーキョーグール',
      rating: 7.6,
      releaseYear: 2014,
      genres: [
        'Action',
        'Drama',
        'Horror',
        'Mystery',
        'Psychological',
        'Supernatural'
      ],
      description:
          'The suspense horror/dark fantasy story is set in Tokyo, which is haunted by mysterious "ghouls" who are devouring humans. People are gripped by the fear of these ghouls whose id...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/b20605-k665mVkSug8D.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20605-RCJ7M71zLmrh.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20605-RCJ7M71zLmrh.jpg',
      episodeInfo: 'SUB · 12 EPS',
      statusLabel: 'Tamat',
      aniListId: 20605,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '5114',
      title: 'Hagane no Renkinjutsushi: FULLMETAL ALCHEMIST',
      japaneseTitle: '鋼の錬金術師 FULLMETAL ALCHEMIST',
      rating: 9,
      releaseYear: 2009,
      genres: ['Action', 'Adventure', 'Drama', 'Fantasy'],
      description:
          '"In order for something to be obtained, something of equal value must be lost." Alchemy is bound by this Law of Equivalent Exchange—something the young brothers Edward and Alpho...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx5114-nSWCgQlmOMtj.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/5114-q0V5URebphSG.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/5114-q0V5URebphSG.jpg',
      episodeInfo: 'SUB · 64 EPS',
      statusLabel: 'Tamat',
      aniListId: 5114,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '20',
      title: 'NARUTO',
      japaneseTitle: 'NARUTO -ナルト-',
      rating: 8,
      releaseYear: 2002,
      genres: [
        'Action',
        'Adventure',
        'Comedy',
        'Drama',
        'Fantasy',
        'Supernatural'
      ],
      description:
          'Naruto Uzumaki, a hyperactive and knuckle-headed ninja, lives in Konohagakure, the Hidden Leaf village. Moments prior to his birth, a huge demon known as the Kyuubi, the Nine-ta...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx20-dE6UHbFFg1A5.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20-HHxhPj5JD13a.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20-HHxhPj5JD13a.jpg',
      episodeInfo: 'SUB · 220 EPS',
      statusLabel: 'Tamat',
      aniListId: 20,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '20954',
      title: 'Koe no Katachi',
      japaneseTitle: '聲の形',
      rating: 8.8,
      releaseYear: 2016,
      genres: ['Drama', 'Romance', 'Slice of Life'],
      description:
          'After transferring into a new school, a deaf girl, Shouko Nishimiya, is bullied by the popular Shouya Ishida. As Shouya continues to bully Shouko, the class turns its back on hi...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx20954-sYRfE5jQRtSB.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20954-f30bHMXa5Qoe.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20954-f30bHMXa5Qoe.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 20954,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '11757',
      title: 'Sword Art Online',
      japaneseTitle: 'ソードアート・オンライン',
      rating: 7,
      releaseYear: 2012,
      genres: ['Action', 'Adventure', 'Fantasy', 'Romance'],
      description:
          'In the near future, a Virtual Reality Massive Multiplayer Online Role-Playing Game (VRMMORPG) called Sword Art Online has been released where players control their avatars with ...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx11757-SxYDUzdr9rh2.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/11757-TlEEV9weG4Ag.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/11757-TlEEV9weG4Ag.jpg',
      episodeInfo: 'SUB · 25 EPS',
      statusLabel: 'Tamat',
      aniListId: 11757,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '21856',
      title: 'Boku no Hero Academia 2',
      japaneseTitle: '僕のヒーローアカデミア２',
      rating: 7.9,
      releaseYear: 2017,
      genres: ['Action', 'Adventure', 'Comedy'],
      description:
          'Taking off right after the last episode of the first season. The school is temporarily closed due to security. When U.A. restarts, it is announced that the highly anticipated Sc...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx21856-gutauxhWAwn6.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21856-wtSHgeHFmzdG.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21856-wtSHgeHFmzdG.jpg',
      episodeInfo: 'SUB · 25 EPS',
      statusLabel: 'Tamat',
      aniListId: 21856,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '21355',
      title: 'Re:Zero kara Hajimeru Isekai Seikatsu',
      japaneseTitle: 'Re:ゼロから始める異世界生活',
      rating: 8.1,
      releaseYear: 2016,
      genres: [
        'Action',
        'Adventure',
        'Drama',
        'Fantasy',
        'Psychological',
        'Romance',
        'Thriller'
      ],
      description:
          'In the story, Subaru Natsuki is an ordinary high school student who is lost in an alternate world, where he is rescued by a beautiful, silver-haired girl. He stays near her to r...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx21355-wRVUrGxpvIQQ.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21355-f9SjOfEJMk5P.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21355-f9SjOfEJMk5P.jpg',
      episodeInfo: 'SUB · 25 EPS',
      statusLabel: 'Tamat',
      aniListId: 21355,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '20755',
      title: 'Ansatsu Kyoushitsu',
      japaneseTitle: '暗殺教室',
      rating: 7.9,
      releaseYear: 2015,
      genres: ['Action', 'Comedy', 'Drama', 'Supernatural'],
      description:
          'Tucked in the mountains near the elite Kunugigaoka Middle School lies a small derelict building that houses the delinquents and dropouts of Class 3-E. Looked down upon by their ...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx20755-dWrhs569YGUO.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20755-D4ipww9U8YkC.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20755-D4ipww9U8YkC.jpg',
      episodeInfo: 'SUB · 22 EPS',
      statusLabel: 'Tamat',
      aniListId: 20755,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '20665',
      title: 'Shigatsu wa Kimi no Uso',
      japaneseTitle: '四月は君の嘘',
      rating: 8.4,
      releaseYear: 2014,
      genres: ['Drama', 'Music', 'Romance', 'Slice of Life'],
      description:
          'Kousei Arima is a child prodigy known as the "Human Metronome" for playing the piano with precision and perfection. Guided by a strict mother and rigorous training, Kousei domin...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx20665-TLgkL8T8IRFd.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20665-j4kSsfhfkM24.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20665-j4kSsfhfkM24.jpg',
      episodeInfo: 'SUB · 22 EPS',
      statusLabel: 'Tamat',
      aniListId: 20665,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '1735',
      title: 'NARUTO: Shippuuden',
      japaneseTitle: 'NARUTO -ナルト- 疾風伝',
      rating: 8.2,
      releaseYear: 2007,
      genres: [
        'Action',
        'Adventure',
        'Comedy',
        'Drama',
        'Fantasy',
        'Supernatural'
      ],
      description:
          'Naruto: Shippuuden is the continuation of the original animated TV series Naruto. The story revolves around an older and slightly more matured Uzumaki Naruto and his quest to sa...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx1735-kGfVm0YqCPcu.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/1735.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/1735.jpg',
      episodeInfo: 'SUB · 500 EPS',
      statusLabel: 'Tamat',
      aniListId: 1735,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '100166',
      title: 'Boku no Hero Academia 3',
      japaneseTitle: '僕のヒーローアカデミア３',
      rating: 7.9,
      releaseYear: 2018,
      genres: ['Action', 'Adventure', 'Comedy', 'Drama'],
      description:
          'Summer is here, and the heroes of Class 1-A and 1-B are in for the toughest training camp of their lives! A group of seasoned pros pushes everyone\'s Quirks to new heights as the...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx100166-jUCZYbzn2XLw.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/100166-k7RXwN5vZg0r.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/100166-k7RXwN5vZg0r.jpg',
      episodeInfo: 'SUB · 25 EPS',
      statusLabel: 'Tamat',
      aniListId: 100166,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '9253',
      title: 'Steins;Gate',
      japaneseTitle: 'シュタインズ・ゲート',
      rating: 8.9,
      releaseYear: 2011,
      genres: ['Drama', 'Psychological', 'Sci-Fi', 'Thriller'],
      description:
          'Self-proclaimed mad scientist Okabe Rintarou lives in a small room in Akihabara, where he invents "future gadgets" with fellow lab members Shiina Mayuri, his air-headed childhoo...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx9253-tIUXF2gfU8Sg.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/n9253-JIhmKgBKsWUN.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/n9253-JIhmKgBKsWUN.jpg',
      episodeInfo: 'SUB · 24 EPS',
      statusLabel: 'Tamat',
      aniListId: 9253,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '97940',
      title: 'Black Clover',
      japaneseTitle: 'ブラッククローバー',
      rating: 7.9,
      releaseYear: 2017,
      genres: ['Action', 'Adventure', 'Comedy', 'Fantasy'],
      description:
          'In a world where magic is everything, Asta and Yuno are both found abandoned at a church on the same day. While Yuno is gifted with exceptional magical powers, Asta is the only ...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx97940-fyh8o7gNbha0.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/97940-1URQdQ4U1a0b.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/97940-1URQdQ4U1a0b.jpg',
      episodeInfo: 'SUB · 170 EPS',
      statusLabel: 'Tamat',
      aniListId: 97940,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '20464',
      title: 'Haikyuu!!',
      japaneseTitle: 'ハイキュー!!',
      rating: 8.3,
      releaseYear: 2014,
      genres: ['Comedy', 'Drama', 'Sports'],
      description:
          'Ever since having witnessed the "Little Giant" and his astonishing skills on the volleyball court, Shouyou Hinata has been bewitched by the dynamic nature of the sport. Even tho...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx20464-ooZUyBe4ptp9.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20464-PpYjO9cPN1gs.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20464-PpYjO9cPN1gs.jpg',
      episodeInfo: 'SUB · 25 EPS',
      statusLabel: 'Tamat',
      aniListId: 20464,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '101291',
      title: 'Seishun Buta Yarou wa Bunny Girl Senpai no Yume wo Minai',
      japaneseTitle: '青春ブタ野郎はバニーガール先輩の夢を見ない',
      rating: 8.1,
      releaseYear: 2018,
      genres: [
        'Comedy',
        'Drama',
        'Mystery',
        'Psychological',
        'Romance',
        'Supernatural'
      ],
      description:
          'There\'s a rumor about a mysterious phenomenon called "puberty syndrome." For example, Sakuta Azusagawa is a high school student who suddenly sees a bunny girl appear in front of...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx101291-wfEdgPqtfU0l.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/n101291-fqIUvQ6apEtD.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/n101291-fqIUvQ6apEtD.jpg',
      episodeInfo: 'SUB · 13 EPS',
      statusLabel: 'Tamat',
      aniListId: 101291,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '140960',
      title: 'SPY×FAMILY',
      japaneseTitle: 'SPY×FAMILY',
      rating: 8.3,
      releaseYear: 2022,
      genres: ['Action', 'Comedy', 'Slice of Life', 'Supernatural'],
      description:
          'Everyone has a part of themselves they cannot show to anyone else. At a time when all nations of the world were involved in a fierce war of information happening behind closed d...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx140960-Kb6R5nYQfjmP.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/140960-Z7xSvkRxHKfj.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/140960-Z7xSvkRxHKfj.jpg',
      episodeInfo: 'SUB · 12 EPS',
      statusLabel: 'Tamat',
      aniListId: 140960,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '124080',
      title: 'Horimiya',
      japaneseTitle: 'ホリミヤ',
      rating: 8.1,
      releaseYear: 2021,
      genres: ['Comedy', 'Romance', 'Slice of Life'],
      description:
          'A secret life is the one thing they have in common. At school, Hori is a prim and perfect social butterfly, but the truth is she\'s a brash homebody. Meanwhile, under a gloomy fa...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx124080-3i22mRVPBS0T.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/124080-ARyLAHHgikRq.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/124080-ARyLAHHgikRq.jpg',
      episodeInfo: 'SUB · 13 EPS',
      statusLabel: 'Tamat',
      aniListId: 124080,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '4224',
      title: 'Toradora!',
      japaneseTitle: 'とらドラ！',
      rating: 7.7,
      releaseYear: 2008,
      genres: ['Comedy', 'Drama', 'Romance', 'Slice of Life'],
      description:
          'Ryuuji Takasu is a gentle high school student with a love for housework; but in contrast to his kind nature, he has an intimidating face that often gets him labeled as a delinqu...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx4224-PXVMBLNwy2aF.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/4224-iPUOHdMde27j.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/4224-iPUOHdMde27j.jpg',
      episodeInfo: 'SUB · 25 EPS',
      statusLabel: 'Tamat',
      aniListId: 4224,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '19815',
      title: 'No Game No Life',
      japaneseTitle: 'ノーゲーム・ノーライフ',
      rating: 7.7,
      releaseYear: 2014,
      genres: ['Adventure', 'Comedy', 'Ecchi', 'Fantasy'],
      description:
          'Bored with life and considering the real world to be just a “crappy game,” savvy sibling shut-ins Sora and Shiro have withdrawn into their own fantasy world filled with video ga...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/b19815-sEOQ9yQaPKlk.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/19815-BqbuD0wyBS3P.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/19815-BqbuD0wyBS3P.jpg',
      episodeInfo: 'SUB · 12 EPS',
      statusLabel: 'Tamat',
      aniListId: 19815,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '104276',
      title: 'Boku no Hero Academia 4',
      japaneseTitle: '僕のヒーローアカデミア４',
      rating: 7.8,
      releaseYear: 2019,
      genres: ['Action', 'Adventure', 'Comedy', 'Drama', 'Sci-Fi'],
      description:
          'The villain world teeters on the brink of war now that All For One is out of the picture. Shigaraki of the League of Villains squares off with Overhaul of the yakuza, vying for ...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx104276-SnEowMvesWIE.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/104276-PQO1pcNzzWT0.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/104276-PQO1pcNzzWT0.jpg',
      episodeInfo: 'SUB · 25 EPS',
      statusLabel: 'Tamat',
      aniListId: 104276,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '269',
      title: 'BLEACH',
      japaneseTitle: 'BLEACH',
      rating: 7.9,
      releaseYear: 2004,
      genres: ['Action', 'Adventure', 'Supernatural'],
      description:
          'Ichigo Kurosaki is a rather normal high school student apart from the fact he has the ability to see ghosts. This ability never impacted his life in a major way until the day he...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx269-d2GmRkJbMopq.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/269-08ar2HJOUAuL.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/269-08ar2HJOUAuL.jpg',
      episodeInfo: 'SUB · 366 EPS',
      statusLabel: 'Tamat',
      aniListId: 269,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '20789',
      title: 'Nanatsu no Taizai',
      japaneseTitle: '七つの大罪',
      rating: 7.2,
      releaseYear: 2014,
      genres: [
        'Action',
        'Adventure',
        'Comedy',
        'Ecchi',
        'Fantasy',
        'Supernatural'
      ],
      description:
          'When they were accused of trying to overthrow the monarchy, the feared warriors the Seven Deadly Sins were sent into exile. Princess Elizabeth discovers the truth - the Sins wer...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx20789-Ma5ouSYPkru9.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20789-qwG9GcxIrmVE.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20789-qwG9GcxIrmVE.jpg',
      episodeInfo: 'SUB · 24 EPS',
      statusLabel: 'Tamat',
      aniListId: 20789,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '21202',
      title: 'Kono Subarashii Sekai ni Shukufuku wo!',
      japaneseTitle: 'この素晴らしい世界に祝福を！',
      rating: 7.9,
      releaseYear: 2016,
      genres: ['Adventure', 'Comedy', 'Ecchi', 'Fantasy'],
      description:
          'Kazuma Satou decides that today is the day to get out of the house for a bit. Since he dies, pointlessly, it\'s clearly a bad choice. The goddess who greets him in the afterlife,...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx21202-mPOr80AEjUcZ.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21202-UWijdV7RMnXo.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21202-UWijdV7RMnXo.jpg',
      episodeInfo: 'SUB · 10 EPS',
      statusLabel: 'Tamat',
      aniListId: 21202,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '112151',
      title: 'Kimetsu no Yaiba: Mugen Ressha-hen',
      japaneseTitle: '鬼滅の刃 無限列車編',
      rating: 8.3,
      releaseYear: 2020,
      genres: [
        'Action',
        'Adventure',
        'Drama',
        'Fantasy',
        'Mystery',
        'Supernatural'
      ],
      description:
          'This Demon Slayer movie sees Tanjiro Kamado and friends from the Demon Slayer corps board the Infinity Train on a new mission to investigate a mysterious series of disappearance...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx112151-1qlQwPB1RrJe.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/112151-eHCBz19nf2yC.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/112151-eHCBz19nf2yC.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 112151,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '99423',
      title: 'Darling in the Franxx',
      japaneseTitle: 'ダーリン・イン・ザ・フランキス',
      rating: 6.9,
      releaseYear: 2018,
      genres: [
        'Action',
        'Drama',
        'Mecha',
        'Psychological',
        'Romance',
        'Sci-Fi'
      ],
      description:
          'The distant future: Humanity established the mobile fort city, Plantation, upon the ruined wasteland. Within the city were pilot quarters, Mistilteinn, otherwise known as the “B...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/nx99423-8MBxtwCeHf8B.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/99423-OQfem628gdxD.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/99423-OQfem628gdxD.jpg',
      episodeInfo: 'SUB · 24 EPS',
      statusLabel: 'Tamat',
      aniListId: 99423,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '145064',
      title: 'Jujutsu Kaisen 2nd Season',
      japaneseTitle: '呪術廻戦 第2期',
      rating: 8.6,
      releaseYear: 2023,
      genres: ['Action', 'Drama', 'Supernatural'],
      description:
          'The past comes to light when second-year students Satoru Gojou and Suguru Getou are tasked with escorting young Riko Amanai to Master Tengen. But when a non-sorcerer user tries ...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx145064-hSNRJM03pvv1.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/145064-esDtAY2He7sk.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/145064-esDtAY2He7sk.jpg',
      episodeInfo: 'SUB · 23 EPS',
      statusLabel: 'Tamat',
      aniListId: 145064,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '20623',
      title: 'Kiseijuu: Sei no Kakuritsu',
      japaneseTitle: '寄生獣 セイの格率',
      rating: 8.1,
      releaseYear: 2014,
      genres: ['Action', 'Drama', 'Horror', 'Psychological', 'Sci-Fi'],
      description:
          'They arrive in silence and darkness. They descend from the skies. They have a hunger for human flesh. They are everywhere. They are parasites, alien creatures who must invade–an...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx20623-dUARfggnNDOe.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20623-xb9PPf8rGOsG.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20623-xb9PPf8rGOsG.jpg',
      episodeInfo: 'SUB · 24 EPS',
      statusLabel: 'Tamat',
      aniListId: 20623,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '30',
      title: 'Shin Seiki Evangelion',
      japaneseTitle: '新世紀エヴァンゲリオン',
      rating: 8.3,
      releaseYear: 1995,
      genres: [
        'Action',
        'Drama',
        'Mecha',
        'Mystery',
        'Psychological',
        'Sci-Fi'
      ],
      description:
          'In the year 2015, the Angels, huge, tremendously powerful, alien war machines, appear in Tokyo for the second time. The only hope for Mankind\'s survival lies in the Evangelion, ...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx30-AI1zr74Dh4ye.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/30-gEMoHHIqxDgN.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/30-gEMoHHIqxDgN.jpg',
      episodeInfo: 'SUB · 26 EPS',
      statusLabel: 'Tamat',
      aniListId: 30,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '142329',
      title: 'Kimetsu no Yaiba: Yuukaku-hen',
      japaneseTitle: '鬼滅の刃 遊郭編',
      rating: 8.5,
      releaseYear: 2022,
      genres: ['Action', 'Adventure', 'Fantasy', 'Supernatural'],
      description:
          'After visiting the Rengoku residence, Tanjirou and his comrades volunteer for a mission within the Entertainment District, a place where desires are sold and demons dwell. They ...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx142329-kET1PIXJv2eW.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/142329-i413SzLmToZN.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/142329-i413SzLmToZN.jpg',
      episodeInfo: 'SUB · 11 EPS',
      statusLabel: 'Tamat',
      aniListId: 142329,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '105310',
      title: 'Enen no Shouboutai',
      japaneseTitle: '炎炎ノ消防隊',
      rating: 7.6,
      releaseYear: 2019,
      genres: ['Action', 'Drama', 'Sci-Fi', 'Supernatural'],
      description:
          'Year 198 of the Solar Era in Tokyo, special fire brigades are fighting against a phenomenon called spontaneous human combustion where human beings are turned into living inferno...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx105310-2PKUvoaA6fTn.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/105310-ygGL9yweZM2Q.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/105310-ygGL9yweZM2Q.jpg',
      episodeInfo: 'SUB · 24 EPS',
      statusLabel: 'Tamat',
      aniListId: 105310,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '14719',
      title: 'JoJo no Kimyou na Bouken (TV)',
      japaneseTitle: 'ジョジョの奇妙な冒険 (TV)',
      rating: 7.7,
      releaseYear: 2012,
      genres: ['Action', 'Adventure', 'Supernatural'],
      description:
          'Beginning its tale in 19th century England, young aristocrat Jonathan Joestar finds himself locked in bitter rivalry with Dio Brando, a low-born boy who Jonathan\'s father took u...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx14719-VT5dRzTBSZ0w.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/14719-m7Hv2AxcNNjM.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/14719-m7Hv2AxcNNjM.jpg',
      episodeInfo: 'SUB · 26 EPS',
      statusLabel: 'Tamat',
      aniListId: 14719,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '97668',
      title: 'One Punch Man 2',
      japaneseTitle: 'ワンパンマン 2',
      rating: 7.4,
      releaseYear: 2019,
      genres: ['Action', 'Comedy', 'Sci-Fi', 'Supernatural'],
      description:
          'Saitama is a hero who only became a hero for fun. After three years of “special training,” he’s become so strong that he’s practically invincible. In fact, he’s too strong—even ...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx97668-nC8gQrXVxt7k.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/97668-8Yo3iH2fxbKR.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/97668-8Yo3iH2fxbKR.jpg',
      episodeInfo: 'SUB · 12 EPS',
      statusLabel: 'Tamat',
      aniListId: 97668,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '20931',
      title: 'Death Parade',
      japaneseTitle: 'デス・パレード',
      rating: 8,
      releaseYear: 2015,
      genres: ['Drama', 'Mystery', 'Psychological', 'Supernatural', 'Thriller'],
      description:
          'When two people die at the same time, they’re sent to a place that’s neither heaven nor hell—a lavish bar between worlds where the stakes are high and the rules are simple: if y...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/nx20931-bktYqOcxPERi.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20931-xDhiTPZmtS3u.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20931-xDhiTPZmtS3u.jpg',
      episodeInfo: 'SUB · 12 EPS',
      statusLabel: 'Tamat',
      aniListId: 20931,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '99263',
      title: 'Tate no Yuusha no Nariagari',
      japaneseTitle: '盾の勇者の成り上がり',
      rating: 7.6,
      releaseYear: 2019,
      genres: ['Action', 'Adventure', 'Fantasy'],
      description:
          'Naofumi Iwatani, an uncharismatic Otaku who spends his days on games and manga, suddenly finds himself summoned to a parallel universe! He discovers he is one of four heroes equ...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx99263-LcazQwdlWzMy.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/99263-IwkmdCTsDY1t.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/99263-IwkmdCTsDY1t.jpg',
      episodeInfo: 'SUB · 25 EPS',
      statusLabel: 'Tamat',
      aniListId: 99263,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '9919',
      title: 'Ao no Exorcist',
      japaneseTitle: '青の祓魔師',
      rating: 7.2,
      releaseYear: 2011,
      genres: ['Action', 'Fantasy', 'Supernatural'],
      description:
          'This world consists of two dimensions joined as one, like a mirror. The first is the world in which the humans live, Assiah. The other is the world of demons, Gehenna. Ordinaril...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx9919-nXS7JOZrWHfS.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/9919-S5idQm3GbZ80.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/9919-S5idQm3GbZ80.jpg',
      episodeInfo: 'SUB · 25 EPS',
      statusLabel: 'Tamat',
      aniListId: 9919,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '98314',
      title: 'Kakegurui',
      japaneseTitle: '賭ケグルイ',
      rating: 7,
      releaseYear: 2017,
      genres: ['Drama', 'Mystery', 'Psychological'],
      description:
          'During daylight hours, an exclusive, elite private school prepares its illustrious students for careers in business, politics, and high society. But when darkness falls, the hal...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/b98314-TSJykxVwCCQN.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/98314-gwgiHiJOj2ls.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/98314-gwgiHiJOj2ls.jpg',
      episodeInfo: 'SUB · 12 EPS',
      statusLabel: 'Tamat',
      aniListId: 98314,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '20594',
      title: 'Sword Art Online II',
      japaneseTitle: 'ソードアート・オンライン II',
      rating: 6.5,
      releaseYear: 2014,
      genres: ['Action', 'Adventure', 'Fantasy', 'Sci-Fi'],
      description:
          'One year after the SAO incident, Kirito is approached by Seijiro Kikuoka from Japan\'s Ministry of Internal Affairs and Communications Department "VR Division" with a rather pecu...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/nx20594-FhRgZ1H9Istt.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20594-BZOLwqidcS1G.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/20594-BZOLwqidcS1G.jpg',
      episodeInfo: 'SUB · 24 EPS',
      statusLabel: 'Tamat',
      aniListId: 20594,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '98659',
      title: 'Youkoso Jitsuryoku Shijou Shugi no Kyoushitsu e',
      japaneseTitle: 'ようこそ実力至上主義の教室へ',
      rating: 7.6,
      releaseYear: 2017,
      genres: ['Drama', 'Psychological'],
      description:
          'Koudo Ikusei Senior High School is a leading school with state-of-the-art facilities. The students there have the freedom to wear any hairstyle and bring any personal effects th...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx98659-WNyPLIZDpGGY.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/98659-u46B5RCNl9il.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/98659-u46B5RCNl9il.jpg',
      episodeInfo: 'SUB · 12 EPS',
      statusLabel: 'Tamat',
      aniListId: 98659,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '131573',
      title: 'Jujutsu Kaisen 0',
      japaneseTitle: '呪術廻戦 0',
      rating: 8.3,
      releaseYear: 2021,
      genres: ['Action', 'Supernatural'],
      description:
          'Yuta Okkotsu is a nervous high school student who is suffering from a serious problem—his childhood friend Rika has turned into a curse and won\'t leave him alone. Since Rika is ...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx131573-rpl82vDEDRm6.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/131573-3veuVz5p0z2I.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/131573-3veuVz5p0z2I.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 131573,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '6547',
      title: 'Angel Beats!',
      japaneseTitle: 'Angel Beats!',
      rating: 7.7,
      releaseYear: 2010,
      genres: ['Action', 'Comedy', 'Drama', 'Supernatural'],
      description:
          'Otonashi wakes up in the afterlife to find out he has no memories of his life before death. Desperate to survive in a war that could yield another unfortunate fate, he joins the...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx6547-SYexAn5aFyss.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/6547-YUUiSjKyxxeQ.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/6547-YUUiSjKyxxeQ.jpg',
      episodeInfo: 'SUB · 13 EPS',
      statusLabel: 'Tamat',
      aniListId: 6547,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '112641',
      title: 'Kaguya-sama wa Kokurasetai?: Tensaitachi no Renai Zunousen',
      japaneseTitle: 'かぐや様は告らせたい？～天才たちの恋愛頭脳戦～',
      rating: 8.5,
      releaseYear: 2020,
      genres: ['Comedy', 'Psychological', 'Romance', 'Slice of Life'],
      description:
          'After a slow but eventful summer vacation, Shuchiin Academy\'s second term is now starting in full force. As August transitions into September, Miyuki Shirogane\'s birthday looms ...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx112641-zoGC8d6FaPXU.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/112641-mKZe0zng0ndV.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/112641-mKZe0zng0ndV.jpg',
      episodeInfo: 'SUB · 12 EPS',
      statusLabel: 'Tamat',
      aniListId: 112641,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '117193',
      title: 'Boku no Hero Academia 5',
      japaneseTitle: '僕のヒーローアカデミア５',
      rating: 7.3,
      releaseYear: 2021,
      genres: ['Action', 'Adventure', 'Comedy', 'Sci-Fi'],
      description:
          'The rivalry between Class 1-A and Class 1-B heats up in a joint training battle. Eager to be a part of the hero course, brainwashing buff Shinso is tasked with competing on both...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx117193-E75BlZmDh1aB.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/117193-37OySoeOMN0z.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/117193-37OySoeOMN0z.jpg',
      episodeInfo: 'SUB · 25 EPS',
      statusLabel: 'Tamat',
      aniListId: 117193,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '18679',
      title: 'Kill la Kill',
      japaneseTitle: 'キルラキル',
      rating: 7.9,
      releaseYear: 2013,
      genres: ['Action', 'Comedy', 'Ecchi'],
      description:
          'After the murder of her father, Ryuuko Matoi has been wandering the land in search of his killer. Following her only lead—the missing half of his invention, the Scissor Blade—sh...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/b18679-lbkq7iYESoFW.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/18679-rpC99hxBxaMn.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/18679-rpC99hxBxaMn.jpg',
      episodeInfo: 'SUB · 24 EPS',
      statusLabel: 'Tamat',
      aniListId: 18679,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '431',
      title: 'Howl no Ugoku Shiro',
      japaneseTitle: 'ハウルの動く城',
      rating: 8.5,
      releaseYear: 2004,
      genres: ['Adventure', 'Drama', 'Fantasy', 'Romance'],
      description:
          'Sophie, a quiet girl working in a hat shop, finds her life thrown into turmoil when she is literally swept off her feet by a handsome but mysterious wizard named Howl. The vain ...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx431-o8Lj3XkjHm2k.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/431-fLBlvTgdqLCz.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/431-fLBlvTgdqLCz.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 431,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '164',
      title: 'Mononoke-hime',
      japaneseTitle: 'もののけ姫',
      rating: 8.5,
      releaseYear: 1997,
      genres: ['Action', 'Adventure', 'Drama', 'Fantasy'],
      description:
          'When an Emishi village is attacked by a fierce demon boar, the young prince Ashitaka puts his life at stake to defend his tribe. With its dying breath, the beast curses the prin...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx164-ySuGzCWVw2cL.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/164-Aj6MINy7VTfs.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/164-Aj6MINy7VTfs.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 164,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '523',
      title: 'Tonari no Totoro',
      japaneseTitle: 'となりのトトロ',
      rating: 8.1,
      releaseYear: 1988,
      genres: ['Adventure', 'Fantasy', 'Slice of Life', 'Supernatural'],
      description:
          'Follow the adventures of Satsuki and her four-year-old sister Mei when they move into a new home in the countryside. To their delight they discover that their new neighbor is a ...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx523-fErBvxOHP7IX.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/523-rl12Q0av1fCr.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/523-rl12Q0av1fCr.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 523,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '104157',
      title: 'Seishun Buta Yarou wa Yumemiru Shoujo no Yume wo Minai',
      japaneseTitle: '青春ブタ野郎はゆめみる少女の夢を見ない',
      rating: 8.4,
      releaseYear: 2019,
      genres: ['Drama', 'Psychological', 'Romance', 'Supernatural'],
      description:
          'In Fujisawa, where the skies are bright and the seas glisten, Sakuta Azusagawa is in his second year of high school. His blissful days with his girlfriend and upperclassman, Mai...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx104157-rk99XI56PaIC.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/104157-PS7tfPpvJKhk.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/104157-PS7tfPpvJKhk.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 104157,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '32',
      title: 'Shin Seiki Evangelion Movie: Air / Magokoro wo, Kimi ni',
      japaneseTitle: '新世紀エヴァンゲリオン劇場版 Air/まごころを、君に',
      rating: 8.6,
      releaseYear: 1997,
      genres: ['Action', 'Drama', 'Mecha', 'Psychological', 'Sci-Fi'],
      description:
          'Shinji Ikari is left emotionally comatose after the death of a dear friend. With his son mentally unable to pilot the humanoid robot Evangelion Unit-01, Gendou Ikari\'s NERV race...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx32-5JYsv0wc122I.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/n32-BH9yHJBQqeOa.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/n32-BH9yHJBQqeOa.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 32,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '171627',
      title: 'Chainsaw Man: Reze-hen',
      japaneseTitle: 'チェンソーマン レゼ篇',
      rating: 9,
      releaseYear: 2025,
      genres: ['Action', 'Drama', 'Horror', 'Romance', 'Supernatural'],
      description:
          'Denji became “Chainsaw Man”, a boy with a devil’s heart, and is now part of Special Division 4’s devil hunters. After a date with Makima, the woman of his dreams, Denji takes sh...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx171627-ZN9D7P46yHnw.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/171627-7esVHhgw69rn.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/171627-7esVHhgw69rn.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 171627,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '16782',
      title: 'Kotonoha no Niwa',
      japaneseTitle: '言の葉の庭',
      rating: 7.5,
      releaseYear: 2013,
      genres: ['Drama', 'Psychological', 'Romance', 'Slice of Life'],
      description:
          'Some people revel and play in the rain; others dread it and hide at the first drop. For high school student Takao, a summer shower is a source of artistic inspiration… but when ...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx16782-qpFGk18UqaHn.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/16782.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/16782.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 16782,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '102976',
      title: 'Kono Subarashii Sekai ni Shukufuku wo! Kurenai Densetsu',
      japaneseTitle: 'この素晴らしい世界に祝福を！紅伝説',
      rating: 8.2,
      releaseYear: 2019,
      genres: [
        'Action',
        'Adventure',
        'Comedy',
        'Ecchi',
        'Fantasy',
        'Supernatural'
      ],
      description:
          'A video game-loving shut-in, Satou Kazuma\'s life should\'ve ended when he was hit by a truck, but through a twist of fate, he ends up reincarnating in another world--and dragging...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx102976-2Yi5icRbjukO.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/102976-xv7fCzBwQ7GU.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/102976-xv7fCzBwQ7GU.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 102976,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '47',
      title: 'AKIRA',
      japaneseTitle: 'AKIRA',
      rating: 7.9,
      releaseYear: 1988,
      genres: [
        'Action',
        'Adventure',
        'Horror',
        'Psychological',
        'Sci-Fi',
        'Supernatural'
      ],
      description:
          'It\'s the year 2019, thirty-one years have passed since the start of World War III. A top-secret child with amazing powers of the mind breaks free from custody and accidentally g...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx47-4CR68arv452h.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/47-fof8HqtNDtvx.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/47-fof8HqtNDtvx.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 47,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '100723',
      title: 'Boku no Hero Academia THE MOVIE: Futari no Hero',
      japaneseTitle: '僕のヒーローアカデミア THE MOVIE 〜2人の英雄〜',
      rating: 7.4,
      releaseYear: 2018,
      genres: ['Action', 'Comedy', 'Drama', 'Sci-Fi'],
      description:
          'The climactic finals are over, and U.A. is getting ready for the summer training camp. Deku and All Might receive an invitation from a certain person to go overseas to a giant a...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx100723-7f5e1BCTCDoB.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/100723-B3tiFsddYmfF.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/100723-B3tiFsddYmfF.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 100723,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '178788',
      title: 'Kimetsu no Yaiba: Mugenjou-hen Movie 1 - Akaza Sairai',
      japaneseTitle: '劇場版「鬼滅の刃」無限城編 第一章 猗窩座再来',
      rating: 8.6,
      releaseYear: 2025,
      genres: ['Action', 'Adventure', 'Drama', 'Fantasy', 'Supernatural'],
      description:
          'Tanjiro Kamado – a boy who joined an organization dedicated to hunting down demons called the Demon Slayer Corps after his younger sister Nezuko was turned into a demon. While g...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx178788-zm3gtpB9TpRt.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/178788-tSHb5MiaNBNL.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/178788-tSHb5MiaNBNL.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 178788,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '142770',
      title: 'Suzume no Tojimari',
      japaneseTitle: 'すずめの戸締まり',
      rating: 8.1,
      releaseYear: 2022,
      genres: ['Adventure', 'Fantasy', 'Mystery', 'Supernatural'],
      description:
          'The story follows Suzume, a 17-year-old girl from a quiet Kyushu town who meets a young man looking for a door. They find a door within ruins in the mountain, and Suzume opens i...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx142770-dDaDIRnsv5jN.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/142770-YgESt2HJXlNg.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/142770-YgESt2HJXlNg.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 142770,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '578',
      title: 'Hotaru no Haka',
      japaneseTitle: '火垂るの墓',
      rating: 8.3,
      releaseYear: 1988,
      genres: ['Drama'],
      description:
          'In the aftermath of a World War II bombing, two orphaned children struggle to survive in the Japanese countryside. To Seita and his four-year-old sister, the helplessness and in...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx578-vU6XcOlb1XFU.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/578.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/578.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 578,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '103047',
      title: 'Violet Evergarden Movie',
      japaneseTitle: '劇場版 ヴァイオレット・エヴァーガーデン',
      rating: 8.7,
      releaseYear: 2020,
      genres: ['Drama', 'Fantasy', 'Slice of Life'],
      description:
          'While writing other people’s emotions, she may have neglected her own. Violet Evergarden, the child soldier turned Auto Memory Doll, writes letters that evoke the words her clie...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx103047-odblDHHEdehK.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/103047-Tjvsh5w1XZP4.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/103047-Tjvsh5w1XZP4.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 103047,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '21403',
      title: 'Sword Art Online: Ordinal Scale',
      japaneseTitle: 'ソードアート・オンライン -オーディナル・スケール-',
      rating: 7.3,
      releaseYear: 2017,
      genres: ['Action', 'Adventure', 'Fantasy', 'Romance', 'Sci-Fi'],
      description:
          'In 2022, the world of virtual reality was upended by the arrival of a new invention from a genius programmer, Akihiko Kayaba. Called NerveGear, it was the first full-dive system...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/nx21403-k8DZhZ3x1BCO.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21403-3CvHjmnIays3.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21403-3CvHjmnIays3.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 21403,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '12355',
      title: 'Ookami Kodomo no Ame to Yuki',
      japaneseTitle: 'おおかみこどもの雨と雪',
      rating: 8.3,
      releaseYear: 2012,
      genres: ['Drama', 'Fantasy', 'Romance', 'Slice of Life'],
      description:
          'The theme of the film is the love between parents and children. The story covers 13 years and begins with a 19-year-old college student named Hana who encounters and falls in "f...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx12355-wNsvhEsXEgrH.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/12355.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/12355.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 12355,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '114963',
      title: 'Nakitai Watashi wa Neko wo Kaburu',
      japaneseTitle: '泣きたい私は猫をかぶる',
      rating: 7.3,
      releaseYear: 2020,
      genres: ['Drama', 'Fantasy', 'Romance'],
      description:
          'Miyo Sasaki is an energetic high school girl who comes from a broken family consisting of her unconfident father and an overly invested stepmother, whose attempts at connecting ...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx114963-QWMbi5ttovSK.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/114963-UiyoYE6udFpW.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/114963-UiyoYE6udFpW.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 114963,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '2890',
      title: 'Gake no Ue no Ponyo',
      japaneseTitle: '崖の上のポニョ',
      rating: 8,
      releaseYear: 2008,
      genres: ['Adventure', 'Fantasy'],
      description:
          'A young boy named Sosuke rescues a goldfish named Ponyo, and they embark on a fantastic journey of friendship and discovery before Ponyo\'s father, a powerful sorcerer, forces he...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx2890-wcNtFr6aUYOR.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/2890-9ABkcfl2a7xS.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/2890-9ABkcfl2a7xS.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 2890,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '113596',
      title: 'Josee to Tora to Sakanatachi',
      japaneseTitle: 'ジョゼと虎と魚たち',
      rating: 8.2,
      releaseYear: 2020,
      genres: ['Drama', 'Romance', 'Slice of Life'],
      description:
          'The story centers on the relationship between Tsuneo and Josee. Tsuneo is a university student, and Josee is a young girl who has rarely gone out of the house by herself due to ...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx113596-LKA0bYJGjLnB.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/113596-8r3fCSFgQHIY.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/113596-8r3fCSFgQHIY.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 113596,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '512',
      title: 'Majo no Takkyuubin',
      japaneseTitle: '魔女の宅急便',
      rating: 8.1,
      releaseYear: 1989,
      genres: ['Adventure', 'Drama', 'Fantasy', 'Slice of Life'],
      description:
          'Kiki is an enterprising young girl who must follow tradition to become a full-fledged witch. Venturing out with only her chatty black cat, Jiji, Kiki flies off for the adventure...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx512-UwP8X4BR8YoM.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/512-Ssp3EE2NdeoA.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/512-Ssp3EE2NdeoA.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 512,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '43',
      title: 'GHOST IN THE SHELL: Koukaku Kidoutai',
      japaneseTitle: 'GHOST IN THE SHELL / 攻殻機動隊',
      rating: 8,
      releaseYear: 1995,
      genres: ['Action', 'Psychological', 'Sci-Fi'],
      description:
          'In the year 2029, Niihama City has become a technologically advanced metropolis. Due to great improvements in cybernetics, its citizens are able to replace their limbs with robo...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx43-Y6EjeEMM14dj.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/43-uDbk1jrG9yod.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/43-uDbk1jrG9yod.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 43,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '108553',
      title: 'Boku no Hero Academia THE MOVIE: Heroes:Rising',
      japaneseTitle: '僕のヒーローアカデミア THE MOVIE ヒーローズ:ライジング',
      rating: 7.8,
      releaseYear: 2019,
      genres: ['Action', 'Sci-Fi'],
      description:
          'The aspiring heroes of UA Class 1-A have been given a new training opportunity during their winter break: To establish and maintain their own professional Hero Agency on the idy...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx108553-yOLfFogpWnTF.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/108553-rEe0n22hRkPH.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/108553-rEe0n22hRkPH.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 108553,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '2236',
      title: 'Toki wo Kakeru Shoujo',
      japaneseTitle: '時をかける少女',
      rating: 7.8,
      releaseYear: 2006,
      genres: ['Drama', 'Romance', 'Sci-Fi'],
      description:
          'The power to travel through time... It can be used for the good of humanity, or just selfishly abused. While many may fantasize about obtaining such a power, it has become nothi...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx2236-tH5fWFkHyVGg.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/2236-rY0fvv53JIOB.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/2236-rY0fvv53JIOB.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 2236,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '9260',
      title: 'Kizumonogatari I: Tekketsu-hen',
      japaneseTitle: '傷物語〈Ⅰ鉄血篇〉',
      rating: 8.3,
      releaseYear: 2016,
      genres: [
        'Action',
        'Drama',
        'Ecchi',
        'Mystery',
        'Psychological',
        'Supernatural'
      ],
      description:
          'First season of the Monogatari Series, part 2/6. Contains the arc Koyomi Vamp from the Kizumonogatari light novel. March 25th—just another day during spring break. Koyomi Ararag...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx9260-cl7sczYOpTeW.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/9260-69LbBxcWN2tA.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/9260-69LbBxcWN2tA.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 9260,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '100643',
      title: 'Made in Abyss: Fukaki Tamashii no Reimei',
      japaneseTitle: 'メイドインアビス 深き魂の黎明',
      rating: 8.5,
      releaseYear: 2020,
      genres: [
        'Action',
        'Adventure',
        'Drama',
        'Fantasy',
        'Horror',
        'Mystery',
        'Psychological',
        'Sci-Fi'
      ],
      description:
          'Dawn of the Deep Soul continues the epic adventure of plucky Riko and Reg who are joined by their new friend Nanachi. Together they descend into the Abyss’ treacherous fifth lay...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx100643-fPH9OgEKKvcI.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/100643-9cSyQS0R5u0o.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/100643-9cSyQS0R5u0o.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 100643,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '1943',
      title: 'Paprika',
      japaneseTitle: 'パプリカ',
      rating: 7.9,
      releaseYear: 2006,
      genres: ['Fantasy', 'Mystery', 'Psychological', 'Sci-Fi', 'Thriller'],
      description:
          'Prepare to enter the realm of fantasy and imagination where reality and dreams collide in a kaleidoscopic mindscape of sheer visual genius. The magical tale centers on a revolut...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/b1943-jMCEYL1Ixmgc.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/1943.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/1943.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 1943,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '7311',
      title: 'Suzumiya Haruhi no Shoushitsu',
      japaneseTitle: '涼宮ハルヒの消失',
      rating: 8.6,
      releaseYear: 2010,
      genres: ['Drama', 'Mystery', 'Sci-Fi', 'Supernatural'],
      description:
          'It is mid-December, and SOS Brigade chief Haruhi Suzumiya announces that the Brigade is going to hold a Christmas party in their clubroom, with Japanese hotpot for dinner. The b...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx7311-9Mfc1YRHwCCW.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/7311-LkdBCThgXouS.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/7311-LkdBCThgXouS.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 7311,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '99457',
      title: 'Sayonara no Asa ni Yakusoku no Hana wo Kazarou',
      japaneseTitle: 'さよならの朝に約束の花をかざろう',
      rating: 8.2,
      releaseYear: 2018,
      genres: ['Drama', 'Fantasy', 'Psychological'],
      description:
          'The people of Iorph live far away from the lands of men, weaving the happenings of each day into a fabric called Hibiol. They live for centuries while maintaining their youthful...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx99457-OD0xtM8NlHNQ.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/99457-OvX44AF17mEL.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/99457-OvX44AF17mEL.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 99457,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '21400',
      title: 'Kizumonogatari III: Reiketsu-hen',
      japaneseTitle: '傷物語〈Ⅲ冷血篇〉',
      rating: 8.7,
      releaseYear: 2017,
      genres: [
        'Action',
        'Drama',
        'Ecchi',
        'Mystery',
        'Psychological',
        'Supernatural'
      ],
      description:
          'First season of the Monogatari Series, part 4/6. Contains the arc Koyomi Vamp from the Kizumonogatari light novel. With help from Meme Oshino, the apparition specialist, Koyomi ...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx21400-38ykNo3j4xXo.png',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21400-5zcYUeVBptdG.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/21400-5zcYUeVBptdG.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 21400,
      hasVideoAvailable: false,
    ),
    AnimeItem(
      id: '109190',
      title: 'Violet Evergarden Gaiden: Eien to Jidou Shuki Ningyou',
      japaneseTitle: 'ヴァイオレット・エヴァーガーデン 外伝~永遠と自動手記人形~',
      rating: 8.4,
      releaseYear: 2019,
      genres: ['Drama', 'Fantasy', 'Slice of Life'],
      description:
          'Violet Evergarden comes to a private women\'s academy to tutor Isabella in the ways of being a lady. Heir to the York family, Isabella feels trapped in this new and uncomfortable...',
      posterUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/bx109190-e8mv1qdmpjLW.jpg',
      backdropUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/109190-SpM8A4w83FnR.jpg',
      bannerUrl:
          'https://s4.anilist.co/file/anilistcdn/media/anime/banner/109190-SpM8A4w83FnR.jpg',
      episodeInfo: 'SUB · MOVIE',
      statusLabel: 'Tamat',
      aniListId: 109190,
      hasVideoAvailable: false,
    ),
  ];

  static const List<AnimeItem> cachedPopularAnime = cachedTrendingAnime;
}
