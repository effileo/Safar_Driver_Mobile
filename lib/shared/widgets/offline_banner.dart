import 'package:flutter/material.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import 'saved_data_notice.dart';

/// Persistent banner displayed when operating on cached trip/demand data (FR-18 / US-17).
class OfflineBanner extends StatelessWidget {
  final String title;
  final DateTime? lastUpdated;
  final VoidCallback onOpenUssd;
  final LanguageController? languageController;

  const OfflineBanner({
    super.key,
    required this.title,
    this.lastUpdated,
    required this.onOpenUssd,
    this.languageController,
  });

  @override
  Widget build(BuildContext context) {
    final tr = languageController?.tr ??
        (String key) => AppLocalizations.translate('EN', key);
    final subtitle = lastUpdated == null
        ? tr('offline_banner_subtitle_no_sync')
        : tr('offline_banner_subtitle_synced')
            .replaceAll('{time}', SavedDataNotice.formatTimestamp(lastUpdated!));

    return Container(
      key: const Key('offline_mode_banner'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: const BoxDecoration(
        color: AppTheme.warningBg,
        border: Border(
          bottom: BorderSide(color: AppTheme.warningBorder),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_outlined, color: AppTheme.warningFg, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppTheme.warningFg,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            key: const Key('offline_banner_ussd_btn'),
            onPressed: onOpenUssd,
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.accentLime,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
            ),
            child: const Text(
              '*842#',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
