import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ethiopian_time.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/saved_data_notice.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../trips/models/trip_model.dart';
import '../services/dashboard_service.dart';

/// Demand Split, Empty Demand, Announce Trip Sheet & Trip Published flow
/// matching Figma Driver / 03, 04, 05, and 11.
class DriverHomeScreen extends StatefulWidget {
  final DashboardService? dashboardService;
  final LanguageController? languageController;
  final DriverComplianceProfile? initialProfile;
  final DemandResponse? initialDemand;
  final ValueChanged<DriverTripModel>? onTripPublished;
  final ValueChanged<DriverTripModel>? onOpenManifest;
  final DateTime Function()? clock;

  /// Bumped by the shell on reconnect so the screen reloads live data (FR-17).
  final int refreshSignal;

  /// Current shell offline state and reactive updates.
  final bool isOffline;
  final ValueListenable<bool>? isOfflineListenable;

  const DriverHomeScreen({
    super.key,
    this.dashboardService,
    this.languageController,
    this.initialProfile,
    this.initialDemand,
    this.onTripPublished,
    this.onOpenManifest,
    this.clock,
    this.refreshSignal = 0,
    this.isOffline = false,
    this.isOfflineListenable,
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

  DateTime _now() => widget.clock?.call() ?? DateTime.now();

  bool get _isOffline => widget.isOfflineListenable?.value ?? widget.isOffline;

  bool get _isShowingSavedData =>
      (_demand?.isFromCache ?? false) || (_profile?.isFromCache ?? false);

  DateTime? get _savedCachedAt {
    if (_demand?.isFromCache ?? false) return _demand?.cachedAt;
    if (_profile?.isFromCache ?? false) return _profile?.cachedAt;
    return null;
  }

  int _lastRefreshSignal = 0;
  int _loadToken = 0;

  @override
  void initState() {
    super.initState();
    _lastRefreshSignal = widget.refreshSignal;
    _profile = widget.initialProfile;
    _demand = widget.initialDemand;
    if (widget.dashboardService != null && widget.initialDemand == null) {
      _isLoading = true;
      _loadDashboard();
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
    setState(() {
      _selectedDate = target;
      // Never leave the previous day's numbers visible while loading a new day.
      _demand = null;
      _selectedCorridorIndex = 0;
      _errorMessage = null;
    });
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

  Future<void> _loadDashboard() async {
    final service = widget.dashboardService;
    if (service == null || !mounted) return;
    final token = ++_loadToken;
    final requestedDate = _formatApiDate(_selectedDate);
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final profile = await service.fetchComplianceProfile();
      if (!mounted || token != _loadToken) return;
      final demand = await service.fetchDemand(date: requestedDate);
      if (!mounted || token != _loadToken) return;
      setState(() {
        _profile = profile;
        _demand = demand;
        if (_selectedCorridorIndex >= demand.corridors.length) {
          _selectedCorridorIndex = 0;
        }
      });
    } on ApiException catch (e) {
      if (!mounted || token != _loadToken) return;
      setState(() {
        _errorMessage = AppLocalizations.formatApiError(e, _tr);
        if (_demand != null && _demand!.date != requestedDate) {
          _demand = null;
          _selectedCorridorIndex = 0;
        }
      });
    } finally {
      if (mounted && token == _loadToken) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _openAnnounceSheet(CorridorDemand corridor) async {
    if (_isOffline || _isShowingSavedData) return;
    final profile = _profile;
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

    final service = widget.dashboardService;
    if (service == null || profile == null || profile.vehicles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.dangerFg,
          content: Text(
            _tr(
              service == null
                  ? 'announce_service_unavailable'
                  : 'announce_no_vehicle',
            ),
          ),
        ),
      );
      return;
    }

    final permitValidVehicles =
        profile.vehicles.where((v) => v.isPermitValid).toList();
    if (permitValidVehicles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.dangerFg,
          content: Text(_tr('announce_no_valid_permit_vehicle')),
        ),
      );
      return;
    }

    final eligibleVehicles =
        permitValidVehicles.where((v) => v.seatCapacity > 0).toList();
    if (eligibleVehicles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.dangerFg,
          content: Text(_tr('announce_unknown_capacity')),
        ),
      );
      return;
    }

    var isOutbound = true;
    var selectedVehicle = eligibleVehicles.first;
    var offeredSeats = selectedVehicle.seatCapacity;
    final defaultDepUtc = EthiopianTime.defaultAnnounceDeparture(now: _now());
    final defaultWall = EthiopianTime.toEthiopianWall(defaultDepUtc);
    var selectedEthDate =
        DateTime.utc(defaultWall.year, defaultWall.month, defaultWall.day);
    var selectedEthTime =
        TimeOfDay(hour: defaultWall.hour, minute: defaultWall.minute);
    var isPublishing = false;
    String? sheetError;

    DateTime chosenDepartureUtc() => EthiopianTime.fromEthiopianWall(
          selectedEthDate.year,
          selectedEthDate.month,
          selectedEthDate.day,
          selectedEthTime.hour,
          selectedEthTime.minute,
        );

    String? validateSelection() {
      final depUtc = chosenDepartureUtc();
      if (!depUtc.isAfter(_now().toUtc())) {
        return _tr('announce_past_time_error');
      }
      if (profile.driver.licenseExpiry.toUtc().isBefore(depUtc)) {
        return _tr('error_license_expires_before_departure');
      }
      if (selectedVehicle.permitExpiry.toUtc().isBefore(depUtc)) {
        return _tr('error_permit_expires_before_departure');
      }
      return null;
    }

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
            final maxCapacity = selectedVehicle.seatCapacity;
            final validationError = validateSelection();
            final displayError = validationError ?? sheetError;

            Future<void> pickDate() async {
              final todayWall = EthiopianTime.todayEthiopianDate(now: _now());
              final firstDate =
                  DateTime(todayWall.year, todayWall.month, todayWall.day);
              final lastDate = firstDate.add(const Duration(days: 60));
              var initialDate = DateTime(
                selectedEthDate.year,
                selectedEthDate.month,
                selectedEthDate.day,
              );
              if (initialDate.isBefore(firstDate)) initialDate = firstDate;
              if (initialDate.isAfter(lastDate)) initialDate = lastDate;

              final picked = await showDatePicker(
                context: ctx,
                initialDate: initialDate,
                firstDate: firstDate,
                lastDate: lastDate,
              );
              if (picked != null && ctx.mounted) {
                setSheetState(() {
                  selectedEthDate =
                      DateTime.utc(picked.year, picked.month, picked.day);
                  sheetError = null;
                });
              }
            }

            Future<void> pickTime() async {
              final picked = await showTimePicker(
                context: ctx,
                initialTime: selectedEthTime,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(alwaysUse24HourFormat: true),
                  child: child!,
                ),
              );
              if (picked != null && ctx.mounted) {
                setSheetState(() {
                  selectedEthTime = picked;
                  sheetError = null;
                });
              }
            }

            return SafeArea(
              top: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.9,
                ),
                child: SingleChildScrollView(
                  key: const Key('announce_sheet_scroll'),
                  padding: EdgeInsets.fromLTRB(
                    18,
                    12,
                    18,
                    16 + MediaQuery.of(ctx).viewInsets.bottom,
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
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              _tr('announce_sheet_title'),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            icon: const Icon(Icons.close, size: 20),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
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
                                label:
                                    '${_tr('outbound_label')} (${corridor.outbound.totalWaiting})',
                                selected: isOutbound,
                                onTap: () => setSheetState(() {
                                  isOutbound = true;
                                  sheetError = null;
                                }),
                              ),
                            ),
                            Expanded(
                              child: _DirectionTab(
                                label:
                                    '${_tr('return_label')} (${corridor.returnDirection.totalWaiting})',
                                selected: !isOutbound,
                                onTap: () => setSheetState(() {
                                  isOutbound = false;
                                  sheetError = null;
                                }),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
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
                              eligibleVehicles.length == 1
                                  ? '${_tr('station_label')}: ${direction.originStationName} • ${selectedVehicle.plateNo} (${selectedVehicle.seatCapacity} ${_tr('seats_word')})'
                                  : '${_tr('station_label')}: ${direction.originStationName}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (eligibleVehicles.length > 1) ...[
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          key: const Key('announce_vehicle_dropdown'),
                          isExpanded: true,
                          initialValue: selectedVehicle.id,
                          decoration: InputDecoration(
                            labelText: _tr('vehicle_select_label'),
                          ),
                          items: eligibleVehicles
                              .map(
                                (v) => DropdownMenuItem<String>(
                                  value: v.id,
                                  child: Text(
                                    '${v.plateNo} · ${v.seatCapacity} ${_tr('seats_word')}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: isPublishing
                              ? null
                              : (vId) {
                                  if (vId == null) return;
                                  final next = eligibleVehicles.firstWhere(
                                    (v) => v.id == vId,
                                    orElse: () => selectedVehicle,
                                  );
                                  setSheetState(() {
                                    selectedVehicle = next;
                                    offeredSeats = next.seatCapacity;
                                    sheetError = null;
                                  });
                                },
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              _tr('departure_time_label'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _tr('ethiopian_time_label'),
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.primaryTeal,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: OutlinedButton.icon(
                              key: const Key('announce_date_picker_btn'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 48),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 10,
                                ),
                                backgroundColor: AppTheme.elevatedSurface,
                                foregroundColor: AppTheme.textPrimary,
                                side: const BorderSide(
                                  color: AppTheme.borderSlate,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: isPublishing ? null : pickDate,
                              icon: const Icon(
                                Icons.calendar_today_outlined,
                                size: 16,
                                color: AppTheme.accentLime,
                              ),
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  EthiopianTime.formatWallDate(selectedEthDate),
                                  maxLines: 1,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: OutlinedButton.icon(
                              key: const Key('announce_time_picker_btn'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 48),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 10,
                                ),
                                backgroundColor: AppTheme.elevatedSurface,
                                foregroundColor: AppTheme.textPrimary,
                                side: const BorderSide(
                                  color: AppTheme.borderSlate,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: isPublishing ? null : pickTime,
                              icon: const Icon(
                                Icons.schedule_rounded,
                                size: 16,
                                color: AppTheme.accentLime,
                              ),
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '${selectedEthTime.hour.toString().padLeft(2, '0')}:'
                                  '${selectedEthTime.minute.toString().padLeft(2, '0')}',
                                  maxLines: 1,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      KeyedSubtree(
                        key: const Key('announce_seats_dropdown'),
                        child: DropdownButtonFormField<int>(
                          key: ValueKey('seats_${selectedVehicle.id}'),
                          isExpanded: true,
                          initialValue: offeredSeats,
                          decoration: InputDecoration(
                            labelText: _tr('offered_seats_label'),
                          ),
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
                          onChanged: isPublishing
                              ? null
                              : (v) => setSheetState(
                                    () => offeredSeats = v ?? offeredSeats,
                                  ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.mintSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.mintBorder),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                _tr('official_mol_fare'),
                                style: const TextStyle(
                                  color: AppTheme.primaryTeal,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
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
                      if (displayError != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          displayError,
                          key: const Key('announce_sheet_error'),
                          style: const TextStyle(
                            color: AppTheme.dangerFg,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      ListenableBuilder(
                        listenable: Listenable.merge(<Listenable?>[
                          widget.languageController,
                          widget.isOfflineListenable,
                        ]),
                        builder: (context, _) {
                          final offlineNow = _isOffline;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (offlineNow) ...[
                                Text(
                                  _tr('action_disabled_offline'),
                                  style: const TextStyle(
                                    color: AppTheme.warningFg,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 8),
                              ],
                              PrimaryButton(
                                key: const Key('publish_trip_confirm_btn'),
                                label: _tr('publish_trip_btn'),
                                height: 48,
                                isLoading: isPublishing,
                                onPressed: offlineNow
                                    ? null
                                    : () async {
                                        if (_isOffline || isPublishing) return;
                                        final localError = validateSelection();
                                        if (localError != null) {
                                          setSheetState(() {
                                            sheetError = localError;
                                          });
                                          return;
                                        }
                                        final routeId = direction.routeId;
                                        if (routeId == null ||
                                            routeId.trim().isEmpty) {
                                          setSheetState(() {
                                            sheetError = _tr(
                                              'direction_unavailable_error',
                                            );
                                          });
                                          return;
                                        }
                                        setSheetState(() {
                                          isPublishing = true;
                                          sheetError = null;
                                        });
                                        try {
                                          final depUtc = chosenDepartureUtc();
                                          final created =
                                              await service.announceTrip(
                                            routeId: routeId,
                                            vehicleId: selectedVehicle.id,
                                            plannedDeparture: depUtc,
                                            offeredSeats: offeredSeats,
                                          );
                                          if (!ctx.mounted) return;
                                          Navigator.of(ctx).pop();
                                          widget.onTripPublished?.call(created);
                                          await _showTripPublishedDialog(
                                            created,
                                          );
                                          if (!mounted) return;
                                          await _loadDashboard();
                                        } on ApiException catch (e) {
                                          if (!ctx.mounted) return;
                                          setSheetState(() {
                                            isPublishing = false;
                                            sheetError =
                                                AppLocalizations.formatApiError(
                                              e,
                                              _tr,
                                            );
                                          });
                                        }
                                      },
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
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
              _tr('trip_published_live_body').replaceAll(
                '{id}',
                trip.id.length > 10 ? trip.id.substring(0, 10) : trip.id,
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              children: [
                StatusBadge(
                  label: _tr('channel_web_badge'),
                  tone: StatusTone.success,
                  showDot: false,
                ),
                StatusBadge(
                  label: _tr('channel_mobile_badge'),
                  tone: StatusTone.success,
                  showDot: false,
                ),
                const StatusBadge(
                  label: '✓ *842# USSD',
                  tone: StatusTone.success,
                  showDot: false,
                ),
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
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable?>[
        widget.languageController,
        widget.isOfflineListenable,
      ]),
      builder: (context, _) {
        final profile = _profile;
        final demand = _demand;
        final displayError = _errorMessage ??
            (widget.dashboardService == null && demand == null
                ? _tr('demand_unavailable_msg')
                : null);
        final corridors = demand?.corridors ?? const <CorridorDemand>[];
        final selectedCorridor =
            corridors.isNotEmpty && _selectedCorridorIndex < corridors.length
                ? corridors[_selectedCorridorIndex]
                : null;
        final isSavedData = _isShowingSavedData;
        final isOffline = _isOffline;
        final actionsDisabled = isOffline || isSavedData;
        final disableReason = isOffline
            ? _tr('action_disabled_offline')
            : (isSavedData ? _tr('action_disabled_saved_data') : null);

        return RefreshIndicator(
          onRefresh: _loadDashboard,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (_isLoading) const LinearProgressIndicator(minHeight: 2),
              if (isSavedData) ...[
                SavedDataNotice(
                  key: const Key('demand_saved_data_notice'),
                  cachedAt: _savedCachedAt,
                  languageController: widget.languageController,
                  onRefresh: _loadDashboard,
                  isLoading: _isLoading,
                ),
                const SizedBox(height: 12),
              ],
              if (displayError != null) ...[
            Card(
              color: AppTheme.warningBg,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  displayError,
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
                    child: _CorridorChip(
                      label: entry.value.label,
                      selected: selected,
                      onTap: () => setState(() => _selectedCorridorIndex = entry.key),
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
          else if (!_isLoading && demand == null && displayError != null)
            Card(
              key: const Key('demand_error_card'),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Icon(Icons.cloud_off_outlined, color: AppTheme.warningFg, size: 28),
                    const SizedBox(height: 8),
                    Text(
                      displayError,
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
            SizedBox(
              width: double.infinity,
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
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
                    seatCapacity: _profile?.primaryVehicle?.seatCapacity ?? 0,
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
                    seatCapacity: _profile?.primaryVehicle?.seatCapacity ?? 0,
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
            onPressed: selectedCorridor == null || actionsDisabled
                ? null
                : () => _openAnnounceSheet(selectedCorridor),
          ),
          if (disableReason != null) ...[
            const SizedBox(height: 6),
            Row(
              key: const Key('announce_disabled_reason'),
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 14,
                  color: AppTheme.warningFg,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    disableReason,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.warningFg,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
      },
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
    final stationName = profile.stationName.trim();
    final subtitle = stationName.isEmpty ? plate : '$plate • $stationName';
    final badge = StatusBadge(
      label: profile.canAnnounceTrip
          ? _tr('can_announce_trips')
          : _tr('flagged_status'),
      tone: profile.canAnnounceTrip ? StatusTone.success : StatusTone.danger,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Large text or a narrow page leaves no room beside the name.
            final textScale = MediaQuery.textScalerOf(context).scale(12) / 12;
            final badgeBesideName = constraints.maxWidth / textScale >= 350;
            final identity = Row(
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
                        subtitle,
                        style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                      ),
                    ],
                  ),
                ),
                if (badgeBesideName) ...[
                  const SizedBox(width: 8),
                  badge,
                ],
              ],
            );
            if (badgeBesideName) return identity;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                identity,
                const SizedBox(height: 10),
                badge,
              ],
            );
          },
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
    final capacity = _profile?.primaryVehicle?.seatCapacity;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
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
                    label: corridor.totalWaiting >= 20
                        ? _tr('high_demand')
                        : _tr('moderate_demand'),
                    tone: corridor.totalWaiting >= 20
                        ? StatusTone.info
                        : StatusTone.neutral,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (peakSlot != null && peakSlot.label.trim().isNotEmpty)
                            ? peakSlot.label
                            : '—',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                      Text(
                        corridor.outbound.origin,
                        style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                      ),
                    ],
                  ),
                ),
                if (capacity != null && capacity > 0) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      '$capacity ${_tr('seats_word')}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                    ),
                  ),
                ],
                const SizedBox(width: 8),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${corridor.officialFareEtb.toStringAsFixed(0)} ETB',
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: AppTheme.primaryTeal,
                        ),
                      ),
                      Text(
                        corridor.outbound.destination,
                        textAlign: TextAlign.end,
                        style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                      ),
                    ],
                  ),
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
  final int seatCapacity;

  const _DirectionDemandCard({
    required this.badgeLabel,
    required this.isOutbound,
    required this.waitingLabel,
    required this.reservedLabel,
    required this.openLabel,
    required this.direction,
    required this.seatCapacity,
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
                Flexible(
                  child: Text(
                    waitingLabel,
                    style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                  ),
                ),
              ],
            ),
            if (seatCapacity > 0) ...[
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: (direction.totalWaiting / seatCapacity).clamp(0.0, 1.0),
                  minHeight: 5,
                  backgroundColor: AppTheme.elevatedSurface,
                  valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                ),
              ),
            ],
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
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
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

class _CorridorChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CorridorChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(999);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppTheme.accentLime : AppTheme.surfaceWhite,
        shape: RoundedRectangleBorder(
          borderRadius: borderRadius,
          side: BorderSide(
            color: selected ? AppTheme.accentLime : AppTheme.borderSlate,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: RoundedRectangleBorder(borderRadius: borderRadius),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? AppTheme.onAccent : AppTheme.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
