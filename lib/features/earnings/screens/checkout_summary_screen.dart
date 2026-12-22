import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/status_badge.dart';
import '../services/earnings_service.dart';

/// Cash Settlement Hero & Ledger Receipt matching Figma Driver / 08.
class CheckoutSummaryScreen extends StatefulWidget {
  final EarningsService? earningsService;
  final LanguageController? languageController;
  final SettlementsResponse? initialData;

  /// Bumped by the shell on reconnect so the screen reloads live data (FR-17).
  final int refreshSignal;

  const CheckoutSummaryScreen({
    super.key,
    this.earningsService,
    this.languageController,
    this.initialData,
    this.refreshSignal = 0,
  });

  @override
  State<CheckoutSummaryScreen> createState() => _CheckoutSummaryScreenState();
}

class _CheckoutSummaryScreenState extends State<CheckoutSummaryScreen> {
  static final NumberFormat _etbFormat = NumberFormat('#,##0.00');

  late SettlementsResponse _data;
  int _selectedIndex = 0;
  bool _isLoading = false;
  String? _errorMessage;

  String _tr(String key) =>
      widget.languageController?.tr(key) ?? AppLocalizations.translate('EN', key);

  int _lastRefreshSignal = 0;

  @override
  void initState() {
    super.initState();
    _lastRefreshSignal = widget.refreshSignal;
    _data = widget.initialData ?? _fallbackSettlements();
    if (widget.earningsService != null && widget.initialData == null) {
      _loadSettlements();
    }
  }

  @override
  void didUpdateWidget(covariant CheckoutSummaryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshSignal != _lastRefreshSignal) {
      _lastRefreshSignal = widget.refreshSignal;
      if (widget.earningsService != null) {
        _loadSettlements();
      }
    }
  }

  SettlementsResponse _fallbackSettlements() {
    return const SettlementsResponse(
      totalNetPayoutEtb: 22230.00,
      settledTripsCount: 1,
      pendingTripsCount: 0,
      settlements: [
        TripSettlementModel(
          tripId: 'TRP-2026-0842',
          origin: 'Mercato',
          destination: 'Hawassa',
          routeLabel: 'Mercato → Hawassa',
          stationName: 'Mercato Desk 02',
          plateNo: 'ET-3-B4821',
          tripStatus: 'Approved',
          officialFareEtb: 650,
          paidPassengers: 38,
          grossFaresEtb: 24700,
          mobileMoneyPax: 30,
          mobileMoneyEtb: 19500,
          walkInCashPax: 8,
          walkInCashEtb: 5200,
          stationFeeRate: 0.10,
          stationFeeEtb: 2470,
          netDriverPayoutEtb: 22230,
          cashHandoverEtb: 2730,
          settlementStatus: 'SETTLED',
          settlementId: 'STL-2026-0418',
          verifiedByOperatorName: 'Olit Oljira',
        ),
      ],
    );
  }

  Future<void> _loadSettlements() async {
    final service = widget.earningsService;
    if (service == null) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await service.fetchSettlements();
      if (!mounted) return;
      setState(() {
        _data = result;
        if (_selectedIndex >= result.settlements.length) {
          _selectedIndex = 0;
        }
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showReceiptDialog(TripSettlementModel item) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Settlement Receipt Summary'),
        content: Text(
          'Trip: ${item.routeLabel}\n'
          'Net Payout: ${_etbFormat.format(item.netDriverPayoutEtb)} ETB\n'
          'Gross Fares: ${_etbFormat.format(item.grossFaresEtb)} ETB\n'
          'Station & MoL Fee (10%): -${_etbFormat.format(item.stationFeeEtb)} ETB\n'
          'Cash Handover: ${_etbFormat.format(item.cashHandoverEtb)} ETB\n'
          'Status: ${item.settlementStatus}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _data.settlements;
    final selected = list.isNotEmpty && _selectedIndex < list.length
        ? list[_selectedIndex]
        : null;

    return RefreshIndicator(
      onRefresh: _loadSettlements,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_isLoading) const LinearProgressIndicator(minHeight: 2),
          if (_errorMessage != null) ...[
            Card(
              color: AppTheme.warningBg,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(color: AppTheme.warningFg, fontSize: 12),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Text(
            _tr('cash_settlement'),
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          if (list.length > 1) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: list.asMap().entries.map((entry) {
                  final isSelected = entry.key == _selectedIndex;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(entry.value.routeLabel),
                      selected: isSelected,
                      selectedColor: AppTheme.primaryTeal,
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : AppTheme.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                      onSelected: (_) => setState(() => _selectedIndex = entry.key),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (selected == null)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No trip settlements recorded yet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.textSecondary),
                ),
              ),
            )
          else ...[
            _buildPayoutHeroCard(selected),
            const SizedBox(height: 14),
            _buildLedgerCard(selected),
            const SizedBox(height: 12),
            _buildVerificationCard(selected),
            const SizedBox(height: 16),
            PrimaryButton(
              key: const Key('download_receipt_btn'),
              label: 'Download Receipt (PDF)',
              icon: Icons.receipt_long_outlined,
              onPressed: () => _showReceiptDialog(selected),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPayoutHeroCard(TripSettlementModel item) {
    final shortId = item.tripId.length > 13 ? item.tripId.substring(0, 13) : item.tripId;
    final isSettled = item.settlementStatus == 'SETTLED';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _tr('net_driver_payout'),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: AppTheme.textMuted,
                  ),
                ),
                StatusBadge(
                  label: isSettled ? 'Settled' : 'Pending',
                  tone: isSettled ? StatusTone.success : StatusTone.warning,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${_etbFormat.format(item.netDriverPayoutEtb)} ETB',
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                color: AppTheme.primaryTeal,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Trip $shortId • ${item.paidPassengers} Pax • ${item.routeLabel}',
              style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLedgerCard(TripSettlementModel item) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _tr('settlement_ledger'),
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
                color: AppTheme.textMuted,
              ),
            ),
            const SizedBox(height: 12),
            _LedgerRow(
              label: 'Gross Fares (${item.paidPassengers} × ${item.officialFareEtb.toStringAsFixed(0)})',
              value: '${_etbFormat.format(item.grossFaresEtb)} ETB',
            ),
            const SizedBox(height: 8),
            _LedgerRow(
              label: 'Mobile Money (${item.mobileMoneyPax} pax)',
              value: '-${_etbFormat.format(item.mobileMoneyEtb)} ETB',
              valueColor: AppTheme.textSecondary,
            ),
            const SizedBox(height: 8),
            _LedgerRow(
              label: 'Walk-in Cash (${item.walkInCashPax} pax)',
              value: '${_etbFormat.format(item.walkInCashEtb)} ETB',
            ),
            const SizedBox(height: 8),
            _LedgerRow(
              label: 'Station & MoL Fee (${(item.stationFeeRate * 100).toStringAsFixed(0)}%)',
              value: '-${_etbFormat.format(item.stationFeeEtb)} ETB',
              valueColor: AppTheme.dangerFg,
            ),
            const Divider(height: 22),
            _LedgerRow(
              label: _tr('cash_handover'),
              value: '${_etbFormat.format(item.cashHandoverEtb)} ETB',
              isBold: true,
              valueColor: AppTheme.primaryTeal,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVerificationCard(TripSettlementModel item) {
    final isSettled = item.settlementStatus == 'SETTLED';
    final stlCode = item.settlementId != null
        ? (item.settlementId!.length > 13
            ? item.settlementId!.substring(0, 13)
            : item.settlementId!)
        : 'PENDING';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isSettled ? AppTheme.mintSurface : AppTheme.warningBg.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isSettled ? AppTheme.mintBorder : const Color(0xFFFCD34D),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isSettled
                ? '$stlCode • Operator Verified'
                : 'Awaiting Station Operator Verification',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13,
              color: isSettled ? AppTheme.primaryTeal : AppTheme.warningFg,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            isSettled
                ? 'Confirmed by ${item.verifiedByOperatorName ?? 'Station Operator'} at ${item.stationName}.'
                : 'Visit ${item.stationName} desk to finalize cash checkout.',
            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _LedgerRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isBold;
  final Color? valueColor;

  const _LedgerRow({
    required this.label,
    required this.value,
    this.isBold = false,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: isBold ? 14 : 13,
              fontWeight: isBold ? FontWeight.w800 : FontWeight.w500,
              color: isBold ? AppTheme.textPrimary : AppTheme.textSecondary,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isBold ? 15 : 13,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w700,
            color: valueColor ?? AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }
}
