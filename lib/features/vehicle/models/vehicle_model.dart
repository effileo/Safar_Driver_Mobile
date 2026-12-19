import '../../trips/models/trip_model.dart';

class AprCapabilityItem {
  final String label;
  final String statusText;
  final bool passed;

  const AprCapabilityItem({
    required this.label,
    required this.statusText,
    required this.passed,
  });
}

class VehicleComplianceState {
  final DriverComplianceProfile profile;
  final List<AprCapabilityItem> checklist;

  const VehicleComplianceState({
    required this.profile,
    required this.checklist,
  });

  factory VehicleComplianceState.fromProfile(DriverComplianceProfile profile) {
    final vehicle = profile.primaryVehicle;
    final permitOk = vehicle?.isPermitValid ?? false;
    final aprOk = profile.canAnnounceTrip;

    return VehicleComplianceState(
      profile: profile,
      checklist: [
        AprCapabilityItem(
          label: 'Tires, Brakes & Lights',
          statusText: aprOk ? 'Passed' : 'Needs Check',
          passed: aprOk,
        ),
        AprCapabilityItem(
          label: 'Route Operating Permit',
          statusText: permitOk ? 'Active' : 'Expired',
          passed: permitOk,
        ),
        AprCapabilityItem(
          label: 'Driver License (${profile.driver.licenseNo})',
          statusText: profile.driver.isLicenseValid ? 'Valid' : 'Expired',
          passed: profile.driver.isLicenseValid,
        ),
        AprCapabilityItem(
          label: 'First Aid & Fire Kit',
          statusText: aprOk ? 'Verified' : 'Pending',
          passed: aprOk,
        ),
      ],
    );
  }
}
