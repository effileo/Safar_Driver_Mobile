enum QueueRequestStatus {
  pending,
  approved,
  rejected,
  cancelled,
  expired;

  static QueueRequestStatus? fromWire(Object? raw) => switch (raw) {
        'Pending' => QueueRequestStatus.pending,
        'Approved' => QueueRequestStatus.approved,
        'Rejected' => QueueRequestStatus.rejected,
        'Cancelled' => QueueRequestStatus.cancelled,
        'Expired' => QueueRequestStatus.expired,
        _ => null,
      };
}

/// The driver's request to take the people waiting on one route. It becomes a
/// trip only after the station operator approves it.
class QueueRequest {
  final String id;
  final QueueRequestStatus status;
  final String routeId;
  final String origin;
  final String destination;
  final String plateNo;
  final DateTime plannedDeparture;
  final int waitingSeats;
  final String? rejectionReason;

  const QueueRequest({
    required this.id,
    required this.status,
    required this.routeId,
    required this.origin,
    required this.destination,
    required this.plateNo,
    required this.plannedDeparture,
    required this.waitingSeats,
    this.rejectionReason,
  });

  /// Null when the server sent something this app version cannot show.
  static QueueRequest? tryFromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final status = QueueRequestStatus.fromWire(json['status']);
    final departure = DateTime.tryParse('${json['plannedDeparture']}');
    if (id is! String || id.isEmpty || status == null || departure == null) {
      return null;
    }
    return QueueRequest(
      id: id,
      status: status,
      routeId: (json['routeId'] as String?) ?? '',
      origin: (json['origin'] as String?) ?? '',
      destination: (json['destination'] as String?) ?? '',
      plateNo: (json['plateNo'] as String?) ?? '',
      plannedDeparture: departure,
      waitingSeats: (json['waitingSeats'] as num?)?.toInt() ?? 0,
      rejectionReason: json['rejectionReason'] as String?,
    );
  }
}
