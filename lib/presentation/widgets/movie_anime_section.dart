import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/anime_item.dart';

class MovieAnimeSection extends StatelessWidget {
  const MovieAnimeSection({
    super.key,
    required this.items,
    required this.onAnimeTap,
    this.onSeeAllTap,
  });

  final List<AnimeItem> items;
  final ValueChanged<AnimeItem> onAnimeTap;
  final VoidCallback? onSeeAllTap;

  /// Returns all unique anime movies from [catalog] with a non-empty poster URL,
  /// prioritizing movies that have a landscape banner image.
  static List<AnimeItem> selectAllMovies(List<AnimeItem> catalog) {
    final seenIds = <String>{};
    final withBanner = <AnimeItem>[];
    final withoutBanner = <AnimeItem>[];
    for (final item in catalog) {
      if (item.episodeInfo.toUpperCase().contains('MOVIE') &&
          item.posterUrl.isNotEmpty &&
          seenIds.add(item.id)) {
        final hasLandscapeBanner = (item.bannerUrl != null &&
                item.bannerUrl!.isNotEmpty &&
                item.bannerUrl != item.posterUrl) ||
            (item.backdropUrl.isNotEmpty &&
                item.backdropUrl != item.posterUrl);
        if (hasLandscapeBanner) {
          withBanner.add(item);
        } else {
          withoutBanner.add(item);
        }
      }
    }
    return [...withBanner, ...withoutBanner];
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Anime Movie',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${items.length} film anime pilihan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (onSeeAllTap != null)
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onSeeAllTap,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppColors.textSecondary.withValues(alpha: 0.28),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Lihat Semua',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(width: 2),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.textPrimary,
                            size: 16,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 186,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final anime = items[index];
              return _LandscapeMovieCard(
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

class _LandscapeMovieCard extends StatelessWidget {
  const _LandscapeMovieCard({
    required this.anime,
    required this.onTap,
  });

  final AnimeItem anime;
  final VoidCallback onTap;

  String get _displayImageUrl {
    if (anime.bannerUrl != null && anime.bannerUrl!.isNotEmpty) {
      return anime.bannerUrl!;
    }
    if (anime.backdropUrl.isNotEmpty) {
      return anime.backdropUrl;
    }
    return anime.posterUrl;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 210,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 126,
                width: 210,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.network(
                        _displayImageUrl,
                        fit: BoxFit.cover,
                        cacheWidth: 480,
                        alignment: Alignment.topCenter,
                        errorBuilder: (_, __, ___) => Image.network(
                          anime.posterUrl,
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                          errorBuilder: (_, __, ___) => Container(
                            color: AppColors.surface,
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.movie_outlined,
                              color: AppColors.textSecondary,
                              size: 32,
                            ),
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
                            stops: [0.0, 0.5, 1.0],
                          ),
                        ),
                      ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xBD000000),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                color: Color(0xFFFBBF24),
                                size: 13,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                anime.rating.toStringAsFixed(1),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Positioned(
                        left: 10,
                        bottom: 8,
                        child: Text(
                          'MOVIE',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.3,
                            shadows: [
                              Shadow(
                                color: Colors.black,
                                blurRadius: 4,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                anime.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
