import 'trip_model.dart';

/// Whether [trip] belongs in History as of [now].
///
/// - `Arrived` and `Cancelled` trips always belong in History.
/// - `Departed` trips stay in Coming until 24 hours after departure, then move
///   to History.
/// - Any other trip (including rejected trips) stays in Coming until 12 hours
///   after departure, then moves to History.
/// - Trips without a departure time stay in Coming unless `Arrived` or
///   `Cancelled`.
bool isHistoryTrip(DriverTripModel trip, DateTime now) {
  if (trip.status == 'Arrived' || trip.status == 'Cancelled') {
    return true;
  }
  final departure = trip.effectiveEstimatedDeparture ?? trip.plannedDeparture;
  if (departure == null) {
    return false;
  }
  final window = Duration(hours: trip.status == 'Departed' ? 24 : 12);
  final cutoffUtc = departure.toUtc().add(window);
  return now.toUtc().isAfter(cutoffUtc);
}

DateTime? _tripSortDeparture(DriverTripModel trip) =>
    trip.effectiveEstimatedDeparture ?? trip.plannedDeparture;

/// Returns a sorted copy of Coming trips (soonest first, no-time last).
List<DriverTripModel> comingTripsInOrder(
  List<DriverTripModel> trips,
  DateTime now,
) =>
    _sortByDeparture(
      trips.where((t) => !isHistoryTrip(t, now)).toList(),
      newestFirst: false,
    );

/// Returns a sorted copy of History trips (newest first, no-time last).
List<DriverTripModel> historyTripsInOrder(
  List<DriverTripModel> trips,
  DateTime now,
) =>
    _sortByDeparture(
      trips.where((t) => isHistoryTrip(t, now)).toList(),
      newestFirst: true,
    );

List<DriverTripModel> _sortByDeparture(
  List<DriverTripModel> items, {
  required bool newestFirst,
}) {
  final indexed = <(int, DriverTripModel)>[
    for (var i = 0; i < items.length; i++) (i, items[i]),
  ];
  indexed.sort((a, b) {
    final cmp = _compareDepartures(a.$2, b.$2, newestFirst: newestFirst);
    return cmp != 0 ? cmp : a.$1.compareTo(b.$1);
  });
  return [for (final entry in indexed) entry.$2];
}

int _compareDepartures(
  DriverTripModel a,
  DriverTripModel b, {
  required bool newestFirst,
}) {
  final da = _tripSortDeparture(a);
  final db = _tripSortDeparture(b);
  if (da == null && db == null) return 0;
  if (da == null) return 1;
  if (db == null) return -1;
  return newestFirst
      ? db.toUtc().compareTo(da.toUtc())
      : da.toUtc().compareTo(db.toUtc());
}
