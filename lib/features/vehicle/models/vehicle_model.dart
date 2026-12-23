import '../../../core/l10n/app_localizations.dart';
import '../../trips/models/trip_model.dart';

enum AprCheckStatus { passed, failed, neutral }

class AprCapabilityItem {
  final String label;
  final String statusText;
  final AprCheckStatus status;

  const AprCapabilityItem({
    required this.label,
    required this.statusText,
    required this.status,
  });
}

class VehicleComplianceState {
  final DriverComplianceProfile profile;
  final List<AprCapabilityItem> checklist;
  final bool isFromCache;
  final DateTime? cachedAt;

  const VehicleComplianceState({
    required this.profile,
    required this.checklist,
    this.isFromCache = false,
    this.cachedAt,
  });

  static List<AprCapabilityItem> buildChecklist(
    DriverComplianceProfile profile, {
    DriverVehicleSummary? vehicle,
    String Function(String)? tr,
  }) {
    final translate = tr ?? (String key) => AppLocalizations.translate('EN', key);
    final selected = vehicle;
    final decision = selected?.latestApprovalDecision?.trim();

    final AprCapabilityItem permitItem;
    if (selected == null) {
      permitItem = AprCapabilityItem(
        label: translate('route_permit_label'),
        statusText: translate('no_vehicle'),
        status: AprCheckStatus.neutral,
      );
    } else {
      permitItem = AprCapabilityItem(
        label: translate('route_permit_label'),
        statusText: selected.isPermitValid
            ? translate('active_status')
            : translate('expired_status'),
        status: selected.isPermitValid
            ? AprCheckStatus.passed
            : AprCheckStatus.failed,
      );
    }

    final licenseValid = profile.driver.isLicenseValid;
    final licenseItem = AprCapabilityItem(
      label: '${translate('driver_license_label')} (${profile.driver.licenseNo})',
      statusText: licenseValid
          ? translate('valid_status')
          : translate('expired_status'),
      status: licenseValid ? AprCheckStatus.passed : AprCheckStatus.failed,
    );

    final AprCapabilityItem stationCheckItem;
    if (decision == 'Approved') {
      stationCheckItem = AprCapabilityItem(
        label: translate('last_station_check_label'),
        statusText: translate('passed_status'),
        status: AprCheckStatus.passed,
      );
    } else if (decision == 'Rejected') {
      stationCheckItem = AprCapabilityItem(
        label: translate('last_station_check_label'),
        statusText: translate('failed_status'),
        status: AprCheckStatus.failed,
      );
    } else {
      stationCheckItem = AprCapabilityItem(
        label: translate('last_station_check_label'),
        statusText: translate('not_inspected_status'),
        status: AprCheckStatus.neutral,
      );
    }

    return [permitItem, licenseItem, stationCheckItem];
  }

  factory VehicleComplianceState.fromProfile(
    DriverComplianceProfile profile, {
    bool? isFromCache,
    DateTime? cachedAt,
  }) {
    return VehicleComplianceState(
      profile: profile,
      checklist: buildChecklist(profile, vehicle: profile.primaryVehicle),
      isFromCache: isFromCache ?? profile.isFromCache,
      cachedAt: cachedAt ?? profile.cachedAt,
    );
  }
}
