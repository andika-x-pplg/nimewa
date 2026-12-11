import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/models/anime_item.dart';
import '../../data/models/my_list_entry.dart';
import '../../data/services/anilist_api_client.dart';
import '../../data/services/anime_api_client.dart';
import '../../data/services/anime_stream_service.dart';
import '../../data/services/my_list_repository.dart';
import '../../data/services/release_notification_repository.dart';
import '../../data/services/schedule_service.dart';
import '../../data/services/user_profile_repository.dart';
import '../widgets/continue_watching_strip.dart';
import '../widgets/custom_bottom_nav.dart';
import '../widgets/empty_continue_watching.dart';
import '../widgets/home_header.dart';
import '../widgets/notification_permission_dialog.dart';
import '../widgets/completed_anime_section.dart';
import '../widgets/movie_anime_section.dart';
import '../widgets/playable_anime_section.dart';
import '../widgets/spotlight_carousel.dart';
import 'completed_anime_screen.dart';
import 'anime_detail_screen.dart';
import 'anime_watch_screen.dart';
import 'explore_screen.dart';
import 'my_list_screen.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';
import 'schedule_screen.dart';

/// Main Shell Screen for Nimeva.
/// Supports switching between Home, Explore, and other tabs via CustomBottomNavBar,
/// and navigating to AnimeDetailScreen when any anime is selected.
class HomeScreen extends StatefulWidget {
  final AnimeStreamService? streamService;
  final ScheduleService? scheduleService;
  final MyListRepository? myListRepository;
  final ReleaseNotificationRepository? notificationRepository;

  /// Shows the one-time notification permission rationale on first launch
  /// (only enabled by the production splash flow).
  final bool enableFirstLaunchNotificationPrompt;

  const HomeScreen({
    super.key,
    this.streamService,
    this.scheduleService,
    this.myListRepository,
    this.notificationRepository,
    this.enableFirstLaunchNotificationPrompt = false,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  late final AnimeStreamService _streamService;
  late final ScheduleService _scheduleService;
  late final MyListRepository _myListRepo;
  late final UserProfileRepository _profileRepo;
  late final ReleaseNotificationRepository _notificationRepo;
  List<AnimeItem> _spotlightItems = AnimeApiClient.cachedTrendingAnime;
  bool _isLoadingSpotlight = false;
  String? _spotlightError;

  final ScrollController _homeScrollController = ScrollController();
  final PageController _pageController = PageController();

  @override
  void initState() {
    super.initState();
    _streamService = widget.streamService ?? const AnimeStreamService();
    _scheduleService = widget.scheduleService ?? ScheduleService();
    _myListRepo = widget.myListRepository ?? MyListRepository.instance;
    _profileRepo = UserProfileRepository.instance;
    _notificationRepo =
        widget.notificationRepository ?? ReleaseNotificationRepository.instance;
    _myListRepo.addListener(_onMyListChanged);
    _profileRepo.addListener(_onMyListChanged);
    _notificationRepo.addListener(_onMyListChanged);
    _notificationRepo.init().then((_) {
      _notificationRepo.evaluateDueReminders();
      _notificationRepo.refreshPermissionStatus();
    });
    if (widget.enableFirstLaunchNotificationPrompt) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _maybeShowFirstLaunchPermissionPrompt(),
      );
    }
    if (!_myListRepo.isInitialized && !_myListRepo.isLoading) {
      _myListRepo.init();
    }
    if (!_profileRepo.isInitialized) {
      _profileRepo.init();
    }
    _loadSpotlight();
  }

  @override
  void dispose() {
    _myListRepo.removeListener(_onMyListChanged);
    _profileRepo.removeListener(_onMyListChanged);
    _notificationRepo.removeListener(_onMyListChanged);
    super.dispose();
  }

  Future<void> _maybeShowFirstLaunchPermissionPrompt() async {
    await _notificationRepo.init();
    if (!mounted || _notificationRepo.hasPromptedForPermission) return;
    final alreadyGranted = await _notificationRepo.refreshPermissionStatus();
    if (!mounted) return;
    if (alreadyGranted) {
      await _notificationRepo.markPermissionPromptSeen(granted: true);
      return;
    }
    final accepted = await showNotificationPermissionDialog(context);
    if (!mounted) return;
    if (accepted) {
      await _notificationRepo.requestPermission();
    } else {
      await _notificationRepo.markPermissionPromptSeen(granted: false);
    }
  }

  void _openNotifications() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NotificationsScreen(
          notificationRepository: _notificationRepo,
          onNotificationTap: (mediaId) {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => AnimeDetailScreen(animeId: mediaId.toString()),
              ),
            );
          },
        ),
      ),
    );
  }

  void _onMyListChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _loadSpotlight() async {
    setState(() {
      _isLoadingSpotlight = true;
      _spotlightError = null;
    });

    try {
      final items = await _streamService.getSpotlightAnime();
      if (mounted) {
        setState(() {
          _spotlightItems = items;
          _isLoadingSpotlight = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _spotlightError = 'Gagal memuat anime unggulan.';
          _isLoadingSpotlight = false;
        });
      }
    }
  }

  void _openAnimeDetail(AnimeItem anime) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AnimeDetailScreen(
          animeId: anime.id,
          previewItem: anime,
          service: _streamService,
          myListRepository: _myListRepo,
        ),
      ),
    );
  }

  Future<void> _openWatchFromEntry(MyListEntry entry) async {
    if (!entry.hasVideoAvailable) {
      _openAnimeDetail(entry.toAnimeItem());
      return;
    }
    try {
      final detail = await _streamService.getAnimeDetail(entry.animeId);
      if (!mounted) return;
      if (detail.episodes.isEmpty) {
        _openAnimeDetail(entry.toAnimeItem());
        return;
      }
      final targetEpNum = entry.watchedEpisode > 0 ? entry.watchedEpisode : 1;
      final targetEpisode = detail.episodes.firstWhere(
        (ep) => ep.episodeNumber == targetEpNum,
        orElse: () => detail.episodes.first,
      );
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AnimeWatchScreen(
            anime: detail,
            initialEpisode: targetEpisode,
            myListRepository: _myListRepo,
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        _openAnimeDetail(entry.toAnimeItem());
      }
    }
  }

  Future<void> _handleToggleSpotlightSave(AnimeItem item) async {
    final existing = _myListRepo.findEntry(
      item.id,
      aniListId: item.aniListId,
      title: item.title,
    );
    if (existing != null) {
      final removed = await _myListRepo.removeEntry(existing.canonicalKey);
      if (!mounted || removed == null) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger?.clearSnackBars();
      messenger?.showSnackBar(
        SnackBar(
          content: Text('${removed.title} dihapus dari My List'),
          backgroundColor: AppColors.surfaceElevated,
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'Urungkan',
            textColor: AppColors.accentBlue,
            onPressed: () {
              _myListRepo.restoreEntry(removed);
            },
          ),
        ),
      );
    } else {
      await _myListRepo.toggleSaveAnime(item);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger?.clearSnackBars();
      messenger?.showSnackBar(
        SnackBar(
          content: Text('${item.title} ditambahkan ke My List'),
          backgroundColor: AppColors.surfaceElevated,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Widget _buildSpotlightSection() {
    if (_spotlightError != null) {
      return Container(
        height: 200,
        margin: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded,
                  color: AppColors.textMuted, size: 32),
              const SizedBox(height: 8),
              Text(
                _spotlightError!,
                style: AppTypography.bodySmall
                    .copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _loadSpotlight,
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.accentBlue),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                child: Text('Coba Lagi',
                    style: AppTypography.labelMedium
                        .copyWith(color: AppColors.accentBlue)),
              ),
            ],
          ),
        ),
      );
    }

    if (_isLoadingSpotlight && _spotlightItems.isEmpty) {
      return Container(
        height: 420,
        margin: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: const Center(
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppColors.accentBlue,
          ),
        ),
      );
    }

    return SpotlightCarousel(
      items: _spotlightItems,
      sectionBadge: 'HOT SPOTLIGHT',
      sectionTitle: 'ANIME POPULER',
      onWatchNow: _openAnimeDetail,
      onAddList: _handleToggleSpotlightSave,
      isSaved: (item) => _myListRepo.contains(
        item.id,
        aniListId: item.aniListId,
        title: item.title,
      ),
    );
  }

  Widget _buildHomeTab() {
    final watchingEntries = _myListRepo.entriesByStatus(MyListStatus.watching);

    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        key: const Key('home_screen_scroll_view'),
        controller: _homeScrollController,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HomeHeader(
              username: _profileRepo.username,
              showNotificationBadge: _notificationRepo.hasUnread,
              onNotificationTap: _openNotifications,
            ),
            const SizedBox(height: 8),
            _buildSpotlightSection(),
            const SizedBox(height: 20),
            if (watchingEntries.isNotEmpty)
              ContinueWatchingStrip(
                entries: watchingEntries,
                onSeeAllTap: () {
                  setState(() {
                    _currentIndex = 3;
                  });
                },
                onEntryTap: (entry) => _openAnimeDetail(entry.toAnimeItem()),
                onPlayTap: _openWatchFromEntry,
              )
            else
              EmptyContinueWatching(
                onExploreTap: () {
                  setState(() {
                    _currentIndex = 1;
                  });
                },
              ),
            const SizedBox(height: 24),
            CompletedAnimeSection(
              items: CompletedAnimeSection.selectWeeklyCompleted(
                AniListApiClient.cachedTrendingAnime,
                excludeIds: _spotlightItems.map((e) => e.id).toSet(),
              ),
              onAnimeTap: _openAnimeDetail,
              onSeeAllTap: () {
                final allCompleted =
                    CompletedAnimeSection.selectAllWeeklyCompleted(
                  AniListApiClient.cachedTrendingAnime,
                );
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CompletedAnimeScreen(
                      items: allCompleted,
                      onAnimeTap: _openAnimeDetail,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 24),
            PlayableAnimeSection(
              items: PlayableAnimeSection.selectAllPlayable(
                AniListApiClient.cachedTrendingAnime,
              ),
              scrollController: _homeScrollController,
              onAnimeTap: _openAnimeDetail,
              onSeeAllTap: () {
                final allPlayable = PlayableAnimeSection.selectAllPlayable(
                  AniListApiClient.cachedTrendingAnime,
                );
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CompletedAnimeScreen(
                      title: 'Video Tersedia',
                      subtitle:
                          '${allPlayable.length} anime bisa ditonton di Nimeva',
                      searchHint: 'Cari anime yang tersedia...',
                      items: allPlayable,
                      onAnimeTap: _openAnimeDetail,
                      showSubtitleBadge: true,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 24),
            MovieAnimeSection(
              items: MovieAnimeSection.selectAllMovies(
                AniListApiClient.cachedTrendingAnime,
              ),
              onAnimeTap: _openAnimeDetail,
              onSeeAllTap: () {
                final allMovies = MovieAnimeSection.selectAllMovies(
                  AniListApiClient.cachedTrendingAnime,
                );
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CompletedAnimeScreen(
                      title: 'Anime Movie',
                      subtitle: '${allMovies.length} film anime pilihan',
                      searchHint: 'Cari anime movie atau genre...',
                      items: allMovies,
                      onAnimeTap: _openAnimeDetail,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  void _navigateToTab(int index) {
    if (_currentIndex == index) return;
    setState(() {
      _currentIndex = index;
    });
    if (_pageController.hasClients) {
      final currentPage = _pageController.page?.round() ?? _currentIndex;
      if ((index - currentPage).abs() <= 1) {
        _pageController.animateToPage(
          index,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        );
      } else {
        _pageController.jumpToPage(index);
      }
    }
  }

  Widget _buildBody() {
    return PageView(
      controller: _pageController,
      allowImplicitScrolling: true,
      physics: const PageScrollPhysics(parent: ClampingScrollPhysics()),
      onPageChanged: (index) {
        if (_currentIndex != index) {
          setState(() {
            _currentIndex = index;
          });
        }
      },
      children: [
        RepaintBoundary(child: _KeepAliveTab(child: _buildHomeTab())),
        RepaintBoundary(
          child: _KeepAliveTab(
            child: ExploreScreen(
              streamService: _streamService,
              onAnimeTap: _openAnimeDetail,
            ),
          ),
        ),
        RepaintBoundary(
          child: _KeepAliveTab(
            child: ScheduleScreen(
              scheduleService: _scheduleService,
              notificationRepository: _notificationRepo,
              onAnimeTap: _openAnimeDetail,
            ),
          ),
        ),
        RepaintBoundary(
          child: _KeepAliveTab(
            child: MyListScreen(
              repository: _myListRepo,
              streamService: _streamService,
              onExploreTap: () => _navigateToTab(1),
            ),
          ),
        ),
        RepaintBoundary(
          child: _KeepAliveTab(
            child: ProfileScreen(
              profileRepository: _profileRepo,
              myListRepository: _myListRepo,
              streamService: _streamService,
              onNavigateTab: _navigateToTab,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      body: _buildBody(),
      bottomNavigationBar: CustomBottomNavBar(
        currentIndex: _currentIndex,
        onTap: _navigateToTab,
        pageController: _pageController,
      ),
    );
  }
}

class _KeepAliveTab extends StatefulWidget {
  const _KeepAliveTab({required this.child});

  final Widget child;

  @override
  State<_KeepAliveTab> createState() => _KeepAliveTabState();
}

class _KeepAliveTabState extends State<_KeepAliveTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
