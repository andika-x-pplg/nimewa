import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/anime_item.dart';
import '../../data/services/anime_stream_resolver.dart';

class CompletedAnimeSection extends StatelessWidget {
  const CompletedAnimeSection({
    super.key,
    required this.items,
    required this.onAnimeTap,
    this.onSeeAllTap,
  });

  final List<AnimeItem> items;
  final ValueChanged<AnimeItem> onAnimeTap;
  final VoidCallback? onSeeAllTap;

  /// Returns all completed anime (`statusLabel == 'Tamat'`) shuffled deterministically per week.
  static List<AnimeItem> selectAllWeeklyCompleted(
    List<AnimeItem> catalog, {
    DateTime? now,
    Set<String> excludeIds = const {},
  }) {
    final seenIds = <String>{};
    final completed = <AnimeItem>[];
    for (final item in catalog) {
      if (item.statusLabel.toLowerCase() == 'tamat' &&
          item.posterUrl.isNotEmpty &&
          !excludeIds.contains(item.id) &&
          seenIds.add(item.id)) {
        completed.add(item);
      }
    }
    if (completed.isEmpty) return const [];

    final current = now ?? DateTime.now();
    final weekSeed = current.difference(DateTime(2024, 1, 1)).inDays ~/ 7;
    completed.shuffle(Random(weekSeed));
    return completed;
  }

  /// Selects a deterministic weekly-rotated subset of completed anime for Home.
  static List<AnimeItem> selectWeeklyCompleted(
    List<AnimeItem> catalog, {
    DateTime? now,
    int count = 33,
    Set<String> excludeIds = const {},
  }) {
    return selectAllWeeklyCompleted(
      catalog,
      now: now,
      excludeIds: excludeIds,
    ).take(count).toList();
  }

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Anime Tamat',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Pilihan episode lengkap · Diperbarui mingguan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (onSeeAllTap != null)
                TextButton(
                  onPressed: onSeeAllTap,
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.primary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'Lihat Semua',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 10,
              mainAxisSpacing: 14,
              childAspectRatio: 0.54,
            ),
            itemBuilder: (context, index) {
              final anime = items[index];
              return CompletedAnimeCard(
                anime: anime,
                onTap: () => onAnimeTap(anime),
              );
            },
          ),
        ),
      ],
    );
  }
}

class CompletedAnimeCard extends StatelessWidget {
  const CompletedAnimeCard({
    super.key,
    required this.anime,
    required this.onTap,
    this.showSubtitleBadge = false,
  });

  final AnimeItem anime;
  final VoidCallback onTap;

  /// Tampilkan keterangan subtitle bawaan pada poster. Hanya diaktifkan
  /// untuk konteks Video Tersedia, bukan untuk seksi Anime Tamat atau Movie.
  final bool showSubtitleBadge;

  String _formatEpisodeBadge(String episodeInfo) {
    final cleaned = episodeInfo.replaceFirst('SUB · ', '').trim();
    return cleaned.isEmpty ? 'TAMAT' : cleaned;
  }

  Widget _buildSubtitlePill(DefaultSubtitleLanguage language) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0xB8000000),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.subtitles_rounded,
              size: 11,
              color: Colors.white,
            ),
            const SizedBox(width: 3),
            Text(
              language.label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final subtitleLanguage = showSubtitleBadge && anime.hasVideoAvailable
        ? AnimeStreamResolver.defaultSubtitleLanguageFor(
            anime.id,
            anime.title,
          )
        : null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.network(
                      anime.posterUrl,
                      fit: BoxFit.cover,
                      cacheWidth: 320,
                      errorBuilder: (_, __, ___) => Container(
                        color: AppColors.surface,
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.movie_outlined,
                          color: AppColors.textSecondary,
                          size: 28,
                        ),
                      ),
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.transparent,
                            Color(0xCC000000),
                          ],
                          stops: [0.0, 0.55, 1.0],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xB8000000),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              color: Color(0xFFFBBF24),
                              size: 12,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              anime.rating.toStringAsFixed(1),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 7,
                      right: 7,
                      bottom: 6,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (subtitleLanguage != null) ...[
                            _buildSubtitlePill(subtitleLanguage),
                            const SizedBox(height: 4),
                          ],
                          Text(
                            _formatEpisodeBadge(anime.episodeInfo),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              shadows: [
                                Shadow(
                                  color: Colors.black,
                                  blurRadius: 4,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 32,
              child: Text(
                anime.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
