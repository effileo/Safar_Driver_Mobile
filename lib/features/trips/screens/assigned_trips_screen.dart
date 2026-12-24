import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ethiopian_time.dart';
import '../../../shared/widgets/saved_data_notice.dart';
import '../../../shared/widgets/status_badge.dart';
import '../models/trip_model.dart';
import '../services/trip_service.dart';

/// Driver's My Trips list with status filters, APR pills, and manifest navigation.
class AssignedTripsScreen extends StatefulWidget {
  final List<DriverTripModel> trips;
  final TripService? tripService;
  final LanguageController? languageController;
  final ValueChanged<DriverTripModel>? onOpenManifest;
  final DateTime Function()? clock;

  /// Bumped by the shell on reconnect so the screen reloads live data (FR-17).
  final int refreshSignal;

  /// Current shell offline state and reactive updates.
  final bool isOffline;
  final ValueListenable<bool>? isOfflineListenable;
  final ValueListenable<bool>? isServerUnreachableListenable;

  const AssignedTripsScreen({
    super.key,
    this.trips = const [],
    this.tripService,
    this.languageController,
    this.onOpenManifest,
    this.clock,
    this.refreshSignal = 0,
    this.isOffline = false,
    this.isOfflineListenable,
    this.isServerUnreachableListenable,
  });

  @override
  State<AssignedTripsScreen> createState() => _AssignedTripsScreenState();
}

class _AssignedTripsScreenState extends State<AssignedTripsScreen> {
  static const List<String> _filters = [
    'All',
    'Announced',
    'Boarding',
    'Approved',
    'Departed',
    'Arrived',
    'Delayed',
    'Cancelled',
    'Flagged',
  ];

  late List<DriverTripModel> _trips;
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
      _liveLoadedAt = DateTime.now();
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
        _liveLoadedAt ??= DateTime.now();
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
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await service.fetchDriverTrips();
      if (!mounted) return;
      setState(() {
        _trips = result.trips;
        _isFromCache = result.isFromCache;
        _cachedAt = result.cachedAt;
        if (!result.isFromCache) {
          _liveLoadedAt = DateTime.now();
        }
        _staleDueToUnreachable = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = AppLocalizations.formatApiError(e, _tr));
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  List<DriverTripModel> get _filteredTrips {
    if (_selectedFilter == 'All') return _trips;
    if (_selectedFilter == 'Flagged') {
      return _trips.where((t) => t.isFlagged).toList();
    }
    if (_selectedFilter == 'Delayed') {
      return _trips.where((t) => t.status == 'Delayed' || t.hasDelay).toList();
    }
    return _trips.where((t) => t.status == _selectedFilter).toList();
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredTrips;

    return RefreshIndicator(
      onRefresh: _loadTrips,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_isLoading) const LinearProgressIndicator(minHeight: 2),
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
            _tr('my_trips_manifest'),
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _filters.map((filter) {
                final selected = filter == _selectedFilter;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(_filterLabel(filter)),
                    selected: selected,
                    showCheckmark: false,
                    selectedColor: AppTheme.accentLime,
                    backgroundColor: AppTheme.surfaceWhite,
                    side: BorderSide(
                      color: selected ? AppTheme.accentLime : AppTheme.borderSlate,
                    ),
                    labelStyle: TextStyle(
                      color: selected ? AppTheme.onAccent : AppTheme.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                    onSelected: (_) => setState(() => _selectedFilter = filter),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),
          if (items.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Icon(Icons.directions_bus_outlined, size: 32, color: AppTheme.textMuted),
                    const SizedBox(height: 8),
                    Text(
                      '${_tr('no_trips_filter_prefix')} "${_filterLabel(_selectedFilter)}" ${_tr('no_trips_filter_suffix')}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ...items.map(_buildTripCard),
        ],
      ),
    );
  }

  Widget _buildTripCard(DriverTripModel t) {
    final occupancy = t.capacity > 0 ? (t.bookedSeats / t.capacity).clamp(0.0, 1.0) : 0.0;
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

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: widget.onOpenManifest == null ? null : () => widget.onOpenManifest!(t),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.elevatedSurface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.borderSlate),
                    ),
                    child: Text(
                      shortId,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ),
                  Wrap(
                    spacing: 6,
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
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppTheme.mintSurface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.mintBorder),
                    ),
                    child: const Icon(
                      Icons.airport_shuttle_rounded,
                      color: AppTheme.accentLime,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      t.route,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        letterSpacing: -0.2,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  if (t.officialFareEtb > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppTheme.elevatedSurface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AppTheme.borderSlate),
                      ),
                      child: Text(
                        '${t.officialFareEtb.toStringAsFixed(0)} ETB',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppTheme.accentLime,
                          fontSize: 13,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.schedule_rounded, size: 14, color: AppTheme.textMuted),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      '${_tr('dep_short')}: $originalDep'
                      '${t.plateNo.isNotEmpty ? ' • ${t.plateNo}' : ''}'
                      ' • ${t.capacity > 0 ? '${t.bookedSeats}/${t.capacity}' : '${t.bookedSeats}'} ${_tr('seats_lower')}',
                      style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
                    ),
                  ),
                ],
              ),
              if (t.capacity > 0) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: occupancy,
                    minHeight: 6,
                    backgroundColor: AppTheme.elevatedSurface,
                    valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.accentLime),
                  ),
                ),
              ],
              if (t.hasDelay ||
                  (t.delayOrCancelNote != null &&
                      t.delayOrCancelNote!.isNotEmpty)) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: AppTheme.warningBg,
                    borderRadius: BorderRadius.circular(10),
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
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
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
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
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
                  style: const TextStyle(fontSize: 11.5, color: AppTheme.dangerFg),
                ),
              ],
              if (widget.onOpenManifest != null) ...[
                const SizedBox(height: 12),
                const Divider(height: 1),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      t.capacity > 0
                          ? '${(occupancy * 100).round()}% ${t.bookedSeats}/${t.capacity}'
                          : '${t.bookedSeats} ${_tr('seats_lower')}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textMuted,
                      ),
                    ),
                    Text(
                      '${_tr('open_manifest_btn')} →',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.accentLime,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
