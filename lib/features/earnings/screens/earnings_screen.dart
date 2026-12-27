import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ethiopian_time.dart';
import '../../../shared/widgets/highland.dart';
import '../../../shared/widgets/saved_data_notice.dart';
import '../services/earnings_service.dart';

enum EarningsPeriod { today, week, month }

/// Start of [period] in Ethiopian time. Weeks start on Monday.
DateTime earningsPeriodStart(EarningsPeriod period, DateTime now) {
  final today = EthiopianTime.todayEthiopianDate(now: now);
  final start = switch (period) {
    EarningsPeriod.today => today,
    EarningsPeriod.week =>
      DateTime.utc(today.year, today.month, today.day - (today.weekday - 1)),
    EarningsPeriod.month => DateTime.utc(today.year, today.month),
  };
  return EthiopianTime.fromEthiopianWall(start.year, start.month, start.day);
}

/// Money the station paid to the driver today, this week and this month.
class EarningsScreen extends StatefulWidget {
  final EarningsService earningsService;
  final LanguageController languageController;
  final DateTime Function()? clock;

  const EarningsScreen({
    super.key,
    required this.earningsService,
    required this.languageController,
    this.clock,
  });

  @override
  State<EarningsScreen> createState() => _EarningsScreenState();
}

class _EarningsScreenState extends State<EarningsScreen> {
  static final NumberFormat _whole = NumberFormat('#,##0');
  static final NumberFormat _cents = NumberFormat('#,##0.00');

  EarningsPeriod _period = EarningsPeriod.week;
  SettlementsResponse? _data;
  ApiException? _error;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await widget.earningsService.fetchSettlements();
      if (mounted) setState(() => _data = data);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _money(double value) =>
      '${(value - value.roundToDouble()).abs() < 0.005 ? _whole.format(value.round()) : _cents.format(value)} ETB';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.languageController,
      builder: (context, _) {
        final tr = widget.languageController.tr;
        final now = widget.clock?.call() ?? DateTime.now();
        final start = earningsPeriodStart(_period, now);
        final data = _data;
        final payments = <DriverPayment>[
          if (data != null)
            for (final p in data.payments)
              if (!p.paidAt.isBefore(start)) p,
        ];
        final total = payments.fold<double>(0, (sum, p) => sum + p.amountEtb);

        return Scaffold(
          backgroundColor: AppTheme.canvasBg,
          appBar: HighlandAppBar(
            time: DayTime.dusk,
            title: Text(tr('earnings_title')),
          ),
          body: HighlandPage(
            sceneHeight: 210,
            onRefresh: _load,
            scene: Stack(
              fit: StackFit.expand,
              children: [
                HighlandScene(
                  time: DayTime.dusk,
                  horizon: 150,
                  sun: (size) => Offset(size.width * 0.8, 96),
                  sunRadius: 22,
                  seed: 23,
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AppTheme.heroDarkTeal.withValues(alpha: 0.5),
                        AppTheme.heroDarkTeal.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            overlay: Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    tr('earnings_received'),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.sunText,
                    ),
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      // No figure until there is data: 0 would be a claim.
                      data == null ? '—' : _money(total),
                      key: const Key('earnings_total'),
                      style: const TextStyle(
                        fontSize: 44,
                        fontWeight: FontWeight.w800,
                        height: 1.05,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            children: [
              if (_isLoading) ...[
                const LinearProgressIndicator(minHeight: 2),
                const SizedBox(height: 10),
              ],
              if (data != null && data.isFromCache) ...[
                SavedDataNotice(
                  cachedAt: data.cachedAt,
                  languageController: widget.languageController,
                  onRefresh: _load,
                  isLoading: _isLoading,
                ),
                const SizedBox(height: 12),
              ],
              if (_error != null) ...[
                Text(
                  AppLocalizations.formatApiError(_error!, tr),
                  key: const Key('earnings_error'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.dangerFg,
                  ),
                ),
                TextButton(onPressed: _load, child: Text(tr('retry_btn'))),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (period, label) in [
                    (EarningsPeriod.today, 'period_today'),
                    (EarningsPeriod.week, 'period_week'),
                    (EarningsPeriod.month, 'period_month'),
                  ])
                    ChoiceChip(
                      key: Key('earnings_${period.name}'),
                      label: Text(tr(label)),
                      selected: _period == period,
                      showCheckmark: false,
                      selectedColor: AppTheme.brandTeal,
                      backgroundColor: AppTheme.surfaceWhite,
                      side: BorderSide.none,
                      labelStyle: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: _period == period
                            ? Colors.white
                            : AppTheme.textPrimary,
                      ),
                      onSelected: (_) => setState(() => _period = period),
                    ),
                ],
              ),
              if (data != null) ...[
                if (data.totalOutstandingEtb > 0) ...[
                  const SizedBox(height: 16),
                  _OutstandingCard(
                    label: tr('total_outstanding_label'),
                    amount: _money(data.totalOutstandingEtb),
                  ),
                ],
                const SizedBox(height: 22),
                Text(
                  '${tr('earnings_payments')} (${payments.length})',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                if (payments.isEmpty)
                  Text(
                    tr('earnings_none'),
                    key: const Key('earnings_empty'),
                    style: const TextStyle(color: AppTheme.textMuted),
                  ),
                for (final payment in payments)
                  _PaymentTile(
                    payment: payment,
                    amount: _money(payment.amountEtb),
                    when: EthiopianTime.formatDeparture(
                      payment.paidAt,
                      now: now,
                      lang: widget.languageController.lang,
                    ),
                  ),
              ],
              const SafeArea(top: false, child: SizedBox.shrink()),
            ],
          ),
        );
      },
    );
  }
}

class _OutstandingCard extends StatelessWidget {
  final String label;
  final String amount;

  const _OutstandingCard({required this.label, required this.amount});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.warningBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 4,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppTheme.warningFg,
            ),
          ),
          Text(
            amount,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppTheme.coralText,
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentTile extends StatelessWidget {
  final DriverPayment payment;
  final String amount;
  final String when;

  const _PaymentTile({
    required this.payment,
    required this.amount,
    required this.when,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          const Icon(Icons.payments_outlined, color: AppTheme.successFg),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '+ $amount',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.successFg,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  payment.route,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${payment.stationName} · $when',
                  style: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
