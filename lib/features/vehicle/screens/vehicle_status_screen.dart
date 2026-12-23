import 'package:flutter/material.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/primary_button.dart';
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

  const VehicleStatusScreen({
    super.key,
    this.vehicleService,
    required this.languageController,
    this.initialState,
    this.onOpenProfile,
    this.refreshSignal = 0,
  });

  @override
  State<VehicleStatusScreen> createState() => _VehicleStatusScreenState();
}

class _VehicleStatusScreenState extends State<VehicleStatusScreen> {
  VehicleComplianceState? _state;
  int _selectedVehicleIndex = 0;
  bool _isLoading = false;
  String? _errorMessage;

  int _lastRefreshSignal = 0;

  @override
  void initState() {
    super.initState();
    _lastRefreshSignal = widget.refreshSignal;
    _state = widget.initialState;
    if (widget.vehicleService != null && widget.initialState == null) {
      _loadCompliance();
    }
  }

  @override
  void didUpdateWidget(covariant VehicleStatusScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshSignal != _lastRefreshSignal) {
      _lastRefreshSignal = widget.refreshSignal;
      if (widget.vehicleService != null) {
        _loadCompliance();
      }
    }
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
      setState(() => _state = result);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showOperatorContactDialog(String stationName) {
    final tr = widget.languageController.tr;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$stationName ${tr('station_operator_suffix')}'),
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                  onPressed: widget.onOpenProfile,
                  icon: const Icon(Icons.person_outline, size: 18),
                  label: Text(tr('profile_title')),
                ),
            ],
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
            if (state.profile.canAnnounceTrip)
              ..._buildVerifiedView(state, tr)
            else
              ..._buildBlockedView(state, tr),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildVerifiedView(
    VehicleComplianceState state,
    String Function(String) tr,
  ) {
    final profile = state.profile;
    final vehicle = _selectedVehicle(profile);

    return [
      _buildIdentityCard(profile, vehicle, isVerified: true, tr: tr),
      const SizedBox(height: 14),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    tr('apr_capability_slip'),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: AppTheme.textMuted,
                    ),
                  ),
                  Text(
                    vehicle?.latestApprovalCode ?? 'APR-READY',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppTheme.primaryTeal,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ...state.checklist.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            item.passed ? Icons.check_circle_outline : Icons.error_outline,
                            size: 16,
                            color: item.passed ? AppTheme.successFg : AppTheme.dangerFg,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            item.label,
                            style: const TextStyle(fontSize: 13, color: AppTheme.textPrimary),
                          ),
                        ],
                      ),
                      Text(
                        item.statusText,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: item.passed ? AppTheme.successFg : AppTheme.dangerFg,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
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

    return [
      _buildIdentityCard(profile, vehicle, isVerified: false, tr: tr),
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
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
            const SizedBox(height: 8),
            if (profile.complianceMessages.isEmpty)
              const Text(
                'Trip announcements and departures are locked until renewed by your Station Operator.',
                style: TextStyle(color: AppTheme.dangerFg, fontSize: 12, height: 1.4),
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
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
              const SizedBox(height: 10),
              _RuleRow(
                label: tr('seat_limit_check'),
                value: 'Max ${vehicle?.seatCapacity ?? 44} ${tr('seats_word')}',
                isDanger: false,
              ),
              const SizedBox(height: 6),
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
        label: '${tr('contact_prefix')} ${profile.stationName} ${tr('station_operator_suffix')}',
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
    required bool isVerified,
    required String Function(String) tr,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: isVerified ? AppTheme.mintSurface : AppTheme.dangerBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isVerified ? AppTheme.mintBorder : AppTheme.dangerBorder,
                        ),
                      ),
                      child: Icon(
                        Icons.directions_bus_filled_rounded,
                        color: isVerified ? AppTheme.accentLime : AppTheme.dangerFg,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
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
                        const SizedBox(height: 2),
                        Text(
                          '${vehicle?.seatCapacity ?? 0} ${tr('seats_word')} • ${profile.stationName}',
                          style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                        ),
                      ],
                    ),
                  ],
                ),
                StatusBadge(
                  label: isVerified ? tr('verified_status') : tr('blocked_status'),
                  tone: isVerified ? StatusTone.success : StatusTone.danger,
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
                        '${profile.driver.name} • ${profile.operatorName}',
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
        Text(label, style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: isDanger ? AppTheme.dangerFg : AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }
}
