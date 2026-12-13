import '../models/trip_model.dart';

class DriverTripService {
  static const List<RouteDemandSummary> demandList = [
    RouteDemandSummary(
      route: 'Addis Ababa ↔ Hawassa',
      outboundBooked: 38,
      outboundRequests: 14,
      returnBooked: 29,
      returnRequests: 19,
    ),
    RouteDemandSummary(
      route: 'Addis Ababa ↔ Adama',
      outboundBooked: 22,
      outboundRequests: 9,
      returnBooked: 18,
      returnRequests: 12,
    ),
  ];

  static const List<DriverTripModel> initialTrips = [
    DriverTripModel(
      id: 'TRP-2026-081',
      route: 'Addis Ababa → Hawassa',
      departureTime: '08:30 AM',
      bookedSeats: 38,
      capacity: 44,
      status: 'Boarding',
    ),
  ];
}
