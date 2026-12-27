import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ethiopian_time.dart';
import '../../../shared/live_refresh.dart';
import '../../../shared/widgets/seat_fare.dart';
import '../../../shared/widgets/highland.dart';
import '../../../shared/widgets/language_switcher.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/saved_data_notice.dart';
import '../../../shared/widgets/status_badge.dart';
import '../models/trip_model.dart';
import '../services/trip_service.dart';
import '../widgets/trip_scene.dart';
import 'trip_seats_screen.dart';

/// Trip Manifest & Delay/Cancel Alert screen matching Figma Driver / 06 & 07.
class TripManifestScreen extends StatefulWidget {
  final String tripId;
  final TripService? tripService;
  final LanguageController languageController;
  final TripManifestResponse? initialManifest;
  final VoidCallback? onTripUpdated;
  final VoidCallback? onOpenUssdSimulator;
  final DateTime Function()? clock;
  final bool isOffline;
  final ValueListenable<bool>? isOfflineListenable;
  final ValueListenable<bool>? isServerUnreachableListenable;
  final ValueListenable<int>? liveTick;

  const TripManifestScreen({
    super.key,
    required this.tripId,
    this.tripService,
    required this.languageController,
    this.initialManifest,
    this.onTripUpdated,
    this.onOpenUssdSimulator,
    this.clock,
    this.isOffline = false,
    this.isOfflineListenable,
    this.isServerUnreachableListenable,
    this.liveTick,
  });

  @override
  State<TripManifestScreen> createState() => _TripManifestScreenState();
}

class _TripManifestScreenState extends State<TripManifestScreen>
    with LiveRefreshMixin<TripManifestScreen> {
  TripManifestResponse? _manifestData;
  DateTime? _liveLoadedAt;
  bool _staleDueToUnreachable = false;
  bool _isLoading = false;
  String? _errorMessage;
  int _loadToken = 0;

  @override
  ValueListenable<int>? get liveTickListenable => widget.liveTick;

  @override
  bool get isLoadingData => _isLoading;

  @override
  void initState() {
    super.initState();
    _manifestData = widget.initialManifest;
    if (widget.initialManifest != null && !widget.initialManifest!.isFromCache) {
      _liveLoadedAt = DateTime.now();
    }
    widget.isServerUnreachableListenable
        ?.addListener(_onServerReachabilityChanged);
    if ((widget.isServerUnreachableListenable?.value ?? false) &&
        _liveLoadedAt != null &&
        !(_manifestData?.isFromCache ?? false)) {
      _staleDueToUnreachable = true;
    }
    if (widget.tripService != null && widget.initialManifest == null) {
      _loadManifest();
    }
  }

  @override
  void didUpdateWidget(covariant TripManifestScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isServerUnreachableListenable !=
        widget.isServerUnreachableListenable) {
      oldWidget.isServerUnreachableListenable
          ?.removeListener(_onServerReachabilityChanged);
      widget.isServerUnreachableListenable
          ?.addListener(_onServerReachabilityChanged);
      if ((widget.isServerUnreachableListenable?.value ?? false) &&
          _liveLoadedAt != null &&
          !(_manifestData?.isFromCache ?? false)) {
        _staleDueToUnreachable = true;
      }
    }
  }

  void _onServerReachabilityChanged() {
    if (!mounted) return;
    if ((widget.isServerUnreachableListenable?.value ?? false) &&
        _liveLoadedAt != null &&
        !(_manifestData?.isFromCache ?? false)) {
      setState(() => _staleDueToUnreachable = true);
    }
  }

  @override
  void dispose() {
    widget.isServerUnreachableListenable
        ?.removeListener(_onServerReachabilityChanged);
    super.dispose();
  }

  Future<void> _loadManifest() async {
    final service = widget.tripService;
    if (service == null) return;
    final token = ++_loadToken;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await service.fetchTripManifest(widget.tripId);
      if (!mounted || token != _loadToken) return;
      setState(() {
        _manifestData = result;
        if (!result.isFromCache) {
          _liveLoadedAt = DateTime.now();
        }
        _staleDueToUnreachable = false;
      });
    } on ApiException catch (e) {
      if (!mounted || token != _loadToken) return;
      setState(
        () => _errorMessage = AppLocalizations.formatApiError(
          e,
          widget.languageController.tr,
        ),
      );
    } finally {
      if (mounted && token == _loadToken) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<TripManifestResponse?> _fetchManifestSilently() async {
    final service = widget.tripService;
    if (service == null || !mounted) return null;
    final token = _loadToken;
    try {
      final result = await service.fetchTripManifest(widget.tripId);
      if (!mounted || token != _loadToken) return null;
      final hasLiveOnScreen =
          _liveLoadedAt != null && !(_manifestData?.isFromCache ?? false);
      if (result.isFromCache && hasLiveOnScreen) return null;
      setState(() {
        _manifestData = result;
        if (!result.isFromCache) {
          _liveLoadedAt = DateTime.now();
        }
        _staleDueToUnreachable = false;
      });
      return result;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> refreshSilently() => _fetchManifestSilently();

  bool get _isOffline => widget.isOfflineListenable?.value ?? widget.isOffline;

  DateTime _now() => widget.clock?.call() ?? DateTime.now();

  String _formatTripTime(DriverTripModel trip, {DateTime? overrideInstant}) {
    final now = _now();
    final instant = overrideInstant ?? trip.plannedDeparture;
    if (instant != null) {
      return EthiopianTime.formatDeparture(
        instant,
        now: now,
        lang: widget.languageController.lang,
      );
    }
    final tr = widget.languageController.tr;
    return trip.departureTime.isEmpty ? tr('scheduled_word') : trip.departureTime;
  }

  Future<void> _openDelayCancelSheet({required bool startInCancelMode}) async {
    final data = _manifestData;
    if (data == null || _isOffline || data.isFromCache) return;

    final updated = await showModalBottomSheet<TripStatusUpdateResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.canvasBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _DelayCancelSheet(
        trip: data.trip,
        tripService: widget.tripService,
        languageController: widget.languageController,
        startInCancelMode: startInCancelMode,
        clock: widget.clock,
        isOffline: _isOffline,
        isOfflineListenable: widget.isOfflineListenable,
      ),
    );

    if (updated == null || !mounted) return;
    _loadToken++;
    widget.onTripUpdated?.call();
    final tr = widget.languageController.tr;
    final String message;
    if (updated.status == 'Cancelled') {
      message = tr('trip_cancelled_result')
          .replaceAll('{notified}', '${updated.notificationsSent}')
          .replaceAll('{refunds}', '${updated.refundsInitiated}');
    } else if (updated.totalDelayMinutes > 0 ||
        updated.estimatedDeparture != null) {
      final origText = _formatTripTime(data.trip);
      final estInstant = updated.estimatedDeparture ??
          (data.trip.plannedDeparture != null && updated.totalDelayMinutes > 0
              ? data.trip.plannedDeparture!
                  .add(Duration(minutes: updated.totalDelayMinutes))
              : null);
      final estText = estInstant != null
          ? _formatTripTime(data.trip, overrideInstant: estInstant)
          : origText;
      message = tr('delay_alert_sent_details_result')
          .replaceAll('{notified}', '${updated.notificationsSent}')
          .replaceAll('{delay}', '${updated.totalDelayMinutes}')
          .replaceAll('{original}', origText)
          .replaceAll('{estimated}', estText);
    } else {
      message = tr('delay_alert_sent_result')
          .replaceAll('{notified}', '${updated.notificationsSent}');
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
    await _loadManifest();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable?>[
        widget.languageController,
        widget.isOfflineListenable,
      ]),
      builder: (context, _) {
        final tr = widget.languageController.tr;
        final data = _manifestData;
        final trip = data?.trip;
        final isSavedData = data?.isFromCache ?? false;
        final isOffline = _isOffline;
        final canDelay = trip != null &&
            const {'Announced', 'Boarding', 'Approved', 'Delayed'}
                .contains(trip.status);
        final canCancel = trip != null &&
            !const {'Arrived', 'Cancelled', 'Departed'}.contains(trip.status);
        final effectiveDeparture = trip == null
            ? null
            : (trip.effectiveEstimatedDeparture ?? trip.plannedDeparture);
        final sky = trip == null
            ? DayTime.night
            : TripScene.skyForDeparture(effectiveDeparture);

        return Scaffold(
          appBar: HighlandAppBar(
            time: sky,
            title: Text(tr('my_trips_manifest')),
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
            onRefresh: _loadManifest,
            scene: TripScene(
              effectiveDeparture,
              time: sky,
              horizon: 76,
              bottomInset: 28,
              seed: 54,
              topScrim: trip != null,
            ),
            overlay: trip == null
                ? null
                : Padding(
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
                              trip.route,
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
                                trip,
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
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: LinearProgressIndicator(minHeight: 2),
                ),
              if (isSavedData || _staleDueToUnreachable) ...[
                SavedDataNotice(
                  key: const Key('manifest_saved_data_notice'),
                  cachedAt: isSavedData ? data?.cachedAt : _liveLoadedAt,
                  languageController: widget.languageController,
                  onRefresh: _loadManifest,
                  isLoading: _isLoading,
                ),
                const SizedBox(height: 12),
              ],
              if (_errorMessage != null) ...[
                Container(
                  decoration: BoxDecoration(
                    color: AppTheme.dangerBg,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _errorMessage!,
                        style: const TextStyle(
                          color: AppTheme.dangerFg,
                          fontSize: 13,
                        ),
                      ),
                      if (trip == null) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                key: const Key('manifest_retry_btn'),
                                onPressed: _loadManifest,
                                child: Text(tr('retry_btn')),
                              ),
                            ),
                            if (widget.onOpenUssdSimulator != null) ...[
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton(
                                  key: const Key('manifest_ussd_fallback_btn'),
                                  onPressed: widget.onOpenUssdSimulator,
                                  child: const Text('*842#'),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (trip != null) ...[
                _buildTripSummaryCard(
                  trip,
                  canDelay: canDelay,
                  canCancel: canCancel,
                  tr: tr,
                  isOffline: isOffline,
                  isSavedData: isSavedData,
                ),
                const SizedBox(height: 16),
                if (trip.capacity > 0) ...[
                  OutlinedButton.icon(
                    key: const Key('manifest_view_seats_btn'),
                    onPressed: () {
                      final currentData = data!;
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => TripSeatsScreen(
                            trip: trip,
                            manifest: currentData.manifest,
                            isFromCache: isSavedData,
                            cachedAt: currentData.cachedAt,
                            languageController: widget.languageController,
                            clock: widget.clock,
                            liveTick: widget.liveTick,
                            isServerUnreachableListenable:
                                widget.isServerUnreachableListenable,
                            onRefresh: widget.tripService == null
                                ? null
                                : () async {
                                    await _loadManifest();
                                    return _manifestData;
                                  },
                            onSilentRefresh: widget.tripService == null
                                ? null
                                : _fetchManifestSilently,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.event_seat),
                    label: Text(tr('view_seats')),
                  ),
                  const SizedBox(height: 14),
                ],
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        '${tr('passenger_manifest')} (${data!.manifest.length})',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${trip.bookedSeats} ${tr('confirmed_word')}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.successFg,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (data.manifest.isEmpty)
                  Container(
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceWhite,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      tr('no_passengers_yet'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppTheme.textSecondary),
                    ),
                  )
                else
                  ...data.manifest.map(_buildPassengerTile),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildTripSummaryCard(
    DriverTripModel trip, {
    required bool canDelay,
    required bool canCancel,
    required String Function(String) tr,
    required bool isOffline,
    required bool isSavedData,
  }) {
    final actionsDisabled = isOffline || isSavedData;
    final disableReason = isOffline
        ? tr('action_disabled_offline')
        : (isSavedData ? tr('action_disabled_saved_data') : null);
    final shortId = trip.id.length > 13 ? trip.id.substring(0, 13) : trip.id;
    final originalDep = _formatTripTime(trip);
    final newDepInstant = trip.effectiveEstimatedDeparture;
    final newDep = newDepInstant != null
        ? _formatTripTime(trip, overrideInstant: newDepInstant)
        : null;
    final hasAnyAction = canDelay || canCancel;

    return Material(
      color: AppTheme.surfaceWhite,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TibebBand(height: 14),
          Padding(
            padding: const EdgeInsets.all(16),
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
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textMuted,
                      ),
                    ),
                    Flexible(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        alignment: WrapAlignment.end,
                        children: [
                          if (trip.approvalCode != null)
                            StatusBadge(
                              label: trip.approvalCode!,
                              tone: trip.approvalDecision == 'Rejected'
                                  ? StatusTone.danger
                                  : StatusTone.success,
                              showDot: false,
                            ),
                          StatusBadge.fromStatus(trip.status, tr: tr),
                          if (trip.hasDelay && trip.status != 'Delayed')
                            StatusBadge(
                              label: tr('status_delayed'),
                              tone: StatusTone.warning,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (trip.status == 'Cancelled' || trip.status == 'Rejected') ...[
                  const SizedBox(height: 10),
                  Text(
                    tr('transfer_none'),
                    key: const Key('manifest_no_transfer'),
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.warningFg,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            originalDep,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800, color: AppTheme.coral),
                          ),
                          Text(
                            trip.origin.isNotEmpty ? trip.origin : trip.route,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.sand,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        trip.capacity > 0
                            ? '${trip.bookedSeats} / ${trip.capacity} ${tr('seats_word')}'
                            : '${trip.bookedSeats} ${tr('seats_word')}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          SeatFare(fareEtb: trip.officialFareEtb, perSeat: tr('per_seat'), style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.primaryTeal,
                            ),),
                          Text(
                            trip.destination,
                            textAlign: TextAlign.end,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (trip.hasDelay) ...[
                  const SizedBox(height: 12),
                  Container(
                    key: const Key('manifest_delay_summary'),
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.warningBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.warningBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          newDep != null
                              ? '${tr('total_delay_label')}: +${trip.totalDelayMinutes} ${tr('min_short')} • ${tr('new_departure_label')}: $newDep'
                              : '${tr('total_delay_label')}: +${trip.totalDelayMinutes} ${tr('min_short')}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.warningFg,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${tr('original_departure_label')}: $originalDep',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (trip.delayOrCancelNote != null &&
                    trip.delayOrCancelNote!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    key: const Key('manifest_delay_cancel_note'),
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: trip.status == 'Cancelled'
                          ? AppTheme.dangerBg
                          : AppTheme.warningBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: trip.status == 'Cancelled'
                            ? AppTheme.dangerBorder
                            : AppTheme.warningBorder,
                      ),
                    ),
                    child: Text(
                      AppLocalizations.formatDelayOrCancelNote(
                        trip.delayOrCancelNote!,
                        tr,
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: trip.status == 'Cancelled'
                            ? AppTheme.dangerFg
                            : AppTheme.warningFg,
                      ),
                    ),
                  ),
                ],
                if (hasAnyAction) ...[
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      if (canDelay)
                        Expanded(
                          child: OutlinedButton(
                            key: const Key('manifest_report_delay_btn'),
                            onPressed: actionsDisabled
                                ? null
                                : () => _openDelayCancelSheet(
                                    startInCancelMode: false,
                                  ),
                            child: Text(tr('report_delay')),
                          ),
                        ),
                      if (canDelay && canCancel) const SizedBox(width: 10),
                      if (canCancel)
                        Expanded(
                          child: OutlinedButton(
                            key: const Key('manifest_cancel_trip_btn'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.dangerFg,
                              side: BorderSide(
                                color: actionsDisabled
                                    ? AppTheme.borderSlate
                                    : AppTheme.dangerBorder,
                              ),
                            ),
                            onPressed: actionsDisabled
                                ? null
                                : () => _openDelayCancelSheet(
                                    startInCancelMode: true,
                                  ),
                            child: Text(tr('cancel_trip')),
                          ),
                        ),
                    ],
                  ),
                  if (disableReason != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      key: const Key('manifest_actions_disabled_reason'),
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          size: 14,
                          color: AppTheme.warningFg,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            disableReason,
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
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPassengerTile(ManifestPassengerItem item) {
    final tr = widget.languageController.tr;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(22),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          ExcludeSemantics(
            child: ClipOval(
              child: Container(
                width: 42,
                height: 42,
                color: AppTheme.sand,
                child: CustomPaint(
                  painter: _PassengerAvatarPainter(item.seatNo),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.displayPassengerName(tr),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item.bookingLine(tr),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              StatusBadge.fromStatus(item.status, tr: tr),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.sand,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'S${item.seatNo}',
                  style: const TextStyle(
                    color: AppTheme.brandTeal,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PassengerAvatarPainter extends CustomPainter {
  final int index;

  const _PassengerAvatarPainter(this.index);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    paintPassenger(
      canvas,
      Offset(size.width / 2, size.height * 1.06),
      size.height * 0.88,
      index,
    );
  }

  @override
  bool shouldRepaint(covariant _PassengerAvatarPainter oldDelegate) =>
      index != oldDelegate.index;
}

class _DelayCancelSheet extends StatefulWidget {
  final DriverTripModel trip;
  final TripService? tripService;
  final LanguageController languageController;
  final bool startInCancelMode;
  final DateTime Function()? clock;
  final bool isOffline;
  final ValueListenable<bool>? isOfflineListenable;

  const _DelayCancelSheet({
    required this.trip,
    required this.tripService,
    required this.languageController,
    required this.startInCancelMode,
    this.clock,
    this.isOffline = false,
    this.isOfflineListenable,
  });

  @override
  State<_DelayCancelSheet> createState() => _DelayCancelSheetState();
}

class _DelayCancelSheetState extends State<_DelayCancelSheet> {
  final TextEditingController _customReasonCtrl = TextEditingController();
  String _selectedReason = 'Traffic / Highway';
  int _selectedDelayMinutes = 30;
  bool _isSubmitting = false;
  bool _isConfirming = false;
  String? _sheetError;

  String _tr(String key) => widget.languageController.tr(key);
  bool get _isOffline => widget.isOfflineListenable?.value ?? widget.isOffline;

  @override
  void dispose() {
    _customReasonCtrl.dispose();
    super.dispose();
  }

  Future<bool?> _confirmCancelDialog() {
    final trip = widget.trip;
    // A delayed trip is known by its new time, as on the page behind.
    final instant = trip.effectiveEstimatedDeparture ?? trip.plannedDeparture;
    final departure = instant != null
        ? EthiopianTime.formatDeparture(
            instant,
            now: widget.clock?.call() ?? DateTime.now(),
            lang: widget.languageController.lang,
          )
        : (trip.departureTime.isEmpty ? _tr('scheduled_word') : trip.departureTime);
    final body = _tr('cancel_confirm_body')
        .replaceAll('{route}', trip.route)
        .replaceAll('{departure}', departure)
        .replaceAll('{count}', '${trip.bookedSeats}');

    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        title: Text(_tr('cancel_confirm_title')),
        content: Text(body),
        actions: [
          TextButton(
            key: const Key('keep_trip_dialog_btn'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(_tr('keep_trip_btn')),
          ),
          ElevatedButton(
            key: const Key('confirm_cancel_dialog_btn'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.dangerSolid,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 44),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(_tr('confirm_cancel_btn')),
          ),
        ],
      ),
    );
  }

  Future<void> _submitUpdate(String targetStatus) async {
    if (_isSubmitting || _isConfirming) return;

    if (_isOffline) {
      setState(() => _sheetError = _tr('action_disabled_offline'));
      return;
    }

    final isCancel = targetStatus == 'Cancelled';
    final String reasonText;
    if (isCancel) {
      final typed = _customReasonCtrl.text.trim();
      if (typed.length < 2 || typed.length > 300) {
        setState(() => _sheetError = _tr('cancel_reason_validation_error'));
        return;
      }
      reasonText = typed;
    } else {
      reasonText = _selectedReason;
    }

    final service = widget.tripService;
    if (service == null) {
      setState(() => _sheetError = _tr('trip_action_service_unavailable'));
      return;
    }

    if (isCancel) {
      setState(() {
        _isConfirming = true;
        _sheetError = null;
      });
      bool? confirmed;
      try {
        confirmed = await _confirmCancelDialog();
      } finally {
        if (mounted) {
          setState(() => _isConfirming = false);
        } else {
          _isConfirming = false;
        }
      }
      if (!mounted || confirmed != true || _isSubmitting) return;
      if (_isOffline) {
        setState(() => _sheetError = _tr('action_disabled_offline'));
        return;
      }
    }

    setState(() {
      _isSubmitting = true;
      _sheetError = null;
    });

    try {
      final res = await service.reportDelayOrCancel(
        tripId: widget.trip.id,
        status: targetStatus,
        reason: reasonText,
        delayMinutes: targetStatus == 'Delayed' ? _selectedDelayMinutes : null,
      );
      if (!mounted) return;
      Navigator.of(context).pop(res);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _sheetError = AppLocalizations.formatApiError(e, _tr);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final trip = widget.trip;
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable?>[
        widget.languageController,
        widget.isOfflineListenable,
      ]),
      builder: (context, _) {
        final offlineNow = _isOffline;
        final busy = _isSubmitting || _isConfirming;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            24 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        _tr('delay_cancel_title'),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700, color: AppTheme.brandTeal),
                      ),
                    ),
                    IconButton(
                      onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceWhite,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          trip.route,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${trip.bookedSeats} ${_tr('booked_notify_suffix')}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (offlineNow) ...[
                  const SizedBox(height: 10),
                  Text(
                    _tr('action_disabled_offline'),
                    style: const TextStyle(
                      color: AppTheme.warningFg,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                if (!widget.startInCancelMode) ...[
                  Text(
                    _tr('delay_reason_label'),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: ['Traffic / Highway', 'Mechanical Check', 'Road / Weather']
                        .map((reason) {
                      final selected = _selectedReason == reason;
                      return ChoiceChip(
                        label: Text(
                          AppLocalizations.translateDelayReason(reason, _tr),
                        ),
                        selected: selected,
                        showCheckmark: false,
                        selectedColor: AppTheme.warningBg,
                        backgroundColor: AppTheme.surfaceWhite,
                        side: BorderSide(
                          color: selected ? AppTheme.warningFg : AppTheme.sandLine,
                        ),
                        labelStyle: TextStyle(
                          color: selected ? AppTheme.warningFg : AppTheme.textPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                        onSelected: busy ? null : (_) => setState(() => _selectedReason = reason),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _tr('estimated_delay_label'),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [15, 30, 60].map((mins) {
                      final selected = _selectedDelayMinutes == mins;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text('+$mins ${_tr('min_short')}'),
                            selected: selected,
                            showCheckmark: false,
                            selectedColor: AppTheme.warningBg,
                            backgroundColor: AppTheme.surfaceWhite,
                            side: BorderSide(
                              color: selected ? AppTheme.warningFg : AppTheme.sandLine,
                            ),
                            labelStyle: TextStyle(
                              color: selected ? AppTheme.warningFg : AppTheme.textPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                            onSelected: busy
                                ? null
                                : (_) => setState(() => _selectedDelayMinutes = mins),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${_tr('current_total_delay_label')}: '
                    '${trip.totalDelayMinutes > 0 ? '+${trip.totalDelayMinutes}' : '0'} '
                    '${_tr('min_short')}',
                    key: const Key('delay_sheet_current_total'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.warningFg,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _tr('delay_additive_note'),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _tr('delay_alerts_channels'),
                    style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  PrimaryButton(
                    key: const Key('confirm_send_delay_btn'),
                    label:
                        '${_tr('send_delay_alert')} (+$_selectedDelayMinutes ${_tr('min_short')})',
                    variant: PrimaryButtonVariant.amber,
                    isLoading: _isSubmitting,
                    onPressed: (offlineNow || busy) ? null : () => _submitUpdate('Delayed'),
                  ),
                  const SizedBox(height: 16),
                ],
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.dangerBg.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.dangerBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _tr('need_cancel_trip'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.dangerFg,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _tr('cancel_refund_note'),
                        style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        key: const Key('cancel_reason_field'),
                        controller: _customReasonCtrl,
                        enabled: !busy,
                        onChanged: (_) {
                          if (_sheetError != null) {
                            setState(() => _sheetError = null);
                          }
                        },
                        decoration: InputDecoration(
                          hintText: _tr('cancel_reason_hint'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      PrimaryButton(
                        key: const Key('confirm_cancel_trip_btn'),
                        label: _tr('request_cancellation'),
                        variant: PrimaryButtonVariant.danger,
                        isLoading: _isSubmitting,
                        onPressed:
                            (offlineNow || busy) ? null : () => _submitUpdate('Cancelled'),
                      ),
                    ],
                  ),
                ),
                if (_sheetError != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _sheetError!,
                    key: const Key('delay_cancel_sheet_error'),
                    style: const TextStyle(color: AppTheme.dangerFg, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
