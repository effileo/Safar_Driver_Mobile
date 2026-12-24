import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/saved_data_notice.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../trips/models/trip_model.dart';
import '../models/vehicle_model.dart';
import '../services/vehicle_service.dart';

/// Vehicle, Driver Identity & APR Compliance screen matching Figma Driver / 09 & 10.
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
  });

  @override
  State<VehicleStatusScreen> createState() => _VehicleStatusScreenState();
}

class _VehicleStatusScreenState extends State<VehicleStatusScreen> {
  VehicleComplianceState? _state;
  int _selectedVehicleIndex = 0;
  DateTime? _liveLoadedAt;
  bool _staleDueToUnreachable = false;
  bool _isLoading = false;
  String? _errorMessage;

  int _lastRefreshSignal = 0;

  @override
  void initState() {
    super.initState();
    _lastRefreshSignal = widget.refreshSignal;
    _state = widget.initialState;
    if (widget.initialState != null && !widget.initialState!.isFromCache) {
      _liveLoadedAt = DateTime.now();
    }
    widget.isServerUnreachableListenable?.addListener(_onServerReachabilityChanged);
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

  Future<void> _loadCompliance() async {
    final service = widget.vehicleService;
    if (service == null) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await service.fetchVehicleCompliance();
      if (!mounted) return;
      setState(() {
        _state = result;
        if (!result.isFromCache) {
          _liveLoadedAt = DateTime.now();
        }
        _staleDueToUnreachable = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(
        () => _errorMessage = AppLocalizations.formatApiError(
          e,
          widget.languageController.tr,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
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

  @override
  Widget build(BuildContext context) {
    final tr = widget.languageController.tr;
    final state = _state;

    return RefreshIndicator(
      onRefresh: _loadCompliance,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_isLoading) const LinearProgressIndicator(minHeight: 2),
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
            Card(
              color: AppTheme.dangerBg,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(color: AppTheme.dangerFg, fontSize: 12),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          SizedBox(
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
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                if (widget.onOpenProfile != null)
                  TextButton.icon(
                    key: const Key('vehicle_profile_btn'),
                    onPressed: widget.onOpenProfile,
                    icon: const Icon(Icons.person_outline, size: 18),
                    label: Text(tr('profile_title')),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (state == null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: _isLoading
                    ? Center(child: Text(tr('loading_vehicle_msg')))
                    : Column(
                        children: [
                          Text(
                            _errorMessage ?? tr('loading_vehicle_msg'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AppTheme.textSecondary),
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
              ),
            )
          else ...[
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
                        onSelected: (_) => setState(() => _selectedVehicleIndex = entry.key),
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
      ),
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
            borderRadius: BorderRadius.circular(14),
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
                    fontSize: 12.5,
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
        variant: PrimaryButtonVariant.outlined,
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
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.dangerBg,
          borderRadius: BorderRadius.circular(14),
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
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  StatusBadge(label: tr('flagged_status'), tone: StatusTone.danger),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (profile.complianceMessages.isEmpty)
              Text(
                tr('blocked_default_msg'),
                style: const TextStyle(color: AppTheme.dangerFg, fontSize: 12, height: 1.4),
              )
            else
              ...profile.complianceMessages.map(
                (msg) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '• $msg',
                    style: const TextStyle(
                      color: AppTheme.dangerFg,
                      fontSize: 12,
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
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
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
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textMuted,
                      ),
                    ),
                    StatusBadge(label: tr('pending_renewal'), tone: StatusTone.warning),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              if (vehicle != null && vehicle.seatCapacity > 0) ...[
                _RuleRow(
                  label: tr('seat_limit_check'),
                  value: '${tr('max_prefix')} ${vehicle.seatCapacity} ${tr('seats_word')}',
                  isDanger: false,
                ),
                const SizedBox(height: 6),
              ],
              _RuleRow(
                label: tr('verification_status'),
                value: tr('pending_operator'),
                isDanger: true,
              ),
            ],
          ),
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
    final idx = _selectedVehicleIndex < profile.vehicles.length ? _selectedVehicleIndex : 0;
    return profile.vehicles[idx];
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
    final subtitleParts = <String>[
      if (capacity > 0) '$capacity ${tr('seats_word')}',
      if (trimmedStation.isNotEmpty) trimmedStation,
    ];
    final (String badgeLabel, StatusTone badgeTone) = isBlocked
        ? (tr('blocked_status'), StatusTone.danger)
        : (isApproved
            ? (tr('verified_status'), StatusTone.success)
            : (isRejected
                ? (tr('failed_status'), StatusTone.danger)
                : (tr('not_inspected_status'), StatusTone.neutral)));
    final (Color iconBg, Color iconBorder, Color iconFg) = isBlocked || isRejected
        ? (AppTheme.dangerBg, AppTheme.dangerBorder, AppTheme.dangerFg)
        : (isApproved
            ? (AppTheme.mintSurface, AppTheme.mintBorder, AppTheme.accentLime)
            : (AppTheme.elevatedSurface, AppTheme.borderSlate, AppTheme.textSecondary));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: iconBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: iconBorder,
                          ),
                        ),
                        child: Icon(
                          Icons.directions_bus_filled_rounded,
                          color: iconFg,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              vehicle?.plateNo ?? tr('no_vehicle'),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            if (subtitleParts.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                subtitleParts.join(' • '),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                StatusBadge(
                  label: badgeLabel,
                  tone: badgeTone,
                ),
              ],
            ),
            const Divider(height: 22),
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppTheme.mintSurface,
                  child: Text(
                    profile.driver.initials,
                    style: const TextStyle(
                      color: AppTheme.primaryTeal,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${profile.driver.name} • ${profile.displayOperatorName(tr)}',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'NID ${profile.driver.nationalId} • ${profile.driver.licenseNo}',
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

class _AprChecklistCard extends StatelessWidget {
  final List<AprCapabilityItem> checklist;
  final DriverVehicleSummary? vehicle;
  final String Function(String) tr;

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

    return Card(
      key: const Key('apr_checklist_card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    tr('apr_capability_slip'),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  trailingText,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: trailingColor,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...checklist.map(
              (item) {
                final (IconData icon, Color color) = switch (item.status) {
                  AprCheckStatus.passed => (Icons.check_circle_outline, AppTheme.successFg),
                  AprCheckStatus.failed => (Icons.error_outline, AppTheme.dangerFg),
                  AprCheckStatus.neutral => (Icons.remove_circle_outline, AppTheme.textMuted),
                };
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Icon(icon, size: 16, color: color),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                item.label,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        item.statusText,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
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
            style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: isDanger ? AppTheme.dangerFg : AppTheme.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
