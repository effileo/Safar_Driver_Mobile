import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ethiopian_time.dart';
import '../../../shared/live_refresh.dart';
import '../../../shared/widgets/highland.dart';
import '../../../shared/widgets/language_switcher.dart';
import '../../../shared/widgets/saved_data_notice.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../vehicle/widgets/seat_plan.dart';
import '../models/trip_model.dart';
import '../widgets/trip_scene.dart';

enum _SeatState { booked, held, free }

/// Read-only visual seat map for a single trip showing booked, held, and free
/// seats alongside passenger details on tap.
class TripSeatsScreen extends StatefulWidget {
  final DriverTripModel trip;
  final List<ManifestPassengerItem> manifest;
  final bool isFromCache;
  final DateTime? cachedAt;
  final LanguageController languageController;
  final Future<TripManifestResponse?> Function()? onRefresh;
  final Future<TripManifestResponse?> Function()? onSilentRefresh;
  final DateTime Function()? clock;
  final ValueListenable<int>? liveTick;
  final ValueListenable<bool>? isServerUnreachableListenable;

  const TripSeatsScreen({
    super.key,
    required this.trip,
    required this.manifest,
    this.isFromCache = false,
    this.cachedAt,
    required this.languageController,
    this.onRefresh,
    this.onSilentRefresh,
    this.clock,
    this.liveTick,
    this.isServerUnreachableListenable,
  });

  @override
  State<TripSeatsScreen> createState() => _TripSeatsScreenState();
}

class _TripSeatsScreenState extends State<TripSeatsScreen>
    with LiveRefreshMixin<TripSeatsScreen> {
  late DriverTripModel _trip;
  late List<ManifestPassengerItem> _manifest;
  late bool _isFromCache;
  DateTime? _cachedAt;
  DateTime? _liveLoadedAt;
  bool _staleDueToUnreachable = false;
  bool _isRefreshing = false;
  int? _selectedSeat;
  int _loadToken = 0;
  final GlobalKey _detailKey = GlobalKey();

  @override
  ValueListenable<int>? get liveTickListenable => widget.liveTick;

  @override
  bool get isLoadingData => _isRefreshing;

  @override
  void initState() {
    super.initState();
    _trip = widget.trip;
    _manifest = widget.manifest;
    _isFromCache = widget.isFromCache;
    _cachedAt = widget.cachedAt;
    if (!_isFromCache) {
      _liveLoadedAt = DateTime.now();
    }
    widget.isServerUnreachableListenable
        ?.addListener(_onServerReachabilityChanged);
    if ((widget.isServerUnreachableListenable?.value ?? false) &&
        _liveLoadedAt != null &&
        !_isFromCache) {
      _staleDueToUnreachable = true;
    }
  }

  @override
  void didUpdateWidget(covariant TripSeatsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isServerUnreachableListenable !=
        widget.isServerUnreachableListenable) {
      oldWidget.isServerUnreachableListenable
          ?.removeListener(_onServerReachabilityChanged);
      widget.isServerUnreachableListenable
          ?.addListener(_onServerReachabilityChanged);
      if ((widget.isServerUnreachableListenable?.value ?? false) &&
          _liveLoadedAt != null &&
          !_isFromCache) {
        _staleDueToUnreachable = true;
      }
    }
    if (widget.trip != oldWidget.trip ||
        widget.manifest != oldWidget.manifest ||
        widget.isFromCache != oldWidget.isFromCache ||
        widget.cachedAt != oldWidget.cachedAt) {
      final previousSelected = _selectedSeat;
      final wasOccupied = previousSelected != null &&
          _manifest.any((item) => item.seatNo == previousSelected);
      _trip = widget.trip;
      _manifest = widget.manifest;
      _isFromCache = widget.isFromCache;
      _cachedAt = widget.cachedAt;
      if (!_isFromCache) {
        _liveLoadedAt = DateTime.now();
        _staleDueToUnreachable = false;
      }
      _clearSelectedSeatIfNeeded(previousSelected, wasOccupied);
    }
  }

  void _onServerReachabilityChanged() {
    if (!mounted) return;
    if ((widget.isServerUnreachableListenable?.value ?? false) &&
        _liveLoadedAt != null &&
        !_isFromCache) {
      setState(() => _staleDueToUnreachable = true);
    }
  }

  @override
  void dispose() {
    widget.isServerUnreachableListenable
        ?.removeListener(_onServerReachabilityChanged);
    super.dispose();
  }

  void _clearSelectedSeatIfNeeded(int? previousSelected, bool wasOccupied) {
    if (previousSelected == null) return;
    final outOfRange =
        previousSelected < 1 || previousSelected > _trip.capacity;
    final isNowFree = !_manifest.any((item) => item.seatNo == previousSelected);
    if (outOfRange || (wasOccupied && isNowFree)) {
      _selectedSeat = null;
    }
  }

  void _applyManifestUpdate(TripManifestResponse updated) {
    final previousSelected = _selectedSeat;
    final wasOccupied = previousSelected != null &&
        _manifest.any((item) => item.seatNo == previousSelected);
    setState(() {
      _trip = updated.trip;
      _manifest = updated.manifest;
      _isFromCache = updated.isFromCache;
      _cachedAt = updated.cachedAt;
      if (!updated.isFromCache) {
        _liveLoadedAt = DateTime.now();
      }
      _staleDueToUnreachable = false;
      _clearSelectedSeatIfNeeded(previousSelected, wasOccupied);
    });
  }

  DateTime _now() => widget.clock?.call() ?? DateTime.now();

  String _formatTripTime(DriverTripModel trip, {DateTime? overrideInstant}) {
    final instant = overrideInstant ?? trip.plannedDeparture;
    if (instant != null) {
      return EthiopianTime.formatDeparture(
        instant,
        now: _now(),
        lang: widget.languageController.lang,
      );
    }
    final tr = widget.languageController.tr;
    return trip.departureTime.isEmpty ? tr('scheduled_word') : trip.departureTime;
  }

  Future<void> _handleRefresh() async {
    final refresh = widget.onRefresh;
    if (refresh == null || _isRefreshing) return;
    final token = ++_loadToken;
    setState(() => _isRefreshing = true);
    try {
      final updated = await refresh();
      if (!mounted || token != _loadToken) return;
      if (updated != null) {
        _applyManifestUpdate(updated);
      }
    } finally {
      if (mounted && token == _loadToken) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  @override
  Future<void> refreshSilently() async {
    final silentRefresh = widget.onSilentRefresh ?? widget.onRefresh;
    if (silentRefresh == null || !mounted) return;
    final token = _loadToken;
    try {
      final updated = await silentRefresh();
      if (!mounted || token != _loadToken || updated == null) return;
      final hasLiveOnScreen = _liveLoadedAt != null && !_isFromCache;
      if (updated.isFromCache && hasLiveOnScreen) return;
      _applyManifestUpdate(updated);
    } catch (_) {
      // Silent refresh preserves existing screen state without showing errors.
    }
  }

  void _selectSeat(int seatNo) {
    setState(() => _selectedSeat = seatNo);
    // On a small phone the details are below the map: bring them into view.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final detail = _detailKey.currentContext;
      if (!mounted || detail == null) return;
      Scrollable.ensureVisible(
        detail,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 250),
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  static bool _isHeldStatus(String status) =>
      status.trim().toLowerCase() == 'locked';

  _SeatBreakdown _computeBreakdown() {
    final capacity = math.max(0, _trip.capacity);
    final bySeat = <int, List<ManifestPassengerItem>>{};
    final unplaced = <ManifestPassengerItem>[];

    for (final item in _manifest) {
      if (item.seatNo >= 1 && item.seatNo <= capacity) {
        bySeat.putIfAbsent(item.seatNo, () => <ManifestPassengerItem>[]).add(item);
      } else {
        unplaced.add(item);
      }
    }

    var bookedCount = 0;
    var heldCount = 0;
    var freeCount = 0;
    final states = <int, _SeatState>{};

    for (var seat = 1; seat <= capacity; seat++) {
      final items = bySeat[seat];
      if (items == null || items.isEmpty) {
        states[seat] = _SeatState.free;
        freeCount++;
      } else if (items.any((item) => !_isHeldStatus(item.status))) {
        states[seat] = _SeatState.booked;
        bookedCount++;
      } else {
        states[seat] = _SeatState.held;
        heldCount++;
      }
    }

    return _SeatBreakdown(
      capacity: capacity,
      bySeat: bySeat,
      states: states,
      unplaced: unplaced,
      bookedCount: bookedCount,
      heldCount: heldCount,
      freeCount: freeCount,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.languageController,
      builder: (context, _) {
        final tr = widget.languageController.tr;
        final breakdown = _computeBreakdown();
        final effectiveDeparture =
            _trip.effectiveEstimatedDeparture ?? _trip.plannedDeparture;
        final sky = TripScene.skyForDeparture(effectiveDeparture);

        return Scaffold(
          appBar: HighlandAppBar(
            time: sky,
            title: Text(tr('seats_page_title')),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: LanguageSwitcher(
                    currentLang: widget.languageController.lang,
                    onSelected: widget.languageController.setLanguage,
                    trackColor: Colors.white.withValues(alpha: 0.16),
                    borderColor: Colors.white.withValues(alpha: 0.35),
                    selectedBgColor: Colors.white,
                    selectedTextColor: sky.topColor,
                    unselectedTextColor: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          body: HighlandPage(
            sceneHeight: 170,
            onRefresh: widget.onRefresh == null ? null : _handleRefresh,
            scene: TripScene(
              effectiveDeparture,
              time: sky,
              horizon: 76,
              bottomInset: 28,
              seed: 54,
              topScrim: true,
            ),
            overlay: Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 34),
              child: Align(
                alignment: Alignment.topLeft,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _trip.route,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _formatTripTime(
                          _trip,
                          overrideInstant: effectiveDeparture,
                        ),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.sunText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            children: [
              if (_isRefreshing)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: LinearProgressIndicator(minHeight: 2),
                ),
              if (_isFromCache || _staleDueToUnreachable) ...[
                SavedDataNotice(
                  key: const Key('seats_saved_data_notice'),
                  cachedAt: _isFromCache ? _cachedAt : _liveLoadedAt,
                  languageController: widget.languageController,
                  onRefresh: widget.onRefresh == null ? null : _handleRefresh,
                  isLoading: _isRefreshing,
                ),
                const SizedBox(height: 12),
              ],
              _buildCountersRow(breakdown, tr),
              const SizedBox(height: 16),
              _buildSeatMapCard(breakdown, tr),
              const SizedBox(height: 16),
              KeyedSubtree(
                key: _detailKey,
                child: _buildDetailCard(breakdown, tr),
              ),
              if (breakdown.unplaced.isNotEmpty) ...[
                const SizedBox(height: 12),
                _buildUnplacedNote(breakdown.unplaced, tr),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildCountersRow(
    _SeatBreakdown breakdown,
    String Function(String) tr,
  ) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _CounterTile(
              key: const Key('seats_counter_booked'),
              count: breakdown.bookedCount,
              label: tr('seat_booked'),
              numberColor: AppTheme.brandTeal,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _CounterTile(
              key: const Key('seats_counter_held'),
              count: breakdown.heldCount,
              label: tr('seat_held'),
              numberColor: AppTheme.warningFg,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _CounterTile(
              key: const Key('seats_counter_free'),
              count: breakdown.freeCount,
              label: tr('seat_free'),
              numberColor: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSeatMapCard(
    _SeatBreakdown breakdown,
    String Function(String) tr,
  ) {
    final registered = _trip.capacity == breakdown.capacity ? _trip.seatRows : null;
    final rowPlans = seatRowPlans(breakdown.capacity, registered: registered);
    final isMinibus = breakdown.capacity <= 18;
    final widestRow = rowPlans.fold<int>(
      isMinibus ? 4 : 5,
      (most, row) =>
          math.max(most, row.seatNumbers.length + (row.hasDriver ? 1 : 0)),
    );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Container(
          decoration: BoxDecoration(
            color: AppTheme.surfaceWhite,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppTheme.borderSlate),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const TibebBand(height: 12),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 14, 8, 14),
                child: Column(
                  children: [
                    if (rowPlans.isNotEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(8, 10, 8, 12),
                        decoration: BoxDecoration(
                          color: AppTheme.mist,
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: AppTheme.brandTeal,
                            width: 2.0,
                          ),
                        ),
                        child: Column(
                          children: [
                            const ExcludeSemantics(
                              child: SizedBox(
                                height: 22,
                                width: double.infinity,
                                child: CustomPaint(
                                  painter: _WindscreenPainter(),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            LayoutBuilder(
                              builder: (context, constraints) {
                                const minGap = 4.0;
                                final seatSize = ((constraints.maxWidth -
                                            (widestRow - 1) * minGap) /
                                        widestRow)
                                    .floorToDouble()
                                    .clamp(widestRow > 5 ? 34.0 : 44.0, isMinibus ? 52.0 : 48.0);
                                final seatHeight = math.max(46.0, seatSize);

                                return Column(
                                  children: [
                                    for (var i = 0; i < rowPlans.length; i++) ...[
                                      if (i > 0)
                                        SizedBox(height: i == 1 ? 10 : 8),
                                      _buildSeatRow(
                                        rowPlans[i],
                                        breakdown: breakdown,
                                        tr: tr,
                                        seatWidth: seatSize,
                                        seatHeight: seatHeight,
                                        maxWidth: constraints.maxWidth,
                                      ),
                                    ],
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 14),
                    _buildLegend(tr),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSeatRow(
    SeatRowPlan plan, {
    required _SeatBreakdown breakdown,
    required String Function(String) tr,
    required double seatWidth,
    required double seatHeight,
    required double maxWidth,
  }) {
    const smallGap = 6.0;

    Widget buildSeat(int seatNo) {
      final state = breakdown.states[seatNo] ?? _SeatState.free;
      final items = breakdown.bySeat[seatNo] ?? const <ManifestPassengerItem>[];
      return _PassengerSeatTile(
        seatNo: seatNo,
        state: state,
        bookings: items,
        isSelected: _selectedSeat == seatNo,
        width: seatWidth,
        height: seatHeight,
        tr: tr,
        onTap: () => _selectSeat(seatNo),
      );
    }

    if (plan.hasDriver) {
      final driverWidget = _DriverSeatTile(
        width: seatWidth,
        height: seatHeight,
        label: tr('seat_driver'),
      );
      if (plan.seatNumbers.isEmpty) {
        return Align(
          alignment: Alignment.centerLeft,
          child: driverWidget,
        );
      }
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          driverWidget,
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < plan.seatNumbers.length; i++) ...[
                if (i > 0) const SizedBox(width: smallGap),
                buildSeat(plan.seatNumbers[i]),
              ],
            ],
          ),
        ],
      );
    }

    if (plan.hasAisle) {
      final leftSeats = plan.seatNumbers.take(plan.leftCount).toList();
      final rightSeats = plan.seatNumbers.skip(plan.leftCount).toList();
      final gap = math.min(
        smallGap,
        math.max(
          2.0,
          (maxWidth - plan.seatNumbers.length * seatWidth) /
              math.max(1, plan.seatNumbers.length),
        ),
      );
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < leftSeats.length; i++) ...[
                if (i > 0) SizedBox(width: gap),
                buildSeat(leftSeats[i]),
              ],
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < rightSeats.length; i++) ...[
                if (i > 0) SizedBox(width: gap),
                buildSeat(rightSeats[i]),
              ],
            ],
          ),
        ],
      );
    }

    final count = plan.seatNumbers.length;
    if (count <= 1) {
      return Center(
        child: count == 1 ? buildSeat(plan.seatNumbers.first) : const SizedBox.shrink(),
      );
    }
    final gap = math.min(
      8.0,
      math.max(2.0, (maxWidth - count * seatWidth) / (count - 1)),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) SizedBox(width: gap),
          buildSeat(plan.seatNumbers[i]),
        ],
      ],
    );
  }

  Widget _buildLegend(String Function(String) tr) {
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        _LegendItem(
          color: AppTheme.brandTeal,
          icon: Icons.person_rounded,
          iconColor: Colors.white,
          label: tr('seat_booked'),
        ),
        _LegendItem(
          color: AppTheme.accentAmber,
          icon: Icons.schedule_rounded,
          iconColor: AppTheme.onAmber,
          label: tr('seat_held'),
        ),
        _LegendItem(
          color: AppTheme.surfaceWhite,
          borderColor: AppTheme.textSubtle,
          label: tr('seat_free'),
        ),
      ],
    );
  }

  Widget _buildDetailCard(
    _SeatBreakdown breakdown,
    String Function(String) tr,
  ) {
    final selected = _selectedSeat;
    if (selected == null) {
      return Container(
        key: const Key('seats_detail_card'),
        decoration: BoxDecoration(
          color: AppTheme.surfaceWhite,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppTheme.borderSlate),
        ),
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(
              Icons.touch_app_rounded,
              color: AppTheme.textMuted,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                tr('seat_tap_hint'),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textMuted,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final state = breakdown.states[selected] ?? _SeatState.free;
    final bookings =
        breakdown.bySeat[selected] ?? const <ManifestPassengerItem>[];
    final seatTitle = tr('seat_number').replaceAll('{n}', '$selected');
    final (String stateLabel, StatusTone tone) = switch (state) {
      _SeatState.booked => (tr('seat_booked'), StatusTone.success),
      _SeatState.held => (tr('seat_held'), StatusTone.warning),
      _SeatState.free => (tr('seat_free'), StatusTone.neutral),
    };

    return Container(
      key: const Key('seats_detail_card'),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.borderSlate),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  seatTitle,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(label: stateLabel, tone: tone),
            ],
          ),
          if (state != _SeatState.free && bookings.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (var i = 0; i < bookings.length; i++) ...[
              if (i > 0) ...[
                const SizedBox(height: 10),
                const Divider(),
                const SizedBox(height: 10),
              ],
              _DetailBookingEntry(
                item: bookings[i],
                showIndividualStatus: bookings.length > 1,
                tr: tr,
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildUnplacedNote(
    List<ManifestPassengerItem> unplaced,
    String Function(String) tr,
  ) {
    final listText = unplaced
        .map((item) => 'S${item.seatNo} ${item.displayPassengerName(tr)}')
        .join(', ');
    final message = tr('seat_not_on_vehicle').replaceAll('{list}', listText);

    return Container(
      key: const Key('seats_unplaced_note'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.warningBg,
        borderRadius: BorderRadius.circular(14),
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
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppTheme.warningFg,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SeatBreakdown {
  final int capacity;
  final Map<int, List<ManifestPassengerItem>> bySeat;
  final Map<int, _SeatState> states;
  final List<ManifestPassengerItem> unplaced;
  final int bookedCount;
  final int heldCount;
  final int freeCount;

  const _SeatBreakdown({
    required this.capacity,
    required this.bySeat,
    required this.states,
    required this.unplaced,
    required this.bookedCount,
    required this.heldCount,
    required this.freeCount,
  });
}

class _CounterTile extends StatelessWidget {
  final int count;
  final String label;
  final Color numberColor;

  const _CounterTile({
    super.key,
    required this.count,
    required this.label,
    required this.numberColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.borderSlate),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: numberColor,
                height: 1.1,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.textMuted,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _PassengerSeatTile extends StatelessWidget {
  final int seatNo;
  final _SeatState state;
  final List<ManifestPassengerItem> bookings;
  final bool isSelected;
  final double width;
  final double height;
  final String Function(String) tr;
  final VoidCallback onTap;

  const _PassengerSeatTile({
    required this.seatNo,
    required this.state,
    required this.bookings,
    required this.isSelected,
    required this.width,
    required this.height,
    required this.tr,
    required this.onTap,
  });

  String _semanticLabel() {
    final seatLabel = tr('seat_number').replaceAll('{n}', '$seatNo');
    final stateLabel = switch (state) {
      _SeatState.booked => tr('seat_booked'),
      _SeatState.held => tr('seat_held'),
      _SeatState.free => tr('seat_free'),
    };
    if (state == _SeatState.free || bookings.isEmpty) {
      return '$seatLabel, $stateLabel';
    }
    final names = bookings.map((b) => b.displayPassengerName(tr)).join(', ');
    return '$seatLabel, $stateLabel, $names';
  }

  @override
  Widget build(BuildContext context) {
    final (Color fill, Color fg, IconData? icon) = switch (state) {
      _SeatState.booked => (
          AppTheme.brandTeal,
          Colors.white,
          Icons.person_rounded,
        ),
      _SeatState.held => (
          AppTheme.accentAmber,
          AppTheme.onAmber,
          Icons.schedule_rounded,
        ),
      _SeatState.free => (
          AppTheme.surfaceWhite,
          AppTheme.textSecondary,
          null,
        ),
    };

    final border = isSelected
        ? Border.all(color: AppTheme.coral, width: 2.5)
        : (state == _SeatState.free
            ? Border.all(color: AppTheme.textSubtle, width: 1.4)
            : Border.all(color: Colors.transparent, width: 1.4));

    return Semantics(
      key: Key('seat_$seatNo'),
      container: true,
      button: true,
      selected: isSelected,
      excludeSemantics: true,
      label: _semanticLabel(),
      onTap: onTap,
      child: SizedBox(
        width: width,
        height: height,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(11),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(11),
                border: border,
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: AppTheme.coral.withValues(alpha: 0.28),
                          spreadRadius: 1.5,
                        ),
                      ]
                    : null,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 13, color: fg),
                      const SizedBox(height: 1),
                    ],
                    Text(
                      '$seatNo',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: fg,
                        height: 1.1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DriverSeatTile extends StatelessWidget {
  final double width;
  final double height;
  final String label;

  const _DriverSeatTile({
    required this.width,
    required this.height,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: label,
      excludeSemantics: true,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: AppTheme.heroDarkTeal,
          borderRadius: BorderRadius.circular(11),
        ),
        alignment: Alignment.center,
        child: const CustomPaint(
          size: Size(20, 20),
          painter: _SteeringWheelPainter(),
        ),
      ),
    );
  }
}

class _SteeringWheelPainter extends CustomPainter {
  const _SteeringWheelPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * 0.42;
    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, stroke);
    canvas.drawCircle(center, radius * 0.24, Paint()..color = Colors.white);

    // Three spokes: left, right, and bottom.
    canvas.drawLine(
      center + Offset(-radius * 0.92, 0),
      center + Offset(radius * 0.92, 0),
      stroke,
    );
    canvas.drawLine(
      center,
      center + Offset(0, radius * 0.92),
      stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _SteeringWheelPainter oldDelegate) => false;
}

class _WindscreenPainter extends CustomPainter {
  const _WindscreenPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final inset = math.min(20.0, size.width * 0.08);
    final path = Path()
      ..moveTo(inset, size.height - 2)
      ..quadraticBezierTo(
        size.width / 2,
        -4,
        size.width - inset,
        size.height - 2,
      )
      ..quadraticBezierTo(
        size.width / 2,
        size.height * 0.55,
        inset,
        size.height - 2,
      )
      ..close();

    canvas.drawPath(path, Paint()..color = AppTheme.pale);
    canvas.drawPath(
      path,
      Paint()
        ..color = AppTheme.brandTeal.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant _WindscreenPainter oldDelegate) => false;
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final Color? borderColor;
  final IconData? icon;
  final Color? iconColor;
  final String label;

  const _LegendItem({
    required this.color,
    this.borderColor,
    this.icon,
    this.iconColor,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(5),
            border: borderColor != null
                ? Border.all(color: borderColor!, width: 1.4)
                : null,
          ),
          alignment: Alignment.center,
          child: icon != null
              ? Icon(icon, size: 11, color: iconColor)
              : null,
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _DetailBookingEntry extends StatelessWidget {
  final ManifestPassengerItem item;
  final bool showIndividualStatus;
  final String Function(String) tr;

  const _DetailBookingEntry({
    required this.item,
    required this.showIndividualStatus,
    required this.tr,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                item.displayPassengerName(tr),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
            if (showIndividualStatus) ...[
              const SizedBox(width: 8),
              StatusBadge.fromStatus(item.status, tr: tr),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Text(
          item.bookingLine(tr),
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppTheme.textMuted,
          ),
        ),
      ],
    );
  }
}
