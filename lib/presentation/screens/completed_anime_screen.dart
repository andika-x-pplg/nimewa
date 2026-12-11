import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/anime_item.dart';
import '../widgets/completed_anime_section.dart';

class CompletedAnimeScreen extends StatefulWidget {
  const CompletedAnimeScreen({
    super.key,
    required this.items,
    required this.onAnimeTap,
    this.title = 'Anime Tamat',
    this.subtitle,
    this.searchHint = 'Cari anime tamat atau genre...',
    this.showSubtitleBadge = false,
  });

  final List<AnimeItem> items;
  final ValueChanged<AnimeItem> onAnimeTap;
  final String title;
  final String? subtitle;
  final String searchHint;

  /// Tampilkan keterangan subtitle bawaan pada poster. Hanya true untuk
  /// layar Video Tersedia.
  final bool showSubtitleBadge;

  @override
  State<CompletedAnimeScreen> createState() => _CompletedAnimeScreenState();
}

class _CompletedAnimeScreenState extends State<CompletedAnimeScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<AnimeItem> get _filteredItems {
    if (_query.isEmpty) return widget.items;
    final lower = _query.toLowerCase();
    return widget.items.where((anime) {
      return anime.title.toLowerCase().contains(lower) ||
          anime.japaneseTitle.toLowerCase().contains(lower) ||
          anime.genres.any((g) => g.toLowerCase().contains(lower));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredItems;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              widget.subtitle ?? '${widget.items.length} anime episode lengkap',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value.trim()),
              style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
              decoration: InputDecoration(
                hintText: widget.searchHint,
                hintStyle: const TextStyle(color: AppColors.textSecondary),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppColors.textSecondary,
                ),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppColors.textSecondary,
                        ),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: AppColors.surface,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? const Center(
                    child: Text(
                      'Tidak ada anime tamat yang cocok.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 14,
                      ),
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    itemCount: filtered.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 14,
                      childAspectRatio: 0.54,
                    ),
                    itemBuilder: (context, index) {
                      final anime = filtered[index];
                      return CompletedAnimeCard(
                        anime: anime,
                        onTap: () => widget.onAnimeTap(anime),
                        showSubtitleBadge: widget.showSubtitleBadge,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
