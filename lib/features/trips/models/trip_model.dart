import '../../../shared/models/driver_model.dart';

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
  final String plateNo;
  final int bookedSeats;
  final int lockedSeats;
  final int capacity;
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
    this.plateNo = '',
    required this.bookedSeats,
    this.lockedSeats = 0,
    required this.capacity,
    this.officialFareEtb = 0,
    required this.status,
    this.isFlagged = false,
    this.approvalCode,
    this.approvalDecision,
    this.approvalReason,
    this.delayOrCancelNote,
  });

  int get availableSeats {
    final free = capacity - bookedSeats - lockedSeats;
    return free < 0 ? 0 : free;
  }

  factory DriverTripModel.fromJson(Map<String, dynamic> json) {
    final origin = (json['origin'] as String?) ?? '';
    final destination = (json['destination'] as String?) ?? '';
    final plannedStr = json['plannedDeparture'] as String?;
    final planned = plannedStr != null ? DateTime.tryParse(plannedStr) : null;
    final formattedDep = planned != null
        ? '${planned.toLocal().hour.toString().padLeft(2, '0')}:${planned.toLocal().minute.toString().padLeft(2, '0')}'
        : '';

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
      plateNo: (json['plateNo'] as String?) ?? '',
      bookedSeats: (json['bookedSeats'] as num?)?.toInt() ?? 0,
      lockedSeats: (json['lockedSeats'] as num?)?.toInt() ?? 0,
      capacity: (json['capacity'] as num?)?.toInt() ?? 44,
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

class RouteDemandSummary {
  final String route;
  final int outboundBooked;
  final int outboundRequests;
  final int returnBooked;
  final int returnRequests;

  const RouteDemandSummary({
    required this.route,
    required this.outboundBooked,
    required this.outboundRequests,
    required this.returnBooked,
    required this.returnRequests,
  });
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
  final DirectionDemand outbound;
  final DirectionDemand returnDirection;
  final int totalWaiting;

  const CorridorDemand({
    required this.corridorKey,
    required this.label,
    required this.officialFareEtb,
    required this.distanceKm,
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
      seatCapacity: (json['seatCapacity'] as num?)?.toInt() ?? 44,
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
  final List<String> complianceMessages;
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
    this.isFromCache = false,
    this.cachedAt,
  });

  DriverVehicleSummary? get primaryVehicle => vehicles.isNotEmpty ? vehicles.first : null;

  factory DriverComplianceProfile.fromJson(
    Map<String, dynamic> json, {
    bool isFromCache = false,
    DateTime? cachedAt,
  }) {
    final operatorJson = json['registeredByOperator'] as Map<String, dynamic>?;
    final stationJson = operatorJson?['assignedStation'] as Map<String, dynamic>?;
    final vehiclesRaw = (json['vehicles'] as List<dynamic>?) ?? const <dynamic>[];
    final complianceJson = (json['compliance'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    final errorsRaw = (complianceJson['complianceErrors'] as List<dynamic>?) ?? const <dynamic>[];

    return DriverComplianceProfile(
      driver: DriverModel.fromJson(
        (json['driver'] as Map<String, dynamic>?) ?? const <String, dynamic>{},
      ),
      operatorName: (operatorJson?['name'] as String?) ?? 'Station Operator',
      stationName: (stationJson?['name'] as String?) ?? 'Mercato',
      vehicles: vehiclesRaw
          .whereType<Map<String, dynamic>>()
          .map(DriverVehicleSummary.fromJson)
          .toList(),
      canAnnounceTrip: (complianceJson['canAnnounceTrip'] as bool?) ?? false,
      aprStatus: (complianceJson['aprStatus'] as String?) ?? 'BLOCKED',
      complianceMessages: errorsRaw
          .whereType<Map<String, dynamic>>()
          .map((e) => (e['message'] as String?) ?? '')
          .where((m) => m.isNotEmpty)
          .toList(),
      isFromCache: isFromCache,
      cachedAt: cachedAt,
    );
  }
}
