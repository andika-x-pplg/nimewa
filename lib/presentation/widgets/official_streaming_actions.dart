import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/models/anime_external_link.dart';

/// Opens an official streaming link (Crunchyroll, Netflix, Bilibili, etc.).
///
/// With a single link it launches directly; with multiple links it shows a
/// platform chooser bottom sheet first. Shared by the anime detail screen
/// and the notifications screen so both behave identically.
Future<void> openOfficialStreaming(
  BuildContext context,
  List<AnimeExternalLink> links,
) async {
  if (links.isEmpty) return;
  if (links.length == 1) {
    final uri = Uri.tryParse(links.first.url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    return;
  }

  if (!context.mounted) return;
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surfaceElevated,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (ctx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pilih Platform Streaming Resmi',
                style: AppTypography.titleMedium.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              ...links.map((link) => ListTile(
                    leading: const Icon(Icons.ondemand_video_rounded,
                        color: AppColors.accentBlue),
                    title: Text(
                      link.site.isNotEmpty ? link.site : 'Platform Resmi',
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios_rounded,
                        size: 14, color: AppColors.textMuted),
                    onTap: () async {
                      Navigator.of(ctx).pop();
                      final uri = Uri.tryParse(link.url);
                      if (uri != null) {
                        await launchUrl(uri,
                            mode: LaunchMode.externalApplication);
                      }
                    },
                  )),
            ],
          ),
        ),
      );
    },
  );
}
