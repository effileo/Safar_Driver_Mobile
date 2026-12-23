import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_theme.dart';

/// Shared notice displayed when a screen is showing cached rather than live data.
class SavedDataNotice extends StatelessWidget {
  final DateTime? cachedAt;
  final LanguageController? languageController;
  final VoidCallback? onRefresh;
  final bool isLoading;

  const SavedDataNotice({
    super.key,
    this.cachedAt,
    this.languageController,
    this.onRefresh,
    this.isLoading = false,
  });

  static final DateFormat _dateTimeFormat = DateFormat('yyyy-MM-dd HH:mm');

  /// Formats a timestamp with both date and time in local time.
  static String formatTimestamp(DateTime dt) =>
      _dateTimeFormat.format(dt.toLocal());

  @override
  Widget build(BuildContext context) {
    final tr = languageController?.tr ??
        (String key) => AppLocalizations.translate('EN', key);
    final message = cachedAt == null
        ? tr('saved_data_notice_no_time')
        : tr('saved_data_notice').replaceAll('{time}', formatTimestamp(cachedAt!));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.warningBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.warningBorder),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.history_rounded,
            color: AppTheme.warningFg,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppTheme.warningFg,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
          ),
          if (onRefresh != null) ...[
            const SizedBox(width: 8),
            TextButton(
              key: const Key('saved_data_refresh_btn'),
              onPressed: isLoading ? null : onRefresh,
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.accentLime,
                disabledForegroundColor: AppTheme.textSubtle,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: Size.zero,
              ),
              child: Text(
                tr('refresh_btn'),
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
