/// One row of seats as registered for a vehicle, from front to back.
class VehicleSeatRow {
  /// Seats left of the aisle, or all seats of a row without an aisle.
  final int left;
  final int right;
  final bool hasAisle;

  /// The driver sits in this row, in front on the left; not a passenger seat.
  final bool hasDriver;

  const VehicleSeatRow({
    required this.left,
    this.right = 0,
    this.hasAisle = false,
    this.hasDriver = false,
  });

  int get seats => left + right;

  /// Null when [raw] is not a list of rows with exactly [capacity] seats, so
  /// the seat map falls back to one guessed from the seat count.
  static List<VehicleSeatRow>? listFromJson(Object? raw, int capacity) {
    if (raw is! List || raw.isEmpty) return null;
    final rows = <VehicleSeatRow>[];
    for (final item in raw) {
      if (item is! Map) return null;
      final left = item['left'];
      final right = item['right'];
      if (left is! int || right is! int || left < 0 || right < 0) return null;
      rows.add(
        VehicleSeatRow(
          left: left,
          right: right,
          hasAisle: item['hasAisle'] == true,
          hasDriver: item['hasDriver'] == true,
        ),
      );
    }
    final total = rows.fold<int>(0, (sum, row) => sum + row.seats);
    return total == capacity ? rows : null;
  }
}

/// Text key for a registered vehicle type; null when unknown or not registered.
String? vehicleTypeLabelKey(String? type) => switch (type) {
      'MinibusStandard' => 'vehicle_type_standard',
      'MinibusHighRoof' => 'vehicle_type_high_roof',
      'MinibusCoaster' => 'vehicle_type_coaster',
      'Bus' => 'vehicle_type_bus',
      'Car' => 'vehicle_type_car',
      _ => null,
    };
