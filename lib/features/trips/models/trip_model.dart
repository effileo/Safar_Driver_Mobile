import '../../../core/l10n/app_localizations.dart';
import '../../../core/utils/ethiopian_time.dart';
import '../../../shared/models/driver_model.dart';
import 'vehicle_layout.dart';

class DriverTripModel {
  final String id;
  final String routeId;
  final String origin;
  final String originStationName;
  final String destination;
  final String destinationStationName;
  final String route;
  final String departureTime;
  final DateTime? plannedDeparture;
  final DateTime? estimatedDeparture;
  final int totalDelayMinutes;
  final String plateNo;
  final int bookedSeats;
  final int lockedSeats;
  final int capacity;

  /// Registered seat rows of the minibus; null when not registered.
  final List<VehicleSeatRow>? seatRows;
  final double officialFareEtb;
  final String status;
  final bool isFlagged;
  final String? approvalCode;
  final String? approvalDecision;
  final String? approvalReason;
  final String? delayOrCancelNote;

  const DriverTripModel({
    required this.id,
    this.routeId = '',
    this.origin = '',
    this.originStationName = '',
    this.destination = '',
    this.destinationStationName = '',
    required this.route,
    required this.departureTime,
    this.plannedDeparture,
    this.estimatedDeparture,
    this.totalDelayMinutes = 0,
    this.plateNo = '',
    required this.bookedSeats,
    this.lockedSeats = 0,
    required this.capacity,
    this.seatRows,
    this.officialFareEtb = 0,
    required this.status,
    this.isFlagged = false,
    this.approvalCode,
    this.approvalDecision,
    this.approvalReason,
    this.delayOrCancelNote,
  });

  bool get hasDelay => totalDelayMinutes > 0;

  DateTime? get effectiveEstimatedDeparture =>
      estimatedDeparture ??
      (totalDelayMinutes > 0 && plannedDeparture != null
          ? plannedDeparture!.add(Duration(minutes: totalDelayMinutes))
          : null);

  int get availableSeats {
    final free = capacity - bookedSeats - lockedSeats;
    return free < 0 ? 0 : free;
  }

  factory DriverTripModel.fromJson(Map<String, dynamic> json) {
    final origin = (json['origin'] as String?) ?? '';
    final destination = (json['destination'] as String?) ?? '';
    final plannedStr = json['plannedDeparture'] as String?;
    final planned = plannedStr != null ? DateTime.tryParse(plannedStr) : null;
    final estimatedStr = json['estimatedDeparture'] as String?;
    final estimated =
        estimatedStr != null ? DateTime.tryParse(estimatedStr) : null;
    final formattedDep =
        planned != null ? EthiopianTime.formatTime(planned) : '';

    return DriverTripModel(
      id: (json['id'] as String?) ?? '',
      routeId: (json['routeId'] as String?) ?? '',
      origin: origin,
      originStationName: (json['originStationName'] as String?) ?? origin,
      destination: destination,
      destinationStationName: (json['destinationStationName'] as String?) ?? destination,
      route: origin.isNotEmpty && destination.isNotEmpty
          ? '$origin → $destination'
          : ((json['route'] as String?) ?? ''),
      departureTime: formattedDep,
      plannedDeparture: planned,
      estimatedDeparture: estimated,
      totalDelayMinutes: (json['totalDelayMinutes'] as num?)?.toInt() ?? 0,
      plateNo: (json['plateNo'] as String?) ?? '',
      bookedSeats: (json['bookedSeats'] as num?)?.toInt() ?? 0,
      lockedSeats: (json['lockedSeats'] as num?)?.toInt() ?? 0,
      capacity: (json['capacity'] as num?)?.toInt() ?? 0,
      seatRows: VehicleSeatRow.listFromJson(
        json['seatRows'],
        (json['capacity'] as num?)?.toInt() ?? 0,
      ),
      officialFareEtb: (json['officialFareEtb'] as num?)?.toDouble() ?? 0,
      status: (json['status'] as String?) ?? 'Announced',
      isFlagged: (json['isFlagged'] as bool?) ?? false,
      approvalCode: json['approvalCode'] as String?,
      approvalDecision: json['approvalDecision'] as String?,
      approvalReason: json['approvalReason'] as String?,
      delayOrCancelNote: json['delayOrCancelNote'] as String?,
    );
  }
}

class DemandTimeSlot {
  final String windowKey;
  final String label;
  final int reservedSeats;
  final int requestedSeats;
  final int totalWaiting;

  const DemandTimeSlot({
    required this.windowKey,
    required this.label,
    required this.reservedSeats,
    required this.requestedSeats,
    required this.totalWaiting,
  });

  factory DemandTimeSlot.fromJson(Map<String, dynamic> json) {
    return DemandTimeSlot(
      windowKey: (json['windowKey'] as String?) ?? '',
      label: (json['label'] as String?) ?? '',
      reservedSeats: (json['reservedSeats'] as num?)?.toInt() ?? 0,
      requestedSeats: (json['requestedSeats'] as num?)?.toInt() ?? 0,
      totalWaiting: (json['totalWaiting'] as num?)?.toInt() ?? 0,
    );
  }
}

class DirectionDemand {
  final String? routeId;
  final String origin;
  final String originStationName;
  final String destination;
  final String destinationStationName;
  final double officialFareEtb;
  final int reservedSeats;
  final int requestedSeats;
  final int totalWaiting;
  final List<DemandTimeSlot> timeWindows;

  const DirectionDemand({
    required this.routeId,
    required this.origin,
    required this.originStationName,
    required this.destination,
    required this.destinationStationName,
    required this.officialFareEtb,
    required this.reservedSeats,
    required this.requestedSeats,
    required this.totalWaiting,
    required this.timeWindows,
  });

  factory DirectionDemand.fromJson(Map<String, dynamic> json) {
    final slotsRaw = (json['timeWindows'] as List<dynamic>?) ?? const <dynamic>[];
    return DirectionDemand(
      routeId: json['routeId'] as String?,
      origin: (json['origin'] as String?) ?? '',
      originStationName: (json['originStationName'] as String?) ?? '',
      destination: (json['destination'] as String?) ?? '',
      destinationStationName: (json['destinationStationName'] as String?) ?? '',
      officialFareEtb: (json['officialFareEtb'] as num?)?.toDouble() ?? 0,
      reservedSeats: (json['reservedSeats'] as num?)?.toInt() ?? 0,
      requestedSeats: (json['requestedSeats'] as num?)?.toInt() ?? 0,
      totalWaiting: (json['totalWaiting'] as num?)?.toInt() ?? 0,
      timeWindows: slotsRaw
          .whereType<Map<String, dynamic>>()
          .map(DemandTimeSlot.fromJson)
          .toList(),
    );
  }
}

class CorridorDemand {
  final String corridorKey;
  final String label;
  final double officialFareEtb;
  final int? distanceKm;
  final int? estimatedDurationMinutes;
  final DirectionDemand outbound;
  final DirectionDemand returnDirection;
  final int totalWaiting;

  const CorridorDemand({
    required this.corridorKey,
    required this.label,
    required this.officialFareEtb,
    required this.distanceKm,
    this.estimatedDurationMinutes,
    required this.outbound,
    required this.returnDirection,
    required this.totalWaiting,
  });

  factory CorridorDemand.fromJson(Map<String, dynamic> json) {
    return CorridorDemand(
      corridorKey: (json['corridorKey'] as String?) ?? '',
      label: (json['label'] as String?) ?? '',
      officialFareEtb: (json['officialFareEtb'] as num?)?.toDouble() ?? 0,
      distanceKm: (json['distanceKm'] as num?)?.toInt(),
      estimatedDurationMinutes:
          (json['estimatedDurationMinutes'] as num?)?.toInt(),
      outbound: DirectionDemand.fromJson(
        (json['outbound'] as Map<String, dynamic>?) ?? const <String, dynamic>{},
      ),
      returnDirection: DirectionDemand.fromJson(
        (json['returnDirection'] as Map<String, dynamic>?) ?? const <String, dynamic>{},
      ),
      totalWaiting: (json['totalWaiting'] as num?)?.toInt() ?? 0,
    );
  }
}

class DemandResponse {
  final String date;
  final List<CorridorDemand> corridors;
  final bool isEmpty;
  final bool isFromCache;
  final DateTime? cachedAt;

  const DemandResponse({
    required this.date,
    required this.corridors,
    required this.isEmpty,
    this.isFromCache = false,
    this.cachedAt,
  });

  factory DemandResponse.fromJson(
    Map<String, dynamic> json, {
    bool isFromCache = false,
    DateTime? cachedAt,
  }) {
    final listRaw = (json['corridors'] as List<dynamic>?) ?? const <dynamic>[];
    final corridors = listRaw
        .whereType<Map<String, dynamic>>()
        .map(CorridorDemand.fromJson)
        .toList();
    return DemandResponse(
      date: (json['date'] as String?) ?? '',
      corridors: corridors,
      isEmpty: (json['isEmpty'] as bool?) ?? corridors.every((c) => c.totalWaiting == 0),
      isFromCache: isFromCache,
      cachedAt: cachedAt,
    );
  }
}

class DriverVehicleSummary {
  final String id;
  final String plateNo;
  final int seatCapacity;

  /// Type and seat rows from the registration; null when not registered.
  final String? vehicleType;
  final List<VehicleSeatRow>? seatRows;
  final DateTime permitExpiry;
  final bool isPermitValid;
  final String complianceStatus;
  final String? latestApprovalCode;
  final String? latestApprovalDecision;
  final String? latestApprovalReason;

  const DriverVehicleSummary({
    required this.id,
    required this.plateNo,
    required this.seatCapacity,
    this.vehicleType,
    this.seatRows,
    required this.permitExpiry,
    required this.isPermitValid,
    required this.complianceStatus,
    this.latestApprovalCode,
    this.latestApprovalDecision,
    this.latestApprovalReason,
  });

  factory DriverVehicleSummary.fromJson(Map<String, dynamic> json) {
    final approval = json['latestApproval'] as Map<String, dynamic>?;
    final expiryStr = json['permitExpiry'] as String?;
    return DriverVehicleSummary(
      id: (json['id'] as String?) ?? '',
      plateNo: (json['plateNo'] as String?) ?? '',
      seatCapacity: (json['seatCapacity'] as num?)?.toInt() ?? 0,
      vehicleType: json['vehicleType'] as String?,
      seatRows: VehicleSeatRow.listFromJson(
        json['seatRows'],
        (json['seatCapacity'] as num?)?.toInt() ?? 0,
      ),
      permitExpiry: expiryStr != null
          ? (DateTime.tryParse(expiryStr) ?? DateTime.now())
          : DateTime.now(),
      isPermitValid: (json['isPermitValid'] as bool?) ?? false,
      complianceStatus: (json['complianceStatus'] as String?) ?? 'FLAGGED',
      latestApprovalCode: approval?['approvalCode'] as String?,
      latestApprovalDecision: approval?['decision'] as String?,
      latestApprovalReason: approval?['reason'] as String?,
    );
  }
}

class DriverComplianceProfile {
  final DriverModel driver;
  final String stationName;
  final String operatorName;
  final List<DriverVehicleSummary> vehicles;
  final bool canAnnounceTrip;
  final String aprStatus;
  /// Problems as written by the server, except a missing route.
  final List<String> complianceMessages;

  /// Cities of the one route the driver is registered on, such as
  /// `Addis Ababa ↔ Hawassa`; null when none is registered.
  final String? assignedRouteLabel;

  /// The server says that this driver has no registered route.
  final bool hasNoRoute;
  final bool isFromCache;
  final DateTime? cachedAt;

  const DriverComplianceProfile({
    required this.driver,
    required this.stationName,
    required this.operatorName,
    required this.vehicles,
    required this.canAnnounceTrip,
    required this.aprStatus,
    required this.complianceMessages,
    this.assignedRouteLabel,
    this.hasNoRoute = false,
    this.isFromCache = false,
    this.cachedAt,
  });

  DriverVehicleSummary? get primaryVehicle => vehicles.isNotEmpty ? vehicles.first : null;

  String displayOperatorName(String Function(String) tr) =>
      operatorName.isNotEmpty ? operatorName : tr('station_operator_suffix');

  List<String> localizedComplianceMessages(String Function(String) tr) => [
        if (hasNoRoute) tr('error_route_not_assigned'),
        ...complianceMessages,
      ];

  factory DriverComplianceProfile.fromJson(
    Map<String, dynamic> json, {
    bool isFromCache = false,
    DateTime? cachedAt,
  }) {
    final operatorJson = json['registeredByOperator'] as Map<String, dynamic>?;
    final stationJson = operatorJson?['assignedStation'] as Map<String, dynamic>?;
    final vehiclesRaw = (json['vehicles'] as List<dynamic>?) ?? const <dynamic>[];
    final complianceJson = (json['compliance'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    final errors = ((complianceJson['complianceErrors'] as List<dynamic>?) ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>();
    final routeJson = json['assignedRoute'] as Map<String, dynamic>?;

    return DriverComplianceProfile(
      driver: DriverModel.fromJson(
        (json['driver'] as Map<String, dynamic>?) ?? const <String, dynamic>{},
      ),
      operatorName: (operatorJson?['name'] as String?)?.trim() ?? '',
      stationName: (stationJson?['name'] as String?) ?? '',
      vehicles: vehiclesRaw
          .whereType<Map<String, dynamic>>()
          .map(DriverVehicleSummary.fromJson)
          .toList(),
      canAnnounceTrip: (complianceJson['canAnnounceTrip'] as bool?) ?? false,
      aprStatus: (complianceJson['aprStatus'] as String?) ?? 'BLOCKED',
      complianceMessages: errors
          .where((e) => e['code'] != 'ROUTE_NOT_ASSIGNED')
          .map((e) => (e['message'] as String?) ?? '')
          .where((m) => m.isNotEmpty)
          .toList(),
      assignedRouteLabel: routeJson == null
          ? null
          : '${routeJson['origin']} ↔ ${routeJson['destination']}',
      hasNoRoute: errors.any((e) => e['code'] == 'ROUTE_NOT_ASSIGNED'),
      isFromCache: isFromCache,
      cachedAt: cachedAt,
    );
  }
}

class ManifestPassengerItem {
  final String reservationId;
  final int seatNo;
  final String passengerName;
  final String bookingCode;
  final String channel;
  final String status;

  /// `Digital` or `Cash` once paid, otherwise null.
  final String? paidWith;
  final DateTime? lockedUntil;

  const ManifestPassengerItem({
    required this.reservationId,
    required this.seatNo,
    required this.passengerName,
    required this.bookingCode,
    required this.channel,
    required this.status,
    this.paidWith,
    this.lockedUntil,
  });

  String get channelLabelKey {
    switch (channel) {
      case 'USSD':
        return 'channel_ussd';
      case 'WalkIn':
        return 'channel_walk_in';
      case 'Web':
        return 'channel_web_mobile_money';
      case 'Mobile':
      default:
        return 'channel_mobile_money';
    }
  }

  String get channelLabel => AppLocalizations.translate('EN', channelLabelKey);

  String localizedChannelLabel(String Function(String) tr) => tr(channelLabelKey);

  /// Booking code, how it was booked and, once paid, how it was paid.
  String bookingLine(String Function(String) tr) => [
        bookingCode,
        localizedChannelLabel(tr),
        if (paidWith == 'Digital') tr('paid_digital'),
        if (paidWith == 'Cash') tr('paid_cash'),
      ].join(' • ');

  String displayPassengerName(String Function(String) tr) =>
      passengerName.isNotEmpty ? passengerName : tr('passenger_word');

  factory ManifestPassengerItem.fromJson(Map<String, dynamic> json) {
    final lockedStr = json['lockedUntil'] as String?;
    return ManifestPassengerItem(
      reservationId: (json['reservationId'] as String?) ?? '',
      seatNo: (json['seatNo'] as num?)?.toInt() ?? 1,
      passengerName: (json['passengerName'] as String?)?.trim() ?? '',
      bookingCode: (json['bookingCode'] as String?) ?? '',
      channel: (json['channel'] as String?) ?? 'Mobile',
      status: (json['status'] as String?) ?? 'Confirmed',
      paidWith: json['paidWith'] as String?,
      lockedUntil: lockedStr != null ? DateTime.tryParse(lockedStr) : null,
    );
  }
}

class TripManifestResponse {
  final DriverTripModel trip;
  final List<ManifestPassengerItem> manifest;
  final bool isFromCache;
  final DateTime? cachedAt;

  const TripManifestResponse({
    required this.trip,
    required this.manifest,
    this.isFromCache = false,
    this.cachedAt,
  });

  factory TripManifestResponse.fromJson(
    Map<String, dynamic> json, {
    bool isFromCache = false,
    DateTime? cachedAt,
  }) {
    final tripJson = (json['trip'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    final listRaw = (json['manifest'] as List<dynamic>?) ?? const <dynamic>[];
    final items = listRaw
        .whereType<Map<String, dynamic>>()
        .map(ManifestPassengerItem.fromJson)
        .toList();

    final plannedStr = tripJson['plannedDeparture'] as String?;
    final estimatedStr = tripJson['estimatedDeparture'] as String?;
    final mappedTrip = DriverTripModel(
      id: (tripJson['id'] as String?) ?? '',
      origin: (tripJson['origin'] as String?) ?? '',
      originStationName: (tripJson['originStationName'] as String?) ?? '',
      destination: (tripJson['destination'] as String?) ?? '',
      destinationStationName: (tripJson['destinationStationName'] as String?) ?? '',
      route: '${(tripJson['origin'] as String?) ?? ''} → ${(tripJson['destination'] as String?) ?? ''}',
      departureTime: _formatTime(plannedStr),
      plannedDeparture: plannedStr != null ? DateTime.tryParse(plannedStr) : null,
      estimatedDeparture:
          estimatedStr != null ? DateTime.tryParse(estimatedStr) : null,
      totalDelayMinutes: (tripJson['totalDelayMinutes'] as num?)?.toInt() ?? 0,
      plateNo: (tripJson['plateNo'] as String?) ?? '',
      bookedSeats: (tripJson['confirmedSeats'] as num?)?.toInt() ?? items.length,
      lockedSeats: (tripJson['lockedSeats'] as num?)?.toInt() ?? 0,
      capacity: (tripJson['capacity'] as num?)?.toInt() ?? 0,
      seatRows: VehicleSeatRow.listFromJson(
        tripJson['seatRows'],
        (tripJson['capacity'] as num?)?.toInt() ?? 0,
      ),
      officialFareEtb: (tripJson['officialFareEtb'] as num?)?.toDouble() ?? 0,
      status: (tripJson['status'] as String?) ?? 'Announced',
      isFlagged: (tripJson['isFlagged'] as bool?) ?? false,
      approvalCode: tripJson['approvalCode'] as String?,
      approvalDecision: tripJson['approvalDecision'] as String?,
      approvalReason: tripJson['approvalReason'] as String?,
      delayOrCancelNote: tripJson['delayOrCancelNote'] as String?,
    );

    return TripManifestResponse(
      trip: mappedTrip,
      manifest: items,
      isFromCache: isFromCache,
      cachedAt: cachedAt,
    );
  }

  static String _formatTime(String? iso) {
    if (iso == null) return '';
    final dt = DateTime.tryParse(iso);
    if (dt == null) return '';
    return EthiopianTime.formatTime(dt);
  }
}

class DriverTripsResult {
  final List<DriverTripModel> trips;
  final bool isFromCache;
  final DateTime? cachedAt;

  const DriverTripsResult({
    required this.trips,
    this.isFromCache = false,
    this.cachedAt,
  });
}

class TripStatusUpdateResult {
  final String tripId;
  final String status;
  final String delayOrCancelNote;
  final int notificationsSent;
  final int refundsInitiated;
  final int totalDelayMinutes;
  final DateTime? estimatedDeparture;

  const TripStatusUpdateResult({
    required this.tripId,
    required this.status,
    required this.delayOrCancelNote,
    required this.notificationsSent,
    required this.refundsInitiated,
    this.totalDelayMinutes = 0,
    this.estimatedDeparture,
  });

  factory TripStatusUpdateResult.fromJson(Map<String, dynamic> json) {
    final estimatedStr = json['estimatedDeparture'] as String?;
    return TripStatusUpdateResult(
      tripId: (json['tripId'] as String?) ?? '',
      status: (json['status'] as String?) ?? '',
      delayOrCancelNote: (json['delayOrCancelNote'] as String?) ?? '',
      notificationsSent: (json['notificationsSent'] as num?)?.toInt() ?? 0,
      refundsInitiated: (json['refundsInitiated'] as num?)?.toInt() ?? 0,
      totalDelayMinutes: (json['totalDelayMinutes'] as num?)?.toInt() ?? 0,
      estimatedDeparture:
          estimatedStr != null ? DateTime.tryParse(estimatedStr) : null,
    );
  }
}
