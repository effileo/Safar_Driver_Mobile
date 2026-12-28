import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ethiopian_time.dart';
import '../../../shared/widgets/highland.dart';
import '../../../shared/widgets/saved_data_notice.dart';
import '../../../shared/widgets/status_badge.dart';
import '../models/driver_alert.dart';
import '../services/alerts_controller.dart';

/// Displays driver approval, settlement, and corridor demand alerts.
class AlertsScreen extends StatefulWidget {
  final AlertsController controller;
  final LanguageController languageController;
  final ValueChanged<DriverAlert>? onTapAlert;
  final DateTime Function()? clock;
  final bool isOffline;
  final ValueListenable<bool>? isOfflineListenable;
  final ValueListenable<bool>? isServerUnreachableListenable;

  const AlertsScreen({
    super.key,
    required this.controller,
    required this.languageController,
    this.onTapAlert,
    this.clock,
    this.isOffline = false,
    this.isOfflineListenable,
    this.isServerUnreachableListenable,
  });

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  static final NumberFormat _amountFormat = NumberFormat('#,##0.00');
  static final NumberFormat _amountCompactFormat = NumberFormat('#,##0');

  late final Set<String> _initiallyUnreadIds;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _initiallyUnreadIds = <String>{
      for (final alert in widget.controller.alerts)
        if (widget.controller.isUnread(alert.id)) alert.id,
    };
    unawaited(widget.controller.markAllRead());
  }

  DateTime _now() => widget.clock?.call() ?? DateTime.now();

  Future<void> _handleRefresh() async {
    if (_isRefreshing) return;
    setState(() => _isRefreshing = true);
    try {
      await widget.controller.refresh();
      if (!mounted) return;
      await widget.controller.markAllRead();
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  void _handleTap(DriverAlert alert) {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
    widget.onTapAlert?.call(alert);
  }

  String _formatAmount(double value) {
    if ((value - value.roundToDouble()).abs() < 0.005) {
      return _amountCompactFormat.format(value.round());
    }
    return _amountFormat.format(value);
  }

  String _formatDemandDate(String isoDate, DateTime now, String lang) {
    final parts = isoDate.split('-');
    if (parts.length == 3) {
      final year = int.tryParse(parts[0]);
      final month = int.tryParse(parts[1]);
      final day = int.tryParse(parts[2]);
      if (year != null && month != null && day != null) {
        return EthiopianTime.formatShortDate(
          EthiopianTime.fromEthiopianWall(year, month, day, 12, 0),
          now: now,
          lang: lang,
        );
      }
    }
    return isoDate;
  }

  String _formatAlertBody(
    DriverAlert alert,
    DateTime now,
    String lang,
    String Function(String) tr,
  ) {
    String tripText(String key) => tr(key)
        .replaceAll('{route}', alert.route)
        .replaceAll(
          '{date}',
          EthiopianTime.formatShortDate(
            alert.plannedDeparture ?? alert.at,
            now: now,
            lang: lang,
          ),
        );
    switch (alert.type) {
      case DriverAlertType.tripApproved:
        return tripText('alert_approved');
      case DriverAlertType.tripRejected:
        return tripText('alert_rejected');
      case DriverAlertType.queueApproved:
        return tripText('alert_queue_approved');
      case DriverAlertType.queueRejected:
        return tripText('alert_queue_rejected');
      case DriverAlertType.settlementPaid:
        return tr('alert_paid')
            .replaceAll('{amount}', _formatAmount(alert.amountEtb ?? 0))
            .replaceAll('{route}', alert.route);
      case DriverAlertType.demandHigh:
        final dateText = _formatDemandDate(alert.date ?? '', now, lang);
        return tr('alert_demand')
            .replaceAll('{seats}', '${alert.seats ?? 0}')
            .replaceAll('{route}', alert.route)
            .replaceAll('{date}', dateText);
    }
  }

  ({IconData icon, Color fg, Color bg}) _visualForType(DriverAlertType type) {
    switch (type) {
      case DriverAlertType.tripApproved:
      case DriverAlertType.queueApproved:
        return (
          icon: Icons.check_circle_outline_rounded,
          fg: AppTheme.successFg,
          bg: AppTheme.successBg,
        );
      case DriverAlertType.tripRejected:
      case DriverAlertType.queueRejected:
        return (
          icon: Icons.cancel_outlined,
          fg: AppTheme.dangerFg,
          bg: AppTheme.dangerBg,
        );
      case DriverAlertType.demandHigh:
        return (
          icon: Icons.trending_up_rounded,
          fg: AppTheme.warningFg,
          bg: AppTheme.warningBg,
        );
      case DriverAlertType.settlementPaid:
        return (
          icon: Icons.payments_outlined,
          fg: AppTheme.brandTeal,
          bg: AppTheme.mintSurface,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable?>[
        widget.controller,
        widget.languageController,
        widget.isOfflineListenable,
        widget.isServerUnreachableListenable,
      ]),
      builder: (context, _) {
        final tr = widget.languageController.tr;
        final lang = widget.languageController.lang;
        final now = _now();
        final alerts = widget.controller.alerts;
        final isOffline =
            widget.isOfflineListenable?.value ?? widget.isOffline;
        final isServerUnreachable =
            widget.isServerUnreachableListenable?.value ?? false;
        final showSavedNotice =
            widget.controller.isFromCache || isOffline || isServerUnreachable;

        return Scaffold(
          backgroundColor: AppTheme.canvasBg,
          appBar: HighlandAppBar(
            time: DayTime.dawn,
            title: Text(
              tr('alerts_title'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              IconButton(
                key: const Key('alerts_refresh_btn'),
                tooltip: tr('refresh_btn'),
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                onPressed: _isRefreshing ? null : _handleRefresh,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          body: HighlandPage(
            sceneHeight: 92,
            onRefresh: _handleRefresh,
            scene: HighlandScene(
              time: DayTime.dawn,
              horizon: 50,
              sunRadius: 11,
              seed: 23,
              sun: (size) => Offset(size.width * 0.72, 26),
            ),
            children: [
              if (_isRefreshing)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: LinearProgressIndicator(minHeight: 2),
                ),
              if (showSavedNotice) ...[
                SavedDataNotice(
                  key: const Key('alerts_saved_data_notice'),
                  cachedAt: widget.controller.lastUpdated,
                  languageController: widget.languageController,
                  onRefresh: _handleRefresh,
                  isLoading: _isRefreshing,
                ),
                const SizedBox(height: 12),
              ],
              if (alerts.isEmpty)
                Container(
                  key: const Key('alerts_empty_state'),
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceWhite,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AppTheme.borderSlate),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: const BoxDecoration(
                          color: AppTheme.mintSurface,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.notifications_none_rounded,
                          color: AppTheme.brandTeal,
                          size: 26,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        tr('alerts_empty'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.textSecondary,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                )
              else
                for (final alert in alerts)
                  _buildAlertCard(
                    alert: alert,
                    now: now,
                    lang: lang,
                    tr: tr,
                  ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAlertCard({
    required DriverAlert alert,
    required DateTime now,
    required String lang,
    required String Function(String) tr,
  }) {
    final visual = _visualForType(alert.type);
    final isInitiallyUnread = _initiallyUnreadIds.contains(alert.id);
    final timeText = EthiopianTime.formatDeparture(
      alert.at,
      now: now,
      lang: lang,
    );
    final bodyText = _formatAlertBody(alert, now, lang, tr);
    final showReason = (alert.type == DriverAlertType.tripRejected ||
            alert.type == DriverAlertType.queueRejected) &&
        alert.reason != null &&
        alert.reason!.isNotEmpty;
    final showApprovalCode = alert.type == DriverAlertType.tripApproved &&
        alert.approvalCode != null &&
        alert.approvalCode!.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('alert_item_${alert.id}'),
          onTap: () => _handleTap(alert),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: isInitiallyUnread
                    ? AppTheme.mintBorder
                    : AppTheme.borderSlate,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: visual.bg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    visual.icon,
                    color: visual.fg,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  timeText,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                                if (showApprovalCode)
                                  StatusBadge(
                                    label: alert.approvalCode!,
                                    tone: StatusTone.success,
                                    showDot: false,
                                  ),
                              ],
                            ),
                          ),
                          if (isInitiallyUnread) ...[
                            const SizedBox(width: 8),
                            Container(
                              key: Key('alert_unread_dot_${alert.id}'),
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: AppTheme.coral,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        bodyText,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                          height: 1.4,
                        ),
                      ),
                      if (showReason) ...[
                        const SizedBox(height: 6),
                        Text(
                          tr('alert_reason')
                              .replaceAll('{reason}', alert.reason!),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: AppTheme.dangerFg,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
