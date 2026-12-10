/// One entry in the in-app notification inbox, created when a reminded
/// episode's airing time has passed.
class AppNotificationItem {
  final String id;
  final int mediaId;
  final String title;
  final String posterUrl;
  final int episodeNumber;
  final DateTime scheduledFor;
  final DateTime deliveredAt;
  final bool isRead;

  const AppNotificationItem({
    required this.id,
    required this.mediaId,
    required this.title,
    this.posterUrl = '',
    required this.episodeNumber,
    required this.scheduledFor,
    required this.deliveredAt,
    this.isRead = false,
  });

  String get body => 'Episode $episodeNumber sudah rilis. Yuk nonton sekarang!';

  AppNotificationItem copyWith({bool? isRead}) {
    return AppNotificationItem(
      id: id,
      mediaId: mediaId,
      title: title,
      posterUrl: posterUrl,
      episodeNumber: episodeNumber,
      scheduledFor: scheduledFor,
      deliveredAt: deliveredAt,
      isRead: isRead ?? this.isRead,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'mediaId': mediaId,
        'title': title,
        'posterUrl': posterUrl,
        'episodeNumber': episodeNumber,
        'scheduledFor': scheduledFor.toIso8601String(),
        'deliveredAt': deliveredAt.toIso8601String(),
        'isRead': isRead,
      };

  factory AppNotificationItem.fromJson(Map<String, dynamic> json) {
    return AppNotificationItem(
      id: json['id']?.toString() ?? '',
      mediaId: (json['mediaId'] as num?)?.toInt() ?? 0,
      title: json['title']?.toString() ?? '',
      posterUrl: json['posterUrl']?.toString() ?? '',
      episodeNumber: (json['episodeNumber'] as num?)?.toInt() ?? 0,
      scheduledFor: DateTime.tryParse(json['scheduledFor']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      deliveredAt: DateTime.tryParse(json['deliveredAt']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      isRead: json['isRead'] == true,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppNotificationItem &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'AppNotificationItem(id: $id, title: $title, ep: $episodeNumber, read: $isRead)';
}
