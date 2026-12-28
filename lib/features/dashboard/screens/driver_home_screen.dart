import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ethiopian_time.dart';
import '../../../core/utils/time_window.dart';
import '../../../shared/live_refresh.dart';
import '../../../shared/widgets/seat_fare.dart';
import '../../../shared/widgets/highland.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/saved_data_notice.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../trips/models/trip_model.dart';
import '../models/queue_request.dart';
import '../services/dashboard_service.dart';
import '../widgets/busy_hills.dart';
import '../widgets/demand_queue.dart';
import '../widgets/demand_scene.dart';
import '../widgets/queue_request_sheet.dart';
import '../widgets/queue_requests_card.dart';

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

  /// Triggers opening the announce trip sheet from the shell bottom bar.
  final Listenable? announceSignal;

  /// Day and route to show, set when the driver opens a busy-route alert.
  final ValueListenable<DemandFocus?>? focusListenable;

  /// Current shell offline state and reactive updates.
  final bool isOffline;
  final ValueListenable<bool>? isOfflineListenable;
  final ValueListenable<bool>? isServerUnreachableListenable;

  /// Shell foreground/resume tick and whether this tab is currently visible.
  final ValueListenable<int>? liveTick;
  final bool isActiveTab;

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
    this.announceSignal,
    this.focusListenable,
    this.isOffline = false,
    this.isOfflineListenable,
    this.isServerUnreachableListenable,
    this.liveTick,
    this.isActiveTab = true,
  });

  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

/// A day (Ethiopian calendar date) and route to open on the Demand page.
class DemandFocus {
  final DateTime day;
  final String origin;
  final String destination;

  const DemandFocus({
    required this.day,
    required this.origin,
    required this.destination,
  });
}

class _DriverHomeScreenState extends State<DriverHomeScreen>
    with LiveRefreshMixin<DriverHomeScreen> {
  DriverComplianceProfile? _profile;
  DemandResponse? _demand;
  DemandResponse? _returnDemand;
  int _selectedCorridorIndex = 0;
  late DateTime _selectedDate;
  late DateTime _returnDate;

  /// Return day being loaded; the page keeps the old day until it arrives.
  DateTime? _pendingReturnDate;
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

  DateTime _now() => widget.clock?.call() ?? DateTime.now();

  bool get _isOffline => widget.isOfflineListenable?.value ?? widget.isOffline;

  bool get _isShowingSavedData =>
      (_demand?.isFromCache ?? false) ||
      (_returnDemand?.isFromCache ?? false) ||
      (_demand == null && (_profile?.isFromCache ?? false));

  DateTime? get _savedCachedAt {
    if (_demand?.isFromCache ?? false) return _demand?.cachedAt;
    if (_returnDemand?.isFromCache ?? false) return _returnDemand?.cachedAt;
    if (_demand == null && (_profile?.isFromCache ?? false)) {
      return _profile?.cachedAt;
    }
    return null;
  }

  int _lastRefreshSignal = 0;
  int _loadToken = 0;
  int _routeSelectionToken = 0;
  bool _isAnnounceSheetOpen = false;

  /// Null until loaded, and on servers without queue requests.
  List<QueueRequest>? _queueRequests;
  String? _cancellingQueueRequestId;
  int _queueLoadToken = 0;

  @override
  void initState() {
    super.initState();
    _selectedDate = _now();
    _returnDate = _selectedDate;
    _lastRefreshSignal = widget.refreshSignal;
    _profile = widget.initialProfile;
    _demand = widget.initialDemand;
    if (widget.initialDemand != null && !widget.initialDemand!.isFromCache) {
      _liveLoadedAt = _now();
    }
    widget.isServerUnreachableListenable
        ?.addListener(_onServerReachabilityChanged);
    if ((widget.isServerUnreachableListenable?.value ?? false) &&
        _liveLoadedAt != null &&
        !_isShowingSavedData) {
      _staleDueToUnreachable = true;
    }
    widget.announceSignal?.addListener(_onAnnounceSignal);
    widget.focusListenable?.addListener(_onFocusRequested);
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
    final targetDay = DateTime(target.year, target.month, target.day);
    final returnDay =
        DateTime(_returnDate.year, _returnDate.month, _returnDate.day);
    setState(() {
      _selectedDate = target;
      if (returnDay.isBefore(targetDay)) {
        _returnDate = target;
      }
      // Never leave the previous day's numbers visible while loading a new day.
      _demand = null;
      _returnDemand = null;
      _selectedCorridorIndex = 0;
      _errorMessage = null;
    });
    await _loadDashboard();
  }

  Future<void> _pickDemandDate() async {
    final now = _now();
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

  Future<void> _selectReturnDemandDate(DateTime target) async {
    final selectedDay =
        DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);
    final targetDay = DateTime(target.year, target.month, target.day);
    final clamped = targetDay.isBefore(selectedDay) ? _selectedDate : target;
    if (_isSameCalendarDay(clamped, _pendingReturnDate ?? _returnDate)) return;

    if (_isSameCalendarDay(clamped, _selectedDate)) {
      _loadToken++;
      setState(() {
        _returnDate = clamped;
        _pendingReturnDate = null;
        _returnDemand = null;
        _isLoading = false;
        _errorMessage = null;
      });
      if (_demand == null && widget.dashboardService != null) {
        await _loadDashboard();
      }
      return;
    }

    await _loadReturnDemand(clamped);
  }

  Future<void> _pickReturnDemandDate() async {
    final firstDate = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
    );
    final lastDate = firstDate.add(const Duration(days: 60));
    var initialDate = DateTime(
      _returnDate.year,
      _returnDate.month,
      _returnDate.day,
    );
    if (initialDate.isBefore(firstDate)) initialDate = firstDate;
    if (initialDate.isAfter(lastDate)) initialDate = lastDate;

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked != null && mounted) {
      await _selectReturnDemandDate(picked);
    }
  }

  @override
  void didUpdateWidget(covariant DriverHomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isServerUnreachableListenable !=
        widget.isServerUnreachableListenable) {
      oldWidget.isServerUnreachableListenable
          ?.removeListener(_onServerReachabilityChanged);
      widget.isServerUnreachableListenable
          ?.addListener(_onServerReachabilityChanged);
      if ((widget.isServerUnreachableListenable?.value ?? false) &&
          _liveLoadedAt != null &&
          !_isShowingSavedData) {
        _staleDueToUnreachable = true;
      }
    }
    if (oldWidget.announceSignal != widget.announceSignal) {
      oldWidget.announceSignal?.removeListener(_onAnnounceSignal);
      widget.announceSignal?.addListener(_onAnnounceSignal);
    }
    if (oldWidget.focusListenable != widget.focusListenable) {
      oldWidget.focusListenable?.removeListener(_onFocusRequested);
      widget.focusListenable?.addListener(_onFocusRequested);
    }
    if (widget.refreshSignal != _lastRefreshSignal) {
      _lastRefreshSignal = widget.refreshSignal;
      if (widget.dashboardService != null) {
        _loadDashboard();
      }
    }
  }

  void _onServerReachabilityChanged() {
    if (!mounted) return;
    if ((widget.isServerUnreachableListenable?.value ?? false) &&
        _liveLoadedAt != null &&
        !_isShowingSavedData) {
      setState(() => _staleDueToUnreachable = true);
    }
  }

  @override
  void dispose() {
    widget.isServerUnreachableListenable
        ?.removeListener(_onServerReachabilityChanged);
    widget.announceSignal?.removeListener(_onAnnounceSignal);
    widget.focusListenable?.removeListener(_onFocusRequested);
    super.dispose();
  }

  Future<void> _onFocusRequested() async {
    final focus = widget.focusListenable?.value;
    if (focus == null || !mounted) return;
    setState(() {
      _selectedDate = focus.day;
      _returnDate = focus.day;
      _demand = null;
      _returnDemand = null;
      _selectedCorridorIndex = 0;
      _errorMessage = null;
    });
    await _loadDashboard();
    final demand = _demand;
    if (!mounted || demand == null || widget.focusListenable?.value != focus) {
      return;
    }
    final index = demand.corridors.indexWhere(
      (c) => <DirectionDemand>[c.outbound, c.returnDirection].any(
        (d) => d.origin == focus.origin && d.destination == focus.destination,
      ),
    );
    if (index > 0) setState(() => _selectedCorridorIndex = index);
  }

  void _onAnnounceSignal() {
    if (!mounted || _isAnnounceSheetOpen) return;
    final corridors = _demand?.corridors ?? const <CorridorDemand>[];
    final selectedCorridor =
        corridors.isNotEmpty && _selectedCorridorIndex < corridors.length
            ? corridors[_selectedCorridorIndex]
            : null;
    final disableReason = _isOffline
        ? _tr('action_disabled_offline')
        : (_isShowingSavedData ? _tr('action_disabled_saved_data') : null);
    if (selectedCorridor == null || disableReason != null) {
      final message = disableReason ?? _tr('demand_unavailable_msg');
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(message),
          ),
        );
      return;
    }
    _openAnnounceSheet(selectedCorridor);
  }

  String? _selectedCorridorKey() {
    final corridors = _demand?.corridors;
    if (corridors == null ||
        _selectedCorridorIndex < 0 ||
        _selectedCorridorIndex >= corridors.length) {
      return null;
    }
    return corridors[_selectedCorridorIndex].corridorKey;
  }

  int _resolveCorridorIndex(
    List<CorridorDemand> corridors,
    String? previousKey,
  ) {
    if (corridors.isEmpty) return 0;
    if (previousKey != null) {
      final matched = corridors.indexWhere((c) => c.corridorKey == previousKey);
      if (matched >= 0) return matched;
      return 0;
    }
    return _selectedCorridorIndex < corridors.length
        ? _selectedCorridorIndex
        : 0;
  }

  Future<void> _loadDashboard() async {
    final service = widget.dashboardService;
    if (service == null || !mounted) return;
    final token = ++_loadToken;
    final requestedDate = _formatApiDate(_selectedDate);
    final sameReturnDay = _isSameCalendarDay(_selectedDate, _returnDate);
    final requestedReturnDate = _formatApiDate(_returnDate);
    setState(() {
      _pendingReturnDate = null;
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final profile = await service.fetchComplianceProfile();
      if (!mounted || token != _loadToken) return;
      final demand = await service.fetchDemand(date: requestedDate);
      if (!mounted || token != _loadToken) return;
      DemandResponse? returnDemand;
      if (!sameReturnDay) {
        returnDemand = await service.fetchDemand(date: requestedReturnDate);
        if (!mounted || token != _loadToken) return;
      }
      final previousKey = _selectedCorridorKey();
      setState(() {
        _profile = profile;
        _demand = demand;
        _returnDemand = sameReturnDay ? null : returnDemand;
        _selectedCorridorIndex = _resolveCorridorIndex(
          demand.corridors,
          previousKey,
        );
        if (!demand.isFromCache &&
            (sameReturnDay || !(returnDemand?.isFromCache ?? false))) {
          _liveLoadedAt = _now();
          _staleDueToUnreachable = false;
        }
      });
      if (!demand.isFromCache) await _loadQueueRequests();
    } on ApiException catch (e) {
      if (!mounted || token != _loadToken) return;
      setState(() {
        _errorMessage = AppLocalizations.formatApiError(e, _tr);
        if (_demand != null && _demand!.date != requestedDate) {
          _demand = null;
          _selectedCorridorIndex = 0;
        }
        if (sameReturnDay ||
            (_returnDemand != null && _returnDemand!.date != requestedReturnDate)) {
          _returnDemand = null;
        }
        // Without its numbers the other day would read as nobody waiting.
        if (_returnDemand == null) _returnDate = _selectedDate;
      });
    } finally {
      if (mounted && token == _loadToken) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Future<void> refreshSilently() async {
    final service = widget.dashboardService;
    if (service == null || !mounted) return;
    final token = _loadToken;
    final routeToken = _routeSelectionToken;
    final requestedDate = _formatApiDate(_selectedDate);
    final sameReturnDay = _isSameCalendarDay(_selectedDate, _returnDate);
    final requestedReturnDate = _formatApiDate(_returnDate);

    try {
      final demand = await service.fetchDemand(date: requestedDate);
      if (!mounted ||
          token != _loadToken ||
          routeToken != _routeSelectionToken) {
        return;
      }
      final hasLiveDemand = _demand != null && !_demand!.isFromCache;
      if (demand.isFromCache && hasLiveDemand) return;

      DemandResponse? returnDemand;
      if (!sameReturnDay) {
        returnDemand = await service.fetchDemand(date: requestedReturnDate);
        if (!mounted ||
            token != _loadToken ||
            routeToken != _routeSelectionToken) {
          return;
        }
        final hasLiveReturn =
            _returnDemand != null && !_returnDemand!.isFromCache;
        if (returnDemand.isFromCache && hasLiveReturn) return;
      }

      final previousKey = _selectedCorridorKey();
      setState(() {
        _demand = demand;
        _returnDemand = sameReturnDay ? null : returnDemand;
        _selectedCorridorIndex = _resolveCorridorIndex(
          demand.corridors,
          previousKey,
        );
        if (!demand.isFromCache &&
            (sameReturnDay || !(returnDemand?.isFromCache ?? false))) {
          _liveLoadedAt = _now();
          _staleDueToUnreachable = false;
        }
      });
      if (!demand.isFromCache) await _loadQueueRequests();
    } catch (_) {
      // Silent refresh preserves existing screen state without showing errors.
    }
  }

  Future<void> _loadReturnDemand(DateTime day) async {
    final service = widget.dashboardService;
    if (service == null || !mounted) return;
    if (_profile == null || _demand == null) {
      setState(() {
        _returnDate = day;
        _returnDemand = null;
      });
      return _loadDashboard();
    }
    final token = ++_loadToken;
    final requestedReturnDate = _formatApiDate(day);
    setState(() {
      _pendingReturnDate = day;
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final returnDemand = await service.fetchDemand(date: requestedReturnDate);
      if (!mounted || token != _loadToken) return;
      setState(() {
        _returnDate = day;
        _returnDemand = returnDemand;
        if (!returnDemand.isFromCache && !(_demand?.isFromCache ?? false)) {
          _liveLoadedAt = _now();
          _staleDueToUnreachable = false;
        }
      });
    } on ApiException catch (e) {
      if (!mounted || token != _loadToken) return;
      setState(() {
        _errorMessage = AppLocalizations.formatApiError(e, _tr);
      });
    } finally {
      if (mounted && token == _loadToken) {
        setState(() {
          _isLoading = false;
          _pendingReturnDate = null;
        });
      }
    }
  }

  String _formatClock(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  DirectionDemand _resolveReturnDirection(CorridorDemand corridor) {
    if (_isSameCalendarDay(_selectedDate, _returnDate)) {
      return corridor.returnDirection;
    }
    final returnCorridors = _returnDemand?.corridors;
    if (returnCorridors != null) {
      for (final c in returnCorridors) {
        if (c.corridorKey == corridor.corridorKey) {
          return c.returnDirection;
        }
      }
    }
    return DirectionDemand(
      routeId: corridor.returnDirection.routeId,
      origin: corridor.returnDirection.origin,
      originStationName: corridor.returnDirection.originStationName,
      destination: corridor.returnDirection.destination,
      destinationStationName: corridor.returnDirection.destinationStationName,
      officialFareEtb: corridor.returnDirection.officialFareEtb,
      reservedSeats: 0,
      requestedSeats: 0,
      totalWaiting: 0,
      timeWindows: const <DemandTimeSlot>[],
    );
  }

  String _formatDemandDayChip(DateTime date) {
    final now = _now();
    final tomorrow = now.add(const Duration(days: 1));
    if (_isSameCalendarDay(date, now)) return _tr('today_word');
    if (_isSameCalendarDay(date, tomorrow)) return _tr('tomorrow_word');
    return EthiopianTime.formatShortDate(
      EthiopianTime.fromEthiopianWall(date.year, date.month, date.day, 12, 0),
      now: now,
      lang: _lang,
    );
  }

  /// Vehicles this driver may take on a trip now; otherwise says why not.
  List<DriverVehicleSummary>? _eligibleVehiclesOrExplain() {
    final profile = _profile;
    if (profile != null && !profile.canAnnounceTrip) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.dangerFg,
          content: Text(
            profile.localizedComplianceMessages(_tr).isNotEmpty
                ? profile.localizedComplianceMessages(_tr).first
                : _tr('compliance_blocked'),
          ),
        ),
      );
      return null;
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
      return null;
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
      return null;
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
      return null;
    }

    return eligibleVehicles;
  }

  /// Coming requests, soonest first; cancelled ones need no attention.
  List<QueueRequest> get _comingQueueRequests {
    final now = _now().toUtc();
    return [
      for (final r in _queueRequests ?? const <QueueRequest>[])
        if (r.status != QueueRequestStatus.cancelled &&
            r.plannedDeparture.toUtc().isAfter(now))
          r,
    ]..sort((a, b) => a.plannedDeparture.compareTo(b.plannedDeparture));
  }

  bool _hasAskedForQueue(DirectionDemand direction, DateTime day) =>
      _comingQueueRequests.any(
        (r) =>
            r.status == QueueRequestStatus.pending &&
            r.routeId == direction.routeId &&
            EthiopianTime.formatDate(r.plannedDeparture) == _formatApiDate(day),
      );

  /// Null when the server has no queue requests, or the queue's day is over.
  VoidCallback? _takeQueueAction(DirectionDemand direction, DateTime day) {
    final today = EthiopianTime.todayEthiopianDate(now: _now());
    if (_queueRequests == null ||
        (direction.routeId?.trim().isEmpty ?? true) ||
        DateTime.utc(day.year, day.month, day.day).isBefore(today)) {
      return null;
    }
    return () => _openQueueSheet(direction, day);
  }

  Future<void> _openQueueSheet(DirectionDemand direction, DateTime day) async {
    if (_isOffline || _isShowingSavedData || _isAnnounceSheetOpen) return;
    final vehicles = _eligibleVehiclesOrExplain();
    final service = widget.dashboardService;
    final profile = _profile;
    final routeId = direction.routeId;
    if (vehicles == null ||
        service == null ||
        profile == null ||
        routeId == null) {
      return;
    }

    _isAnnounceSheetOpen = true;
    try {
      final sent = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppTheme.canvasBg,
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => QueueRequestSheet(
          direction: direction,
          day: day,
          dayLabel: _formatDemandDayChip(day),
          vehicles: vehicles,
          licenseExpiry: profile.driver.licenseExpiry,
          now: _now,
          lang: _lang,
          tr: _tr,
          isOfflineListenable: widget.isOfflineListenable,
          onSubmit: (vehicleId, departure) => service.requestQueue(
            routeId: routeId,
            vehicleId: vehicleId,
            plannedDeparture: departure,
          ),
        ),
      );
      if (!mounted) return;
      if (sent == true) _showMessage(_tr('queue_sent'));
      // Also after closing early: the request may have been saved by then.
      await _loadQueueRequests();
    } finally {
      _isAnnounceSheetOpen = false;
    }
  }

  Future<void> _cancelQueueRequest(QueueRequest request) async {
    final service = widget.dashboardService;
    if (service == null || _isOffline || _cancellingQueueRequestId != null) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_tr('queue_cancel_confirm')),
        content: Text(
          '${request.origin} → ${request.destination} · '
          '${EthiopianTime.formatDeparture(request.plannedDeparture, now: _now(), lang: _lang)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(_tr('queue_keep_btn')),
          ),
          TextButton(
            key: const Key('queue_cancel_confirm_btn'),
            style: TextButton.styleFrom(foregroundColor: AppTheme.dangerFg),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(_tr('queue_cancel_btn')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _cancellingQueueRequestId = request.id);
    try {
      await service.cancelQueueRequest(request.id);
    } on ApiException catch (e) {
      if (mounted) _showMessage(AppLocalizations.formatApiError(e, _tr));
    } finally {
      if (mounted) setState(() => _cancellingQueueRequestId = null);
    }
    await _loadQueueRequests();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(behavior: SnackBarBehavior.floating, content: Text(message)),
      );
  }

  /// Keeps the last known list on failure: demand stays usable without it.
  Future<void> _loadQueueRequests() async {
    final service = widget.dashboardService;
    if (service == null || !mounted) return;
    final token = ++_queueLoadToken;
    try {
      final requests = await service.fetchQueueRequests();
      if (!mounted || token != _queueLoadToken) return;
      setState(() => _queueRequests = requests);
    } on ApiException {
      // The next refresh tries again.
    }
  }

  Future<void> _openAnnounceSheet(CorridorDemand corridor) async {
    if (_isOffline || _isShowingSavedData) return;
    final eligibleVehicles = _eligibleVehiclesOrExplain();
    final service = widget.dashboardService;
    final profile = _profile;
    if (eligibleVehicles == null || service == null || profile == null) return;

    var isOutbound = true;
    var selectedVehicle = eligibleVehicles.first;
    var offeredSeats = selectedVehicle.seatCapacity;
    final defaultDepUtc = EthiopianTime.defaultAnnounceDeparture(now: _now());
    final defaultWall = EthiopianTime.toEthiopianWall(defaultDepUtc);
    var selectedEthDate =
        DateTime.utc(defaultWall.year, defaultWall.month, defaultWall.day);
    var selectedEthTime =
        TimeOfDay(hour: defaultWall.hour, minute: defaultWall.minute);

    final initialReturnUtc = _defaultReturnDepartureUtc(
      defaultDepUtc,
      corridor.estimatedDurationMinutes,
    );
    final initialReturnWall = EthiopianTime.toEthiopianWall(initialReturnUtc);
    var selectedReturnEthDate = DateTime.utc(
      initialReturnWall.year,
      initialReturnWall.month,
      initialReturnWall.day,
    );
    var selectedReturnEthTime = TimeOfDay(
      hour: initialReturnWall.hour,
      minute: initialReturnWall.minute,
    );
    var returnEditedByDriver = false;
    // The driver may not know the return yet, so it is only sent when added.
    var addReturn = false;

    var isPublishing = false;
    String? sheetError;

    DateTime chosenDepartureUtc() => EthiopianTime.fromEthiopianWall(
          selectedEthDate.year,
          selectedEthDate.month,
          selectedEthDate.day,
          selectedEthTime.hour,
          selectedEthTime.minute,
        );

    DateTime chosenReturnDepartureUtc() => EthiopianTime.fromEthiopianWall(
          selectedReturnEthDate.year,
          selectedReturnEthDate.month,
          selectedReturnEthDate.day,
          selectedReturnEthTime.hour,
          selectedReturnEthTime.minute,
        );

    void applyDefaultReturnFromGoing() {
      if (returnEditedByDriver) return;
      final defaultRetUtc = _defaultReturnDepartureUtc(
        chosenDepartureUtc(),
        corridor.estimatedDurationMinutes,
      );
      final retWall = EthiopianTime.toEthiopianWall(defaultRetUtc);
      selectedReturnEthDate =
          DateTime.utc(retWall.year, retWall.month, retWall.day);
      selectedReturnEthTime =
          TimeOfDay(hour: retWall.hour, minute: retWall.minute);
    }

    String? validateSelection() {
      final goingUtc = chosenDepartureUtc();
      final returnUtc = chosenReturnDepartureUtc();
      if (!goingUtc.isAfter(_now().toUtc())) {
        return _tr('announce_past_time_error');
      }
      final latestUtc = addReturn ? returnUtc : goingUtc;
      final durationMinutes = corridor.estimatedDurationMinutes;
      if (addReturn && durationMinutes != null) {
        final arrivalUtc = goingUtc.add(Duration(minutes: durationMinutes));
        if (returnUtc.isBefore(arrivalUtc) || !returnUtc.isAfter(goingUtc)) {
          final arrivalLabel = EthiopianTime.formatDeparture(
            arrivalUtc,
            now: _now(),
            lang: _lang,
          );
          return _tr('return_after_arrival').replaceAll('{time}', arrivalLabel);
        }
      } else if (addReturn) {
        if (!returnUtc.isAfter(goingUtc)) {
          return _tr('error_return_too_early');
        }
      }
      final licenseExpiryUtc = profile.driver.licenseExpiry.toUtc();
      if (licenseExpiryUtc.isBefore(goingUtc) ||
          licenseExpiryUtc.isBefore(latestUtc)) {
        return _tr('error_license_expires_before_departure');
      }
      final permitExpiryUtc = selectedVehicle.permitExpiry.toUtc();
      if (permitExpiryUtc.isBefore(goingUtc) ||
          permitExpiryUtc.isBefore(latestUtc)) {
        return _tr('error_permit_expires_before_departure');
      }
      return null;
    }

    _isAnnounceSheetOpen = true;
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppTheme.canvasBg,
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (ctx) {
          return StatefulBuilder(
            builder: (ctx, setSheetState) {
              final goingDirection =
                  isOutbound ? corridor.outbound : corridor.returnDirection;
              final returnDirection =
                  isOutbound ? corridor.returnDirection : corridor.outbound;
              final canAddReturn =
                  returnDirection.routeId?.trim().isNotEmpty ?? false;
              if (!canAddReturn) addReturn = false;
              // The day shown for this direction on the Demand page.
              final returnWaiting = isOutbound
                  ? _resolveReturnDirection(corridor).totalWaiting
                  : corridor.outbound.totalWaiting;
              final returnWaitingDay =
                  _formatDemandDayChip(isOutbound ? _returnDate : _selectedDate);
              final maxCapacity = selectedVehicle.seatCapacity;
              final validationError = validateSelection();
              final displayError = validationError ?? sheetError;
              final durationMinutes = corridor.estimatedDurationMinutes;
              final estimatedArrivalUtc = durationMinutes != null
                  ? chosenDepartureUtc().add(Duration(minutes: durationMinutes))
                  : null;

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
                    applyDefaultReturnFromGoing();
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
                    applyDefaultReturnFromGoing();
                    sheetError = null;
                  });
                }
              }

              Future<void> pickReturnDate() async {
                final firstDate = DateTime(
                  selectedEthDate.year,
                  selectedEthDate.month,
                  selectedEthDate.day,
                );
                final lastDate = firstDate.add(const Duration(days: 60));
                var initialDate = DateTime(
                  selectedReturnEthDate.year,
                  selectedReturnEthDate.month,
                  selectedReturnEthDate.day,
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
                    returnEditedByDriver = true;
                    selectedReturnEthDate =
                        DateTime.utc(picked.year, picked.month, picked.day);
                    sheetError = null;
                  });
                }
              }

              Future<void> pickReturnTime() async {
                final picked = await showTimePicker(
                  context: ctx,
                  initialTime: selectedReturnEthTime,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(alwaysUse24HourFormat: true),
                    child: child!,
                  ),
                );
                if (picked != null && ctx.mounted) {
                  setSheetState(() {
                    returnEditedByDriver = true;
                    selectedReturnEthTime = picked;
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
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const TibebBand(height: 14),
                      Flexible(
                        child: SingleChildScrollView(
                          key: const Key('announce_sheet_scroll'),
                          padding: EdgeInsets.fromLTRB(
                            20,
                            12,
                            20,
                            20 + MediaQuery.of(ctx).viewInsets.bottom,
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
                                    color: AppTheme.sandLine,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      _tr('announce_sheet_title'),
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.brandTeal,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: () => Navigator.of(ctx).pop(),
                                    icon: const Icon(Icons.close, size: 20),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              // Starting direction toggle (return trip is always the reverse)
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: AppTheme.sand,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: _DirectionTab(
                                        label:
                                            _tr('starting_from').replaceAll('{city}', corridor.outbound.origin),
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
                                            _tr('starting_from').replaceAll('{city}', corridor.returnDirection.origin),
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
                              if (eligibleVehicles.length > 1) ...[
                                const SizedBox(height: 12),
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
                              const SizedBox(height: 12),
                              // Going trip group
                              _TripGroupCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      _tr('going_trip_title'),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.brandTeal,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${goingDirection.origin} → ${goingDirection.destination}',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      eligibleVehicles.length == 1
                                          ? '${_tr('station_label')}: ${goingDirection.originStationName} • ${selectedVehicle.plateNo} (${selectedVehicle.seatCapacity} ${_tr('seats_word')})'
                                          : '${_tr('station_label')}: ${goingDirection.originStationName}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textMuted,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            _tr('departure_time_label'),
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppTheme.textSecondary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            _tr('ethiopian_time_label'),
                                            textAlign: TextAlign.end,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppTheme.coralText,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Expanded(
                                          flex: 3,
                                          child: _SheetDateTimeButton(
                                            key: const Key(
                                              'announce_date_picker_btn',
                                            ),
                                            icon: Icons.calendar_today_outlined,
                                            label: EthiopianTime.formatWallDate(
                                              selectedEthDate,
                                            ),
                                            onPressed:
                                                isPublishing ? null : pickDate,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          flex: 2,
                                          child: _SheetDateTimeButton(
                                            key: const Key(
                                              'announce_time_picker_btn',
                                            ),
                                            icon: Icons.schedule_rounded,
                                            label: _formatClock(selectedEthTime),
                                            onPressed:
                                                isPublishing ? null : pickTime,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (estimatedArrivalUtc != null) ...[
                                      const SizedBox(height: 8),
                                      Text(
                                        _tr('arrives_about').replaceAll(
                                          '{time}',
                                          EthiopianTime.formatDeparture(
                                            estimatedArrivalUtc,
                                            now: _now(),
                                            lang: _lang,
                                          ),
                                        ),
                                        key: const Key('announce_arrives_about'),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              // Return trip group
                              _TripGroupCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Material(
                                      type: MaterialType.transparency,
                                      child: SwitchListTile(
                                        key: const Key('announce_add_return'),
                                        contentPadding: EdgeInsets.zero,
                                        value: addReturn,
                                        activeThumbColor: Colors.white,
                                        activeTrackColor: AppTheme.brandTeal,
                                        inactiveThumbColor: AppTheme.textMuted,
                                        inactiveTrackColor: Colors.white,
                                        trackOutlineColor: const WidgetStatePropertyAll(
                                          AppTheme.textMuted,
                                        ),
                                        onChanged: isPublishing || !canAddReturn
                                            ? null
                                            : (on) => setSheetState(() {
                                                  addReturn = on;
                                                  sheetError = null;
                                                }),
                                        title: Text(
                                          _tr('add_return_trip'),
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.textPrimary,
                                          ),
                                        ),
                                        subtitle: Text(
                                          !canAddReturn
                                              ? _tr('error_return_route_not_found')
                                              : returnWaiting > 0
                                                  ? _tr('return_waiting_hint')
                                                      .replaceAll('{count}', '$returnWaiting')
                                                      .replaceAll('{city}', returnDirection.origin)
                                                      .replaceAll('{day}', returnWaitingDay)
                                                  : _tr('return_optional_hint'),
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: returnWaiting > 0
                                                ? FontWeight.w600
                                                : FontWeight.w400,
                                            color: returnWaiting > 0
                                                ? AppTheme.coralText
                                                : AppTheme.textMuted,
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (addReturn) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      '${returnDirection.origin} → ${returnDirection.destination}',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${_tr('station_label')}: ${returnDirection.originStationName}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textMuted,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Expanded(
                                          flex: 3,
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              Text(
                                                _tr('return_date_label'),
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppTheme.textSecondary,
                                                ),
                                              ),
                                              const SizedBox(height: 6),
                                              _SheetDateTimeButton(
                                                key: const Key(
                                                  'announce_return_date',
                                                ),
                                                icon: Icons
                                                    .calendar_today_outlined,
                                                label: EthiopianTime
                                                    .formatWallDate(
                                                  selectedReturnEthDate,
                                                ),
                                                onPressed: isPublishing
                                                    ? null
                                                    : pickReturnDate,
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          flex: 2,
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              Text(
                                                _tr('return_time_label'),
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppTheme.textSecondary,
                                                ),
                                              ),
                                              const SizedBox(height: 6),
                                              _SheetDateTimeButton(
                                                key: const Key(
                                                  'announce_return_time',
                                                ),
                                                icon: Icons.schedule_rounded,
                                                label: _formatClock(
                                                  selectedReturnEthTime,
                                                ),
                                                onPressed: isPublishing
                                                    ? null
                                                    : pickReturnTime,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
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
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.mintSurface,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: AppTheme.mintBorder),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${_tr('official_mol_fare')} · ${_tr('per_seat')}',
                                        style: const TextStyle(
                                          color: AppTheme.primaryTeal,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${goingDirection.officialFareEtb.toStringAsFixed(2)} ETB',
                                      style: const TextStyle(
                                        color: AppTheme.primaryTeal,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 17,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (displayError != null) ...[
                                const SizedBox(height: 10),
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
                              const SizedBox(height: 14),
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
                                                final goingRouteId = goingDirection.routeId;
                                                if (goingRouteId == null ||
                                                    goingRouteId.trim().isEmpty) {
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
                                                  final retUtc = chosenReturnDepartureUtc();
                                                  final created =
                                                      await service.announce(
                                                    routeId: goingRouteId,
                                                    vehicleId: selectedVehicle.id,
                                                    plannedDeparture: depUtc,
                                                    returnDeparture: addReturn ? retUtc : null,
                                                    offeredSeats: offeredSeats,
                                                  );
                                                  _loadToken++;
                                                  if (!ctx.mounted) {
                                                    // The form was closed while saving: still show the new trip.
                                                    if (mounted) await _loadDashboard();
                                                    return;
                                                  }
                                                  Navigator.of(ctx).pop();
                                                  widget.onTripPublished?.call(created.trip);
                                                  if (created.returnTrip != null) {
                                                    widget.onTripPublished
                                                        ?.call(created.returnTrip!);
                                                  }
                                                  await _showPublishedDialog(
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
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
    } finally {
      if (mounted) {
        _isAnnounceSheetOpen = false;
      }
    }
  }

  String _formatTripRoute(DriverTripModel trip) {
    if (trip.origin.isNotEmpty && trip.destination.isNotEmpty) {
      return '${trip.origin} → ${trip.destination}';
    }
    return trip.route;
  }

  String _formatTripDeparture(DriverTripModel trip) {
    final departure = trip.plannedDeparture;
    if (departure != null) {
      final time =
          EthiopianTime.formatDeparture(departure, now: _now(), lang: _lang);
      final isToday = _isSameCalendarDay(
        EthiopianTime.toEthiopianWall(departure.toUtc()),
        EthiopianTime.toEthiopianWall(_now().toUtc()),
      );
      return isToday ? '${_tr('today_word')}, $time' : time;
    }
    return trip.departureTime;
  }

  Future<void> _showPublishedDialog(AnnounceResult result) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: SingleChildScrollView(
          child: Column(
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
                _tr(
                  result.returnTrip == null
                      ? 'trip_announced_title'
                      : 'both_trips_announced',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.brandTeal,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppTheme.mintSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.mintBorder),
                ),
                child: Column(
                  children: [
                    _PublishedTripLine(
                      route: _formatTripRoute(result.trip),
                      departure: _formatTripDeparture(result.trip),
                    ),
                    if (result.returnTrip != null) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Divider(height: 1, color: AppTheme.mintBorder),
                    ),
                    _PublishedTripLine(
                      route: _formatTripRoute(result.returnTrip!),
                      departure: _formatTripDeparture(result.returnTrip!),
                    ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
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
                    widget.onOpenManifest!(result.trip);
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

        final isDifferentReturnDay = !_isSameCalendarDay(_selectedDate, _returnDate);
        final effectiveReturnDir = selectedCorridor != null
            ? _resolveReturnDirection(selectedCorridor)
            : null;
        final effectiveTotalWaiting = selectedCorridor != null
            ? selectedCorridor.outbound.totalWaiting +
                effectiveReturnDir!.totalWaiting
            : 0;
        final hasDemand = selectedCorridor != null &&
            (effectiveTotalWaiting > 0 ||
                (isDifferentReturnDay && selectedCorridor.totalWaiting > 0));
        final roadLabel = hasDemand
            ? _tr('demand_road_label')
                .replaceAll('{a}', '${selectedCorridor.outbound.totalWaiting}')
                .replaceAll('{from}', selectedCorridor.outbound.origin)
                .replaceAll('{b}', '${effectiveReturnDir!.totalWaiting}')
                .replaceAll('{to}', effectiveReturnDir.origin)
            : null;

        return HighlandPage(
          sceneHeight: 300,
          onRefresh: _loadDashboard,
          scene: DemandScene(
            outboundWaiting:
                hasDemand ? selectedCorridor.outbound.totalWaiting : 0,
            returnWaiting: hasDemand ? effectiveReturnDir!.totalWaiting : 0,
            semanticLabel: roadLabel,
          ),
          overlay: hasDemand
              ? _buildSceneOverlay(selectedCorridor, effectiveReturnDir!)
              : null,
          children: [
            if (_isLoading) ...[
              const LinearProgressIndicator(minHeight: 2),
              const SizedBox(height: 12),
            ],
            if (isSavedData || _staleDueToUnreachable) ...[
              SavedDataNotice(
                key: const Key('demand_saved_data_notice'),
                cachedAt: isSavedData ? _savedCachedAt : _liveLoadedAt,
                languageController: widget.languageController,
                onRefresh: _loadDashboard,
                isLoading: _isLoading,
              ),
              const SizedBox(height: 12),
            ],
            if (displayError != null) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.warningBg,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Text(
                  displayError,
                  style: const TextStyle(
                    color: AppTheme.warningFg,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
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
                        onTap: () => setState(() {
                          _routeSelectionToken++;
                          _selectedCorridorIndex = entry.key;
                        }),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 14),
            ],
            if (profile != null) ...[
              _buildDriverBanner(profile),
              const SizedBox(height: 14),
            ],
            if (_isLoading && demand == null)
              _SoftCard(
                key: const Key('loading_demand_card'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 32,
                ),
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
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              )
            else if (!_isLoading && demand == null && displayError != null)
              _SoftCard(
                key: const Key('demand_error_card'),
                child: Column(
                  children: [
                    const Icon(
                      Icons.cloud_off_outlined,
                      color: AppTheme.warningFg,
                      size: 28,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      displayError,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    PrimaryButton(
                      label: _tr('retry_btn'),
                      variant: PrimaryButtonVariant.outlined,
                      onPressed: _loadDashboard,
                    ),
                  ],
                ),
              )
            else if (!hasDemand)
              _buildEmptyDemandCard(corridors)
            else
              _buildDemandSummary(selectedCorridor, effectiveReturnDir!),
            if (hasDemand) ...[
              const SizedBox(height: 16),
              DemandQueueCard(
                key: const Key('demand_queue_card'),
                outbound: selectedCorridor.outbound,
                returnDirection: effectiveReturnDir!,
                outboundDay: _formatDemandDayChip(_selectedDate),
                returnDay: _formatDemandDayChip(_returnDate),
                seatCapacity: profile?.primaryVehicle?.seatCapacity ?? 0,
                lang: _lang,
                tr: _tr,
                onTakeOutbound:
                    _takeQueueAction(selectedCorridor.outbound, _selectedDate),
                onTakeReturn: _takeQueueAction(effectiveReturnDir, _returnDate),
                askedOutbound:
                    _hasAskedForQueue(selectedCorridor.outbound, _selectedDate),
                askedReturn: _hasAskedForQueue(effectiveReturnDir, _returnDate),
                actionsDisabled: actionsDisabled,
              ),
            ],
            if (_comingQueueRequests.isNotEmpty) ...[
              const SizedBox(height: 16),
              QueueRequestsCard(
                key: const Key('queue_requests_card'),
                requests: _comingQueueRequests,
                cancellingId: _cancellingQueueRequestId,
                onCancel: actionsDisabled ? null : _cancelQueueRequest,
                now: _now(),
                lang: _lang,
                tr: _tr,
              ),
            ],
            const SizedBox(height: 16),
            PrimaryButton(
              key: const Key('open_announce_trip_btn'),
              label: _tr('announce_trip_btn'),
              backgroundColor: AppTheme.accentAmber,
              foregroundColor: AppTheme.heroDarkTeal,
              onPressed: selectedCorridor == null || actionsDisabled
                  ? null
                  : () => _openAnnounceSheet(selectedCorridor),
            ),
            if (disableReason != null) ...[
              const SizedBox(height: 8),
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
            if (hasDemand) ...[
              const SizedBox(height: 16),
              _buildPeakWindowCard(selectedCorridor, effectiveTotalWaiting),
            ],
            const SizedBox(height: 14),
            Text(
              _tr('info_only_notice'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSceneOverlay(
    CorridorDemand corridor,
    DirectionDemand returnDir,
  ) {
    final outbound = corridor.outbound;
    final waitingLabel = _tr('waiting');
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                heightFactor: 1,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: _SceneCountCluster(
                    count: outbound.totalWaiting,
                    waitingLabel: waitingLabel,
                    city: outbound.origin,
                    isLeft: true,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                heightFactor: 1,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: _SceneCountCluster(
                    count: returnDir.totalWaiting,
                    waitingLabel: waitingLabel,
                    city: returnDir.origin,
                    isLeft: false,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDateSelectorRow() {
    final now = _now();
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
            selectedColor: AppTheme.brandTeal,
            backgroundColor: AppTheme.sand,
            side: BorderSide.none,
            labelStyle: TextStyle(
              color: isToday ? Colors.white : AppTheme.textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
            onSelected: (_) => _selectDemandDate(now),
          ),
          const SizedBox(width: 8),
          ChoiceChip(
            key: const Key('demand_date_tomorrow'),
            label: Text(_tr('tomorrow_word')),
            selected: isTomorrow,
            showCheckmark: false,
            selectedColor: AppTheme.brandTeal,
            backgroundColor: AppTheme.sand,
            side: BorderSide.none,
            labelStyle: TextStyle(
              color: isTomorrow ? Colors.white : AppTheme.textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
            onSelected: (_) => _selectDemandDate(tomorrow),
          ),
          const SizedBox(width: 8),
          ActionChip(
            key: const Key('demand_date_picker'),
            avatar: Icon(
              Icons.calendar_today_outlined,
              size: 14,
              color: isCustom ? Colors.white : AppTheme.brandTeal,
            ),
            backgroundColor: isCustom ? AppTheme.brandTeal : AppTheme.sand,
            side: BorderSide.none,
            label: Text(
              isCustom ? _formatApiDate(_selectedDate) : _tr('pick_date_label'),
              style: TextStyle(
                color: isCustom ? Colors.white : AppTheme.textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 13,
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Large text or a narrow page leaves no room beside the name.
          final textScale = MediaQuery.textScalerOf(context).scale(12) / 12;
          final badgeBesideName = constraints.maxWidth / textScale >= 350;
          final identity = Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: AppTheme.pale,
                child: Text(
                  profile.driver.initials,
                  style: const TextStyle(
                    color: AppTheme.brandTeal,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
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
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: AppTheme.textMuted,
                      ),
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
    );
  }

  Widget _buildDemandSummary(
    CorridorDemand corridor,
    DirectionDemand returnDir,
  ) {
    final outbound = corridor.outbound;
    final seatCapacity = _profile?.primaryVehicle?.seatCapacity ?? 0;
    final headingText = _isSameCalendarDay(_selectedDate, _now())
        ? _tr('corridor_demand_today')
        : '${_tr('corridor_demand_today').split('·').first.trim()} · ${_formatApiDate(_selectedDate)}';
    final fareText =
        '${corridor.officialFareEtb.toStringAsFixed(0)} ETB ${_tr('per_seat')}';

    return Column(
      key: const Key('demand_road_card'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _DemandDirectionTile(
                  badgeLabel: '↗ ${_tr('outbound')}',
                  isOutbound: true,
                  reservedLabel: _tr('reserved_word'),
                  openLabel: _tr('open_word'),
                  direction: outbound,
                  seatCapacity: seatCapacity,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _DemandDirectionTile(
                  badgeLabel: '↘ ${_tr('return_dir')}',
                  isOutbound: false,
                  reservedLabel: _tr('reserved_word'),
                  openLabel: _tr('open_word'),
                  direction: returnDir,
                  seatCapacity: seatCapacity,
                  returnDayLabel: _formatDemandDayChip(_returnDate),
                  onReturnDayTap: _pickReturnDemandDate,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: Text(
                headingText,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: Text(
                fareText,
                textAlign: TextAlign.end,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.coralText,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEmptyDemandCard(List<CorridorDemand> corridors) {
    final hasNoRoute = corridors.isEmpty && (_profile?.hasNoRoute ?? false);
    return _SoftCard(
      key: const Key('empty_demand_card'),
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
            _tr(hasNoRoute ? 'no_route_title' : 'empty_demand_title'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppTheme.brandTeal,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _tr(hasNoRoute ? 'error_route_not_assigned' : 'empty_demand_body'),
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
                  _routeSelectionToken++;
                  _selectedCorridorIndex =
                      (_selectedCorridorIndex + 1) % corridors.length;
                });
              },
              child: Text(
                '${_tr('switch_to_prefix')} ${corridors[(_selectedCorridorIndex + 1) % corridors.length].label} →',
                style: const TextStyle(
                  color: AppTheme.primaryTeal,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPeakWindowCard(CorridorDemand corridor, int effectiveTotalWaiting) {
    final returnDir = _resolveReturnDirection(corridor);
    final capacity = _profile?.primaryVehicle?.seatCapacity;
    final showDayChips = !_isSameCalendarDay(_selectedDate, _returnDate);
    final (String badgeLabel, StatusTone badgeTone) = effectiveTotalWaiting <= 0
        ? (_tr('nobody_waiting'), StatusTone.neutral)
        : effectiveTotalWaiting >= 20
            ? (_tr('high_demand'), StatusTone.info)
            : (_tr('moderate_demand'), StatusTone.neutral);

    return _SoftCard(
      key: const Key('peak_card'),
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
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.brandTeal,
                  ),
                ),
                StatusBadge(
                  label: badgeLabel,
                  tone: badgeTone,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (capacity != null && capacity > 0)
                  Text(
                    '$capacity ${_tr('seats_word')}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                SeatFare(fareEtb: corridor.officialFareEtb, perSeat: _tr('per_seat'), style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: AppTheme.primaryTeal,
                  ),),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, color: AppTheme.sandLine),
          ),
          _buildPeakDirectionSection(
            key: const Key('peak_outbound'),
            direction: corridor.outbound,
            dayChip: showDayChips ? _formatDemandDayChip(_selectedDate) : null,
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, color: AppTheme.sandLine),
          ),
          _buildPeakDirectionSection(
            key: const Key('peak_return'),
            direction: returnDir,
            dayChip: showDayChips ? _formatDemandDayChip(_returnDate) : null,
          ),
        ],
      ),
    );
  }

  Widget _buildPeakDirectionSection({
    required Key key,
    required DirectionDemand direction,
    String? dayChip,
  }) {
    final windows = direction.timeWindows;
    var maxWaiting = 0;
    var peakIndex = 0;
    for (var i = 0; i < windows.length; i++) {
      if (windows[i].totalWaiting > maxWaiting) {
        maxWaiting = windows[i].totalWaiting;
        peakIndex = i;
      }
    }
    // The named window and the highlighted bar must be the same one.
    // Waiting passengers outside every window have no busiest time to name.
    final peakSlot = maxWaiting > 0 ? windows[peakIndex] : null;
    final hasWaiting = direction.totalWaiting > 0;
    final windowLabel =
        (peakSlot != null && peakSlot.label.trim().isNotEmpty)
            ? peakSlot.label
            : null;
    final waitingCount = peakSlot?.totalWaiting ?? direction.totalWaiting;

    return Column(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${direction.origin} → ${direction.destination}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              if (dayChip != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppTheme.sand,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    dayChip,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (!hasWaiting)
          Text(
            _tr('nobody_waiting'),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppTheme.textMuted,
            ),
          )
        else ...[
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 10,
              runSpacing: 4,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (windowLabel != null)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        TimeWindow.clock(windowLabel),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                          color: AppTheme.coral,
                        ),
                      ),
                      if (TimeWindow.spoken(windowLabel, _lang, _tr)
                          case final spoken?)
                        Text(
                          spoken,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                    ],
                  ),
                Text(
                  '$waitingCount ${_tr('waiting')}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (peakSlot != null && windows.length >= 2) ...[
            const SizedBox(height: 12),
            BusyHills(
              windows: windows,
              peakIndex: peakIndex,
            ),
          ],
        ],
      ],
    );
  }
}

class _SceneCountCluster extends StatelessWidget {
  final int count;
  final String waitingLabel;
  final String city;
  final bool isLeft;

  const _SceneCountCluster({
    required this.count,
    required this.waitingLabel,
    required this.city,
    required this.isLeft,
  });

  @override
  Widget build(BuildContext context) {
    final countText = Text(
      '$count',
      maxLines: 1,
      style: const TextStyle(
        fontSize: 54,
        fontWeight: FontWeight.w800,
        height: 1.0,
        color: Colors.white,
      ),
    );
    final details = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment:
          isLeft ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      children: [
        Text(
          waitingLabel,
          maxLines: 1,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppTheme.sunText,
          ),
        ),
        Text(
          city,
          maxLines: 1,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ],
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: isLeft
          ? [countText, const SizedBox(width: 8), details]
          : [details, const SizedBox(width: 8), countText],
    );
  }
}

class _SoftCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(22),
      ),
      child: child,
    );
  }
}

class _DemandDirectionTile extends StatelessWidget {
  final String badgeLabel;
  final bool isOutbound;
  final String reservedLabel;
  final String openLabel;
  final DirectionDemand direction;
  final int seatCapacity;
  final String? returnDayLabel;
  final VoidCallback? onReturnDayTap;

  const _DemandDirectionTile({
    required this.badgeLabel,
    required this.isOutbound,
    required this.reservedLabel,
    required this.openLabel,
    required this.direction,
    required this.seatCapacity,
    this.returnDayLabel,
    this.onReturnDayTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isOutbound ? AppTheme.brandTeal : AppTheme.accentAmber;
    final fg = isOutbound ? Colors.white : AppTheme.onAmber;
    final badgeBg = isOutbound
        ? Colors.white.withValues(alpha: 0.16)
        : AppTheme.onAmber.withValues(alpha: 0.10);
    final barBg = isOutbound
        ? Colors.white.withValues(alpha: 0.22)
        : AppTheme.onAmber.withValues(alpha: 0.18);

    final badgeWidget = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: badgeBg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        badgeLabel,
        style: TextStyle(
          color: fg,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (returnDayLabel == null)
                badgeWidget
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    badgeWidget,
                    Semantics(
                      button: true,
                      child: Material(
                        color: AppTheme.onAmber.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          key: const Key('demand_return_day'),
                          onTap: onReturnDayTap,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.calendar_today_outlined,
                                  size: 11,
                                  color: fg,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    returnDayLabel!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: fg,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 10),
              Text(
                '${direction.origin} → ${direction.destination}',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${direction.reservedSeats} $reservedLabel · ${direction.requestedSeats} $openLabel',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: fg,
                ),
              ),
            ],
          ),
          if (seatCapacity > 0) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: (direction.totalWaiting / seatCapacity).clamp(0.0, 1.0),
                minHeight: 5,
                backgroundColor: barBg,
                valueColor: AlwaysStoppedAnimation<Color>(fg),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Computes the default UTC return departure for a given going UTC departure.
DateTime _defaultReturnDepartureUtc(
  DateTime goingDepUtc,
  int? estimatedDurationMinutes,
) {
  if (estimatedDurationMinutes == null) {
    final goingWall = EthiopianTime.toEthiopianWall(goingDepUtc);
    return EthiopianTime.fromEthiopianWall(
      goingWall.year,
      goingWall.month,
      goingWall.day + 1,
      7,
      0,
    );
  }
  final arrivalUtc = goingDepUtc.add(Duration(minutes: estimatedDurationMinutes));
  final arrivalWall = EthiopianTime.toEthiopianWall(arrivalUtc);
  final minReturnWall = EthiopianTime.toEthiopianWall(
    arrivalUtc.add(const Duration(hours: 2)),
  );
  var roundedWall = DateTime.utc(
    minReturnWall.year,
    minReturnWall.month,
    minReturnWall.day,
    minReturnWall.hour,
    minReturnWall.minute < 30 ? 0 : 30,
  );
  if (roundedWall.isBefore(minReturnWall)) {
    roundedWall = roundedWall.add(const Duration(minutes: 30));
  }
  final isNight = roundedWall.hour > 18 ||
      (roundedWall.hour == 18 && roundedWall.minute > 0) ||
      roundedWall.hour < 5;
  if (isNight) {
    final nextMorningDay =
        arrivalWall.hour < 5 ? arrivalWall.day : arrivalWall.day + 1;
    return EthiopianTime.fromEthiopianWall(
      arrivalWall.year,
      arrivalWall.month,
      nextMorningDay,
      7,
      0,
    );
  }
  return roundedWall.subtract(EthiopianTime.offset);
}

class _TripGroupCard extends StatelessWidget {
  final Widget child;

  const _TripGroupCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderSlate),
      ),
      child: child,
    );
  }
}

class _SheetDateTimeButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  const _SheetDateTimeButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        backgroundColor: AppTheme.surfaceWhite,
        foregroundColor: AppTheme.textPrimary,
        side: const BorderSide(color: AppTheme.sandLine),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      onPressed: onPressed,
      icon: Icon(icon, size: 16, color: AppTheme.brandTeal),
      label: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(label, maxLines: 1),
      ),
    );
  }
}

class _PublishedTripLine extends StatelessWidget {
  final String route;
  final String departure;

  const _PublishedTripLine({
    required this.route,
    required this.departure,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 3,
          child: Text(
            route,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          flex: 2,
          child: Text(
            departure,
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppTheme.brandTeal,
            ),
          ),
        ),
      ],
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
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: selected ? AppTheme.brandTeal : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppTheme.textSecondary,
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
        color: selected ? AppTheme.brandTeal : AppTheme.sand,
        shape: RoundedRectangleBorder(borderRadius: borderRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: RoundedRectangleBorder(borderRadius: borderRadius),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : AppTheme.textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
