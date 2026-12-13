class DriverTripModel {
  final String id;
  final String route;
  final String departureTime;
  final int bookedSeats;
  final int capacity;
  final String status;

  const DriverTripModel({
    required this.id,
    required this.route,
    required this.departureTime,
    required this.bookedSeats,
    required this.capacity,
    required this.status,
  });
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
