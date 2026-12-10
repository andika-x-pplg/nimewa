/// Represents a character appearing in an anime, together with the
/// Japanese voice actor credited for the role.
class AnimeCharacterItem {
  final int id;
  final String name;
  final String nativeName;
  final String imageUrl;
  final String role;
  final String voiceActorName;
  final String voiceActorImageUrl;

  const AnimeCharacterItem({
    required this.id,
    required this.name,
    this.nativeName = '',
    this.imageUrl = '',
    this.role = '',
    this.voiceActorName = '',
    this.voiceActorImageUrl = '',
  });

  /// Parses one AniList character edge:
  /// `{ role, node: { id, name: { full, native }, image: { large } },
  ///    voiceActors: [{ name: { full }, image: { large } }] }`
  factory AnimeCharacterItem.fromJson(Map<String, dynamic> json) {
    final node = json['node'] as Map<String, dynamic>? ?? {};
    final id = node['id'] is num
        ? (node['id'] as num).toInt()
        : int.tryParse(node['id']?.toString() ?? '0') ?? 0;

    final names = node['name'] as Map<String, dynamic>? ?? {};
    final name = names['full']?.toString() ??
        names['native']?.toString() ??
        'Unknown Character';

    final image = node['image'] as Map<String, dynamic>? ?? {};
    final imageUrl =
        image['large']?.toString() ?? image['medium']?.toString() ?? '';

    final voiceActors = json['voiceActors'] as List<dynamic>? ?? [];
    var voiceActorName = '';
    var voiceActorImageUrl = '';
    if (voiceActors.isNotEmpty) {
      final first = voiceActors.first;
      if (first is Map<String, dynamic>) {
        final vaNames = first['name'] as Map<String, dynamic>? ?? {};
        voiceActorName = vaNames['full']?.toString() ?? '';
        final vaImage = first['image'] as Map<String, dynamic>? ?? {};
        voiceActorImageUrl =
            vaImage['large']?.toString() ?? vaImage['medium']?.toString() ?? '';
      }
    }

    return AnimeCharacterItem(
      id: id,
      name: name,
      nativeName: names['native']?.toString() ?? '',
      imageUrl: imageUrl,
      role: json['role']?.toString() ?? '',
      voiceActorName: voiceActorName,
      voiceActorImageUrl: voiceActorImageUrl,
    );
  }

  /// Indonesian label for the AniList role.
  String get roleLabel {
    switch (role.toUpperCase()) {
      case 'MAIN':
        return 'Utama';
      case 'SUPPORTING':
        return 'Pendukung';
      case 'BACKGROUND':
        return 'Latar';
      default:
        return role;
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AnimeCharacterItem &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name;

  @override
  int get hashCode => Object.hash(id, name);

  @override
  String toString() =>
      'AnimeCharacterItem(id: $id, name: $name, role: $role, va: $voiceActorName)';
}
