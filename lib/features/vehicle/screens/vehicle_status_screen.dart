import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/live_refresh.dart';
import '../../../shared/widgets/highland.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/saved_data_notice.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../trips/models/trip_model.dart';
import '../../trips/models/vehicle_layout.dart';
import '../models/vehicle_model.dart';
import '../services/vehicle_service.dart';
import '../widgets/check_stamp.dart';
import '../widgets/seat_plan.dart';

/// Vehicle, Driver Identity & APR Compliance screen.
class VehicleStatusScreen extends StatefulWidget {
  final VehicleService? vehicleService;
  final LanguageController languageController;
  final VehicleComplianceState? initialState;
  final VoidCallback? onOpenProfile;

  /// Bumped by the shell on reconnect so the screen reloads live data (FR-17).
  final int refreshSignal;

  /// Current shell offline state and reactive updates.
  final bool isOffline;
  final ValueListenable<bool>? isOfflineListenable;
  final ValueListenable<bool>? isServerUnreachableListenable;

  /// Shell foreground/resume tick and whether this tab is currently visible.
  final ValueListenable<int>? liveTick;
  final bool isActiveTab;

  const VehicleStatusScreen({
    super.key,
    this.vehicleService,
    required this.languageController,
    this.initialState,
    this.onOpenProfile,
    this.refreshSignal = 0,
    this.isOffline = false,
    this.isOfflineListenable,
    this.isServerUnreachableListenable,
    this.liveTick,
    this.isActiveTab = true,
  });

  @override
  State<VehicleStatusScreen> createState() => _VehicleStatusScreenState();
}

class _VehicleStatusScreenState extends State<VehicleStatusScreen>
    with LiveRefreshMixin<VehicleStatusScreen> {
  VehicleComplianceState? _state;
  int _selectedVehicleIndex = 0;
  DateTime? _liveLoadedAt;
  bool _staleDueToUnreachable = false;
  bool _isLoading = false;
  String? _errorMessage;

  int _lastRefreshSignal = 0;
  int _loadToken = 0;

  @override
  ValueListenable<int>? get liveTickListenable => widget.liveTick;

  @override
  bool get isActiveTab => widget.isActiveTab;

  @override
  bool get isLoadingData => _isLoading;

  @override
  void initState() {
    super.initState();
    _lastRefreshSignal = widget.refreshSignal;
    _state = widget.initialState;
    if (widget.initialState != null && !widget.initialState!.isFromCache) {
      _liveLoadedAt = DateTime.now();
    }
    widget.isServerUnreachableListenable
        ?.addListener(_onServerReachabilityChanged);
    if ((widget.isServerUnreachableListenable?.value ?? false) &&
        _liveLoadedAt != null &&
        !(_state?.isFromCache ?? false)) {
      _staleDueToUnreachable = true;
    }
    if (widget.vehicleService != null && widget.initialState == null) {
      _loadCompliance();
    }
  }

  @override
  void didUpdateWidget(covariant VehicleStatusScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isServerUnreachableListenable !=
        widget.isServerUnreachableListenable) {
      oldWidget.isServerUnreachableListenable
          ?.removeListener(_onServerReachabilityChanged);
      widget.isServerUnreachableListenable
          ?.addListener(_onServerReachabilityChanged);
      if ((widget.isServerUnreachableListenable?.value ?? false) &&
          _liveLoadedAt != null &&
          !(_state?.isFromCache ?? false)) {
        _staleDueToUnreachable = true;
      }
    }
    if (widget.refreshSignal != _lastRefreshSignal) {
      _lastRefreshSignal = widget.refreshSignal;
      if (widget.vehicleService != null) {
        _loadCompliance();
      }
    }
  }

  void _onServerReachabilityChanged() {
    if (!mounted) return;
    if ((widget.isServerUnreachableListenable?.value ?? false) &&
        _liveLoadedAt != null &&
        !(_state?.isFromCache ?? false)) {
      setState(() => _staleDueToUnreachable = true);
    }
  }

  @override
  void dispose() {
    widget.isServerUnreachableListenable
        ?.removeListener(_onServerReachabilityChanged);
    super.dispose();
  }

  int _resolveVehicleIndex(
    DriverComplianceProfile profile,
    String? previousVehicleId,
  ) {
    if (profile.vehicles.isEmpty) return 0;
    if (previousVehicleId != null) {
      final matched = profile.vehicles.indexWhere(
        (v) => v.id == previousVehicleId,
      );
      if (matched >= 0) return matched;
      return 0;
    }
    return _selectedVehicleIndex < profile.vehicles.length
        ? _selectedVehicleIndex
        : 0;
  }

  Future<void> _loadCompliance() async {
    final service = widget.vehicleService;
    if (service == null) return;
    final token = ++_loadToken;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await service.fetchVehicleCompliance();
      if (!mounted || token != _loadToken) return;
      final prevVehicleId =
          _state == null ? null : _selectedVehicle(_state!.profile)?.id;
      setState(() {
        _state = result;
        if (!result.isFromCache) {
          _liveLoadedAt = DateTime.now();
        }
        _staleDueToUnreachable = false;
        _selectedVehicleIndex = _resolveVehicleIndex(
          result.profile,
          prevVehicleId,
        );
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

  @override
  Future<void> refreshSilently() async {
    final service = widget.vehicleService;
    if (service == null || !mounted) return;
    final token = _loadToken;
    try {
      final result = await service.fetchVehicleCompliance();
      if (!mounted || token != _loadToken) return;
      final hasLiveOnScreen =
          _liveLoadedAt != null && !(_state?.isFromCache ?? false);
      if (result.isFromCache && hasLiveOnScreen) return;
      final prevVehicleId =
          _state == null ? null : _selectedVehicle(_state!.profile)?.id;
      setState(() {
        _state = result;
        if (!result.isFromCache) {
          _liveLoadedAt = DateTime.now();
        }
        _staleDueToUnreachable = false;
        _selectedVehicleIndex = _resolveVehicleIndex(
          result.profile,
          prevVehicleId,
        );
      });
    } catch (_) {
      // Silent refresh preserves existing screen state without showing errors.
    }
  }

  void _showOperatorContactDialog(String stationName) {
    final tr = widget.languageController.tr;
    final trimmedStation = stationName.trim();
    final title = trimmedStation.isEmpty
        ? tr('station_operator_suffix')
        : '$trimmedStation ${tr('station_operator_suffix')}';
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(tr('reinspection_dialog_body')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(tr('ok_btn')),
          ),
        ],
      ),
    );
  }

  static BoxDecoration _softCardDecoration() => BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(22),
      );

  Widget _buildScene() {
    return Stack(
      fit: StackFit.expand,
      children: [
        HighlandScene(
          time: DayTime.noon,
          horizon: 178,
          sunRadius: 21,
          seed: 40,
          sun: (size) {
            final contentW = math.min(size.width, 640.0);
            final xOffset = (size.width - contentW) / 2.0;
            return Offset(xOffset + contentW * 0.20, 108);
          },
          foreground: (canvas, size) {
            final contentW = math.min(size.width, 640.0);
            final xOffset = (size.width - contentW) / 2.0;
            paintHighlandRoad(canvas, size.width, 248, height: 54);
            paintAcacia(
              canvas,
              Offset(xOffset + 22, 254),
              0.78,
              color: const Color(0xFF0F4A42),
            );
            final busScale =
                size.width < 340 ? 1.45 * (size.width / 340.0) : 1.45;
            final busX = (size.width - minibusSideSize.width * busScale) / 2.0;
            final busY = 282.0 - minibusSideSize.height * busScale;
            canvas
              ..save()
              ..translate(busX, busY);
            paintMinibusSide(canvas, busScale);
            canvas.restore();
          },
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 120,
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

  Widget _buildOverlay(String Function(String) tr) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  tr('vehicle_apr_status'),
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                if (widget.onOpenProfile != null)
                  TextButton.icon(
                    key: const Key('vehicle_profile_btn'),
                    onPressed: widget.onOpenProfile,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.zero,
                    ),
                    icon: const Icon(Icons.person_outline, size: 18),
                    label: Text(tr('profile_title')),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tr = widget.languageController.tr;
    final state = _state;
    final vehicle = state == null ? null : _selectedVehicle(state.profile);

    return HighlandPage(
      scene: _buildScene(),
      sceneHeight: 330,
      overlay: _buildOverlay(tr),
      onRefresh: _loadCompliance,
      children: [
        if (_isLoading) ...[
          const LinearProgressIndicator(minHeight: 2),
          const SizedBox(height: 10),
        ],
        if (state != null && (state.isFromCache || _staleDueToUnreachable)) ...[
          SavedDataNotice(
            key: const Key('vehicle_saved_data_notice'),
            cachedAt: state.isFromCache ? state.cachedAt : _liveLoadedAt,
            languageController: widget.languageController,
            onRefresh: _loadCompliance,
            isLoading: _isLoading,
          ),
          const SizedBox(height: 12),
        ],
        if (_errorMessage != null) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.dangerBg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppTheme.dangerBorder),
            ),
            child: Text(
              _errorMessage!,
              style: const TextStyle(
                color: AppTheme.dangerFg,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (state == null)
          Container(
            decoration: _softCardDecoration(),
            padding: const EdgeInsets.all(24),
            child: _isLoading
                ? Center(
                    child: Text(
                      tr('loading_vehicle_msg'),
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  )
                : Column(
                    children: [
                      Text(
                        _errorMessage ?? tr('loading_vehicle_msg'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      PrimaryButton(
                        key: const Key('vehicle_retry_btn'),
                        label: tr('retry_btn'),
                        variant: PrimaryButtonVariant.outlined,
                        onPressed: _loadCompliance,
                      ),
                    ],
                  ),
          )
        else ...[
          _buildPlatePill(vehicle, tr),
          const SizedBox(height: 12),
          if (state.profile.vehicles.length > 1) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: state.profile.vehicles.asMap().entries.map((entry) {
                  final selected = entry.key == _selectedVehicleIndex;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(entry.value.plateNo),
                      selected: selected,
                      showCheckmark: false,
                      selectedColor: AppTheme.brandTeal,
                      backgroundColor: AppTheme.sand,
                      side: BorderSide(
                        color: selected ? AppTheme.brandTeal : AppTheme.sand,
                      ),
                      labelStyle: TextStyle(
                        color:
                            selected ? AppTheme.onAccent : AppTheme.textPrimary,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w500,
                        fontSize: 12,
                      ),
                      onSelected: (_) =>
                          setState(() => _selectedVehicleIndex = entry.key),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (_isSelectedVehicleBlocked(state.profile))
            ..._buildBlockedView(state, tr)
          else
            ..._buildNormalView(state, tr),
        ],
      ],
    );
  }

  bool _isSelectedVehicleBlocked(DriverComplianceProfile profile) {
    final vehicle = _selectedVehicle(profile);
    return !profile.canAnnounceTrip ||
        !profile.driver.isLicenseValid ||
        vehicle == null ||
        !vehicle.isPermitValid;
  }

  List<Widget> _buildNormalView(
    VehicleComplianceState state,
    String Function(String) tr,
  ) {
    final profile = state.profile;
    final vehicle = _selectedVehicle(profile);
    final isRejected = vehicle?.latestApprovalDecision?.trim() == 'Rejected';
    final checklist = VehicleComplianceState.buildChecklist(
      profile,
      vehicle: vehicle,
      tr: tr,
    );

    return [
      _buildIdentityCard(profile, vehicle, isBlocked: false, tr: tr),
      if (isRejected) ...[
        const SizedBox(height: 12),
        Container(
          key: const Key('rejected_inspection_note'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.warningBg,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppTheme.warningBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.info_outline_rounded,
                color: AppTheme.warningFg,
                size: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  tr('rejected_inspection_note'),
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 14),
      _AprChecklistCard(
        checklist: checklist,
        vehicle: vehicle,
        tr: tr,
      ),
      const SizedBox(height: 16),
      PrimaryButton(
        label: tr('request_reinspection_btn'),
        backgroundColor: AppTheme.pale,
        foregroundColor: AppTheme.brandTeal,
        onPressed: () => _showOperatorContactDialog(profile.stationName),
      ),
    ];
  }

  List<Widget> _buildBlockedView(
    VehicleComplianceState state,
    String Function(String) tr,
  ) {
    final profile = state.profile;
    final vehicle = _selectedVehicle(profile);
    final checklist = VehicleComplianceState.buildChecklist(
      profile,
      vehicle: vehicle,
      tr: tr,
    );
    final trimmedStation = profile.stationName.trim();
    final contactLabel = trimmedStation.isEmpty
        ? tr('contact_operator')
        : '${tr('contact_prefix')} $trimmedStation ${tr('station_operator_suffix')}';

    return [
      _buildIdentityCard(profile, vehicle, isBlocked: true, tr: tr),
      const SizedBox(height: 12),
      Container(
        key: const Key('apr_blocked_card'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.dangerBg,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppTheme.dangerBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  Text(
                    tr('apr_check_failed'),
                    style: const TextStyle(
                      color: AppTheme.dangerFg,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  StatusBadge(
                    label: tr('flagged_status'),
                    tone: StatusTone.danger,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (profile.localizedComplianceMessages(tr).isEmpty)
              Text(
                tr('blocked_default_msg'),
                style: const TextStyle(
                  color: AppTheme.dangerFg,
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  height: 1.4,
                ),
              )
            else
              ...profile.localizedComplianceMessages(tr).map(
                (msg) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '• $msg',
                    style: const TextStyle(
                      color: AppTheme.dangerFg,
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      _AprChecklistCard(
        checklist: checklist,
        vehicle: vehicle,
        tr: tr,
      ),
      const SizedBox(height: 12),
      Container(
        decoration: _softCardDecoration(),
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  Text(
                    tr('blocked_rules_title'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  StatusBadge(
                    label: tr('pending_renewal'),
                    tone: StatusTone.warning,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (vehicle != null && vehicle.seatCapacity > 0) ...[
              _RuleRow(
                label: tr('seat_limit_check'),
                value:
                    '${tr('max_prefix')} ${vehicle.seatCapacity} ${tr('seats_word')}',
                isDanger: false,
              ),
              const SizedBox(height: 8),
            ],
            _RuleRow(
              label: tr('verification_status'),
              value: tr('pending_operator'),
              isDanger: true,
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      PrimaryButton(
        key: const Key('blocked_publish_trip_btn'),
        label: tr('blocked_publish_btn'),
        onPressed: null,
      ),
      const SizedBox(height: 10),
      PrimaryButton(
        label: contactLabel,
        onPressed: () => _showOperatorContactDialog(profile.stationName),
      ),
    ];
  }

  DriverVehicleSummary? _selectedVehicle(DriverComplianceProfile profile) {
    if (profile.vehicles.isEmpty) return null;
    final idx =
        _selectedVehicleIndex < profile.vehicles.length ? _selectedVehicleIndex : 0;
    return profile.vehicles[idx];
  }

  Widget _buildPlatePill(
    DriverVehicleSummary? vehicle,
    String Function(String) tr,
  ) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
        decoration: BoxDecoration(
          color: AppTheme.surfaceWhite,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppTheme.heroDarkTeal, width: 2.5),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            vehicle?.plateNo ?? tr('no_vehicle'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: AppTheme.heroDarkTeal,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildIdentityCard(
    DriverComplianceProfile profile,
    DriverVehicleSummary? vehicle, {
    required bool isBlocked,
    required String Function(String) tr,
  }) {
    final decision = vehicle?.latestApprovalDecision?.trim();
    final isApproved = decision == 'Approved';
    final isRejected = decision == 'Rejected';
    final capacity = vehicle?.seatCapacity ?? 0;
    final trimmedStation = profile.stationName.trim();
    final typeKey = vehicleTypeLabelKey(vehicle?.vehicleType);
    final routeLabel = profile.assignedRouteLabel;

    final (String badgeLabel, StatusTone badgeTone) = isBlocked
        ? (tr('blocked_status'), StatusTone.danger)
        : (isApproved
            ? (tr('verified_status'), StatusTone.success)
            : (isRejected
                ? (tr('failed_status'), StatusTone.danger)
                : (tr('not_inspected_status'), StatusTone.neutral)));

    return Container(
      decoration: _softCardDecoration(),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              if (capacity > 0)
                Text(
                  '$capacity ${tr('seats_word')}',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
              StatusBadge(
                label: badgeLabel,
                tone: badgeTone,
              ),
            ],
          ),
          if (typeKey != null) ...[
            const SizedBox(height: 4),
            Text(
              tr(typeKey),
              key: const Key('vehicle_type_text'),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
          if (capacity > 0) ...[
            const SizedBox(height: 14),
            Center(
              child: SeatPlan(
                seatCapacity: capacity,
                registeredRows: vehicle?.seatRows,
                semanticLabel:
                    tr('seat_plan_label').replaceAll('{count}', '$capacity'),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Text(
            '${profile.driver.name} • ${profile.displayOperatorName(tr)}',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            profile.driver.nationalId.isEmpty
                ? profile.driver.licenseNo
                : 'NID ${profile.driver.nationalId} • ${profile.driver.licenseNo}',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: AppTheme.textMuted,
            ),
          ),
          if (trimmedStation.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              trimmedStation,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: AppTheme.textMuted,
              ),
            ),
          ],
          if (routeLabel != null) ...[
            const SizedBox(height: 10),
            Row(
              key: const Key('registered_route_row'),
              children: [
                const Icon(
                  Icons.route_rounded,
                  size: 18,
                  color: AppTheme.brandTeal,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${tr('registered_route_label')}: $routeLabel',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _AprChecklistCard extends StatelessWidget {
  final List<AprCapabilityItem> checklist;
  final DriverVehicleSummary? vehicle;
  final String Function(String) tr;

  static const List<double> _stampAngles = <double>[-0.14, 0.09, -0.07];

  const _AprChecklistCard({
    required this.checklist,
    required this.vehicle,
    required this.tr,
  });

  @override
  Widget build(BuildContext context) {
    final decision = vehicle?.latestApprovalDecision?.trim();
    final isApproved = decision == 'Approved';
    final isRejected = decision == 'Rejected';
    final approvalCode = isApproved ? vehicle?.latestApprovalCode : null;

    final (String trailingText, Color trailingColor) =
        approvalCode != null && approvalCode.isNotEmpty
            ? (approvalCode, AppTheme.primaryTeal)
            : (isRejected
                ? (tr('failed_status'), AppTheme.dangerFg)
                : (isApproved
                    ? (tr('passed_status'), AppTheme.successFg)
                    : (tr('not_inspected_status'), AppTheme.textMuted)));

    return Container(
      key: const Key('apr_checklist_card'),
      decoration: _VehicleStatusScreenState._softCardDecoration(),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  tr('apr_capability_slip'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.brandTeal,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  trailingText,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: trailingColor,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              // HighlandPage (40) + card padding (36) = 76; 340 - 76 = 264.
              final isNarrow = constraints.maxWidth < 264;
              if (isNarrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < checklist.length; i++) ...[
                      if (i > 0) const SizedBox(height: 14),
                      _NarrowChecklistItem(
                        item: checklist[i],
                        angle: _stampAngles[i % _stampAngles.length],
                      ),
                    ],
                  ],
                );
              }
              return Center(
                child: Wrap(
                  alignment: WrapAlignment.spaceEvenly,
                  runAlignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 16,
                  children: [
                    for (var i = 0; i < checklist.length; i++)
                      _StampChecklistItem(
                        item: checklist[i],
                        angle: _stampAngles[i % _stampAngles.length],
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _StampChecklistItem extends StatelessWidget {
  final AprCapabilityItem item;
  final double angle;

  const _StampChecklistItem({
    required this.item,
    required this.angle,
  });

  @override
  Widget build(BuildContext context) {
    final color = CheckStamp.colorFor(item.status);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 100),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          CheckStamp(
            status: item.status,
            size: 92,
            angle: angle,
          ),
          const SizedBox(height: 10),
          Text(
            item.statusText,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            item.label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppTheme.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _NarrowChecklistItem extends StatelessWidget {
  final AprCapabilityItem item;
  final double angle;

  const _NarrowChecklistItem({
    required this.item,
    required this.angle,
  });

  @override
  Widget build(BuildContext context) {
    final color = CheckStamp.colorFor(item.status);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        CheckStamp(
          status: item.status,
          size: 56,
          angle: angle,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.statusText,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                item.label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RuleRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isDanger;

  const _RuleRow({
    required this.label,
    required this.value,
    required this.isDanger,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: AppTheme.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: isDanger ? AppTheme.dangerFg : AppTheme.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
