enum DriverAlertType {
  tripApproved,
  tripRejected,
  queueApproved,
  queueRejected,
  settlementPaid,
  demandHigh;

  static DriverAlertType? fromWire(Object? raw) {
    if (raw is! String) return null;
    switch (raw.trim()) {
      case 'TRIP_APPROVED':
        return DriverAlertType.tripApproved;
      case 'TRIP_REJECTED':
        return DriverAlertType.tripRejected;
      case 'QUEUE_APPROVED':
        return DriverAlertType.queueApproved;
      case 'QUEUE_REJECTED':
        return DriverAlertType.queueRejected;
      case 'SETTLEMENT_PAID':
        return DriverAlertType.settlementPaid;
      case 'DEMAND_HIGH':
        return DriverAlertType.demandHigh;
      default:
        return null;
    }
  }
}

class DriverAlert {
  static final RegExp _isoDatePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  final String id;
  final DriverAlertType type;
  final DateTime at;
  final String? tripId;
  final String origin;
  final String destination;
  final DateTime? plannedDeparture;
  final String? approvalCode;
  final String? reason;
  final double? amountEtb;
  final int? seats;
  final String? date;

  const DriverAlert({
    required this.id,
    required this.type,
    required this.at,
    this.tripId,
    required this.origin,
    required this.destination,
    this.plannedDeparture,
    this.approvalCode,
    this.reason,
    this.amountEtb,
    this.seats,
    this.date,
  });

  String get route => '$origin → $destination';

  static String? _readOptionalString(
    Map<String, dynamic> json,
    String key, {
    required void Function() onInvalid,
  }) {
    final value = json[key];
    if (value == null) return null;
    if (value is! String) {
      onInvalid();
      return null;
    }
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static bool _isValidIsoDate(String value) {
    if (!_isoDatePattern.hasMatch(value)) return false;
    final parts = value.split('-');
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return false;
    if (month < 1 || month > 12 || day < 1 || day > 31) return false;
    final dt = DateTime.utc(year, month, day);
    return dt.year == year && dt.month == month && dt.day == day;
  }

  /// Parses an alert object from `/api/drivers/alerts`, returning `null` if the
  /// type is unknown or required data is missing or malformed.
  static DriverAlert? tryFromJson(Map<String, dynamic> json) {
    final idRaw = json['id'];
    if (idRaw is! String) return null;
    final id = idRaw.trim();
    if (id.isEmpty) return null;

    final type = DriverAlertType.fromWire(json['type']);
    if (type == null) return null;

    final atRaw = json['at'];
    if (atRaw is! String) return null;
    final at = DateTime.tryParse(atRaw.trim());
    if (at == null) return null;

    final originRaw = json['origin'];
    final destRaw = json['destination'];
    if (originRaw is! String || destRaw is! String) return null;
    final origin = originRaw.trim();
    final destination = destRaw.trim();
    if (origin.isEmpty || destination.isEmpty) return null;

    var invalidField = false;
    void markInvalid() => invalidField = true;

    final tripId = _readOptionalString(json, 'tripId', onInvalid: markInvalid);
    final plannedStr =
        _readOptionalString(json, 'plannedDeparture', onInvalid: markInvalid);
    final approvalCode =
        _readOptionalString(json, 'approvalCode', onInvalid: markInvalid);
    final reason = _readOptionalString(json, 'reason', onInvalid: markInvalid);
    final date = _readOptionalString(json, 'date', onInvalid: markInvalid);
    if (invalidField) return null;

    DateTime? plannedDeparture;
    if (plannedStr != null) {
      plannedDeparture = DateTime.tryParse(plannedStr);
      if (plannedDeparture == null) return null;
    }

    final amountRaw = json['amountEtb'];
    double? amountEtb;
    if (amountRaw != null) {
      if (amountRaw is! num || !amountRaw.isFinite) return null;
      amountEtb = amountRaw.toDouble();
    }

    final seatsRaw = json['seats'];
    int? seats;
    if (seatsRaw != null) {
      if (seatsRaw is! num || !seatsRaw.isFinite) return null;
      if (seatsRaw is! int && seatsRaw != seatsRaw.roundToDouble()) return null;
      seats = seatsRaw.toInt();
    }

    switch (type) {
      case DriverAlertType.tripApproved:
      case DriverAlertType.tripRejected:
      case DriverAlertType.queueApproved:
      case DriverAlertType.queueRejected:
        break;
      case DriverAlertType.settlementPaid:
        if (amountEtb == null || amountEtb < 0) return null;
      case DriverAlertType.demandHigh:
        if (seats == null || seats <= 0) return null;
        if (date == null || !_isValidIsoDate(date)) return null;
    }

    return DriverAlert(
      id: id,
      type: type,
      at: at,
      tripId: tripId,
      origin: origin,
      destination: destination,
      plannedDeparture: plannedDeparture,
      approvalCode: approvalCode,
      reason: reason,
      amountEtb: amountEtb,
      seats: seats,
      date: date,
    );
  }
}

class DriverAlertsResponse {
  final DateTime? generatedAt;
  final List<DriverAlert> alerts;
  final bool isFromCache;
  final DateTime? cachedAt;

  const DriverAlertsResponse({
    this.generatedAt,
    required this.alerts,
    this.isFromCache = false,
    this.cachedAt,
  });

  factory DriverAlertsResponse.fromJson(
    Map<String, dynamic> json, {
    bool isFromCache = false,
    DateTime? cachedAt,
  }) {
    final generatedAtRaw = json['generatedAt'];
    final generatedAt =
        generatedAtRaw is String ? DateTime.tryParse(generatedAtRaw) : null;

    final rawList = json['alerts'];
    final indexed = <(int, DriverAlert)>[];
    if (rawList is List) {
      for (var i = 0; i < rawList.length; i++) {
        final item = rawList[i];
        if (item is! Map<String, dynamic>) continue;
        final parsed = DriverAlert.tryFromJson(item);
        if (parsed != null) {
          indexed.add((i, parsed));
        }
      }
    }

    indexed.sort((a, b) {
      final byAt = b.$2.at.toUtc().compareTo(a.$2.at.toUtc());
      if (byAt != 0) return byAt;
      return a.$1.compareTo(b.$1);
    });

    return DriverAlertsResponse(
      generatedAt: generatedAt,
      alerts: List<DriverAlert>.unmodifiable(indexed.map((e) => e.$2)),
      isFromCache: isFromCache,
      cachedAt: cachedAt,
    );
  }
}
