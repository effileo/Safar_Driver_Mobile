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
  static final NumberFormat _etbCompactFormat = NumberFormat('#,##0');

  late SettlementsResponse _data;
  int _selectedIndex = 0;
  bool _userPickedTrip = false;
  bool _hasLoadedLiveOnce = false;
  bool _isLoading = false;
  String? _errorMessage;

  String _tr(String key) =>
      widget.languageController?.tr(key) ?? AppLocalizations.translate('EN', key);

  int _lastRefreshSignal = 0;

  @override
  void initState() {
    super.initState();
    _lastRefreshSignal = widget.refreshSignal;
    if (widget.earningsService != null && widget.initialData == null) {
      _data = const SettlementsResponse(
        totalNetPayoutEtb: 0,
        settledTripsCount: 0,
        pendingTripsCount: 0,
        settlements: [],
      );
      _isLoading = true;
      _loadSettlements();
    } else {
      _data = widget.initialData ?? _fallbackSettlements();
      _selectedIndex = _defaultIndexFor(_data.settlements);
      _hasLoadedLiveOnce = true;
    }
  }

  int _defaultIndexFor(List<TripSettlementModel> list) {
    final settledIdx = list.indexWhere((s) => s.settlementStatus == 'SETTLED');
    if (settledIdx >= 0) return settledIdx;
    final activeIdx = list.indexWhere((s) => s.netDriverPayoutEtb > 0 || s.paidPassengers > 0);
    return activeIdx >= 0 ? activeIdx : 0;
  }

  String _tripChipLabel(TripSettlementModel item) {
    final datePart = item.plannedDeparture != null
        ? DateFormat('MMM d').format(item.plannedDeparture!.toLocal())
        : item.tripStatus;
    return '${item.routeLabel} · $datePart · ${_etbCompactFormat.format(item.netDriverPayoutEtb)} ETB';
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
        _hasLoadedLiveOnce = true;
        if (!_userPickedTrip || _selectedIndex >= result.settlements.length) {
          _selectedIndex = _defaultIndexFor(result.settlements);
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
    final isSettled = item.settlementStatus == 'SETTLED';
    final stlCode = item.settlementId ?? 'PENDING';
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_tr('receipt_summary_title')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _LedgerRow(label: _tr('trip_word'), value: item.routeLabel),
            const SizedBox(height: 6),
            _LedgerRow(
              label: _tr('gross_fares_label'),
              value: '${_etbFormat.format(item.grossFaresEtb)} ETB',
            ),
            const SizedBox(height: 6),
            _LedgerRow(
              label: '${_tr('station_mol_fee_label')} (${(item.stationFeeRate * 100).toStringAsFixed(0)}%)',
              value: '-${_etbFormat.format(item.stationFeeEtb)} ETB',
              valueColor: AppTheme.dangerFg,
            ),
            const SizedBox(height: 6),
            _LedgerRow(
              label: _tr('cash_handover'),
              value: '${_etbFormat.format(item.cashHandoverEtb)} ETB',
            ),
            const Divider(height: 18),
            _LedgerRow(
              label: _tr('net_driver_payout'),
              value: '${_etbFormat.format(item.netDriverPayoutEtb)} ETB',
              isBold: true,
              valueColor: AppTheme.primaryTeal,
            ),
            const SizedBox(height: 8),
            Text(
              '${item.plateNo} • $stlCode • ${isSettled ? _tr('settled_status') : _tr('pending_status')}',
              style: const TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(_tr('done_btn')),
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
            _buildSummaryStrip(),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: list.asMap().entries.map((entry) {
                  final isSelected = entry.key == _selectedIndex;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(_tripChipLabel(entry.value)),
                      selected: isSelected,
                      showCheckmark: false,
                      selectedColor: AppTheme.accentLime,
                      backgroundColor: AppTheme.surfaceWhite,
                      side: BorderSide(
                        color: isSelected ? AppTheme.accentLime : AppTheme.borderSlate,
                      ),
                      labelStyle: TextStyle(
                        color: isSelected ? AppTheme.onAccent : AppTheme.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                      onSelected: (_) => setState(() {
                        _selectedIndex = entry.key;
                        _userPickedTrip = true;
                      }),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (_isLoading && !_hasLoadedLiveOnce)
            Card(
              key: const Key('loading_settlements_card'),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
                child: Column(
                  children: [
                    const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.4),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _tr('loading_settlements_msg'),
                      style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                    ),
                  ],
                ),
              ),
            )
          else if (selected == null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Text(
                      _tr('no_settlements_yet'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppTheme.textSecondary),
                    ),
                    if (_errorMessage != null && widget.earningsService != null) ...[
                      const SizedBox(height: 12),
                      PrimaryButton(
                        key: const Key('settlements_retry_btn'),
                        label: _tr('retry_btn'),
                        variant: PrimaryButtonVariant.outlined,
                        onPressed: _loadSettlements,
                      ),
                    ],
                  ],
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
              label: _tr('download_receipt_btn'),
              icon: Icons.receipt_long_outlined,
              onPressed: () => _showReceiptDialog(selected),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSummaryStrip() {
    return Container(
      key: const Key('settlements_summary_bar'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.elevatedSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderSlate),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _tr('total_net_payout_label'),
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                  color: AppTheme.textMuted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${_etbFormat.format(_data.totalNetPayoutEtb)} ETB',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: AppTheme.accentLime,
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            children: [
              StatusBadge(
                label: '${_data.settledTripsCount} ${_tr('settled_status')}',
                tone: StatusTone.success,
              ),
              StatusBadge(
                label: '${_data.pendingTripsCount} ${_tr('pending_status')}',
                tone: StatusTone.warning,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPayoutHeroCard(TripSettlementModel item) {
    final shortId = item.tripId.length > 13 ? item.tripId.substring(0, 13) : item.tripId;
    final isSettled = item.settlementStatus == 'SETTLED';

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isSettled ? AppTheme.mintBorder : AppTheme.borderSlate,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: AppTheme.mintSurface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppTheme.mintBorder),
                      ),
                      child: const Icon(
                        Icons.account_balance_wallet_outlined,
                        color: AppTheme.accentLime,
                        size: 15,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _tr('net_driver_payout'),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
                StatusBadge(
                  label: isSettled ? _tr('settled_status') : _tr('pending_status'),
                  tone: isSettled ? StatusTone.success : StatusTone.warning,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '${_etbFormat.format(item.netDriverPayoutEtb)} ETB',
              style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.5,
                color: AppTheme.primaryTeal,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${_tr('trip_word')} $shortId • ${item.paidPassengers} ${_tr('pax_short')} • ${item.routeLabel}',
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
              label: '${_tr('gross_fares_label')} (${item.paidPassengers} × ${item.officialFareEtb.toStringAsFixed(0)})',
              value: '${_etbFormat.format(item.grossFaresEtb)} ETB',
            ),
            const SizedBox(height: 8),
            _LedgerRow(
              label: '${_tr('mobile_money_label')} (${item.mobileMoneyPax} ${_tr('pax_short').toLowerCase()})',
              value: '-${_etbFormat.format(item.mobileMoneyEtb)} ETB',
              valueColor: AppTheme.textSecondary,
            ),
            const SizedBox(height: 8),
            _LedgerRow(
              label: '${_tr('walk_in_cash_label')} (${item.walkInCashPax} ${_tr('pax_short').toLowerCase()})',
              value: '${_etbFormat.format(item.walkInCashEtb)} ETB',
            ),
            const SizedBox(height: 8),
            _LedgerRow(
              label: '${_tr('station_mol_fee_label')} (${(item.stationFeeRate * 100).toStringAsFixed(0)}%)',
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
        color: isSettled ? AppTheme.mintSurface : AppTheme.warningBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isSettled ? AppTheme.mintBorder : AppTheme.warningBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isSettled
                ? '$stlCode • ${_tr('operator_verified_suffix')}'
                : _tr('awaiting_operator_verif'),
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13,
              color: isSettled ? AppTheme.primaryTeal : AppTheme.warningFg,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            isSettled
                ? '${_tr('confirmed_by_prefix')} ${item.verifiedByOperatorName ?? _tr('station_operator_suffix')} (${item.stationName}).'
                : '${_tr('visit_station_checkout')} ${item.stationName} ${_tr('visit_station_checkout_suffix')}',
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
