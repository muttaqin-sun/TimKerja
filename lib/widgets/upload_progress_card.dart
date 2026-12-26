import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum UploadStatus { idle, uploading, success, error }

class UploadProgressCard extends StatelessWidget {
  final UploadStatus status;
  final String fileName;
  final String? errorMessage;

  const UploadProgressCard({
    super.key,
    required this.status,
    required this.fileName,
    this.errorMessage,
  });

  @override
  Widget build(BuildContext context) {
    if (status == UploadStatus.idle) return const SizedBox.shrink();

    Color accentColor = AppColors.primary;
    String statusText = 'Mengunggah $fileName...';
    if (status == UploadStatus.success) {
      accentColor = AppColors.success;
      statusText = 'Berhasil diunggah!';
    } else if (status == UploadStatus.error) {
      accentColor = AppColors.error;
      statusText = errorMessage ?? 'Gagal mengunggah berkas';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.roundedMd,
        border: Border.all(color: accentColor.withOpacity(0.4)),
      ),
      child: Row(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            transitionBuilder: (child, anim) =>
                ScaleTransition(scale: anim, child: child),
            child: _buildLeadingIndicator(accentColor),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  statusText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.cardTitle.copyWith(fontSize: 13),
                ),
                const SizedBox(height: 2),
                Text(
                  status == UploadStatus.uploading
                      ? 'Mohon tunggu sebentar...'
                      : (status == UploadStatus.success
                            ? fileName
                            : 'Periksa koneksi internet dan coba lagi'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.cardSubtitle.copyWith(fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeadingIndicator(Color accentColor) {
    if (status == UploadStatus.success) {
      return Container(
        key: const ValueKey('success'),
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: AppColors.success.withOpacity(0.15),
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.check_circle_rounded,
          color: AppColors.success,
          size: 30,
        ),
      );
    }

    if (status == UploadStatus.error) {
      return Container(
        key: const ValueKey('error'),
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: AppColors.error.withOpacity(0.15),
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.error_rounded,
          color: AppColors.error,
          size: 30,
        ),
      );
    }

    return SizedBox(
      key: const ValueKey('uploading'),
      width: 44,
      height: 44,
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: CircularProgressIndicator(
          strokeWidth: 3.5,
          strokeCap: StrokeCap.round,
          color: accentColor,
          backgroundColor: accentColor.withOpacity(0.15),
        ),
      ),
    );
  }
}
