import 'package:flutter/material.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/driver_model.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../trips/models/trip_model.dart';
import '../../trips/services/trip_service.dart';
import '../services/dashboard_service.dart';

/// Demand Split, Empty Demand, Announce Trip Sheet & Trip Published flow
/// matching Figma Driver / 03, 04, 05, and 11.
class DriverHomeScreen extends StatefulWidget {
  final void Function(String route, String time)? onAnnounceTrip;
  final DashboardService? dashboardService;
  final LanguageController? languageController;
  final DriverComplianceProfile? initialProfile;
  final DemandResponse? initialDemand;
  final ValueChanged<DriverTripModel>? onTripPublished;
  final ValueChanged<DriverTripModel>? onOpenManifest;

  /// Bumped by the shell on reconnect so the screen reloads live data (FR-17).
  final int refreshSignal;

  const DriverHomeScreen({
    super.key,
    this.onAnnounceTrip,
    this.dashboardService,
    this.languageController,
    this.initialProfile,
    this.initialDemand,
    this.onTripPublished,
    this.onOpenManifest,
    this.refreshSignal = 0,
  });

  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> {
  DriverComplianceProfile? _profile;
  DemandResponse? _demand;
  int _selectedCorridorIndex = 0;
  DateTime _selectedDate = DateTime.now();
  bool _isLoading = false;
  String? _errorMessage;

  String _tr(String key) =>
      widget.languageController?.tr(key) ?? AppLocalizations.translate('EN', key);

  int _lastRefreshSignal = 0;

  @override
  void initState() {
    super.initState();
    _lastRefreshSignal = widget.refreshSignal;
    if (widget.dashboardService != null && widget.initialDemand == null) {
      _profile = widget.initialProfile;
      _demand = null;
      _isLoading = true;
      _loadDashboard();
    } else {
      _profile = widget.initialProfile ?? _fallbackProfile();
      _demand = widget.initialDemand ?? _fallbackDemand();
    }
  }

  String _formatApiDate(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-'
      '${dt.month.toString().padLeft(2, '0')}-'
      '${dt.day.toString().padLeft(2, '0')}';

  bool _isSameCalendarDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _selectDemandDate(DateTime target) async {
    if (_isSameCalendarDay(target, _selectedDate)) return;
    setState(() => _selectedDate = target);
    await _loadDashboard();
  }

  Future<void> _pickDemandDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(now.year - 1),
      lastDate: now.add(const Duration(days: 60)),
    );
    if (picked != null && mounted) {
      await _selectDemandDate(picked);
    }
  }

  @override
  void didUpdateWidget(covariant DriverHomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshSignal != _lastRefreshSignal) {
      _lastRefreshSignal = widget.refreshSignal;
      if (widget.dashboardService != null) {
        _loadDashboard();
      }
    }
  }

  DriverComplianceProfile _fallbackProfile() {
    return DriverComplianceProfile(
      driver: DriverModel(
        id: 'drv-local',
        name: 'Fita Alemayehu',
        phone: '+251911482910',
        preferredLang: 'EN',
        isActive: true,
        nationalId: 'NID-8842-1903',
        licenseNo: 'PSV-ETH-A-49201',
        licenseExpiry: DateTime.now().add(const Duration(days: 365)),
        registeredByOperatorId: 'op-14',
      ),
      stationName: 'Mercato',
      operatorName: 'Olit Oljira',
      vehicles: [
        DriverVehicleSummary(
          id: 'veh-local',
          plateNo: 'ET-3-B4821',
          seatCapacity: 44,
          permitExpiry: DateTime.now().add(const Duration(days: 365)),
          isPermitValid: true,
          complianceStatus: 'VERIFIED',
          latestApprovalCode: 'APR-1904',
          latestApprovalDecision: 'Approved',
        ),
      ],
      canAnnounceTrip: true,
      aprStatus: 'APR_READY',
      complianceMessages: const [],
    );
  }

  DemandResponse _fallbackDemand() {
    final corridors = DriverTripService.demandList.asMap().entries.map((entry) {
      final idx = entry.key;
      final d = entry.value;
      final parts = d.route.split('↔').map((e) => e.trim()).toList();
      final origin = parts.isNotEmpty ? parts.first : 'Addis Ababa';
      final dest = parts.length > 1 ? parts[1] : 'Hawassa';
      final fare = idx == 0 ? 650.0 : 220.0;
      return CorridorDemand(
        corridorKey: 'corridor-$idx',
        label: d.route,
        officialFareEtb: fare,
        distanceKm: idx == 0 ? 275 : 99,
        outbound: DirectionDemand(
          routeId: 'route-out-$idx',
          origin: origin,
          originStationName: '$origin Terminal',
          destination: dest,
          destinationStationName: '$dest Central',
          officialFareEtb: fare,
          reservedSeats: d.outboundBooked,
          requestedSeats: d.outboundRequests,
          totalWaiting: d.outboundBooked + d.outboundRequests,
          timeWindows: [
            DemandTimeSlot(
              windowKey: '08-10',
              label: '08–10h',
              reservedSeats: d.outboundBooked,
              requestedSeats: d.outboundRequests,
              totalWaiting: d.outboundBooked + d.outboundRequests,
            ),
          ],
        ),
        returnDirection: DirectionDemand(
          routeId: 'route-ret-$idx',
          origin: dest,
          originStationName: '$dest Central',
          destination: origin,
          destinationStationName: '$origin Terminal',
          officialFareEtb: fare,
          reservedSeats: d.returnBooked,
          requestedSeats: d.returnRequests,
          totalWaiting: d.returnBooked + d.returnRequests,
          timeWindows: [
            DemandTimeSlot(
              windowKey: '15-17',
              label: '15–17h',
              reservedSeats: d.returnBooked,
              requestedSeats: d.returnRequests,
              totalWaiting: d.returnBooked + d.returnRequests,
            ),
          ],
        ),
        totalWaiting:
            d.outboundBooked + d.outboundRequests + d.returnBooked + d.returnRequests,
      );
    }).toList();

    return DemandResponse(
      date: DateTime.now().toIso8601String().slice(0, 10),
      corridors: corridors,
      isEmpty: corridors.isEmpty,
    );
  }

  Future<void> _loadDashboard() async {
    final service = widget.dashboardService;
    if (service == null || !mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final profile = await service.fetchComplianceProfile();
      final demand = await service.fetchDemand(date: _formatApiDate(_selectedDate));
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _demand = demand;
        if (_selectedCorridorIndex >= demand.corridors.length) {
          _selectedCorridorIndex = 0;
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

  Future<void> _openAnnounceSheet(CorridorDemand corridor) async {
    final profile = _profile;
    final vehicle = profile?.primaryVehicle;
    if (profile != null && !profile.canAnnounceTrip) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.dangerFg,
          content: Text(
            profile.complianceMessages.isNotEmpty
                ? profile.complianceMessages.first
                : _tr('compliance_blocked'),
          ),
        ),
      );
      return;
    }

    var isOutbound = true;
    var selectedSlotHours = 2;
    var offeredSeats = vehicle?.seatCapacity ?? 44;
    var isPublishing = false;
    String? sheetError;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final direction = isOutbound ? corridor.outbound : corridor.returnDirection;
            final maxCapacity = vehicle?.seatCapacity ?? 44;
            final targetTime = DateTime.now().add(Duration(hours: selectedSlotHours));
            final timeLabel =
                '${_tr('today_word')}, ${targetTime.hour.toString().padLeft(2, '0')}:${targetTime.minute.toString().padLeft(2, '0')}';

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                24 + MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppTheme.borderSlate,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _tr('announce_sheet_title'),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: const Icon(Icons.close, size: 20),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Outbound / Return toggle
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppTheme.canvasBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.borderSlate),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _DirectionTab(
                            label: '${_tr('outbound_label')} (${corridor.outbound.totalWaiting})',
                            selected: isOutbound,
                            onTap: () => setSheetState(() => isOutbound = true),
                          ),
                        ),
                        Expanded(
                          child: _DirectionTab(
                            label: '${_tr('return_label')} (${corridor.returnDirection.totalWaiting})',
                            selected: !isOutbound,
                            onTap: () => setSheetState(() => isOutbound = false),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.elevatedSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.borderSlate),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${direction.origin} → ${direction.destination}',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_tr('station_label')}: ${direction.originStationName}',
                          style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: selectedSlotHours,
                          decoration: InputDecoration(labelText: _tr('departure_time_label')),
                          items: [
                            DropdownMenuItem(value: 2, child: Text(_tr('in_2_hours'))),
                            DropdownMenuItem(value: 4, child: Text(_tr('in_4_hours'))),
                            DropdownMenuItem(value: 24, child: Text(_tr('tomorrow_0800'))),
                          ],
                          onChanged: (v) =>
                              setSheetState(() => selectedSlotHours = v ?? selectedSlotHours),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: offeredSeats,
                          decoration: InputDecoration(labelText: _tr('offered_seats_label')),
                          items: [
                            DropdownMenuItem(
                              value: maxCapacity,
                              child: Text('$maxCapacity / $maxCapacity'),
                            ),
                            if (maxCapacity >= 20)
                              DropdownMenuItem(
                                value: maxCapacity - 4,
                                child: Text('${maxCapacity - 4} / $maxCapacity'),
                              ),
                          ],
                          onChanged: (v) =>
                              setSheetState(() => offeredSeats = v ?? offeredSeats),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: AppTheme.mintSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.mintBorder),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _tr('official_mol_fare'),
                          style: const TextStyle(
                            color: AppTheme.primaryTeal,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          '${direction.officialFareEtb.toStringAsFixed(2)} ETB',
                          style: const TextStyle(
                            color: AppTheme.primaryTeal,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (sheetError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      sheetError!,
                      style: const TextStyle(
                        color: AppTheme.dangerFg,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  PrimaryButton(
                    key: const Key('publish_trip_confirm_btn'),
                    label: _tr('publish_trip_btn'),
                    isLoading: isPublishing,
                    onPressed: () async {
                      final routeLabel = '${direction.origin} → ${direction.destination}';
                      if (widget.dashboardService != null &&
                          direction.routeId != null &&
                          vehicle != null) {
                        setSheetState(() {
                          isPublishing = true;
                          sheetError = null;
                        });
                        try {
                          final dep = selectedSlotHours == 24
                              ? DateTime.now().add(const Duration(days: 1)).copyWith(hour: 8, minute: 0)
                              : DateTime.now().add(Duration(hours: selectedSlotHours));
                          final created = await widget.dashboardService!.announceTrip(
                            routeId: direction.routeId!,
                            vehicleId: vehicle.id,
                            plannedDeparture: dep,
                            offeredSeats: offeredSeats,
                          );
                          if (!ctx.mounted) return;
                          Navigator.of(ctx).pop();
                          widget.onTripPublished?.call(created);
                          await _showTripPublishedDialog(created);
                          if (!mounted) return;
                          await _loadDashboard();
                        } on ApiException catch (e) {
                          setSheetState(() {
                            isPublishing = false;
                            sheetError = e.message;
                          });
                        }
                      } else {
                        Navigator.of(ctx).pop();
                        widget.onAnnounceTrip?.call(routeLabel, timeLabel);
                        final localTrip = DriverTripModel(
                          id: 'TRP-${DateTime.now().millisecondsSinceEpoch}',
                          origin: direction.origin,
                          destination: direction.destination,
                          route: routeLabel,
                          departureTime: timeLabel,
                          plateNo: vehicle?.plateNo ?? 'ET-3-B4821',
                          bookedSeats: 0,
                          capacity: offeredSeats,
                          officialFareEtb: direction.officialFareEtb,
                          status: 'Announced',
                        );
                        widget.onTripPublished?.call(localTrip);
                      }
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showTripPublishedDialog(DriverTripModel trip) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: const BoxDecoration(
                color: AppTheme.successBg,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check, color: AppTheme.successFg, size: 28),
            ),
            const SizedBox(height: 12),
            Text(
              _tr('trip_announced_title'),
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'Record ${trip.id.length > 10 ? trip.id.substring(0, 10) : trip.id} is live across all Safar channels.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 12),
            const Wrap(
              spacing: 6,
              children: [
                StatusBadge(label: '✓ Web', tone: StatusTone.success, showDot: false),
                StatusBadge(label: '✓ Mobile', tone: StatusTone.success, showDot: false),
                StatusBadge(label: '✓ *842# USSD', tone: StatusTone.success, showDot: false),
              ],
            ),
            const SizedBox(height: 16),
            if (widget.onOpenManifest != null) ...[
              PrimaryButton(
                label: _tr('open_manifest_btn'),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  widget.onOpenManifest!(trip);
                },
              ),
              const SizedBox(height: 8),
            ],
            PrimaryButton(
              label: _tr('back_to_demand_btn'),
              variant: PrimaryButtonVariant.outlined,
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    final demand = _demand;
    final corridors = demand?.corridors ?? const <CorridorDemand>[];
    final selectedCorridor =
        corridors.isNotEmpty && _selectedCorridorIndex < corridors.length
            ? corridors[_selectedCorridorIndex]
            : null;

    return RefreshIndicator(
      onRefresh: _loadDashboard,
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
          if (profile != null) _buildDriverBanner(profile),
          const SizedBox(height: 12),
          _buildDateSelectorRow(),
          const SizedBox(height: 10),
          if (corridors.isNotEmpty) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: corridors.asMap().entries.map((entry) {
                  final selected = entry.key == _selectedCorridorIndex;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(entry.value.label),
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
                      onSelected: (_) => setState(() => _selectedCorridorIndex = entry.key),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (_isLoading && demand == null)
            Card(
              key: const Key('loading_demand_card'),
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
                      _tr('loading_demand_msg'),
                      style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                    ),
                  ],
                ),
              ),
            )
          else if (!_isLoading && demand == null && _errorMessage != null)
            Card(
              key: const Key('demand_error_card'),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Icon(Icons.cloud_off_outlined, color: AppTheme.warningFg, size: 28),
                    const SizedBox(height: 8),
                    Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    PrimaryButton(
                      label: _tr('retry_btn'),
                      variant: PrimaryButtonVariant.outlined,
                      onPressed: _loadDashboard,
                    ),
                  ],
                ),
              ),
            )
          else if (selectedCorridor == null || selectedCorridor.totalWaiting == 0)
            _buildEmptyDemandCard(corridors)
          else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _isSameCalendarDay(_selectedDate, DateTime.now())
                      ? _tr('corridor_demand_today')
                      : '${_tr('corridor_demand_today').split('·').first.trim()} · ${_formatApiDate(_selectedDate)}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: AppTheme.textMuted,
                  ),
                ),
                Text(
                  '${selectedCorridor.officialFareEtb.toStringAsFixed(0)} ETB ${_tr('mol_short')}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.primaryTeal,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _DirectionDemandCard(
                    badgeLabel: '↗ ${_tr('outbound')}',
                    isOutbound: true,
                    waitingLabel: _tr('waiting'),
                    reservedLabel: _tr('reserved_word'),
                    openLabel: _tr('open_word'),
                    direction: selectedCorridor.outbound,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _DirectionDemandCard(
                    badgeLabel: '↘ ${_tr('return_dir')}',
                    isOutbound: false,
                    waitingLabel: _tr('waiting'),
                    reservedLabel: _tr('reserved_word'),
                    openLabel: _tr('open_word'),
                    direction: selectedCorridor.returnDirection,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _buildPeakWindowCard(selectedCorridor),
          ],
          const SizedBox(height: 14),
          Text(
            _tr('info_only_notice'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
          ),
          const SizedBox(height: 8),
          PrimaryButton(
            key: const Key('open_announce_trip_btn'),
            label: _tr('announce_trip_btn'),
            onPressed: selectedCorridor == null
                ? null
                : () => _openAnnounceSheet(selectedCorridor),
          ),
        ],
      ),
    );
  }

  Widget _buildDateSelectorRow() {
    final now = DateTime.now();
    final tomorrow = now.add(const Duration(days: 1));
    final isToday = _isSameCalendarDay(_selectedDate, now);
    final isTomorrow = _isSameCalendarDay(_selectedDate, tomorrow);
    final isCustom = !isToday && !isTomorrow;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ChoiceChip(
            key: const Key('demand_date_today'),
            label: Text(_tr('today_word')),
            selected: isToday,
            showCheckmark: false,
            selectedColor: AppTheme.accentLime,
            backgroundColor: AppTheme.surfaceWhite,
            side: BorderSide(color: isToday ? AppTheme.accentLime : AppTheme.borderSlate),
            labelStyle: TextStyle(
              color: isToday ? AppTheme.onAccent : AppTheme.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
            onSelected: (_) => _selectDemandDate(now),
          ),
          const SizedBox(width: 8),
          ChoiceChip(
            key: const Key('demand_date_tomorrow'),
            label: Text(_tr('tomorrow_word')),
            selected: isTomorrow,
            showCheckmark: false,
            selectedColor: AppTheme.accentLime,
            backgroundColor: AppTheme.surfaceWhite,
            side: BorderSide(color: isTomorrow ? AppTheme.accentLime : AppTheme.borderSlate),
            labelStyle: TextStyle(
              color: isTomorrow ? AppTheme.onAccent : AppTheme.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
            onSelected: (_) => _selectDemandDate(tomorrow),
          ),
          const SizedBox(width: 8),
          ActionChip(
            key: const Key('demand_date_picker'),
            avatar: Icon(
              Icons.calendar_today_outlined,
              size: 14,
              color: isCustom ? AppTheme.onAccent : AppTheme.accentLime,
            ),
            backgroundColor: isCustom ? AppTheme.accentLime : AppTheme.surfaceWhite,
            side: BorderSide(color: isCustom ? AppTheme.accentLime : AppTheme.borderSlate),
            label: Text(
              isCustom ? _formatApiDate(_selectedDate) : _tr('pick_date_label'),
              style: TextStyle(
                color: isCustom ? AppTheme.onAccent : AppTheme.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            onPressed: _pickDemandDate,
          ),
        ],
      ),
    );
  }

  Widget _buildDriverBanner(DriverComplianceProfile profile) {
    final plate = profile.primaryVehicle?.plateNo ?? _tr('no_vehicle');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: AppTheme.mintSurface,
              child: Text(
                profile.driver.initials,
                style: const TextStyle(
                  color: AppTheme.primaryTeal,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profile.driver.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$plate • ${profile.stationName}',
                    style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                  ),
                ],
              ),
            ),
            StatusBadge(
              label: profile.canAnnounceTrip ? _tr('apr_ready') : _tr('flagged_status'),
              tone: profile.canAnnounceTrip ? StatusTone.success : StatusTone.danger,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyDemandCard(List<CorridorDemand> corridors) {
    return Card(
      key: const Key('empty_demand_card'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
        child: Column(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: const BoxDecoration(
                color: AppTheme.mintSurface,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.search_off_rounded, color: AppTheme.primaryTeal),
            ),
            const SizedBox(height: 12),
            Text(
              _tr('empty_demand_title'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _tr('empty_demand_body'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: _tr('refresh_demand_btn'),
              variant: PrimaryButtonVariant.outlined,
              onPressed: _loadDashboard,
            ),
            if (corridors.length > 1) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: () {
                  setState(() {
                    _selectedCorridorIndex = (_selectedCorridorIndex + 1) % corridors.length;
                  });
                },
                child: Text(
                  '${_tr('switch_to_prefix')} ${corridors[(_selectedCorridorIndex + 1) % corridors.length].label} →',
                  style: const TextStyle(
                    color: AppTheme.primaryTeal,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPeakWindowCard(CorridorDemand corridor) {
    final peakSlot = corridor.outbound.timeWindows.isNotEmpty
        ? corridor.outbound.timeWindows.first
        : null;
    final capacity = _profile?.primaryVehicle?.seatCapacity ?? 44;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _tr('next_peak_window'),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: AppTheme.textMuted,
                  ),
                ),
                StatusBadge(
                  label: corridor.totalWaiting >= 20 ? _tr('high_demand') : _tr('moderate_demand'),
                  tone: corridor.totalWaiting >= 20 ? StatusTone.info : StatusTone.neutral,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      peakSlot?.label ?? '14:30',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                    ),
                    Text(
                      corridor.outbound.origin,
                      style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                    ),
                  ],
                ),
                Text(
                  '$capacity ${_tr('seats_word')}',
                  style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${corridor.officialFareEtb.toStringAsFixed(0)} ETB',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AppTheme.primaryTeal,
                      ),
                    ),
                    Text(
                      corridor.outbound.destination,
                      style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DirectionDemandCard extends StatelessWidget {
  final String badgeLabel;
  final bool isOutbound;
  final String waitingLabel;
  final String reservedLabel;
  final String openLabel;
  final DirectionDemand direction;

  const _DirectionDemandCard({
    required this.badgeLabel,
    required this.isOutbound,
    required this.waitingLabel,
    required this.reservedLabel,
    required this.openLabel,
    required this.direction,
  });

  @override
  Widget build(BuildContext context) {
    final accentColor = isOutbound ? AppTheme.accentLime : AppTheme.warningFg;
    final badgeBg = isOutbound ? AppTheme.mintSurface : AppTheme.warningBg;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isOutbound ? AppTheme.mintBorder : AppTheme.borderSlate,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                badgeLabel,
                style: TextStyle(
                  color: accentColor,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${direction.origin} → ${direction.destination}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '${direction.totalWaiting}',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  waitingLabel,
                  style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: (direction.totalWaiting / 44).clamp(0.0, 1.0),
                minHeight: 5,
                backgroundColor: AppTheme.elevatedSurface,
                valueColor: AlwaysStoppedAnimation<Color>(accentColor),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${direction.reservedSeats} $reservedLabel · ${direction.requestedSeats} $openLabel',
              style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _DirectionTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _DirectionTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppTheme.accentLime : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: selected ? AppTheme.onAccent : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}

extension on String {
  String slice(int start, int end) =>
      length >= end ? substring(start, end) : this;
}
