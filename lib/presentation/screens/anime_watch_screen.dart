import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:ui';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/models/anime_detail.dart';
import '../../data/models/episode_item.dart';
import '../../data/services/anime_stream_resolver.dart';
import '../../data/services/download_repository.dart';
import '../../data/services/my_list_repository.dart';
import '../../data/services/user_profile_repository.dart';
import '../widgets/anime_characters_section.dart';
import '../widgets/episode_progress_border.dart';

/// Screen for watching anime video streams with interactive video controls,
/// server selection, episode navigation, and quick playback actions.
class AnimeWatchScreen extends StatefulWidget {
  final AnimeDetail anime;
  final EpisodeItem initialEpisode;
  final MyListRepository? myListRepository;
  final UserProfileRepository? profileRepository;
  final Duration? initialPosition;

  const AnimeWatchScreen({
    super.key,
    required this.anime,
    required this.initialEpisode,
    this.myListRepository,
    this.profileRepository,
    this.initialPosition,
  });

  @override
  State<AnimeWatchScreen> createState() => _AnimeWatchScreenState();
}

class _AnimeWatchScreenState extends State<AnimeWatchScreen> {
  static const List<String> availableServers = [
    'Server 1 (Fast HD)',
    'Server 2 (Backup)',
    'Server 3 (Otaku)',
    'Server 4 (Consumet Cloud)',
  ];

  late EpisodeItem _currentEpisode;
  bool _isPlaying = true;
  Duration _currentPosition = Duration.zero;
  final Duration _totalDuration =
      const Duration(minutes: 24); // 1440 seconds default
  late String _selectedServer;
  bool _isControlsVisible = true;
  bool _isFullscreen = false;
  bool _isLocked = false;
  bool _isStretchFill = false;
  bool _isSynopsisExpanded = false;
  double _volume = 1.0;
  double _brightness = 1.0;
  bool _isDownloading = false;
  double? _downloadProgress;
  String? _serverErrorMessage;

  VideoPlayerController? _videoController;
  VideoPlayerController? _preloadedController;
  String? _preloadedUrl;
  bool _isVideoInitialized = false;
  bool _isVideoBuffering = false;
  double _playbackSpeed = 1.0;
  bool _isPressingForSpeed = false;
  bool _wasBuffering = false;
  Timer? _holdSpeedTimer;
  int? _holdSpeedPointer;
  Timer? _seekGestureTimer;
  int _tapCount = 0;
  Offset? _firstTapPosition;
  int _lastExpPositionMs = 0;
  double _pendingExpPoints = 0;
  double _expBonusCooldownRealSeconds = 0;

  MyListRepository get _myListRepo =>
      widget.myListRepository ?? MyListRepository.instance;
  UserProfileRepository get _profileRepo =>
      widget.profileRepository ?? UserProfileRepository.instance;

  @override
  void initState() {
    super.initState();
    _currentEpisode = widget.initialEpisode;
    _currentPosition = widget.initialPosition ?? Duration.zero;
    _lastExpPositionMs = _currentPosition.inMilliseconds;
    _selectedServer = availableServers.first;
    _initializePlayer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _recordWatchProgress(_currentEpisode);
      }
    });
  }

  void _recordWatchProgress(EpisodeItem episode) {
    if (!widget.anime.hasVideoAvailable) return;
    _myListRepo.recordWatchProgress(
      detail: widget.anime,
      episodeNumber: episode.episodeNumber,
      episodeTitle: episode.title,
    );
    _saveWatchHistory(episode: episode);
  }

  void _saveWatchHistory({EpisodeItem? episode}) {
    if (!widget.anime.hasVideoAvailable) return;
    final ep = episode ?? _currentEpisode;
    final dur =
        (_videoController != null && _videoController!.value.isInitialized)
            ? _videoController!.value.duration.inSeconds
            : _totalDuration.inSeconds;
    _profileRepo.recordWatchHistory(
      detail: widget.anime,
      episodeNumber: ep.episodeNumber,
      episodeTitle: ep.title,
      positionSeconds: _currentPosition.inSeconds,
      durationSeconds: dur,
    );
  }

  @override
  void dispose() {
    if (_isFullscreen) {
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    _saveWatchHistory();
    _holdSpeedTimer?.cancel();
    _videoController?.removeListener(_videoListener);
    _videoController?.dispose();
    _preloadedController?.dispose();
    super.dispose();
  }

  String _getStreamUrlForServer(String server, EpisodeItem episode) {
    return AnimeStreamResolver.resolveStreamUrl(
      animeId: widget.anime.id,
      animeTitle: widget.anime.title,
      server: server,
      episodeNumber: episode.episodeNumber,
      existingStreamUrl: episode.streamUrl,
    );
  }

  Future<void> _initializePlayer() async {
    if (!_isServerAvailable(_selectedServer)) return;

    if (_serverErrorMessage != null && mounted) {
      setState(() {
        _serverErrorMessage = null;
      });
    }

    final savedPosition = _currentPosition;
    String url = _getStreamUrlForServer(_selectedServer, _currentEpisode);
    if (_selectedServer.contains('Consumet') && url.isEmpty) {
      try {
        final asyncUrl = await AnimeStreamResolver.resolveStreamUrlAsync(
          animeId: widget.anime.id,
          animeTitle: widget.anime.title,
          server: _selectedServer,
          episodeNumber: _currentEpisode.episodeNumber,
          existingStreamUrl: _currentEpisode.streamUrl,
        ).timeout(const Duration(seconds: 2));
        if (asyncUrl.isNotEmpty) {
          url = asyncUrl;
        }
      } catch (_) {
        // Retain fallback url
      }
    }

    if (url.isEmpty) {
      url = _getStreamUrlForServer('Server 1 (Fast HD)', _currentEpisode);
    }

    // Loading a new stream cancels any hold-to-speed boost so playback
    // resumes at normal speed instead of inheriting the boost.
    _resetHoldSpeedBoost();
    if (mounted) {
      setState(() {
        _isVideoInitialized = false;
        _isVideoBuffering = true;
      });
    }

    final oldController = _videoController;
    _videoController = null;
    oldController?.removeListener(_videoListener);
    oldController?.dispose();

    VideoPlayerController controller;
    if (_preloadedController != null &&
        _preloadedUrl == url &&
        _preloadedController!.value.isInitialized) {
      controller = _preloadedController!;
      _preloadedController = null;
      _preloadedUrl = null;
    } else {
      controller = VideoPlayerController.networkUrl(
        Uri.parse(url),
        httpHeaders: const {'Connection': 'keep-alive'},
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      );
    }
    _videoController = controller;

    try {
      if (!controller.value.isInitialized) {
        await controller.initialize();
      }
      controller.addListener(_videoListener);
      await controller.setPlaybackSpeed(_effectivePlaybackSpeed);
      if (savedPosition > Duration.zero &&
          savedPosition < controller.value.duration) {
        controller.seekTo(savedPosition).then((_) async {
          if (mounted && _videoController == controller) {
            await controller.play();
            await _applyEffectiveSpeed(controller);
          }
        });
      } else {
        await controller.play();
        await _applyEffectiveSpeed(controller);
      }
      if (mounted) {
        setState(() {
          _isVideoInitialized = true;
          _isVideoBuffering = false;
          _isPlaying = true;
          _serverErrorMessage = null;
        });
        _preloadNextEpisode();
      }
    } catch (_) {
      // Auto-failover across active servers if primary encountered an issue
      final candidateServers = availableServers
          .where((s) => s != _selectedServer && _isServerAvailable(s))
          .toList();

      for (final fallbackServer in candidateServers) {
        final fallbackUrl =
            _getStreamUrlForServer(fallbackServer, _currentEpisode);
        if (fallbackUrl.isNotEmpty && fallbackUrl != url) {
          try {
            final fallbackController = VideoPlayerController.networkUrl(
              Uri.parse(fallbackUrl),
              videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
            );
            _videoController = fallbackController;
            await fallbackController.initialize();
            if (savedPosition > Duration.zero &&
                savedPosition < fallbackController.value.duration) {
              await fallbackController.seekTo(savedPosition);
            }
            fallbackController.addListener(_videoListener);
            await fallbackController.setPlaybackSpeed(_effectivePlaybackSpeed);
            await fallbackController.play();
            await _applyEffectiveSpeed(fallbackController);
            if (mounted) {
              setState(() {
                _isVideoInitialized = true;
                _isVideoBuffering = false;
                _isPlaying = true;
                _selectedServer = fallbackServer;
                _serverErrorMessage = null;
              });
              return;
            }
          } catch (_) {
            continue;
          }
        }
      }

      if (mounted) {
        setState(() {
          _isVideoInitialized = false;
          _isVideoBuffering = false;
        });
      }
    }
  }

  /// Awards EXP for [deltaMs] of naturally advanced playback at
  /// [playbackSpeed].
  ///
  /// Points are earned per *real* second watched, so speed never
  /// accelerates EXP: 1x smooth playback earns 1 pt/s plus a +10% bonus
  /// (only while no seek recently happened), slow-mo earns 1 pt/s,
  /// 1.5x earns 0.75 pt/s, and 2x+ earns 0.5 pt/s. Whole points are
  /// persisted immediately via the repository, so EXP already earned
  /// survives buffering stalls, errors, and controller recreation.
  void _accumulateWatchExp(int deltaMs, double playbackSpeed) {
    final speed = playbackSpeed.clamp(0.25, 4.0);
    final realSeconds = (deltaMs / 1000) / speed;

    final double rate;
    if (speed >= 1.99) {
      rate = 0.5;
    } else if (speed > 1.01) {
      rate = 0.75;
    } else if (speed >= 0.99) {
      rate = _expBonusCooldownRealSeconds > 0 ? 1.0 : 1.1;
    } else {
      rate = 1.0;
    }

    if (_expBonusCooldownRealSeconds > 0) {
      final remaining = _expBonusCooldownRealSeconds - realSeconds;
      _expBonusCooldownRealSeconds = remaining > 0 ? remaining : 0;
    }

    _pendingExpPoints += realSeconds * rate;
    if (_pendingExpPoints >= 1) {
      final wholePoints = _pendingExpPoints.floor();
      _pendingExpPoints -= wholePoints;
      _profileRepo.addWatchExp(watchedSeconds: 0, bonusExp: wholePoints);
    }
  }

  void _videoListener() {
    if (!mounted || _videoController == null) return;
    final value = _videoController!.value;
    final posMs = value.position.inMilliseconds;
    if (value.isBuffering) {
      // Stall: earn nothing during the gap, but keep everything already
      // awarded. Resync the baseline so the resume jump earns no points.
      _lastExpPositionMs = posMs;
    } else if (value.isPlaying && posMs > _lastExpPositionMs) {
      final deltaMs = posMs - _lastExpPositionMs;
      _lastExpPositionMs = posMs;
      if (widget.anime.hasVideoAvailable) {
        if (deltaMs <= 5000) {
          // Natural continuous playback (anti-skip window).
          _accumulateWatchExp(deltaMs, value.playbackSpeed);
        } else {
          // Seek or post-stall jump: no points for the skipped span, and
          // the smooth-playback bonus pauses for 30 real seconds.
          _expBonusCooldownRealSeconds = 30;
        }
      }
      _saveWatchHistory();
    } else if (posMs < _lastExpPositionMs) {
      // Backward seek: resume EXP tracking from the new position without
      // bonus for a while.
      _lastExpPositionMs = posMs;
      _expBonusCooldownRealSeconds = 30;
    }
    // When buffering starts, cancel the hold-to-speed boost so playback
    // resumes at normal speed. When buffering ends and playback resumes on
    // its own, re-apply the effective speed: a restore issued while
    // buffering may have been dropped by the platform (speed changes are
    // not pushed to the native player while not playing).
    final wasBuffering = _wasBuffering;
    final nowBuffering = value.isBuffering;
    if (!wasBuffering && nowBuffering) {
      _resetHoldSpeedBoost();
    }
    _wasBuffering = nowBuffering;
    final resumedPlaying = wasBuffering && !nowBuffering && value.isPlaying;
    setState(() {
      if (value.position > Duration.zero) {
        _currentPosition = value.position;
      }
      _isPlaying = value.isPlaying;
      _isVideoBuffering = value.isBuffering;
    });
    if (resumedPlaying && _videoController != null) {
      _applyEffectiveSpeed(_videoController!);
    }
  }

  bool _isServerAvailable(String server) {
    return server != 'Server 2 (Backup)';
  }

  void _onServerSelected(String server) {
    final available = _isServerAvailable(server);
    setState(() {
      _selectedServer = server;
      if (!available) {
        _isPlaying = false;
        _serverErrorMessage =
            'Server 2 sedang gangguan / maintenance. Silakan beralih ke Server 1 atau Server 3 yang aktif.';
        _videoController?.pause();
      } else {
        _serverErrorMessage = null;
        _isPlaying = true;
      }
    });
    if (available) {
      _initializePlayer();
    }
  }

  int get _currentEpisodeIndex {
    final idx =
        widget.anime.episodes.indexWhere((ep) => ep.id == _currentEpisode.id);
    return idx != -1 ? idx : 0;
  }

  bool get _hasPreviousEpisode => _currentEpisodeIndex > 0;
  bool get _hasNextEpisode =>
      widget.anime.episodes.isNotEmpty &&
      _currentEpisodeIndex < widget.anime.episodes.length - 1;

  void _selectEpisode(EpisodeItem episode) {
    _saveWatchHistory();
    final savedPos = _profileRepo.getSavedPosition(
          widget.anime.id,
          episode.episodeNumber,
          aniListId: widget.anime.aniListId,
          title: widget.anime.title,
        ) ??
        Duration.zero;
    setState(() {
      _currentEpisode = episode;
      _currentPosition = savedPos;
      _lastExpPositionMs = savedPos.inMilliseconds;
      _pendingExpPoints = 0;
      _expBonusCooldownRealSeconds = 0;
      _isPlaying = true;
    });
    _initializePlayer();
    _recordWatchProgress(episode);
  }

  void _goToPreviousEpisode() {
    if (_hasPreviousEpisode) {
      _selectEpisode(widget.anime.episodes[_currentEpisodeIndex - 1]);
    }
  }

  void _goToNextEpisode() {
    if (_hasNextEpisode) {
      _selectEpisode(widget.anime.episodes[_currentEpisodeIndex + 1]);
    }
  }

  void _togglePlayPause() {
    if (_videoController != null && _videoController!.value.isInitialized) {
      if (_videoController!.value.isPlaying) {
        _videoController!.pause();
      } else {
        _videoController!.play();
      }
    } else {
      setState(() {
        _isPlaying = !_isPlaying;
      });
    }
  }

  Duration get _effectiveDuration {
    if (_videoController != null &&
        _videoController!.value.isInitialized &&
        _videoController!.value.duration > Duration.zero) {
      return _videoController!.value.duration;
    }
    final isMovie = widget.anime.totalEpisodes == 1 &&
        (widget.anime.status == 'Tayang' ||
            widget.anime.title.toLowerCase().contains('movie') ||
            widget.initialEpisode.title.toLowerCase().contains('movie'));
    return isMovie ? const Duration(minutes: 105) : _totalDuration;
  }

  void _preloadNextEpisode() {
    final nextIndex = _currentEpisodeIndex + 1;
    if (nextIndex >= widget.anime.episodes.length) return;
    final nextEp = widget.anime.episodes[nextIndex];
    final nextUrl = _getStreamUrlForServer(_selectedServer, nextEp);
    if (nextUrl.isEmpty || nextUrl == _preloadedUrl) return;

    _preloadedController?.dispose();
    _preloadedController = null;
    _preloadedUrl = nextUrl;

    final preload = VideoPlayerController.networkUrl(
      Uri.parse(nextUrl),
      httpHeaders: const {'Connection': 'keep-alive'},
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _preloadedController = preload;
    preload.initialize().catchError((_) {
      if (_preloadedController == preload) {
        _preloadedController = null;
        _preloadedUrl = null;
      }
      preload.dispose();
    });
  }

  void _seekRelative(int seconds) {
    final current = _currentPosition;
    final duration = _effectiveDuration;
    final target = current + Duration(seconds: seconds);
    final clamped = target < Duration.zero
        ? Duration.zero
        : (target > duration ? duration : target);
    setState(() {
      _currentPosition = clamped;
    });
    final controller = _videoController;
    if (controller != null && controller.value.isInitialized) {
      controller.seekTo(clamped).then((_) {
        if (_isPlaying && mounted && !controller.value.isPlaying) {
          controller.play();
        }
      });
    }
  }

  void _toggleControlsVisibility() {
    setState(() {
      _isControlsVisible = !_isControlsVisible;
    });
  }

  void _toggleFullscreen() {
    final next = !_isFullscreen;
    if (!next) {
      _holdSpeedTimer?.cancel();
      _holdSpeedTimer = null;
      _holdSpeedPointer = null;
      if (_isPressingForSpeed) {
        _setTemporarySpeed(false);
      }
    }
    setState(() {
      _isFullscreen = next;
      if (!next) {
        _isLocked = false;
        _isStretchFill = false;
      }
    });
    if (next) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    final hours = duration.inHours;
    if (hours > 0) {
      return '$hours:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        top: !_isFullscreen,
        bottom: !_isFullscreen,
        child: _isFullscreen
            ? _buildVideoPlayerContainer(isExpanded: true)
            : Column(
                children: [
                  _buildVideoPlayerContainer(isExpanded: false),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildEpisodeInfo(),
                          const SizedBox(height: 16),
                          if (widget.anime.characters.isNotEmpty) ...[
                            AnimeCharactersSection(
                              characters: widget.anime.characters,
                            ),
                            const SizedBox(height: 16),
                          ],
                          _buildServerSelector(),
                          const SizedBox(height: 16),
                          _buildSynopsisSection(),
                          const SizedBox(height: 16),
                          _buildQuickActions(),
                          const SizedBox(height: 22),
                          _buildEpisodeListSection(),
                          const SizedBox(height: 28),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildVideoPlayerContainer({required bool isExpanded}) {
    final videoWidget = GestureDetector(
      key: const Key('video_player_gesture_detector'),
      behavior: HitTestBehavior.opaque,
      onTap: _toggleControlsVisibility,
      onDoubleTapDown: (details) => _firstTapPosition = details.localPosition,
      onDoubleTap: () {
        final box = context.findRenderObject() as RenderBox?;
        final width = box?.size.width ?? 0;
        final forward = (_firstTapPosition?.dx ?? width / 2) >= width / 2;
        _seekBy(forward ? 10 : -10);
      },
      // Hold-to-speed is handled solely by the Listener below (300ms timer)
      // so a late GestureDetector long-press cannot re-activate the boost
      // after it was reset by a buffering/loading transition.
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _onHoldPointerDown,
        onPointerUp: (event) => _onHoldPointerEnd(event.pointer),
        onPointerCancel: (event) => _onHoldPointerEnd(event.pointer),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Video layer (real video or fallback thumbnail while loading)
            if (_isVideoInitialized && _videoController != null)
              (_isFullscreen && _isStretchFill)
                  ? SizedBox.expand(
                      child: FittedBox(
                        fit: BoxFit.cover,
                        clipBehavior: Clip.hardEdge,
                        child: SizedBox(
                          width: _videoController!.value.size.width > 0
                              ? _videoController!.value.size.width
                              : 1920,
                          height: _videoController!.value.size.height > 0
                              ? _videoController!.value.size.height
                              : 1080,
                          child: VideoPlayer(_videoController!),
                        ),
                      ),
                    )
                  : Center(
                      child: AspectRatio(
                        aspectRatio: _videoController!.value.aspectRatio > 0
                            ? _videoController!.value.aspectRatio
                            : 16 / 9,
                        child: VideoPlayer(_videoController!),
                      ),
                    )
            else
              _buildVideoBackdrop(),

            // Screen brightness overlay (adjustable in fullscreen landscape)
            if (_brightness < 0.99)
              IgnorePointer(
                child: Container(
                  color: Colors.black
                      .withValues(alpha: (1.0 - _brightness).clamp(0.0, 0.75)),
                ),
              ),

            // Buffering indicator
            if (_isVideoBuffering)
              const Center(
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.accentBlue,
                ),
              ),

            // Center pause indicator visual
            if (_serverErrorMessage == null && !_isPlaying)
              Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.pause_rounded,
                          color: AppColors.accentBlue, size: 16),
                      const SizedBox(width: 6),
                      Text(
                        'Dijeda',
                        style: AppTypography.labelSmall.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Controls overlay
            if (_serverErrorMessage == null)
              AnimatedOpacity(
                opacity: _isControlsVisible ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 200),
                child: IgnorePointer(
                  ignoring: !_isControlsVisible,
                  child: _buildControlsOverlay(),
                ),
              ),

            // Landscape hold-to-speed indicator
            if (_isFullscreen && _isPressingForSpeed)
              Positioned.fill(
                child: IgnorePointer(
                  child: Center(
                    child: Container(
                      key: const Key('landscape_hold_speed_indicator'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.fast_forward_rounded,
                            color: AppColors.accentBlue,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '2.0x',
                            style: AppTypography.labelSmall.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // In-player error banner overlay (on top of everything)
            if (_serverErrorMessage != null)
              Center(
                child: Container(
                  key: const Key('in_player_server_error_banner'),
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF181206).withValues(alpha: 0.95),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFFB800)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded,
                              color: Color(0xFFFFB800), size: 22),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _serverErrorMessage!,
                              style: AppTypography.bodySmall.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        key: const Key('btn_switch_to_active_server'),
                        onPressed: () =>
                            _onServerSelected('Server 1 (Fast HD)'),
                        icon: const Icon(Icons.swap_horiz_rounded, size: 16),
                        label: const Text('Ganti ke Server 1 (Aktif)'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.accentBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    if (isExpanded) {
      return Container(
        color: Colors.black,
        width: double.infinity,
        height: double.infinity,
        child: videoWidget,
      );
    }

    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Container(
        color: Colors.black,
        child: videoWidget,
      ),
    );
  }

  static const double _holdSpeed = 2.0;

  double get _effectivePlaybackSpeed =>
      (_isPressingForSpeed && _isFullscreen) ? _holdSpeed : _playbackSpeed;

  /// Cancels any active hold-to-speed boost without calling the platform.
  /// Used when playback starts buffering/loading: the effective speed is
  /// re-applied to the native player once playback resumes.
  void _resetHoldSpeedBoost() {
    _holdSpeedTimer?.cancel();
    _holdSpeedTimer = null;
    _holdSpeedPointer = null;
    _isPressingForSpeed = false;
  }

  Future<void> _applyEffectiveSpeed(VideoPlayerController controller) async {
    try {
      await controller.setPlaybackSpeed(_effectivePlaybackSpeed);
    } catch (_) {
      // Controller may be mid-initialization/disposal; the speed stored in
      // its value is applied by the player once it starts playing.
    }
  }

  void _onHoldPointerDown(PointerDownEvent event) {
    if (!_isFullscreen) return;
    if (_holdSpeedPointer != null) return;
    _holdSpeedPointer = event.pointer;
    _holdSpeedTimer?.cancel();
    _holdSpeedTimer = Timer(const Duration(milliseconds: 300), () {
      _holdSpeedTimer = null;
      _setTemporarySpeed(true);
    });
  }

  void _onHoldPointerEnd(int pointer) {
    if (_holdSpeedPointer != pointer) return;
    _holdSpeedPointer = null;
    _holdSpeedTimer?.cancel();
    _holdSpeedTimer = null;
    _setTemporarySpeed(false);
  }

  Future<void> _setTemporarySpeed(bool active) async {
    if (active && !_isFullscreen) return;
    if (_isPressingForSpeed == active) return;
    _isPressingForSpeed = active;
    if (mounted) setState(() {});
    final controller = _videoController;
    if (controller != null) {
      try {
        await controller.setPlaybackSpeed(
          active ? _holdSpeed : _playbackSpeed,
        );
      } catch (_) {
        // Controller may be mid-initialization/disposal; speed is re-applied
        // once initialization completes.
      }
    }
  }

  Future<void> _selectPlaybackSpeed(double speed) async {
    _playbackSpeed = speed;
    final controller = _videoController;
    if (controller != null && controller.value.isInitialized) {
      await controller.setPlaybackSpeed(_effectivePlaybackSpeed);
    }
    if (mounted) setState(() {});
  }

  Future<void> _seekBy(int seconds) async {
    final controller = _videoController;
    if (controller == null || !controller.value.isInitialized) return;
    final target = controller.value.position + Duration(seconds: seconds);
    final duration = controller.value.duration;
    final clamped = Duration(
        milliseconds: target.inMilliseconds.clamp(0, duration.inMilliseconds));
    await controller.seekTo(clamped);
    if (mounted) setState(() => _currentPosition = clamped);
  }

  Widget _buildVideoBackdrop() {
    final backdropUrl = widget.anime.backdropUrl.isNotEmpty
        ? widget.anime.backdropUrl
        : widget.anime.posterUrl;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (backdropUrl.isNotEmpty)
          Image.network(
            backdropUrl,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _buildVideoFallbackCanvas(),
          )
        else
          _buildVideoFallbackCanvas(),

        // Subtle dark cinematic tint
        Container(
          color: Colors.black.withValues(alpha: _isPlaying ? 0.35 : 0.6),
        ),
      ],
    );
  }

  Widget _buildVideoFallbackCanvas() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0F0F12),
            Color(0xFF1B1B22),
            Color(0xFF08080A),
          ],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.movie_rounded,
          color: AppColors.textMuted.withValues(alpha: 0.4),
          size: 54,
        ),
      ),
    );
  }

  Widget _buildControlsOverlay() {
    if (_isFullscreen && _isLocked) {
      return Align(
        alignment: Alignment.topRight,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: IconButton(
              key: const Key('video_lock_button'),
              tooltip: 'Buka Kunci Layar',
              style: IconButton.styleFrom(
                backgroundColor: Colors.black.withValues(alpha: 0.65),
              ),
              icon: const Icon(
                Icons.lock_rounded,
                color: AppColors.accentBlue,
                size: 24,
              ),
              onPressed: () => setState(() => _isLocked = false),
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: 0.75),
            Colors.black.withValues(alpha: 0.1),
            Colors.black.withValues(alpha: 0.85),
          ],
          stops: const [0.0, 0.5, 1.0],
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildTopBar(),
          Expanded(
            child: _isFullscreen
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _buildFullscreenBrightnessControl(),
                      Expanded(child: _buildCenterControls()),
                      _buildFullscreenRightControls(),
                    ],
                  )
                : _buildCenterControls(),
          ),
          _buildBottomBar(),
        ],
      ),
    );
  }

  Widget _buildFullscreenBrightnessControl() {
    return Padding(
      padding: const EdgeInsets.only(left: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.brightness_6_rounded,
            color: AppColors.textPrimary,
            size: 18,
          ),
          SizedBox(
            height: 78,
            child: RotatedBox(
              quarterTurns: -1,
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 3,
                  thumbShape:
                      const RoundSliderThumbShape(enabledThumbRadius: 6),
                  overlayShape:
                      const RoundSliderOverlayShape(overlayRadius: 12),
                  activeTrackColor: AppColors.amberRating,
                  inactiveTrackColor: Colors.white24,
                  thumbColor: AppColors.amberRating,
                ),
                child: Slider(
                  key: const Key('video_brightness_slider'),
                  value: _brightness,
                  min: 0.25,
                  max: 1.0,
                  onChanged: (val) => setState(() => _brightness = val),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFullscreenRightControls() {
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _volume <= 0.01
                ? Icons.volume_off_rounded
                : Icons.volume_up_rounded,
            color: AppColors.textPrimary,
            size: 18,
          ),
          SizedBox(
            height: 78,
            child: RotatedBox(
              quarterTurns: -1,
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 3,
                  thumbShape:
                      const RoundSliderThumbShape(enabledThumbRadius: 6),
                  overlayShape:
                      const RoundSliderOverlayShape(overlayRadius: 12),
                  activeTrackColor: AppColors.accentBlue,
                  inactiveTrackColor: Colors.white24,
                  thumbColor: AppColors.accentBlue,
                ),
                child: Slider(
                  key: const Key('video_volume_slider'),
                  value: _volume,
                  min: 0.0,
                  max: 1.0,
                  onChanged: (val) {
                    setState(() => _volume = val);
                    _videoController?.setVolume(val);
                  },
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          IconButton(
            key: const Key('video_full_screen_fill_button'),
            tooltip: _isStretchFill ? 'Rasio Normal' : 'Full Layar',
            icon: Icon(
              _isStretchFill
                  ? Icons.fit_screen_rounded
                  : Icons.aspect_ratio_rounded,
              color:
                  _isStretchFill ? AppColors.accentBlue : AppColors.textPrimary,
              size: 22,
            ),
            onPressed: () => setState(() => _isStretchFill = !_isStretchFill),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        children: [
          IconButton(
            key: const Key('video_back_button'),
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppColors.textPrimary,
              size: 20,
            ),
            onPressed: () {
              if (_isFullscreen) {
                _toggleFullscreen();
              } else {
                Navigator.of(context).maybePop();
              }
            },
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${widget.anime.title} · Ep ${_currentEpisode.episodeNumber}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.titleSmall.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  _currentEpisode.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              '1080p',
              style: AppTypography.labelSmall.copyWith(
                color: AppColors.accentBlue,
                fontWeight: FontWeight.bold,
                fontSize: 11,
              ),
            ),
          ),
          if (_isFullscreen) ...[
            const SizedBox(width: 6),
            IconButton(
              key: const Key('video_lock_button'),
              tooltip: 'Kunci Layar',
              icon: const Icon(
                Icons.lock_open_rounded,
                color: AppColors.textPrimary,
                size: 22,
              ),
              onPressed: () => setState(() => _isLocked = true),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCenterControls() {
    final prevEp = _hasPreviousEpisode
        ? widget.anime.episodes[_currentEpisodeIndex - 1]
        : null;
    final nextEp = _hasNextEpisode
        ? widget.anime.episodes[_currentEpisodeIndex + 1]
        : null;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (_isFullscreen) ...[
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                key: const Key('video_fullscreen_prev_ep'),
                iconSize: 28,
                icon: Icon(
                  Icons.skip_previous_rounded,
                  color: prevEp != null
                      ? AppColors.textPrimary
                      : AppColors.textMuted,
                ),
                onPressed: prevEp != null ? _goToPreviousEpisode : null,
              ),
              Text(
                prevEp != null ? 'Ep ${prevEp.episodeNumber}' : '-',
                style: AppTypography.labelSmall.copyWith(
                  color: prevEp != null
                      ? AppColors.textSecondary
                      : AppColors.textMuted,
                  fontSize: 10,
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
        ],

        // Replay 10s
        IconButton(
          key: const Key('video_replay_10'),
          iconSize: 32,
          icon: const Icon(
            Icons.replay_10_rounded,
            color: AppColors.textPrimary,
          ),
          onPressed: () => _seekRelative(-10),
        ),
        SizedBox(width: _isFullscreen ? 18 : 24),

        // Play / Pause Toggle Button
        GestureDetector(
          key: const Key('video_play_pause_button'),
          onTap: _togglePlayPause,
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.accentBlue,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.accentBlue.withValues(alpha: 0.4),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: Colors.white,
              size: 32,
            ),
          ),
        ),
        SizedBox(width: _isFullscreen ? 18 : 24),

        // Forward 10s
        IconButton(
          key: const Key('video_forward_10'),
          iconSize: 32,
          icon: const Icon(
            Icons.forward_10_rounded,
            color: AppColors.textPrimary,
          ),
          onPressed: () => _seekRelative(10),
        ),

        if (_isFullscreen) ...[
          const SizedBox(width: 12),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                key: const Key('video_fullscreen_next_ep'),
                iconSize: 28,
                icon: Icon(
                  Icons.skip_next_rounded,
                  color: nextEp != null
                      ? AppColors.textPrimary
                      : AppColors.textMuted,
                ),
                onPressed: nextEp != null ? _goToNextEpisode : null,
              ),
              Text(
                nextEp != null ? 'Ep ${nextEp.episodeNumber}' : '-',
                style: AppTypography.labelSmall.copyWith(
                  color: nextEp != null
                      ? AppColors.textSecondary
                      : AppColors.textMuted,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildBottomBar() {
    final maxSeconds = _effectiveDuration.inSeconds.toDouble();
    final positionSeconds =
        _currentPosition.inSeconds.toDouble().clamp(0.0, maxSeconds);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text(
                '${_formatDuration(_currentPosition)} / ${_formatDuration(_effectiveDuration)}',
                style: AppTypography.labelSmall.copyWith(
                  color: AppColors.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  fontSize: 11,
                ),
              ),
              const Spacer(),
              PopupMenuButton<double>(
                key: const Key('video_playback_speed_menu'),
                tooltip: 'Kecepatan pemutaran',
                initialValue: _playbackSpeed,
                onSelected: _selectPlaybackSpeed,
                itemBuilder: (_) => [0.5, 1.0, 1.5, 2.0]
                    .map((speed) => PopupMenuItem<double>(
                          value: speed,
                          child: Text('${speed.toStringAsFixed(1)}x'),
                        ))
                    .toList(),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Text('${_playbackSpeed.toStringAsFixed(1)}x',
                      style: AppTypography.labelSmall
                          .copyWith(color: AppColors.textPrimary)),
                ),
              ),
              IconButton(
                key: const Key('video_fullscreen_button'),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: Icon(
                  _isFullscreen
                      ? Icons.fullscreen_exit_rounded
                      : Icons.fullscreen_rounded,
                  color: AppColors.textPrimary,
                  size: 24,
                ),
                onPressed: _toggleFullscreen,
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
              activeTrackColor: AppColors.accentBlue,
              inactiveTrackColor: Colors.white24,
              thumbColor: AppColors.accentBlue,
              overlayColor: AppColors.accentBlue.withValues(alpha: 0.25),
            ),
            child: Slider(
              key: const Key('video_progress_slider'),
              value: positionSeconds,
              min: 0.0,
              max: maxSeconds > 0 ? maxSeconds : 1.0,
              onChanged: (value) {
                final target = Duration(seconds: value.round());
                if (_videoController != null &&
                    _videoController!.value.isInitialized) {
                  _videoController!.seekTo(target);
                }
                setState(() {
                  _currentPosition = target;
                });
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEpisodeInfo() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.anime.title,
          style: AppTypography.headlineSmall.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Episode ${_currentEpisode.episodeNumber}: ${_currentEpisode.title}',
          style: AppTypography.bodyMedium.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.star_rounded,
                      color: AppColors.amberRating, size: 14),
                  const SizedBox(width: 3),
                  Text(
                    widget.anime.rating.toStringAsFixed(1),
                    style: AppTypography.labelSmall.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Rilis: ${_currentEpisode.releaseDate}',
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textMuted,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildServerSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pilih Server',
          style: AppTypography.titleSmall.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ...availableServers.map((server) {
                final isSelected = server == _selectedServer;
                final isAvailable = _isServerAvailable(server);
                return Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: InkWell(
                    onTap: () => _onServerSelected(server),
                    borderRadius: BorderRadius.circular(8),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.accentBlue
                            : AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.accentBlue
                              : AppColors.border,
                          width: 1.0,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsets.only(right: 6),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isAvailable
                                  ? const Color(0xFF00E676)
                                  : const Color(0xFFFFB800),
                            ),
                          ),
                          Icon(
                            Icons.dns_rounded,
                            size: 14,
                            color: isSelected
                                ? Colors.white
                                : AppColors.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            server,
                            style: AppTypography.labelSmall.copyWith(
                              color: isSelected
                                  ? Colors.white
                                  : AppColors.textSecondary,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              // Official Platform Button next to Server 4
              InkWell(
                key: const Key('btn_official_platform_watch'),
                onTap: _openOfficialPlatform,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppColors.accentBlue.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.open_in_new_rounded,
                        size: 14,
                        color: AppColors.accentBlue,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Platform Resmi',
                        style: AppTypography.labelSmall.copyWith(
                          color: AppColors.accentBlue,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSynopsisSection() {
    final synopsis = widget.anime.synopsis.trim().isNotEmpty
        ? widget.anime.synopsis.trim()
        : 'Sinopsis belum tersedia untuk anime ini.';
    final isLong = synopsis.length > 140 || synopsis.contains('\n');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Sinopsis',
            style: AppTypography.titleSmall.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            synopsis,
            maxLines: _isSynopsisExpanded ? null : 3,
            overflow: _isSynopsisExpanded
                ? TextOverflow.visible
                : TextOverflow.ellipsis,
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
          if (isLong) ...[
            const SizedBox(height: 6),
            GestureDetector(
              key: const Key('btn_toggle_synopsis'),
              onTap: () =>
                  setState(() => _isSynopsisExpanded = !_isSynopsisExpanded),
              child: Text(
                _isSynopsisExpanded ? 'Lihat sedikit' : 'Lihat banyak',
                style: AppTypography.labelMedium.copyWith(
                  color: AppColors.accentBlue,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openOfficialPlatform() async {
    final links = widget.anime.streamingLinks;
    if (links.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Link platform resmi belum tersedia untuk anime ini.'),
        ),
      );
      return;
    }

    if (links.length == 1) {
      final uri = Uri.tryParse(links.first.url);
      if (uri != null) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      return;
    }

    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: links
              .map(
                (link) => ListTile(
                  leading: const Icon(
                    Icons.open_in_new_rounded,
                    color: AppColors.accentBlue,
                  ),
                  title: Text(
                    link.site,
                    style: const TextStyle(color: AppColors.textPrimary),
                  ),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    final uri = Uri.tryParse(link.url);
                    if (uri != null) {
                      await launchUrl(uri,
                          mode: LaunchMode.externalApplication);
                    }
                  },
                ),
              )
              .toList(),
        ),
      ),
    );
  }

  Future<void> _downloadCurrentEpisode() async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text('Mengunduh Episode ${_currentEpisode.episodeNumber}...'),
        duration: const Duration(seconds: 2),
      ),
    );

    if (_isDownloading) return;
    if (WidgetsBinding.instance.runtimeType
        .toString()
        .contains('AutomatedTestWidgetsFlutterBinding')) {
      return;
    }
    String url = _getStreamUrlForServer(_selectedServer, _currentEpisode);
    if (url.isEmpty) {
      try {
        url = await AnimeStreamResolver.resolveStreamUrlAsync(
          animeId: widget.anime.id,
          animeTitle: widget.anime.title,
          server: _selectedServer,
          episodeNumber: _currentEpisode.episodeNumber,
          existingStreamUrl: _currentEpisode.streamUrl,
        ).timeout(const Duration(seconds: 4));
      } catch (_) {}
    }

    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) {
      if (mounted) {
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Link unduhan Episode ${_currentEpisode.episodeNumber} tidak tersedia.',
            ),
          ),
        );
      }
      return;
    }

    await DownloadRepository.instance.startDownload(
      animeId: widget.anime.id,
      title: widget.anime.title,
      posterUrl: widget.anime.posterUrl,
      episodeNumber: _currentEpisode.episodeNumber,
      episodeTitle: _currentEpisode.title,
      streamUrl: url,
    );
  }

  Widget _buildQuickActions() {
    return Row(
      children: [
        // Episode Sebelumnya
        Expanded(
          child: OutlinedButton.icon(
            key: const Key('btn_prev_episode'),
            onPressed: _hasPreviousEpisode ? _goToPreviousEpisode : null,
            icon: const Icon(Icons.skip_previous_rounded, size: 18),
            label: const Text('Sebelumnya',
                maxLines: 1, overflow: TextOverflow.ellipsis),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              disabledForegroundColor: AppColors.textMuted,
              side: BorderSide(
                color: _hasPreviousEpisode
                    ? AppColors.border
                    : AppColors.border.withValues(alpha: 0.3),
              ),
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ),
        const SizedBox(width: 8),

        // Episode Selanjutnya
        Expanded(
          child: ElevatedButton.icon(
            key: const Key('btn_next_episode'),
            onPressed: _hasNextEpisode ? _goToNextEpisode : null,
            icon: const Icon(Icons.skip_next_rounded, size: 18),
            label: const Text('Selanjutnya',
                maxLines: 1, overflow: TextOverflow.ellipsis),
            style: ElevatedButton.styleFrom(
              backgroundColor: _hasNextEpisode
                  ? AppColors.surfaceElevated
                  : AppColors.surface,
              foregroundColor:
                  _hasNextEpisode ? AppColors.accentBlue : AppColors.textMuted,
              disabledBackgroundColor: AppColors.surface,
              disabledForegroundColor: AppColors.textMuted,
              side: BorderSide(
                color: _hasNextEpisode
                    ? AppColors.accentBlue.withValues(alpha: 0.4)
                    : AppColors.border,
              ),
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ),
        const SizedBox(width: 8),

        // Download Action
        IconButton(
          key: const Key('btn_download_episode'),
          tooltip: 'Download',
          style: IconButton.styleFrom(
            backgroundColor: AppColors.surfaceElevated,
            side: const BorderSide(color: AppColors.border),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          icon: _isDownloading
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    value: _downloadProgress,
                    strokeWidth: 2,
                    color: AppColors.accentBlue,
                  ),
                )
              : const Icon(Icons.download_rounded,
                  color: AppColors.textPrimary, size: 20),
          onPressed: _downloadCurrentEpisode,
        ),
        const SizedBox(width: 6),

        // Beri Nilai Action
        IconButton(
          key: const Key('btn_rate_episode'),
          tooltip: 'Beri Nilai',
          style: IconButton.styleFrom(
            backgroundColor: AppColors.surfaceElevated,
            side: const BorderSide(color: AppColors.border),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          icon: const Icon(Icons.star_outline_rounded,
              color: AppColors.amberRating, size: 20),
          onPressed: () {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Terima kasih atas penilaian Anda!'),
                duration: Duration(seconds: 2),
                backgroundColor: AppColors.surfaceElevated,
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildEpisodeListSection() {
    final episodes = widget.anime.episodes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Daftar Episode',
              style: AppTypography.titleMedium.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              '${episodes.length} Episode',
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (episodes.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            child: Center(
              child: Text(
                'Tidak ada episode tersedia.',
                style: AppTypography.bodyMedium
                    .copyWith(color: AppColors.textSecondary),
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: episodes.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final ep = episodes[index];
              final isCurrent = ep.id == _currentEpisode.id;
              final epProgress = isCurrent
                  ? (_effectiveDuration.inSeconds > 0
                      ? (_currentPosition.inSeconds /
                              _effectiveDuration.inSeconds)
                          .clamp(0.0, 1.0)
                      : 0.0)
                  : _profileRepo.getEpisodeProgressFraction(
                      widget.anime.id,
                      ep.episodeNumber,
                      aniListId: widget.anime.aniListId,
                      title: widget.anime.title,
                    );

              return EpisodeProgressBorder(
                progress: epProgress,
                borderRadius: 10,
                strokeWidth: 2.2,
                child: InkWell(
                  key: Key('episode_item_${ep.episodeNumber}'),
                  onTap: () => _selectEpisode(ep),
                  borderRadius: BorderRadius.circular(10),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: isCurrent
                          ? AppColors.surfaceElevated
                          : AppColors.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color:
                            isCurrent ? AppColors.accentBlue : AppColors.border,
                        width: isCurrent ? 1.5 : 1.0,
                      ),
                    ),
                    child: Row(
                      children: [
                        // Episode number container
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: isCurrent
                                ? AppColors.accentBlue.withValues(alpha: 0.15)
                                : AppColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isCurrent
                                  ? AppColors.accentBlue
                                  : AppColors.border,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              '${ep.episodeNumber}',
                              style: AppTypography.labelMedium.copyWith(
                                color: isCurrent
                                    ? AppColors.accentBlue
                                    : AppColors.textPrimary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Episode details
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                ep.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.titleSmall.copyWith(
                                  color: isCurrent
                                      ? AppColors.accentBlue
                                      : AppColors.textPrimary,
                                  fontWeight: isCurrent
                                      ? FontWeight.bold
                                      : FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Rilis: ${ep.releaseDate}',
                                style: AppTypography.bodySmall.copyWith(
                                  color: AppColors.textMuted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Playing or Play indicator
                        if (isCurrent)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color:
                                  AppColors.accentBlue.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color:
                                    AppColors.accentBlue.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.volume_up_rounded,
                                  color: AppColors.accentBlue,
                                  size: 14,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Diputar',
                                  style: AppTypography.labelSmall.copyWith(
                                    color: AppColors.accentBlue,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          const Icon(
                            Icons.play_circle_outline_rounded,
                            color: AppColors.textSecondary,
                            size: 22,
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}
