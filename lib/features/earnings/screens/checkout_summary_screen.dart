import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ethiopian_time.dart';
import '../../../shared/live_refresh.dart';
import '../../../shared/widgets/highland.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/saved_data_notice.dart';
import '../../../shared/widgets/status_badge.dart';
import '../services/earnings_service.dart';
import '../widgets/climb_scene.dart';

/// Cash Settlement Hero & Ledger Receipt screen.
class CheckoutSummaryScreen extends StatefulWidget {
  final EarningsService? earningsService;
  final LanguageController? languageController;
  final VoidCallback? onOpenEarnings;
  final SettlementsResponse? initialData;

  /// Bumped by the shell on reconnect so the screen reloads live data (FR-17).
  final int refreshSignal;

  /// Current shell offline state and reactive updates.
  final bool isOffline;
  final ValueListenable<bool>? isOfflineListenable;
  final ValueListenable<bool>? isServerUnreachableListenable;

  /// Shell foreground/resume tick and whether this tab is currently visible.
  final ValueListenable<int>? liveTick;
  final bool isActiveTab;

  const CheckoutSummaryScreen({
    super.key,
    this.earningsService,
    this.languageController,
    this.onOpenEarnings,
    this.initialData,
    this.refreshSignal = 0,
    this.isOffline = false,
    this.isOfflineListenable,
    this.isServerUnreachableListenable,
    this.liveTick,
    this.isActiveTab = true,
  });

  @override
  State<CheckoutSummaryScreen> createState() => _CheckoutSummaryScreenState();
}

class _CheckoutSummaryScreenState extends State<CheckoutSummaryScreen>
    with LiveRefreshMixin<CheckoutSummaryScreen> {
  static final NumberFormat _etbFormat = NumberFormat('#,##0.00');
  static final NumberFormat _etbCompactFormat = NumberFormat('#,##0');

  late SettlementsResponse _data;
  int _selectedIndex = 0;
  String? _selectedTripId;
  bool _userPickedTrip = false;
  bool _hasLoadedLiveOnce = false;
  DateTime? _liveLoadedAt;
  bool _staleDueToUnreachable = false;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  ValueListenable<int>? get liveTickListenable => widget.liveTick;

  @override
  bool get isActiveTab => widget.isActiveTab;

  @override
  bool get isLoadingData => _isLoading;

  String get _lang => widget.languageController?.lang ?? 'EN';

  String _tr(String key) =>
      widget.languageController?.tr(key) ?? AppLocalizations.translate('EN', key);

  int _lastRefreshSignal = 0;
  int _loadToken = 0;

  static const SettlementsResponse _emptySettlements = SettlementsResponse(
    totalNetPayoutEtb: 0,
    settledTripsCount: 0,
    pendingTripsCount: 0,
    settlements: [],
  );

  @override
  void initState() {
    super.initState();
    _lastRefreshSignal = widget.refreshSignal;
    widget.isServerUnreachableListenable
        ?.addListener(_onServerReachabilityChanged);
    if (widget.earningsService != null && widget.initialData == null) {
      _data = _emptySettlements;
      _isLoading = true;
      _loadSettlements();
    } else {
      _data = widget.initialData ?? _emptySettlements;
      _selectedIndex = _defaultIndexFor(_data.settlements);
      if (_data.settlements.isNotEmpty) {
        _selectedTripId = _data.settlements[_selectedIndex].tripId;
      }
      _hasLoadedLiveOnce = true;
      if (widget.initialData != null && !widget.initialData!.isFromCache) {
        _liveLoadedAt = DateTime.now();
        if (widget.isServerUnreachableListenable?.value ?? false) {
          _staleDueToUnreachable = true;
        }
      }
    }
  }

  _SettlementUiState _statusOf(TripSettlementModel item) {
    switch (item.settlementStatus.trim().toUpperCase()) {
      case 'SETTLED':
        return _SettlementUiState.settled;
      case 'PARTIAL':
        return _SettlementUiState.partial;
      default:
        return _SettlementUiState.pending;
    }
  }

  String _statusLabel(_SettlementUiState status) {
    return switch (status) {
      _SettlementUiState.settled => _tr('settled_status'),
      _SettlementUiState.partial => _tr('partly_settled_status'),
      _SettlementUiState.pending => _tr('pending_status'),
    };
  }

  /// The newest trip the station still owes money for, else the newest trip
  /// that earned money.
  int _defaultIndexFor(List<TripSettlementModel> list) {
    int newestWhere(bool Function(TripSettlementModel) test) {
      var best = -1;
      for (var i = 0; i < list.length; i++) {
        if (!test(list[i])) continue;
        if (best < 0) {
          best = i;
          continue;
        }
        final departure = list[i].plannedDeparture;
        final bestDeparture = list[best].plannedDeparture;
        if (departure != null &&
            (bestDeparture == null || departure.isAfter(bestDeparture))) {
          best = i;
        }
      }
      return best;
    }

    final owed = newestWhere((s) => s.outstandingEtb > 0);
    if (owed >= 0) return owed;
    final earned = newestWhere(
      (s) =>
          s.netDriverPayoutEtb > 0 ||
          s.paidPassengers > 0 ||
          s.settledTotalEtb > 0,
    );
    return earned >= 0 ? earned : 0;
  }

  String _tripChipLabel(TripSettlementModel item) {
    final datePart = item.plannedDeparture != null
        ? EthiopianTime.formatShortDate(item.plannedDeparture!, lang: _lang)
        : _tr(StatusBadge.statusKey(item.tripStatus));
    return '${item.routeLabel} · $datePart · ${_etbCompactFormat.format(item.netDriverPayoutEtb)} ETB';
  }

  @override
  void didUpdateWidget(covariant CheckoutSummaryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isServerUnreachableListenable !=
        widget.isServerUnreachableListenable) {
      oldWidget.isServerUnreachableListenable
          ?.removeListener(_onServerReachabilityChanged);
      widget.isServerUnreachableListenable
          ?.addListener(_onServerReachabilityChanged);
      if ((widget.isServerUnreachableListenable?.value ?? false) &&
          _liveLoadedAt != null &&
          !_data.isFromCache) {
        _staleDueToUnreachable = true;
      }
    }
    if (widget.refreshSignal != _lastRefreshSignal) {
      _lastRefreshSignal = widget.refreshSignal;
      if (widget.earningsService != null) {
        _loadSettlements();
      }
    }
  }

  void _onServerReachabilityChanged() {
    if (!mounted) return;
    if ((widget.isServerUnreachableListenable?.value ?? false) &&
        _liveLoadedAt != null &&
        !_data.isFromCache) {
      setState(() => _staleDueToUnreachable = true);
    }
  }

  @override
  void dispose() {
    widget.isServerUnreachableListenable
        ?.removeListener(_onServerReachabilityChanged);
    super.dispose();
  }

  int _resolveSelectedIndex(List<TripSettlementModel> list) {
    if (list.isEmpty) return 0;
    if (_userPickedTrip) {
      if (_selectedTripId != null) {
        final matched = list.indexWhere((s) => s.tripId == _selectedTripId);
        if (matched >= 0) return matched;
      }
      if (_selectedIndex < list.length) return _selectedIndex;
    }
    return _defaultIndexFor(list);
  }

  Future<void> _loadSettlements() async {
    final service = widget.earningsService;
    if (service == null) return;
    final token = ++_loadToken;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await service.fetchSettlements();
      if (!mounted || token != _loadToken) return;
      setState(() {
        _data = result;
        _hasLoadedLiveOnce = true;
        if (!result.isFromCache) {
          _liveLoadedAt = DateTime.now();
        }
        _staleDueToUnreachable = false;
        _selectedIndex = _resolveSelectedIndex(result.settlements);
        if (result.settlements.isNotEmpty) {
          _selectedTripId = result.settlements[_selectedIndex].tripId;
        }
      });
    } on ApiException catch (e) {
      if (!mounted || token != _loadToken) return;
      setState(() => _errorMessage = AppLocalizations.formatApiError(e, _tr));
    } finally {
      if (mounted && token == _loadToken) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Future<void> refreshSilently() async {
    final service = widget.earningsService;
    if (service == null || !mounted) return;
    final token = _loadToken;
    try {
      final result = await service.fetchSettlements();
      if (!mounted || token != _loadToken) return;
      final hasLiveOnScreen = _liveLoadedAt != null && !_data.isFromCache;
      if (result.isFromCache && hasLiveOnScreen) return;
      setState(() {
        _data = result;
        _hasLoadedLiveOnce = true;
        if (!result.isFromCache) {
          _liveLoadedAt = DateTime.now();
        }
        _staleDueToUnreachable = false;
        _selectedIndex = _resolveSelectedIndex(result.settlements);
        if (result.settlements.isNotEmpty) {
          _selectedTripId = result.settlements[_selectedIndex].tripId;
        }
      });
    } catch (_) {
      // Silent refresh preserves existing screen state without showing errors.
    }
  }

  void _showReceiptDialog(TripSettlementModel item) {
    final status = _statusOf(item);
    final stlCode = item.settlementId ?? 'PENDING';
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_tr('receipt_summary_title')),
        content: SingleChildScrollView(
          child: Column(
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
              if (status == _SettlementUiState.partial) ...[
                const SizedBox(height: 6),
                _LedgerRow(
                  label: _tr('already_received_label'),
                  value: '${_etbFormat.format(item.settledTotalEtb)} ETB',
                ),
                const SizedBox(height: 6),
                _LedgerRow(
                  label: _tr('still_to_be_paid_label'),
                  value: '${_etbFormat.format(item.outstandingEtb)} ETB',
                  isBold: true,
                  valueColor: AppTheme.warningFg,
                ),
              ],
              const SizedBox(height: 8),
              Text(
                '${item.plateNo} • $stlCode • ${_statusLabel(status)}',
                style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
              ),
            ],
          ),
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

  Widget _buildScene(TripSettlementModel? selected) {
    final status =
        selected == null ? _SettlementUiState.pending : _statusOf(selected);
    final isSettled = status == _SettlementUiState.settled;
    final total = selected?.netDriverPayoutEtb ?? 0.0;
    final showProgress = selected != null && total > 0;
    final received = !showProgress
        ? 0.0
        : (isSettled
            ? total
            : selected.settledTotalEtb.clamp(0.0, total).toDouble());
    final fraction =
        showProgress ? (received / total).clamp(0.0, 1.0).toDouble() : 0.0;
    final moneyRoadLabel = showProgress
        ? _tr('money_road_label')
            .replaceAll('{paid}', _formatRoadAmount(received))
            .replaceAll('{total}', _formatRoadAmount(total))
        : null;

    return Stack(
      fit: StackFit.expand,
      children: [
        ClimbScene(
          fraction,
          showProgress: showProgress,
          semanticLabel: moneyRoadLabel,
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 155,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppTheme.heroDarkTeal.withValues(alpha: 0.45),
                    AppTheme.heroDarkTeal.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOverlay(TripSettlementModel? selected) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _tr('cash_settlement'),
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: AppTheme.sunText,
              ),
            ),
            if (selected != null) ...[
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  '${_etbFormat.format(selected.netDriverPayoutEtb)} ETB',
                  style: const TextStyle(
                    fontSize: 42,
                    fontWeight: FontWeight.w800,
                    height: 1.05,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _data.settlements;
    final selected = list.isNotEmpty && _selectedIndex < list.length
        ? list[_selectedIndex]
        : null;

    return HighlandPage(
      scene: _buildScene(selected),
      sceneHeight: 330,
      overlay: _buildOverlay(selected),
      onRefresh: _loadSettlements,
      children: [
        if (_isLoading) ...[
          const LinearProgressIndicator(minHeight: 2),
          const SizedBox(height: 10),
        ],
        if (_data.isFromCache || _staleDueToUnreachable) ...[
          SavedDataNotice(
            key: const Key('settlements_saved_data_notice'),
            cachedAt: _data.isFromCache ? _data.cachedAt : _liveLoadedAt,
            languageController: widget.languageController,
            onRefresh: _loadSettlements,
            isLoading: _isLoading,
          ),
          const SizedBox(height: 12),
        ],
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
        if (widget.onOpenEarnings != null) ...[
          PrimaryButton(
            key: const Key('settle_open_earnings_btn'),
            label: _tr('earnings_open_btn'),
            variant: PrimaryButtonVariant.outlined,
            icon: Icons.insights_outlined,
            onPressed: widget.onOpenEarnings,
          ),
          const SizedBox(height: 14),
        ],
        if (list.length > 1) ...[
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
                    selectedColor: AppTheme.brandTeal,
                    backgroundColor: AppTheme.sand,
                    side: BorderSide(
                      color: isSelected ? AppTheme.brandTeal : AppTheme.sand,
                    ),
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : AppTheme.textPrimary,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                      fontSize: 12,
                    ),
                    onSelected: (_) => setState(() {
                      _selectedIndex = entry.key;
                      _selectedTripId = entry.value.tripId;
                      _userPickedTrip = true;
                    }),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),
          _buildSummaryStrip(),
          const SizedBox(height: 12),
        ],
        if (_isLoading && !_hasLoadedLiveOnce)
          Container(
            key: const Key('loading_settlements_card'),
            decoration: _softCardDecoration(),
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
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          )
        else if (selected == null)
          Container(
            decoration: _softCardDecoration(),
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
    );
  }

  BoxDecoration _softCardDecoration() => BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(22),
      );

  String _formatRoadAmount(double value) {
    if ((value - value.roundToDouble()).abs() < 0.005) {
      return _etbCompactFormat.format(value.round());
    }
    return _etbFormat.format(value);
  }

  Widget _buildSummaryStrip() {
    return Column(
      key: const Key('settlements_summary_bar'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 24,
          runSpacing: 10,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _tr('total_net_payout_label'),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.textMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_etbFormat.format(_data.totalNetPayoutEtb)} ETB',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.successFg,
                  ),
                ),
              ],
            ),
            if (_data.totalOutstandingEtb > 0)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _tr('total_outstanding_label'),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.textMuted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${_etbFormat.format(_data.totalOutstandingEtb)} ETB',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.coralText,
                    ),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            StatusBadge(
              label: '${_data.settledTripsCount} ${_tr('settled_status')}',
              tone: StatusTone.success,
            ),
            if (_data.partialTripsCount > 0)
              StatusBadge(
                label:
                    '${_data.partialTripsCount} ${_tr('partly_settled_status')}',
                tone: StatusTone.warning,
              ),
            StatusBadge(
              label: '${_data.pendingTripsCount} ${_tr('pending_status')}',
              tone: StatusTone.warning,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPayoutHeroCard(TripSettlementModel item) {
    final shortId =
        item.tripId.length > 13 ? item.tripId.substring(0, 13) : item.tripId;
    final status = _statusOf(item);
    final isSettled = status == _SettlementUiState.settled;
    final isPartial = status == _SettlementUiState.partial;

    return Container(
      key: const Key('payout_hero_card'),
      decoration: _softCardDecoration(),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: AppTheme.mintSurface,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.account_balance_wallet_outlined,
                        color: AppTheme.brandTeal,
                        size: 16,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _tr('net_driver_payout'),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                StatusBadge(
                  key: const Key('settlement_status_badge'),
                  label: _statusLabel(status),
                  tone: isSettled ? StatusTone.success : StatusTone.warning,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              '${_etbFormat.format(item.netDriverPayoutEtb)} ETB',
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                height: 1.1,
                color: AppTheme.primaryTeal,
              ),
            ),
          ),
          if (isPartial) ...[
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                // HighlandPage (40) + hero card padding (40) = 80; 340 - 80 = 260.
                final isNarrow = constraints.maxWidth < 260;
                final receivedTile = _PartialAmountTile(
                  label: _tr('already_received_label'),
                  amount: '${_etbFormat.format(item.settledTotalEtb)} ETB',
                  background: AppTheme.brandTeal,
                  labelColor: Colors.white,
                  amountColor: Colors.white,
                );
                final pendingTile = _PartialAmountTile(
                  label: _tr('still_to_be_paid_label'),
                  amount: '${_etbFormat.format(item.outstandingEtb)} ETB',
                  background: AppTheme.accentAmber,
                  labelColor: AppTheme.onAmber,
                  amountColor: AppTheme.onAmber,
                );
                if (isNarrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      receivedTile,
                      const SizedBox(height: 10),
                      pendingTile,
                    ],
                  );
                }
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: receivedTile),
                      const SizedBox(width: 10),
                      Expanded(child: pendingTile),
                    ],
                  ),
                );
              },
            ),
          ],
          const SizedBox(height: 12),
          Text(
            '${_tr('trip_word')} $shortId • ${item.paidPassengers} ${_tr('pax_short')} • ${item.routeLabel}',
            style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
          ),
          if (item.unpaidPassengers > 0) ...[
            const SizedBox(height: 12),
            Container(
              key: const Key('unpaid_passengers_notice'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.warningBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.warningBorder),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.info_outline_rounded,
                      color: AppTheme.warningFg,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _tr('unpaid_passengers_notice')
                          .replaceAll('{count}', '${item.unpaidPassengers}'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.warningFg,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLedgerCard(TripSettlementModel item) {
    return ClipPath(
      clipper: const _ReceiptClipper(),
      child: Container(
        color: AppTheme.surfaceWhite,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TibebBand(height: 14),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 27),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _tr('settlement_ledger'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.brandTeal,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _LedgerRow(
                    label:
                        '${_tr('gross_fares_label')} (${item.paidPassengers} × ${item.officialFareEtb.toStringAsFixed(0)})',
                    value: '${_etbFormat.format(item.grossFaresEtb)} ETB',
                  ),
                  const _DashedDivider(verticalPadding: 10),
                  _LedgerRow(
                    label:
                        '${_tr('mobile_money_label')} (${item.mobileMoneyPax} ${_tr('pax_short').toLowerCase()})',
                    value: '-${_etbFormat.format(item.mobileMoneyEtb)} ETB',
                    valueColor: AppTheme.textSecondary,
                  ),
                  const _DashedDivider(verticalPadding: 10),
                  _LedgerRow(
                    label:
                        '${_tr('walk_in_cash_label')} (${item.walkInCashPax} ${_tr('pax_short').toLowerCase()})',
                    value: '${_etbFormat.format(item.walkInCashEtb)} ETB',
                  ),
                  const _DashedDivider(verticalPadding: 12),
                  _LedgerRow(
                    label: _tr('cash_handover'),
                    value: '${_etbFormat.format(item.cashHandoverEtb)} ETB',
                    isBold: true,
                    valueColor: AppTheme.primaryTeal,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVerificationCard(TripSettlementModel item) {
    final status = _statusOf(item);
    final isSettled = status == _SettlementUiState.settled;
    final isPartial = status == _SettlementUiState.partial;
    final stlCode = item.settlementId != null
        ? (item.settlementId!.length > 13
            ? item.settlementId!.substring(0, 13)
            : item.settlementId!)
        : 'PENDING';

    final trimmedStation = item.stationName.trim();
    final verifier =
        item.verifiedByOperatorName ?? _tr('station_operator_suffix');
    final remainingMessage = trimmedStation.isEmpty
        ? _tr('partial_settlement_remaining_generic')
        : _tr('partial_settlement_remaining_station')
            .replaceAll('{station}', trimmedStation);
    final verificationMessage = isSettled
        ? (trimmedStation.isEmpty
            ? '${_tr('confirmed_by_prefix')} $verifier.'
            : '${_tr('confirmed_by_prefix')} $verifier ($trimmedStation).')
        : isPartial
            ? (item.verifiedByOperatorName != null
                ? '${_tr('confirmed_by_prefix')} $verifier. $remainingMessage'
                : remainingMessage)
            : (trimmedStation.isEmpty
                ? _tr('visit_station_checkout_generic')
                : '${_tr('visit_station_checkout')} $trimmedStation ${_tr('visit_station_checkout_suffix')}');

    final title = isSettled
        ? '$stlCode • ${_tr('operator_verified_suffix')}'
        : isPartial
            ? (item.settlementId != null
                ? '$stlCode • ${_tr('partly_settled_status')}'
                : _tr('partly_settled_status'))
            : _tr('awaiting_operator_verif');

    return Container(
      key: const Key('verification_status_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isSettled ? AppTheme.mintSurface : AppTheme.warningBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isSettled ? AppTheme.mintBorder : AppTheme.warningBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: isSettled ? AppTheme.primaryTeal : AppTheme.warningFg,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            verificationMessage,
            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _PartialAmountTile extends StatelessWidget {
  final String label;
  final String amount;
  final Color background;
  final Color labelColor;
  final Color amountColor;

  const _PartialAmountTile({
    required this.label,
    required this.amount,
    required this.background,
    required this.labelColor,
    required this.amountColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: labelColor,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              amount,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: amountColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _SettlementUiState { settled, partial, pending }

Path _buildReceiptPath(Size size) {
  const double radius = 22.0;
  const double toothWidth = 9.0;
  const double toothHeight = 7.0;

  final path = Path()
    ..moveTo(0, radius)
    ..arcToPoint(
      const Offset(radius, 0),
      radius: const Radius.circular(radius),
      clockwise: true,
    )
    ..lineTo(size.width - radius, 0)
    ..arcToPoint(
      Offset(size.width, radius),
      radius: const Radius.circular(radius),
      clockwise: true,
    );

  final count = (size.width / toothWidth).floor();
  if (count <= 0 || size.height <= toothHeight) {
    path
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    return path;
  }

  final double bottomNotchY = size.height - toothHeight;
  final double startX = (size.width - count * toothWidth) / 2;

  path.lineTo(size.width, bottomNotchY);
  path.lineTo(startX + count * toothWidth, bottomNotchY);
  for (var i = count - 1; i >= 0; i--) {
    final double xRight = startX + (i + 1) * toothWidth;
    final double xMid = xRight - toothWidth / 2;
    final double xLeft = startX + i * toothWidth;
    path.lineTo(xMid, size.height);
    path.lineTo(xLeft, bottomNotchY);
  }
  path.lineTo(0, bottomNotchY);
  path.close();
  return path;
}

class _ReceiptClipper extends CustomClipper<Path> {
  const _ReceiptClipper();

  @override
  Path getClip(Size size) => _buildReceiptPath(size);

  @override
  bool shouldReclip(covariant _ReceiptClipper oldClipper) => false;
}

class _DashedDivider extends StatelessWidget {
  final double verticalPadding;

  const _DashedDivider({this.verticalPadding = 10});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: verticalPadding),
      child: const SizedBox(
        width: double.infinity,
        height: 1,
        child: CustomPaint(
          painter: _DashedLinePainter(color: AppTheme.borderSlate),
        ),
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  final Color color;

  const _DashedLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    const double dashWidth = 5.0;
    const double gapWidth = 4.0;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    final double y = size.height / 2;
    var x = 0.0;
    while (x < size.width) {
      final endX = math.min(x + dashWidth, size.width);
      canvas.drawLine(Offset(x, y), Offset(endX, y), paint);
      x += dashWidth + gapWidth;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) =>
      color != oldDelegate.color;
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
    // No LayoutBuilder here: the receipt dialog measures its content first.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: isBold ? 14 : 13,
              fontWeight: isBold ? FontWeight.w600 : FontWeight.w400,
              color: isBold ? AppTheme.textPrimary : AppTheme.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: isBold ? 17 : 14,
              fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
              color: valueColor ?? AppTheme.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
