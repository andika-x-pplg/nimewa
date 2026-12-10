import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/models/anime_detail.dart';
import '../../data/models/anime_external_link.dart';
import '../../data/models/app_notification_item.dart';
import '../../data/models/release_reminder.dart';
import '../../data/models/schedule_entry.dart';
import '../../data/services/anime_stream_service.dart';
import '../../data/services/release_notification_repository.dart';
import '../widgets/anime_image_placeholder.dart';
import '../widgets/official_streaming_actions.dart';
import '../widgets/schedule_timeline_card.dart';
import 'anime_detail_screen.dart';

/// Inbox of episode-release notifications plus active schedule reminders.
///
/// Opening this screen marks inbox entries as read, which clears the blue
/// unread dot on the home/schedule bell icons.
class NotificationsScreen extends StatefulWidget {
  final ReleaseNotificationRepository? notificationRepository;
  final void Function(int mediaId)? onNotificationTap;
  final AnimeStreamService? streamService;

  /// Loads the anime detail (for official streaming links) when a
  /// notification is tapped. Defaults to [AnimeStreamService.getAnimeDetail].
  final Future<AnimeDetail> Function(int mediaId)? detailLoader;

  /// Clock used for schedule-card status text. Defaults to [DateTime.now].
  final DateTime Function()? nowProvider;

  const NotificationsScreen({
    super.key,
    this.notificationRepository,
    this.onNotificationTap,
    this.streamService,
    this.detailLoader,
    this.nowProvider,
  });

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final ReleaseNotificationRepository _repo;

  @override
  void initState() {
    super.initState();
    _repo =
        widget.notificationRepository ?? ReleaseNotificationRepository.instance;
    _repo.addListener(_onRepoChanged);
    _repo.init().then((_) {
      _repo.evaluateDueReminders();
      _repo.markAllRead();
    });
  }

  @override
  void dispose() {
    _repo.removeListener(_onRepoChanged);
    super.dispose();
  }

  void _onRepoChanged() {
    if (mounted) setState(() {});
  }

  void _openNotification(int mediaId) {
    if (widget.onNotificationTap != null) {
      widget.onNotificationTap!(mediaId);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AnimeDetailScreen(animeId: mediaId.toString()),
      ),
    );
  }

  Future<List<AnimeExternalLink>> _loadStreamingLinks(int mediaId) async {
    try {
      final AnimeDetail detail;
      if (widget.detailLoader != null) {
        detail = await widget.detailLoader!(mediaId);
      } else {
        final service = widget.streamService ?? const AnimeStreamService();
        detail = await service.getAnimeDetail(mediaId.toString());
      }
      return detail.streamingLinks;
    } catch (_) {
      return const [];
    }
  }

  void _showOptionsSheet({
    required String title,
    required String posterUrl,
    required String subtitle,
    required int mediaId,
  }) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetCtx) => _NotificationOptionsSheet(
        title: title,
        posterUrl: posterUrl,
        subtitle: subtitle,
        loadStreamingLinks: () => _loadStreamingLinks(mediaId),
        onOpenOfficial: (links) async {
          if (links.length == 1) {
            Navigator.of(sheetCtx).pop();
            if (!mounted) return;
            await openOfficialStreaming(context, links);
          } else {
            await openOfficialStreaming(sheetCtx, links);
          }
        },
        onOpenDetail: () {
          Navigator.of(sheetCtx).pop();
          _openNotification(mediaId);
        },
      ),
    );
  }

  void _showNotificationOptions(AppNotificationItem item) {
    _showOptionsSheet(
      title: item.title,
      posterUrl: item.posterUrl,
      subtitle: item.body,
      mediaId: item.mediaId,
    );
  }

  void _showReminderOptions(ReleaseReminder reminder) {
    _showOptionsSheet(
      title: reminder.title,
      posterUrl: reminder.posterUrl,
      subtitle:
          'Episode ${reminder.episodeNumber} akan rilis pada ${_formatDateTime(reminder.airingAt)}.',
      mediaId: reminder.mediaId,
    );
  }

  DateTime _now() => widget.nowProvider?.call() ?? DateTime.now();

  ScheduleEntry _entryFromNotification(AppNotificationItem item) {
    var scheduleId = 0;
    final parts = item.id.split(':');
    if (parts.length >= 3) {
      scheduleId = int.tryParse(parts[1]) ?? 0;
    }
    return ScheduleEntry(
      scheduleId: scheduleId,
      mediaId: item.mediaId,
      title: item.title,
      posterUrl: item.posterUrl,
      episodeNumber: item.episodeNumber,
      airingAt: item.scheduledFor,
    );
  }

  ScheduleEntry _entryFromReminder(ReleaseReminder reminder) {
    return ScheduleEntry(
      scheduleId: reminder.scheduleId,
      mediaId: reminder.mediaId,
      title: reminder.title,
      posterUrl: reminder.posterUrl,
      episodeNumber: reminder.episodeNumber,
      airingAt: reminder.airingAt,
    );
  }

  Future<bool> _confirmDelete(String title) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        key: const Key('delete_notification_confirm_dialog'),
        backgroundColor: AppColors.surfaceElevated,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Hapus Notifikasi?',
          style: AppTypography.titleMedium.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'Apakah yakin menghapus notifikasi "$title" ini?',
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            key: const Key('delete_notification_cancel_button'),
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(
              'Batalkan',
              style: AppTypography.labelMedium.copyWith(
                color: AppColors.textMuted,
              ),
            ),
          ),
          FilledButton(
            key: const Key('delete_notification_confirm_button'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE5484D),
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text(
              'Hapus',
              style: AppTypography.labelMedium.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _confirmDeleteNotification(AppNotificationItem item) async {
    final confirmed = await _confirmDelete(item.title);
    if (!confirmed || !mounted) return;
    await _repo.deleteNotification(item.id);
  }

  Future<void> _confirmRemoveReminder(ReleaseReminder reminder) async {
    final confirmed = await _confirmDelete(reminder.title);
    if (!confirmed || !mounted) return;
    await _repo.removeReminder(reminder.key);
  }

  @override
  Widget build(BuildContext context) {
    final notifications = _repo.notifications;
    final reminders = _repo.reminders;

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      appBar: AppBar(
        backgroundColor: AppColors.bgPrimary,
        elevation: 0,
        leading: IconButton(
          key: const Key('notifications_back_button'),
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppColors.textPrimary,
          ),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          'Notifikasi',
          style: AppTypography.titleMedium.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: ListView(
        key: const Key('notifications_screen_list'),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          if (notifications.isNotEmpty || reminders.isNotEmpty) ...[
            Container(
              key: const Key('notifications_total_count'),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.surfaceCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.notifications_active_rounded,
                    size: 18,
                    color: AppColors.accentBlue,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${notifications.length + reminders.length} notifikasi',
                    style: AppTypography.labelLarge.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${notifications.length} rilis · ${reminders.length} pengingat aktif',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (notifications.isEmpty && reminders.isEmpty)
            const _EmptyNotificationsState(),
          if (notifications.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 10, top: 4),
              child: Text(
                'Rilis Terbaru',
                style: AppTypography.titleSmall.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            for (final item in notifications)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GestureDetector(
                  onLongPress: () => _confirmDeleteNotification(item),
                  child: ScheduleTimelineCard(
                    key: Key('notification_item_${item.id}'),
                    entry: _entryFromNotification(item),
                    now: _now(),
                    isReminded: false,
                    onTap: () => _showNotificationOptions(item),
                  ),
                ),
              ),
          ],
          if (reminders.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 10, top: 6),
              child: Text(
                'Pengingat Aktif',
                style: AppTypography.titleSmall.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            for (final reminder in reminders)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GestureDetector(
                  onLongPress: () => _confirmRemoveReminder(reminder),
                  child: ScheduleTimelineCard(
                    key: Key('active_reminder_${reminder.key}'),
                    entry: _entryFromReminder(reminder),
                    now: _now(),
                    isReminded: true,
                    onTap: () => _showReminderOptions(reminder),
                    onReminderToggle: () => _confirmRemoveReminder(reminder),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  String _formatDateTime(DateTime dt) {
    final day = dt.day.toString().padLeft(2, '0');
    final month = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$day/$month/${dt.year} · $hh:$mm';
  }
}

class _EmptyNotificationsState extends StatelessWidget {
  const _EmptyNotificationsState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const Key('notifications_empty_state'),
      padding: const EdgeInsets.only(top: 120),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.notifications_none_rounded,
            color: AppColors.textMuted,
            size: 56,
          ),
          const SizedBox(height: 16),
          Text(
            'Belum ada notifikasi',
            style: AppTypography.titleSmall.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Tambahkan pengingat dari halaman Jadwal agar kamu '
            'diberitahu saat episode baru rilis.',
            textAlign: TextAlign.center,
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bottom sheet shown when a notification is tapped: offers watching on an
/// official platform (same behavior as the anime detail screen) or opening
/// the anime detail page.
class _NotificationOptionsSheet extends StatefulWidget {
  final String title;
  final String posterUrl;
  final String subtitle;
  final Future<List<AnimeExternalLink>> Function() loadStreamingLinks;
  final Future<void> Function(List<AnimeExternalLink> links) onOpenOfficial;
  final VoidCallback onOpenDetail;

  const _NotificationOptionsSheet({
    required this.title,
    required this.posterUrl,
    required this.subtitle,
    required this.loadStreamingLinks,
    required this.onOpenOfficial,
    required this.onOpenDetail,
  });

  @override
  State<_NotificationOptionsSheet> createState() =>
      _NotificationOptionsSheetState();
}

class _NotificationOptionsSheetState extends State<_NotificationOptionsSheet> {
  List<AnimeExternalLink>? _links;

  @override
  void initState() {
    super.initState();
    widget.loadStreamingLinks().then((links) {
      if (mounted) setState(() => _links = links);
    });
  }

  @override
  Widget build(BuildContext context) {
    final links = _links;
    final isLoading = links == null;
    final hasLinks = links != null && links.isNotEmpty;

    return SafeArea(
      key: const Key('notification_options_sheet'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 52,
                    height: 68,
                    child: widget.posterUrl.trim().isEmpty
                        ? AnimeImagePlaceholder(
                            title: widget.title,
                            showTitle: false,
                            iconSize: 20,
                          )
                        : Image.network(
                            widget.posterUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => AnimeImagePlaceholder(
                              title: widget.title,
                              showTitle: false,
                              iconSize: 20,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.titleSmall.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.subtitle,
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              key: const Key('notification_official_streaming_button'),
              onPressed: hasLinks ? () => widget.onOpenOfficial(links) : null,
              icon: isLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.accentBlue,
                      ),
                    )
                  : Icon(
                      Icons.open_in_new_rounded,
                      size: 18,
                      color:
                          hasLinks ? AppColors.accentBlue : AppColors.textMuted,
                    ),
              label: Text(
                isLoading
                    ? 'Memuat platform resmi...'
                    : !hasLinks
                        ? 'Platform resmi tidak tersedia'
                        : links.length == 1
                            ? 'Tonton di Platform Resmi (${links.first.site})'
                            : 'Tonton di Platform Resmi',
                style: AppTypography.labelMedium.copyWith(
                  color: hasLinks ? AppColors.accentBlue : AppColors.textMuted,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: OutlinedButton.styleFrom(
                side: BorderSide(
                  color:
                      hasLinks ? AppColors.accentBlue : AppColors.borderSubtle,
                  width: 1.2,
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                backgroundColor: AppColors.accentBlue.withValues(alpha: 0.08),
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              key: const Key('notification_open_detail_button'),
              onPressed: widget.onOpenDetail,
              icon: const Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: AppColors.textSecondary,
              ),
              label: Text(
                'Lihat Detail Anime',
                style: AppTypography.labelMedium.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
