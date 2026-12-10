import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

/// Shows the "Izinkan Notifikasi?" rationale dialog.
///
/// Returns `true` when the user accepts (the caller should then trigger
/// the system permission request), `false` when declined or dismissed.
Future<bool> showNotificationPermissionDialog(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => AlertDialog(
      key: const Key('notification_permission_dialog'),
      backgroundColor: AppColors.surfaceElevated,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      icon: const Icon(
        Icons.notifications_active_rounded,
        color: AppColors.accentBlue,
        size: 36,
      ),
      title: Text(
        'Izinkan Notifikasi?',
        style: AppTypography.titleMedium.copyWith(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.bold,
        ),
      ),
      content: Text(
        'Nimeva boleh mengirim notifikasi saat episode anime yang kamu '
        'tambahkan di Jadwal sudah rilis, supaya kamu tidak ketinggalan '
        'episode terbaru.',
        style: AppTypography.bodySmall.copyWith(
          color: AppColors.textSecondary,
        ),
      ),
      actions: [
        TextButton(
          key: const Key('notification_permission_deny_button'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(
            'Nanti Dulu',
            style: AppTypography.labelMedium.copyWith(
              color: AppColors.textMuted,
            ),
          ),
        ),
        FilledButton(
          key: const Key('notification_permission_allow_button'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.accentBlue,
          ),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(
            'Izinkan',
            style: AppTypography.labelMedium.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    ),
  );
  return result ?? false;
}
