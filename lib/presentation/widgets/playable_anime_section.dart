import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/anime_item.dart';
import 'completed_anime_section.dart';

class PlayableAnimeSection extends StatefulWidget {
  const PlayableAnimeSection({
    super.key,
    required this.items,
    required this.onAnimeTap,
    this.onSeeAllTap,
    this.scrollController,
  });

  final List<AnimeItem> items;
  final ValueChanged<AnimeItem> onAnimeTap;
  final VoidCallback? onSeeAllTap;
  final ScrollController? scrollController;

  static const int initialVisibleCount = 18;

  /// Returns all unique anime from [catalog] that have playable videos in Nimeva
  /// and a non-empty poster URL.
  static List<AnimeItem> selectAllPlayable(List<AnimeItem> catalog) {
    final seenIds = <String>{};
    final playable = <AnimeItem>[];
    for (final item in catalog) {
      if (item.hasVideoAvailable &&
          item.posterUrl.isNotEmpty &&
          seenIds.add(item.id)) {
        playable.add(item);
      }
    }
    return playable;
  }

  @override
  State<PlayableAnimeSection> createState() => _PlayableAnimeSectionState();
}

class _PlayableAnimeSectionState extends State<PlayableAnimeSection> {
  final GlobalKey _gridKey = GlobalKey();
  bool _isExpanded = false;
  double _stickyTop = 0;

  @override
  void initState() {
    super.initState();
    widget.scrollController?.addListener(_updateStickyPosition);
  }

  @override
  void didUpdateWidget(covariant PlayableAnimeSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController?.removeListener(_updateStickyPosition);
      widget.scrollController?.addListener(_updateStickyPosition);
    }
  }

  @override
  void dispose() {
    widget.scrollController?.removeListener(_updateStickyPosition);
    super.dispose();
  }

  void _updateStickyPosition() {
    if (!_isExpanded || !mounted) return;
    final ctx = _gridKey.currentContext;
    if (ctx == null) return;
    final renderBox = ctx.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return;

    final gridTop = renderBox.localToGlobal(Offset.zero).dy;
    final gridHeight = renderBox.size.height;
    final viewportHeight = MediaQuery.sizeOf(context).height;
    const buttonHeight = 44.0;
    const bottomMargin = 112.0;

    final maxTop = (gridHeight - buttonHeight - 8).clamp(0.0, double.infinity);
    final desiredTop =
        ((viewportHeight - bottomMargin) - gridTop - buttonHeight)
            .clamp(0.0, maxTop);

    if ((desiredTop - _stickyTop).abs() > 0.5) {
      setState(() {
        _stickyTop = desiredTop;
      });
    }
  }

  void _toggleExpanded() {
    setState(() {
      _isExpanded = !_isExpanded;
      _stickyTop = 0;
    });
    if (_isExpanded) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _updateStickyPosition();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();

    final hasMore = widget.items.length > PlayableAnimeSection.initialVisibleCount;
    final visibleItems = _isExpanded || !hasMore
        ? widget.items
        : widget.items.take(PlayableAnimeSection.initialVisibleCount).toList();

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
                      'Video Tersedia',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${widget.items.length} anime bisa ditonton langsung di Nimeva',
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
              if (widget.onSeeAllTap != null)
                TextButton(
                  onPressed: widget.onSeeAllTap,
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
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              GridView.builder(
                key: _gridKey,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.only(bottom: _isExpanded && hasMore ? 60 : 0),
                itemCount: visibleItems.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 14,
                  childAspectRatio: 0.54,
                ),
                itemBuilder: (context, index) {
                  final anime = visibleItems[index];
                  return CompletedAnimeCard(
                    anime: anime,
                    onTap: () => widget.onAnimeTap(anime),
                    showSubtitleBadge: true,
                  );
                },
              ),
              if (_isExpanded && hasMore)
                Positioned(
                  top: _stickyTop,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: _DiamondActionButton(
                      label: 'Lihat Sedikit',
                      icon: Icons.keyboard_arrow_up_rounded,
                      onTap: _toggleExpanded,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (!_isExpanded && hasMore) ...[
          const SizedBox(height: 16),
          Center(
            child: _DiamondActionButton(
              label: 'Lihat Banyak',
              icon: Icons.keyboard_arrow_down_rounded,
              onTap: _toggleExpanded,
            ),
          ),
        ],
      ],
    );
  }
}

class _DiamondActionButton extends StatelessWidget {
  const _DiamondActionButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return Material(
      color: Colors.transparent,
      elevation: 6,
      shadowColor: Colors.black.withValues(alpha: 0.45),
      shape: BeveledRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: primary.withValues(alpha: 0.85), width: 1.2),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
          decoration: ShapeDecoration(
            color: AppColors.surface.withValues(alpha: 0.94),
            shape: BeveledRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: primary, size: 18),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
