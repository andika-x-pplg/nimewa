import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/models/anime_item.dart';
import '../../data/models/schedule_entry.dart';
import '../../data/services/release_notification_repository.dart';
import '../../data/services/schedule_service.dart';
import '../widgets/notification_permission_dialog.dart';
import '../widgets/schedule_timeline_card.dart';
import '../widgets/schedule_week_bar.dart';
import 'notifications_screen.dart';

/// Responsive weekly anime release schedule screen backed by [ScheduleService].
class ScheduleScreen extends StatefulWidget {
  final ScheduleService? scheduleService;
  final ReleaseNotificationRepository? notificationRepository;
  final void Function(AnimeItem anime)? onAnimeTap;
  final DateTime Function()? nowProvider;

  const ScheduleScreen({
    super.key,
    this.scheduleService,
    this.notificationRepository,
    this.onAnimeTap,
    this.nowProvider,
  });

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen>
    with WidgetsBindingObserver {
  static const double largeScreenMinWidth = 600.0;
  static const double _wideComfortPaddingMinWidth = 720.0;
  static const double _maxContentWidth = 960.0;

  late final ScheduleService _scheduleService;
  late final ReleaseNotificationRepository _notificationRepo;
  late DateTime Function() _nowProvider;
  late DateTime _selectedDate;

  WeeklyScheduleResult? _scheduleResult;
  bool _isLoading = true;
  String? _errorMessage;
  Set<String> get _remindedKeys =>
      _notificationRepo.reminders.map((r) => r.key).toSet();
  int _loadRequestId = 0;
  String? _loadingWeekKey;
  String? _pendingRolloverWeekKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleService = widget.scheduleService ?? ScheduleService();
    _notificationRepo =
        widget.notificationRepository ?? ReleaseNotificationRepository.instance;
    _notificationRepo.addListener(_onNotificationRepoChanged);
    _notificationRepo.init();
    _notificationRepo.refreshPermissionStatus();
    _nowProvider = widget.nowProvider ?? DateTime.now;
    final initialNow = _currentNow();
    _selectedDate = _dateOnly(initialNow);
    _loadSchedule(updateStateBeforeFetch: false);
  }

  void _onNotificationRepoChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant ScheduleScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.nowProvider != oldWidget.nowProvider) {
      _nowProvider = widget.nowProvider ?? DateTime.now;
    }
    _checkAndHandleWeekRollover(deferToPostFrame: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkAndHandleWeekRollover();
    }
  }

  @override
  void dispose() {
    _notificationRepo.removeListener(_onNotificationRepoChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  DateTime _currentNow() => _nowProvider().toLocal();

  DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  String _weekKeyFor(DateTime dt) =>
      ScheduleDateHelper.dateKey(ScheduleDateHelper.weekStartSunday(dt));

  void _checkAndHandleWeekRollover({bool deferToPostFrame = false}) {
    final now = _currentNow();
    final currentWeekKey = _weekKeyFor(now);
    final result = _scheduleResult;

    if (result == null) {
      if (!deferToPostFrame && !_isLoading) {
        _selectedDate = _dateOnly(now);
        _loadSchedule();
      }
      return;
    }

    final loadedWeekKey = _weekKeyFor(result.weekStart);
    if (currentWeekKey == loadedWeekKey) {
      if (!_isLoading) {
        _pendingRolloverWeekKey = null;
      }
      return;
    }

    if (_isLoading && _loadingWeekKey == currentWeekKey) {
      return;
    }

    if (deferToPostFrame) {
      if (_pendingRolloverWeekKey == currentWeekKey) {
        return;
      }
      _pendingRolloverWeekKey = currentWeekKey;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final latestNow = _currentNow();
        final latestWeekKey = _weekKeyFor(latestNow);
        final latestResult = _scheduleResult;
        if (latestResult != null &&
            _weekKeyFor(latestResult.weekStart) == latestWeekKey) {
          _pendingRolloverWeekKey = null;
          return;
        }
        if (_isLoading && _loadingWeekKey == latestWeekKey) {
          return;
        }
        _selectedDate = _dateOnly(latestNow);
        _loadSchedule();
      });
      return;
    }

    _pendingRolloverWeekKey = currentWeekKey;
    _selectedDate = _dateOnly(now);
    _loadSchedule();
  }

  String _entryReminderKey(ScheduleEntry entry) =>
      '${entry.scheduleId}:${entry.mediaId}';

  bool _isReminded(ScheduleEntry entry) =>
      _notificationRepo.isReminded(_entryReminderKey(entry));

  DateTime _resolveSelectedDate(List<DateTime> weekDays, DateTime today) {
    final selectedKey = ScheduleDateHelper.dateKey(_selectedDate);
    for (final day in weekDays) {
      if (ScheduleDateHelper.dateKey(day) == selectedKey) {
        return _dateOnly(day);
      }
    }
    return today;
  }

  Set<String> _computeReminderDateKeys() {
    final result = _scheduleResult;
    if (result == null || _remindedKeys.isEmpty) {
      return const <String>{};
    }
    final keys = <String>{};
    for (final entry in result.entriesByDateKey.entries) {
      if (entry.value.any(_isReminded)) {
        keys.add(entry.key);
      }
    }
    return keys;
  }

  Future<void> _loadSchedule({
    bool forceRefresh = false,
    bool updateStateBeforeFetch = true,
  }) async {
    final fetchNow = _currentNow();
    final requestWeekKey = _weekKeyFor(fetchNow);
    final requestId = ++_loadRequestId;
    _loadingWeekKey = requestWeekKey;
    if (updateStateBeforeFetch && mounted) {
      setState(() {
        _isLoading = true;
        if (_scheduleResult == null) {
          _errorMessage = null;
        }
      });
    }

    try {
      final result = await _scheduleService.fetchWeeklySchedule(
        now: fetchNow,
        forceRefresh: forceRefresh,
      );
      if (!mounted || requestId != _loadRequestId) return;
      setState(() {
        _scheduleResult = result;
        _isLoading = false;
        _loadingWeekKey = null;
        _errorMessage = null;
        if (_weekKeyFor(result.weekStart) == _weekKeyFor(_currentNow())) {
          _pendingRolloverWeekKey = null;
        }
      });
    } catch (_) {
      if (!mounted || requestId != _loadRequestId) return;
      if (_scheduleResult == null) {
        setState(() {
          _isLoading = false;
          _loadingWeekKey = null;
          _errorMessage = 'Gagal memuat jadwal tayang anime.';
        });
      } else {
        setState(() {
          _isLoading = false;
          _loadingWeekKey = null;
        });
        _showSnackBar(
            'Gagal memperbarui jadwal. Periksa koneksi internet Anda.');
      }
    }
  }

  Future<void> _toggleReminder(ScheduleEntry entry) async {
    final key = _entryReminderKey(entry);

    if (_isReminded(entry)) {
      await _notificationRepo.removeReminder(key);
      if (!mounted) return;
      _showSnackBar(
        'Pengingat dihapus untuk ${entry.title} Ep. ${entry.episodeNumber}.',
      );
      return;
    }

    // Adding a reminder requires OS notification permission. When it is
    // not granted, ask again via the rationale dialog first.
    var granted = await _notificationRepo.refreshPermissionStatus();
    if (!granted && mounted) {
      final accepted = await showNotificationPermissionDialog(context);
      if (!mounted) return;
      if (!accepted) {
        await _notificationRepo.markPermissionPromptSeen(granted: false);
        if (!mounted) return;
        _showSnackBar(
          'Notifikasi belum diizinkan. Pengingat untuk ${entry.title} '
          'tidak disimpan.',
        );
        return;
      }
      granted = await _notificationRepo.requestPermission();
      if (!mounted) return;
      if (!granted) {
        _showSnackBar(
          'Izin notifikasi ditolak. Aktifkan lewat Pengaturan HP untuk '
          'menerima pengingat rilis episode.',
        );
        return;
      }
    }

    await _notificationRepo.addReminder(entry);
    if (!mounted) return;
    _showSnackBar(
      'Pengingat diaktifkan untuk ${entry.title} Ep. ${entry.episodeNumber}.',
    );
  }

  void _openNotifications() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NotificationsScreen(
          notificationRepository: _notificationRepo,
          onNotificationTap: widget.onAnimeTap == null
              ? null
              : (mediaId) {
                  final anime = _findEntryAnimeItem(mediaId);
                  if (anime != null) widget.onAnimeTap!(anime);
                },
        ),
      ),
    );
  }

  AnimeItem? _findEntryAnimeItem(int mediaId) {
    final result = _scheduleResult;
    if (result == null) return null;
    for (final entries in result.entriesByDateKey.values) {
      for (final entry in entries) {
        if (entry.mediaId == mediaId) return entry.toAnimeItem();
      }
    }
    return null;
  }

  void _showSnackBar(String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
          backgroundColor: AppColors.surfaceElevated,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final now = _currentNow();
    _checkAndHandleWeekRollover(deferToPostFrame: true);
    final today = _dateOnly(now);
    final weekDays = ScheduleDateHelper.weekDays(now);
    final selectedDate = _resolveSelectedDate(weekDays, today);
    final bottomReserve = 32.0 + MediaQuery.paddingOf(context).bottom;

    return Container(
      color: AppColors.bgPrimary,
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth = constraints.maxWidth;
            final isWide = maxWidth > largeScreenMinWidth;
            final contentPadding = isWide
                ? (maxWidth > _wideComfortPaddingMinWidth ? 24.0 : 16.0)
                : (maxWidth < 352.0 ? 12.0 : 16.0);
            final weekBarPadding = isWide
                ? contentPadding
                : ((maxWidth - 320.0) / 2.0).clamp(0.0, 16.0);

            return Center(
              child: ConstrainedBox(
                key: const Key('schedule_max_width_container'),
                constraints: const BoxConstraints(maxWidth: _maxContentWidth),
                child: RefreshIndicator(
                  color: AppColors.accentBlue,
                  backgroundColor: AppColors.surfaceElevated,
                  onRefresh: () => _loadSchedule(forceRefresh: true),
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          contentPadding,
                          12,
                          contentPadding,
                          14,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: _buildHeader(),
                        ),
                      ),
                      ..._buildBodySlivers(
                        now: now,
                        today: today,
                        weekDays: weekDays,
                        selectedDate: selectedDate,
                        isWide: isWide,
                        contentPadding: contentPadding,
                        weekBarPadding: weekBarPadding,
                      ),
                      SliverToBoxAdapter(
                        child: SizedBox(height: bottomReserve),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Jangan lewatkan episode terbaru.',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelMedium.copyWith(
                  color: AppColors.textSecondary,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Jadwal Rilis',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.headlineMedium.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        _buildNotificationsButton(),
      ],
    );
  }

  Widget _buildNotificationsButton() {
    final hasUnread = _notificationRepo.hasUnread;
    return Semantics(
      button: true,
      label: 'Notifikasi',
      child: Tooltip(
        message: 'Notifikasi',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: const Key('schedule_notifications_button'),
            onTap: _openNotifications,
            borderRadius: BorderRadius.circular(22),
            child: Ink(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.surfaceElevated,
                border: Border.all(
                  color: AppColors.borderSubtle,
                  width: 1.0,
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Icon(
                    Icons.notifications_outlined,
                    size: 21,
                    color: AppColors.textPrimary,
                  ),
                  if (hasUnread)
                    Positioned(
                      top: 9,
                      right: 9,
                      child: Container(
                        key: const Key('schedule_notification_badge'),
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: AppColors.accentBlue,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildBodySlivers({
    required DateTime now,
    required DateTime today,
    required List<DateTime> weekDays,
    required DateTime selectedDate,
    required bool isWide,
    required double contentPadding,
    required double weekBarPadding,
  }) {
    if (_isLoading && _scheduleResult == null) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _buildLoadingState(),
        ),
      ];
    }

    if (_errorMessage != null && _scheduleResult == null) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _buildErrorState(contentPadding),
        ),
      ];
    }

    final result = _scheduleResult;
    if (result == null) {
      return const [];
    }

    final dayEntries = result.entriesForDate(selectedDate);
    final visibleEntries = dayEntries;

    return [
      SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: weekBarPadding),
        sliver: SliverToBoxAdapter(
          child: ScheduleWeekBar(
            days: weekDays,
            selectedDate: selectedDate,
            today: today,
            reminderDateKeys: _computeReminderDateKeys(),
            onDaySelected: (day) {
              setState(() {
                _selectedDate = _dateOnly(day);
              });
            },
          ),
        ),
      ),
      if (result.isStaleCache)
        SliverPadding(
          padding: EdgeInsets.fromLTRB(contentPadding, 14, contentPadding, 0),
          sliver: SliverToBoxAdapter(
            child: _buildOfflineBanner(),
          ),
        ),
      SliverPadding(
        padding: EdgeInsets.fromLTRB(contentPadding, 18, contentPadding, 12),
        sliver: SliverToBoxAdapter(
          child: _buildSectionHeader(
            selectedDate: selectedDate,
            now: now,
            episodeCount: visibleEntries.length,
          ),
        ),
      ),
      if (visibleEntries.isEmpty)
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: contentPadding),
            child: _buildEmptyState(
              selectedDate: selectedDate,
              today: today,
            ),
          ),
        )
      else if (isWide)
        _buildTwoColumnGridSliver(
          entries: visibleEntries,
          now: now,
          contentPadding: contentPadding,
        )
      else
        _buildSingleColumnTimelineSliver(
          entries: visibleEntries,
          now: now,
          contentPadding: contentPadding,
        ),
    ];
  }

  Widget _buildOfflineBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.accentAmber.withValues(alpha: 0.45),
          width: 1.0,
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            size: 18,
            color: AppColors.accentAmber,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Mode offline. Menampilkan jadwal tersimpan.',
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed:
                _isLoading ? null : () => _loadSchedule(forceRefresh: true),
            style: TextButton.styleFrom(
              minimumSize: const Size(44, 44),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              backgroundColor: AppColors.accentBlue,
              disabledBackgroundColor:
                  AppColors.accentBlue.withValues(alpha: 0.5),
              foregroundColor: AppColors.textPrimary,
              disabledForegroundColor: AppColors.textPrimary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: _isLoading
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Memuat...',
                        style: AppTypography.labelMedium.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  )
                : Text(
                    'Segarkan',
                    style: AppTypography.labelMedium.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader({
    required DateTime selectedDate,
    required DateTime now,
    required int episodeCount,
  }) {
    final title = ScheduleDateHelper.sectionHeaderTitle(selectedDate, now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.titleLarge.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$episodeCount episode',
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSingleColumnTimelineSliver({
    required List<ScheduleEntry> entries,
    required DateTime now,
    required double contentPadding,
  }) {
    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: contentPadding),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) => _buildScheduleCard(
            entry: entries[index],
            now: now,
            isLastInColumn: index == entries.length - 1,
            showTimelineRail: true,
          ),
          childCount: entries.length,
        ),
      ),
    );
  }

  Widget _buildTwoColumnGridSliver({
    required List<ScheduleEntry> entries,
    required DateTime now,
    required double contentPadding,
  }) {
    final rowCount = (entries.length + 1) ~/ 2;
    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: contentPadding),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, rowIndex) {
            final leftIndex = rowIndex * 2;
            final rightIndex = leftIndex + 1;
            final leftEntry = entries[leftIndex];
            final rightEntry =
                rightIndex < entries.length ? entries[rightIndex] : null;
            final isLastRow = rowIndex == rowCount - 1;

            return Padding(
              padding: EdgeInsets.only(bottom: isLastRow ? 0 : 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _buildScheduleCard(
                      entry: leftEntry,
                      now: now,
                      isLastInColumn: true,
                      showTimelineRail: false,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: rightEntry != null
                        ? _buildScheduleCard(
                            entry: rightEntry,
                            now: now,
                            isLastInColumn: true,
                            showTimelineRail: false,
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            );
          },
          childCount: rowCount,
        ),
      ),
    );
  }

  Widget _buildScheduleCard({
    required ScheduleEntry entry,
    required DateTime now,
    required bool isLastInColumn,
    required bool showTimelineRail,
  }) {
    return ScheduleTimelineCard(
      entry: entry,
      now: now,
      isReminded: _isReminded(entry),
      isLastInColumn: isLastInColumn,
      showTimelineRail: showTimelineRail,
      onTap: () => widget.onAnimeTap?.call(entry.toAnimeItem()),
      onReminderToggle: () => _toggleReminder(entry),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: AppColors.accentBlue,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Memuat jadwal anime...',
              textAlign: TextAlign.center,
              style: AppTypography.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(double contentPadding) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(
          vertical: 40,
          horizontal: contentPadding,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 40,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 12),
            Text(
              _errorMessage ?? 'Gagal memuat jadwal tayang anime.',
              textAlign: TextAlign.center,
              style: AppTypography.titleMedium.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Periksa koneksi internet Anda lalu coba muat ulang.',
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => _loadSchedule(forceRefresh: true),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(132, 44),
                backgroundColor: AppColors.accentBlue,
                foregroundColor: AppColors.textPrimary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                'Coba Lagi',
                style: AppTypography.labelLarge.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState({
    required DateTime selectedDate,
    required DateTime today,
  }) {
    final isSelectedToday = ScheduleDateHelper.dateKey(selectedDate) ==
        ScheduleDateHelper.dateKey(today);

    final IconData icon = Icons.calendar_today_rounded;
    final String message = 'Tidak ada jadwal tayang pada hari ini.';
    final String actionLabel;
    final VoidCallback onAction;

    if (isSelectedToday) {
      actionLabel = 'Muat Ulang';
      onAction = () => _loadSchedule(forceRefresh: true);
    } else {
      actionLabel = 'Kembali ke Hari Ini';
      onAction = () {
        setState(() {
          _selectedDate = today;
        });
      };
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 40,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTypography.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: onAction,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(140, 44),
                backgroundColor: AppColors.accentBlue,
                foregroundColor: AppColors.textPrimary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                actionLabel,
                style: AppTypography.labelLarge.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
