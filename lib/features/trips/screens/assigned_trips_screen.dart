import 'package:flutter/material.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/status_badge.dart';
import '../models/trip_model.dart';
import '../services/trip_service.dart';

/// Driver's My Trips list with status filters, APR pills, and manifest navigation.
class AssignedTripsScreen extends StatefulWidget {
  final List<DriverTripModel> trips;
  final TripService? tripService;
  final LanguageController? languageController;
  final ValueChanged<DriverTripModel>? onOpenManifest;

  /// Bumped by the shell on reconnect so the screen reloads live data (FR-17).
  final int refreshSignal;

  const AssignedTripsScreen({
    super.key,
    this.trips = const [],
    this.tripService,
    this.languageController,
    this.onOpenManifest,
    this.refreshSignal = 0,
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
    'Delayed',
    'Cancelled',
    'Flagged',
  ];

  late List<DriverTripModel> _trips;
  String _selectedFilter = 'All';
  bool _isLoading = false;
  String? _errorMessage;

  String _tr(String key) =>
      widget.languageController?.tr(key) ?? AppLocalizations.translate('EN', key);

  @override
  void initState() {
    super.initState();
    _lastRefreshSignal = widget.refreshSignal;
    _trips = List.of(widget.trips);
    if (widget.tripService != null) {
      _loadTrips();
    }
  }

  int _lastRefreshSignal = 0;

  @override
  void didUpdateWidget(covariant AssignedTripsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tripService == null && widget.trips != oldWidget.trips) {
      _trips = List.of(widget.trips);
    }
    if (widget.refreshSignal != _lastRefreshSignal) {
      _lastRefreshSignal = widget.refreshSignal;
      if (widget.tripService != null) {
        _loadTrips();
      }
    }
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
      setState(() => _trips = result.trips);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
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
                    label: Text(filter),
                    selected: selected,
                    selectedColor: AppTheme.primaryTeal,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : AppTheme.textPrimary,
                      fontWeight: FontWeight.w700,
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
                      'No trips in "$_selectedFilter" state.',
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

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: widget.onOpenManifest == null ? null : () => widget.onOpenManifest!(t),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    shortId,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textMuted,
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
                      if (t.isFlagged) const StatusBadge(label: 'Flagged', tone: StatusTone.danger),
                      StatusBadge.fromStatus(t.status),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      t.route,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  if (t.officialFareEtb > 0)
                    Text(
                      '${t.officialFareEtb.toStringAsFixed(0)} ETB',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppTheme.primaryTeal,
                        fontSize: 14,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Dep: ${t.departureTime.isEmpty ? 'Scheduled' : t.departureTime}'
                '${t.plateNo.isNotEmpty ? ' • ${t.plateNo}' : ''}'
                ' • ${t.bookedSeats}/${t.capacity} seats',
                style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: occupancy,
                  minHeight: 5,
                  backgroundColor: AppTheme.borderSlate,
                  valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.primaryTeal),
                ),
              ),
              if (t.delayOrCancelNote != null && t.delayOrCancelNote!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppTheme.warningBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    t.delayOrCancelNote!,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.warningFg,
                    ),
                  ),
                ),
              ],
              if (t.approvalReason != null && t.approvalReason!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Operator note: ${t.approvalReason!}',
                  style: const TextStyle(fontSize: 11, color: AppTheme.dangerFg),
                ),
              ],
              if (widget.onOpenManifest != null) ...[
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      '${_tr('open_manifest_btn')} →',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primaryTeal,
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
