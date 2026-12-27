import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ethiopian_time.dart';
import '../../../shared/live_refresh.dart';
import '../../../shared/widgets/seat_fare.dart';
import '../../../shared/widgets/highland.dart';
import '../../../shared/widgets/saved_data_notice.dart';
import '../../../shared/widgets/status_badge.dart';
import '../models/trip_model.dart';
import '../models/trip_sections.dart';
import '../services/trip_service.dart';
import '../widgets/boarding_pass_card.dart';
import '../widgets/trip_scene.dart';

/// Driver's My Trips list with status filters, next-trip boarding pass, and manifest navigation.
class AssignedTripsScreen extends StatefulWidget {
  final List<DriverTripModel> trips;
  final TripService? tripService;
  final LanguageController? languageController;
  final ValueChanged<DriverTripModel>? onOpenManifest;
  final ValueChanged<List<DriverTripModel>>? onTripsLoaded;
  final DateTime Function()? clock;

  /// Bumped by the shell on reconnect so the screen reloads live data (FR-17).
  final int refreshSignal;

  /// Current shell offline state and reactive updates.
  final bool isOffline;
  final ValueListenable<bool>? isOfflineListenable;
  final ValueListenable<bool>? isServerUnreachableListenable;

  /// Shell foreground/resume tick and whether this tab is currently visible.
  final ValueListenable<int>? liveTick;
  final bool isActiveTab;

  const AssignedTripsScreen({
    super.key,
    this.trips = const [],
    this.tripService,
    this.languageController,
    this.onOpenManifest,
    this.onTripsLoaded,
    this.clock,
    this.refreshSignal = 0,
    this.isOffline = false,
    this.isOfflineListenable,
    this.isServerUnreachableListenable,
    this.liveTick,
    this.isActiveTab = true,
  });

  @override
  State<AssignedTripsScreen> createState() => _AssignedTripsScreenState();
}

class _AssignedTripsScreenState extends State<AssignedTripsScreen>
    with LiveRefreshMixin<AssignedTripsScreen> {
  static const List<String> _comingFilters = [
    'All',
    'Announced',
    'Boarding',
    'Approved',
    'Delayed',
    'Departed',
    'Flagged',
  ];

  static const List<String> _historyFilters = [
    'All',
    'Arrived',
    'Cancelled',
    'Flagged',
  ];

  static const Set<String> _nextTripEligibleStatuses = <String>{
    'Announced',
    'Boarding',
    'Approved',
    'Delayed',
  };

  late List<DriverTripModel> _trips;
  bool _showHistory = false;
  String _selectedFilter = 'All';
  bool _isFromCache = false;
  DateTime? _cachedAt;
  DateTime? _liveLoadedAt;
  bool _staleDueToUnreachable = false;
  bool _isLoading = false;
  String? _errorMessage;

  String get _lang => widget.languageController?.lang ?? 'EN';

  String _tr(String key) =>
      widget.languageController?.tr(key) ?? AppLocalizations.translate('EN', key);

  DateTime _now() => widget.clock?.call() ?? DateTime.now();

  String _filterLabel(String filter) => switch (filter) {
        'All' => _tr('filter_all'),
        'Announced' => _tr('filter_announced'),
        'Boarding' => _tr('filter_boarding'),
        'Approved' => _tr('filter_approved'),
        'Departed' => _tr('filter_departed'),
        'Arrived' => _tr('filter_arrived'),
        'Delayed' => _tr('filter_delayed'),
        'Cancelled' => _tr('filter_cancelled'),
        'Flagged' => _tr('filter_flagged'),
        _ => filter,
      };

  @override
  void initState() {
    super.initState();
    _lastRefreshSignal = widget.refreshSignal;
    _trips = List.of(widget.trips);
    if (widget.tripService == null && _trips.isNotEmpty) {
      _liveLoadedAt = _now();
    }
    widget.isServerUnreachableListenable?.addListener(_onServerReachabilityChanged);
    if ((widget.isServerUnreachableListenable?.value ?? false) &&
        _liveLoadedAt != null &&
        !_isFromCache) {
      _staleDueToUnreachable = true;
    }
    if (widget.tripService != null) {
      _loadTrips();
    }
  }

  int _lastRefreshSignal = 0;
  int _loadToken = 0;

  @override
  ValueListenable<int>? get liveTickListenable => widget.liveTick;

  @override
  bool get isActiveTab => widget.isActiveTab;

  @override
  bool get isLoadingData => _isLoading;

  @override
  void didUpdateWidget(covariant AssignedTripsScreen oldWidget) {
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
    if (widget.tripService == null && widget.trips != oldWidget.trips) {
      _trips = List.of(widget.trips);
      if (_trips.isNotEmpty) {
        _liveLoadedAt ??= _now();
      }
    }
    if (widget.refreshSignal != _lastRefreshSignal) {
      _lastRefreshSignal = widget.refreshSignal;
      if (widget.tripService != null) {
        _loadTrips();
      }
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

  Future<void> _loadTrips() async {
    final service = widget.tripService;
    if (service == null) return;
    final token = ++_loadToken;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await service.fetchDriverTrips();
      if (!mounted || token != _loadToken) return;
      setState(() {
        _trips = result.trips;
        _isFromCache = result.isFromCache;
        _cachedAt = result.cachedAt;
        if (!result.isFromCache) {
          _liveLoadedAt = _now();
        }
        _staleDueToUnreachable = false;
      });
      widget.onTripsLoaded?.call(result.trips);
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
    final service = widget.tripService;
    if (service == null || !mounted) return;
    final token = _loadToken;
    try {
      final result = await service.fetchDriverTrips();
      if (!mounted || token != _loadToken) return;
      final hasLiveOnScreen = _liveLoadedAt != null && !_isFromCache;
      if (result.isFromCache && hasLiveOnScreen) return;
      setState(() {
        _trips = result.trips;
        _isFromCache = result.isFromCache;
        _cachedAt = result.cachedAt;
        if (!result.isFromCache) {
          _liveLoadedAt = _now();
        }
        _staleDueToUnreachable = false;
      });
      widget.onTripsLoaded?.call(result.trips);
    } catch (_) {
      // Silent refresh preserves existing screen state without showing errors.
    }
  }

  void _selectSection(bool showHistory) {
    if (_showHistory == showHistory) return;
    setState(() {
      _showHistory = showHistory;
      _selectedFilter = 'All';
    });
  }

  List<DriverTripModel> _applyFilter(List<DriverTripModel> sectionTrips) {
    if (_selectedFilter == 'All') return sectionTrips;
    if (_selectedFilter == 'Flagged') {
      return sectionTrips.where((t) => t.isFlagged).toList();
    }
    if (_selectedFilter == 'Delayed') {
      return sectionTrips
          .where((t) => t.status == 'Delayed' || t.hasDelay)
          .toList();
    }
    return sectionTrips.where((t) => t.status == _selectedFilter).toList();
  }

  int? _findNextTripIndex(List<DriverTripModel> trips, DateTime now) {
    int? bestIndex;
    DateTime? bestDeparture;
    final nowUtc = now.toUtc();

    for (var i = 0; i < trips.length; i++) {
      final trip = trips[i];
      if (!_nextTripEligibleStatuses.contains(trip.status)) continue;
      final departure = trip.effectiveEstimatedDeparture ?? trip.plannedDeparture;
      if (departure == null) continue;
      final depUtc = departure.toUtc();
      if (!depUtc.isAfter(nowUtc)) continue;
      if (bestDeparture == null || depUtc.isBefore(bestDeparture)) {
        bestDeparture = depUtc;
        bestIndex = i;
      }
    }
    return bestIndex;
  }

  BoxDecoration _whiteCardDecoration() => BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(22),
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable?>[widget.languageController]),
      builder: (context, _) {
        final now = _now();
        final comingTrips = comingTripsInOrder(_trips, now);
        final historyTrips = historyTripsInOrder(_trips, now);
        final activeSectionTrips = _showHistory ? historyTrips : comingTrips;
        final items = _applyFilter(activeSectionTrips);
        final filters = _showHistory ? _historyFilters : _comingFilters;
        final nextIndex = (!_showHistory && _selectedFilter == 'All')
            ? _findNextTripIndex(items, now)
            : null;
        final nextTrip = nextIndex != null ? items[nextIndex] : null;
        final otherTrips = nextIndex != null
            ? <DriverTripModel>[
                for (var i = 0; i < items.length; i++)
                  if (i != nextIndex) items[i],
              ]
            : items;

        return HighlandPage(
          sceneHeight: 130,
          onRefresh: _loadTrips,
          scene: HighlandScene(
            time: DayTime.night,
            horizon: 72,
            sun: (size) {
              final contentLeft =
                  (size.width - math.min(size.width, 640.0)) / 2;
              final contentWidth = math.min(size.width, 640.0);
              return Offset(contentLeft + contentWidth * 0.65, 34);
            },
            sunRadius: 10,
            seed: 8,
          ),
          overlay: Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 34),
            child: Align(
              alignment: Alignment.bottomLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.bottomLeft,
                child: Text(
                  _tr('my_trips_manifest'),
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
          children: [
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: LinearProgressIndicator(minHeight: 2),
              ),
            if (_isFromCache || _staleDueToUnreachable) ...[
              SavedDataNotice(
                key: const Key('trips_saved_data_notice'),
                cachedAt: _isFromCache ? _cachedAt : _liveLoadedAt,
                languageController: widget.languageController,
                onRefresh: _loadTrips,
                isLoading: _isLoading,
              ),
              const SizedBox(height: 12),
            ],
            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.warningBg,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppTheme.warningBorder),
                ),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(
                    color: AppTheme.warningFg,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppTheme.sand,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _TripsViewChoice(
                      key: const Key('trips_view_coming'),
                      label: _tr('trips_coming'),
                      count: comingTrips.length,
                      selected: !_showHistory,
                      onTap: () => _selectSection(false),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _TripsViewChoice(
                      key: const Key('trips_view_history'),
                      label: _tr('trips_history'),
                      count: historyTrips.length,
                      selected: _showHistory,
                      onTap: () => _selectSection(true),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: filters.map((filter) {
                  final selected = filter == _selectedFilter;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(_filterLabel(filter)),
                      selected: selected,
                      showCheckmark: false,
                      selectedColor: AppTheme.brandTeal,
                      backgroundColor: AppTheme.sand,
                      side: BorderSide.none,
                      shape: const StadiumBorder(),
                      labelStyle: TextStyle(
                        color:
                            selected ? AppTheme.onAccent : AppTheme.textPrimary,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w500,
                        fontSize: 12,
                      ),
                      onSelected: (_) =>
                          setState(() => _selectedFilter = filter),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16),
            if (items.isEmpty)
              Container(
                width: double.infinity,
                decoration: _whiteCardDecoration(),
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Icon(
                      Icons.directions_bus_outlined,
                      size: 32,
                      color: AppTheme.textMuted,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _selectedFilter == 'All'
                          ? _tr(_showHistory
                              ? 'no_past_trips'
                              : 'no_coming_trips')
                          : '${_tr('no_trips_filter_prefix')} "${_filterLabel(_selectedFilter)}" ${_tr('no_trips_filter_suffix')}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              )
            else if (nextTrip != null) ...[
              Text(
                _tr('next_trip_label'),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              BoardingPassCard(
                key: const Key('next_trip_pass'),
                trip: nextTrip,
                now: now,
                lang: _lang,
                tr: _tr,
                onTap: widget.onOpenManifest == null
                    ? null
                    : () => widget.onOpenManifest!(nextTrip),
              ),
              if (otherTrips.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text(
                  _tr('other_trips_label'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                ...otherTrips.map(_buildTripCard),
              ],
            ] else
              ...items.map(_buildTripCard),
          ],
        );
      },
    );
  }

  Widget _buildTripCard(DriverTripModel t) {
    final occupancy =
        t.capacity > 0 ? (t.bookedSeats / t.capacity).clamp(0.0, 1.0) : 0.0;
    final shortId = t.id.length > 13 ? t.id.substring(0, 13) : t.id;
    final now = _now();
    final originalDep = t.plannedDeparture != null
        ? EthiopianTime.formatDeparture(
            t.plannedDeparture!,
            now: now,
            lang: _lang,
          )
        : (t.departureTime.isEmpty ? _tr('scheduled_word') : t.departureTime);
    final newDepInstant = t.effectiveEstimatedDeparture;
    final newDep = newDepInstant != null
        ? EthiopianTime.formatDeparture(newDepInstant, now: now, lang: _lang)
        : null;
    final effectiveDeparture = newDepInstant ?? t.plannedDeparture;
    final isMuted = t.status == 'Cancelled' ||
        t.status == 'Rejected' ||
        t.approvalDecision == 'Rejected';

    final seatsSummary =
        '${t.capacity > 0 ? '${t.bookedSeats}/${t.capacity}' : '${t.bookedSeats}'} ${_tr('seats_lower')}';
    final plateSeatsLine =
        t.plateNo.isNotEmpty ? '${t.plateNo} • $seatsSummary' : seatsSummary;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 6,
            children: [
              Text(
                '${_tr('dep_short')}: $originalDep',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.coralText,
                ),
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (t.approvalCode != null)
                    StatusBadge(
                      label: t.approvalCode!,
                      tone: t.approvalDecision == 'Rejected'
                          ? StatusTone.danger
                          : StatusTone.success,
                      showDot: false,
                    ),
                  if (t.isFlagged)
                    StatusBadge(
                      label: _tr('flagged_status'),
                      tone: StatusTone.danger,
                    ),
                  StatusBadge.fromStatus(t.status, tr: _tr),
                  if (t.hasDelay && t.status != 'Delayed')
                    StatusBadge(
                      label: _tr('status_delayed'),
                      tone: StatusTone.warning,
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                t.route,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
            if (t.officialFareEtb > 0) ...[
              const SizedBox(width: 8),
              Container(
                constraints: const BoxConstraints(maxWidth: 112),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.sand,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: SeatFare(fareEtb: t.officialFareEtb, perSeat: _tr('per_seat'), alignment: CrossAxisAlignment.center, style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppTheme.brandTeal,
                    fontSize: 14,
                  ),),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Text(
          plateSeatsLine,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w400,
            color: AppTheme.textSecondary,
          ),
        ),
        if (t.capacity > 0) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: occupancy,
              minHeight: 5,
              backgroundColor: AppTheme.sand,
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppTheme.brandTeal,
              ),
            ),
          ),
        ],
        if (t.hasDelay ||
            (t.delayOrCancelNote != null &&
                t.delayOrCancelNote!.isNotEmpty)) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: AppTheme.warningBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.warningBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (t.hasDelay)
                  Text(
                    newDep != null
                        ? '${_tr('total_delay_label')}: +${t.totalDelayMinutes} ${_tr('min_short')} • ${_tr('new_departure_label')}: $newDep'
                        : '${_tr('total_delay_label')}: +${t.totalDelayMinutes} ${_tr('min_short')}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.warningFg,
                    ),
                  ),
                if (t.delayOrCancelNote != null &&
                    t.delayOrCancelNote!.isNotEmpty) ...[
                  if (t.hasDelay) const SizedBox(height: 2),
                  Text(
                    AppLocalizations.formatDelayOrCancelNote(
                      t.delayOrCancelNote!,
                      _tr,
                    ),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.warningFg,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        if (t.approvalReason != null && t.approvalReason!.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            '${_tr('operator_note_prefix')}: ${t.approvalReason!}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w400,
              color: AppTheme.dangerFg,
            ),
          ),
        ],
        const SizedBox(height: 12),
        const Divider(height: 1, color: AppTheme.sandLine),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                t.capacity > 0
                    ? '$shortId • ${(occupancy * 100).round()}%'
                    : shortId,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textMuted,
                ),
              ),
              if (widget.onOpenManifest != null)
                Text(
                  '${_tr('open_manifest_btn')} →',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.brandTeal,
                  ),
                ),
            ],
          ),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onOpenManifest == null
              ? null
              : () => widget.onOpenManifest!(t),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 300) {
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: content,
                );
              }
              return Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: 92,
                    child: TripScene(
                      effectiveDeparture,
                      seed: (t.id.hashCode.abs() % 89) + 11,
                      compact: true,
                      luggage: false,
                      showAcacia: false,
                      greyscale: isMuted,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(108, 16, 16, 16),
                    child: content,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _TripsViewChoice extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _TripsViewChoice({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppTheme.onAccent : AppTheme.textPrimary;
    final badgeBg = selected
        ? Colors.white.withValues(alpha: 0.2)
        : AppTheme.surfaceWhite;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppTheme.brandTeal : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w600,
                          color: fg,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$count',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: fg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
