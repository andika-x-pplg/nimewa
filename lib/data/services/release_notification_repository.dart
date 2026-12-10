import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/app_notification_item.dart';
import '../models/release_reminder.dart';
import '../models/schedule_entry.dart';
import 'local_notification_service.dart';
import 'reminder_notification_scheduler.dart';

/// Persists episode-release reminders and the in-app notification inbox,
/// and keeps OS scheduled notifications in sync via
/// [ReminderNotificationScheduler].
class ReleaseNotificationRepository extends ChangeNotifier {
  static final ReleaseNotificationRepository instance =
      ReleaseNotificationRepository._internal();

  ReleaseNotificationRepository._internal()
      : _storageFile = null,
        _disablePersistence = false,
        _clock = DateTime.now,
        _scheduler = LocalNotificationService();

  ReleaseNotificationRepository({
    File? storageFile,
    bool disablePersistence = false,
    ReminderNotificationScheduler? scheduler,
    DateTime Function()? clock,
  })  : _storageFile = storageFile,
        _disablePersistence = disablePersistence,
        _clock = clock ?? DateTime.now,
        _scheduler = scheduler ?? LocalNotificationService();

  final File? _storageFile;
  final bool _disablePersistence;
  final DateTime Function() _clock;
  final ReminderNotificationScheduler _scheduler;

  final List<ReleaseReminder> _reminders = [];
  final List<AppNotificationItem> _inbox = [];
  bool _initialized = false;
  bool _permissionPromptSeen = false;
  bool _permissionGranted = false;
  Future<void> _persistChain = Future<void>.value();

  bool get isInitialized => _initialized;

  /// Whether the first-launch permission rationale has been shown before.
  bool get hasPromptedForPermission => _permissionPromptSeen;

  /// Last known OS permission state (see [refreshPermissionStatus]).
  bool get isPermissionGranted => _permissionGranted;

  /// Active (not yet aired) reminders, soonest airing first.
  List<ReleaseReminder> get reminders {
    final list = List<ReleaseReminder>.from(_reminders);
    list.sort((a, b) => a.airingAt.compareTo(b.airingAt));
    return List.unmodifiable(list);
  }

  /// Inbox notifications, newest first.
  List<AppNotificationItem> get notifications {
    final list = List<AppNotificationItem>.from(_inbox);
    list.sort((a, b) => b.deliveredAt.compareTo(a.deliveredAt));
    return List.unmodifiable(list);
  }

  int get unreadCount => _inbox.where((n) => !n.isRead).length;
  bool get hasUnread => unreadCount > 0;

  bool isReminded(String key) => _reminders.any((r) => r.key == key);

  String reminderKeyFor(ScheduleEntry entry) =>
      '${entry.scheduleId}:${entry.mediaId}';

  File _resolveDefaultStorageFile() {
    final custom = _storageFile;
    if (custom != null) return custom;
    if (Platform.isAndroid) {
      final androidDir = Directory('/data/user/0/com.example.nimeva/files');
      if (androidDir.existsSync()) {
        return File('${androidDir.path}/nimeva_notifications.json');
      }
    }
    final home =
        Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
    if (home != null && home.isNotEmpty && home != '/') {
      return File('$home/.nimeva/nimeva_notifications.json');
    }
    return File('${Directory.systemTemp.path}/nimeva_notifications.json');
  }

  Future<void> init({bool forceReload = false}) async {
    if (_initialized && !forceReload) return;
    if (_disablePersistence) {
      _initialized = true;
      evaluateDueReminders();
      return;
    }
    try {
      final file = _resolveDefaultStorageFile();
      if (file.existsSync()) {
        final raw = file.readAsStringSync();
        if (raw.trim().isNotEmpty) {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic>) {
            _permissionPromptSeen = decoded['permissionPromptSeen'] == true;
            _permissionGranted = decoded['permissionGranted'] == true;
            _reminders.clear();
            final rawReminders = decoded['reminders'];
            if (rawReminders is List) {
              for (final item in rawReminders) {
                if (item is Map<String, dynamic>) {
                  _reminders.add(ReleaseReminder.fromJson(item));
                }
              }
            }
            _inbox.clear();
            final rawInbox = decoded['notifications'];
            if (rawInbox is List) {
              for (final item in rawInbox) {
                if (item is Map<String, dynamic>) {
                  _inbox.add(AppNotificationItem.fromJson(item));
                }
              }
            }
          }
        }
      }
    } catch (_) {
      // Non-fatal: start with empty in-memory state.
    }
    _initialized = true;
    evaluateDueReminders();
    notifyListeners();
  }

  Future<void> _persist() {
    if (_disablePersistence) return Future<void>.value();
    _persistChain = _persistChain.then((_) async {
      try {
        final file = _resolveDefaultStorageFile();
        if (!file.parent.existsSync()) {
          file.parent.createSync(recursive: true);
        }
        final payload = jsonEncode({
          'permissionPromptSeen': _permissionPromptSeen,
          'permissionGranted': _permissionGranted,
          'reminders': _reminders.map((r) => r.toJson()).toList(),
          'notifications': _inbox.map((n) => n.toJson()).toList(),
        });
        await file.writeAsString(payload);
      } catch (_) {
        // Non-fatal in sandboxed environments; in-memory state stays intact.
      }
    });
    return _persistChain;
  }

  /// Refreshes the cached OS permission state from the platform.
  Future<bool> refreshPermissionStatus() async {
    try {
      _permissionGranted = await _scheduler.areNotificationsEnabled();
    } catch (_) {
      // Keep last known state.
    }
    return _permissionGranted;
  }

  /// Records that the rationale prompt was shown (accepted or declined),
  /// so the first-launch prompt only appears once.
  Future<void> markPermissionPromptSeen({bool? granted}) async {
    _permissionPromptSeen = true;
    if (granted != null) _permissionGranted = granted;
    notifyListeners();
    await _persist();
  }

  /// Asks the OS for the notification permission and caches the outcome.
  Future<bool> requestPermission() async {
    _permissionPromptSeen = true;
    bool? result;
    try {
      result = await _scheduler.requestNotificationPermission();
    } catch (_) {
      result = false;
    }
    _permissionGranted = result ?? _permissionGranted;
    notifyListeners();
    await _persist();
    // Re-schedule active reminders now that permission may be granted, and
    // drop OS schedules if it was denied.
    if (_permissionGranted) {
      for (final reminder in _reminders) {
        await _scheduler.scheduleReminder(reminder);
      }
    }
    return _permissionGranted;
  }

  /// Adds a reminder for [entry]. If the episode has already aired, an
  /// inbox notification is delivered immediately instead.
  Future<void> addReminder(ScheduleEntry entry) async {
    final now = _clock();
    final reminder = ReleaseReminder(
      scheduleId: entry.scheduleId,
      mediaId: entry.mediaId,
      title: entry.title,
      posterUrl: entry.posterUrl,
      episodeNumber: entry.episodeNumber,
      airingAt: entry.airingAt,
      createdAt: now,
    );
    if (!entry.airingAt.isAfter(now)) {
      _deliverReminder(reminder, deliveredAt: now);
      notifyListeners();
      await _persist();
      return;
    }
    _reminders.removeWhere((r) => r.key == reminder.key);
    _reminders.add(reminder);
    notifyListeners();
    await _persist();
    if (_permissionGranted) {
      await _scheduler.scheduleReminder(reminder);
    }
  }

  Future<void> removeReminder(String key) async {
    final existing = _reminders.where((r) => r.key == key).toList();
    _reminders.removeWhere((r) => r.key == key);
    notifyListeners();
    await _persist();
    for (final reminder in existing) {
      await _scheduler.cancelReminder(reminder.notificationId);
    }
  }

  /// Converts every reminder whose airing time has passed into an unread
  /// inbox notification. Returns how many were delivered.
  int evaluateDueReminders() {
    final now = _clock();
    final due = _reminders.where((r) => !r.airingAt.isAfter(now)).toList();
    if (due.isEmpty) return 0;
    for (final reminder in due) {
      _deliverReminder(reminder, deliveredAt: reminder.airingAt);
    }
    _reminders.removeWhere((r) => due.contains(r));
    notifyListeners();
    _persist();
    return due.length;
  }

  void _deliverReminder(ReleaseReminder reminder,
      {required DateTime deliveredAt}) {
    final id = 'release:${reminder.key}';
    if (_inbox.any((n) => n.id == id)) return;
    _inbox.add(
      AppNotificationItem(
        id: id,
        mediaId: reminder.mediaId,
        title: reminder.title,
        posterUrl: reminder.posterUrl,
        episodeNumber: reminder.episodeNumber,
        scheduledFor: reminder.airingAt,
        deliveredAt: deliveredAt,
      ),
    );
  }

  Future<void> markRead(String id) async {
    final index = _inbox.indexWhere((n) => n.id == id);
    if (index < 0 || _inbox[index].isRead) return;
    _inbox[index] = _inbox[index].copyWith(isRead: true);
    notifyListeners();
    await _persist();
  }

  Future<void> markAllRead() async {
    if (_inbox.every((n) => n.isRead)) return;
    for (var i = 0; i < _inbox.length; i++) {
      if (!_inbox[i].isRead) {
        _inbox[i] = _inbox[i].copyWith(isRead: true);
      }
    }
    notifyListeners();
    await _persist();
  }

  Future<void> clearNotifications() async {
    _inbox.clear();
    notifyListeners();
    await _persist();
  }

  /// Deletes one inbox notification. If the notification still has a linked
  /// active reminder, that reminder is removed as well (its OS scheduled
  /// notification is cancelled and its schedule bell turns back off).
  Future<void> deleteNotification(String id) async {
    final hadInboxItem = _inbox.any((n) => n.id == id);
    _inbox.removeWhere((n) => n.id == id);

    ReleaseReminder? linkedReminder;
    if (id.startsWith('release:')) {
      final key = id.substring('release:'.length);
      for (final reminder in _reminders) {
        if (reminder.key == key) {
          linkedReminder = reminder;
          break;
        }
      }
      _reminders.removeWhere((r) => r.key == key);
    }

    if (!hadInboxItem && linkedReminder == null) return;
    notifyListeners();
    await _persist();
    if (linkedReminder != null) {
      await _scheduler.cancelReminder(linkedReminder.notificationId);
    }
  }
}
