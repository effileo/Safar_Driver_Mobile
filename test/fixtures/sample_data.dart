import 'package:safar_driver_mobile/features/earnings/services/earnings_service.dart';
import 'package:safar_driver_mobile/features/trips/models/trip_model.dart';
import 'package:safar_driver_mobile/shared/models/driver_model.dart';

/// Shared test fixtures moved out of production fallback code.
DriverModel sampleDriverModel({bool expiredLicense = false}) => DriverModel(
      id: 'drv-1',
      name: 'Fita Alemayehu',
      phone: '+251911482910',
      preferredLang: 'EN',
      isActive: true,
      nationalId: 'NID-8842-1903',
      licenseNo: 'PSV-ETH-A-49201',
      licenseExpiry: expiredLicense
          ? DateTime.now().subtract(const Duration(days: 10))
          : DateTime.now().add(const Duration(days: 180)),
      registeredByOperatorId: 'op-14',
    );

DriverVehicleSummary sampleVehicle({
  String id = 'veh-1',
  String plateNo = 'ET-3-B4821',
  int seatCapacity = 44,
  bool isPermitValid = true,
  String complianceStatus = 'VERIFIED',
  String? latestApprovalCode,
  String? latestApprovalDecision,
  String? latestApprovalReason,
}) =>
    DriverVehicleSummary(
      id: id,
      plateNo: plateNo,
      seatCapacity: seatCapacity,
      permitExpiry: isPermitValid
          ? DateTime.now().add(const Duration(days: 180))
          : DateTime.now().subtract(const Duration(days: 5)),
      isPermitValid: isPermitValid,
      complianceStatus: complianceStatus,
      latestApprovalCode: latestApprovalCode,
      latestApprovalDecision: latestApprovalDecision,
      latestApprovalReason: latestApprovalReason,
    );

DriverComplianceProfile sampleComplianceProfile({
  bool expiredLicense = false,
  List<DriverVehicleSummary>? vehicles,
  bool canAnnounceTrip = true,
  String aprStatus = 'APR_READY',
  List<String> complianceMessages = const [],
}) =>
    DriverComplianceProfile(
      driver: sampleDriverModel(expiredLicense: expiredLicense),
      stationName: 'Mercato',
      operatorName: 'Olit Oljira',
      vehicles: vehicles ?? [sampleVehicle()],
      canAnnounceTrip: canAnnounceTrip,
      aprStatus: aprStatus,
      complianceMessages: complianceMessages,
    );

SettlementsResponse sampleSettlementsResponse() => const SettlementsResponse(
      totalNetPayoutEtb: 24700.00,
      settledTripsCount: 1,
      pendingTripsCount: 0,
      settlements: [
        TripSettlementModel(
          tripId: 'TRP-2026-0842',
          origin: 'Mercato',
          destination: 'Hawassa',
          routeLabel: 'Mercato → Hawassa',
          stationName: 'Mercato Desk 02',
          plateNo: 'ET-3-B4821',
          tripStatus: 'Approved',
          officialFareEtb: 650,
          paidPassengers: 38,
          grossFaresEtb: 24700,
          mobileMoneyPax: 30,
          mobileMoneyEtb: 19500,
          walkInCashPax: 8,
          walkInCashEtb: 5200,
          taxPercent: 15,
          taxEtb: 3705,
          netDriverPayoutEtb: 20995,
          cashHandoverEtb: 5200,
          settlementStatus: 'SETTLED',
          settlementId: 'STL-2026-0418',
          verifiedByOperatorName: 'Olit Oljira',
        ),
      ],
    );
