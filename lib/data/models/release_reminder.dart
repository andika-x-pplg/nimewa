/// A persisted reminder for one scheduled episode airing.
///
/// Created when the user enables the bell on a schedule entry; converted
/// into an [AppNotificationItem] once the episode airing time has passed.
class ReleaseReminder {
  final int scheduleId;
  final int mediaId;
  final String title;
  final String posterUrl;
  final int episodeNumber;
  final DateTime airingAt;
  final DateTime createdAt;

  const ReleaseReminder({
    required this.scheduleId,
    required this.mediaId,
    required this.title,
    this.posterUrl = '',
    required this.episodeNumber,
    required this.airingAt,
    required this.createdAt,
  });

  /// Stable key shared with the schedule screen reminder state.
  String get key => '$scheduleId:$mediaId';

  /// Stable 31-bit notification id for the OS scheduled notification.
  int get notificationId => key.hashCode & 0x7fffffff;

  Map<String, dynamic> toJson() => {
        'scheduleId': scheduleId,
        'mediaId': mediaId,
        'title': title,
        'posterUrl': posterUrl,
        'episodeNumber': episodeNumber,
        'airingAt': airingAt.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory ReleaseReminder.fromJson(Map<String, dynamic> json) {
    return ReleaseReminder(
      scheduleId: (json['scheduleId'] as num?)?.toInt() ?? 0,
      mediaId: (json['mediaId'] as num?)?.toInt() ?? 0,
      title: json['title']?.toString() ?? '',
      posterUrl: json['posterUrl']?.toString() ?? '',
      episodeNumber: (json['episodeNumber'] as num?)?.toInt() ?? 0,
      airingAt: DateTime.tryParse(json['airingAt']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReleaseReminder &&
          runtimeType == other.runtimeType &&
          key == other.key;

  @override
  int get hashCode => key.hashCode;

  @override
  String toString() =>
      'ReleaseReminder(key: $key, title: $title, ep: $episodeNumber, airingAt: $airingAt)';
}
