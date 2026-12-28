import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/features/trips/models/trip_model.dart';
import 'package:safar_driver_mobile/features/trips/models/vehicle_layout.dart';
import 'package:safar_driver_mobile/features/trips/screens/trip_seats_screen.dart';
import 'package:safar_driver_mobile/features/vehicle/widgets/seat_plan.dart';

/// `'0+1/2+2/4'` as the server sends it.
List<Map<String, dynamic>> _rows(String layout) => [
      for (final (index, part) in layout.split('/').indexed)
        {
          'left': int.parse(part.split('+').first),
          'right': part.contains('+') ? int.parse(part.split('+').last) : 0,
          'hasAisle': part.contains('+'),
          'hasDriver': index == 0,
        },
    ];

DriverTripModel _trip(int capacity, String layout) => DriverTripModel.fromJson({
      'id': 'trip-1',
      'origin': 'Addis Ababa',
      'destination': 'Hawassa',
      'plannedDeparture': '2026-12-30T05:00:00.000Z',
      'capacity': capacity,
      'seatRows': _rows(layout),
      'status': 'Announced',
    });

void main() {
  test('uses the registered rows and refuses rows that do not fit', () {
    final trip = _trip(25, '0+1/2+2/2+2/2+2/2+2/2+2/4');
    final plans = seatRowPlans(trip.capacity, registered: trip.seatRows);
    expect(plans, hasLength(7));
    expect(plans.first.hasDriver, isTrue);
    expect(plans.first.seatNumbers, [1]);
    expect(plans[1].seatNumbers, [2, 3, 4, 5]);
    expect(plans[1].leftCount, 2);
    expect(plans.last.hasAisle, isFalse);
    expect(plans.last.seatNumbers, [22, 23, 24, 25]);

    expect(_trip(15, '0+2/2+1').seatRows, isNull);
    expect(VehicleSeatRow.listFromJson(null, 15), isNull);
    expect(
      VehicleSeatRow.listFromJson([
        {'left': '2', 'right': 1},
      ], 3),
      isNull,
    );
  });

  testWidgets('draws every seat of different minibuses on a small phone',
      (tester) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(320, 2200);
    tester.view.devicePixelRatio = 1.0;
    final language = LanguageController('EN');

    for (final (capacity, layout) in [
      (11, '0+2/2+1/2+1/3'),
      (15, '0+2/2+1/2+1/2+1/4'),
      (25, '0+1/2+2/2+2/2+2/2+2/2+2/4'),
      (21, '0+1/3+2/3+2/3+2/5'),
      (14, '0+2/6/6'),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: TripSeatsScreen(
            key: ValueKey<String>(layout),
            trip: _trip(capacity, layout),
            manifest: const <ManifestPassengerItem>[],
            languageController: language,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: layout);
      for (var n = 1; n <= capacity; n++) {
        expect(find.byKey(Key('seat_$n')), findsOneWidget, reason: '$layout $n');
      }
      // The last row is where this minibus has it, not where a guess puts it.
      final lastRow = int.parse(layout.split('/').last);
      double top(int n) => tester.getTopLeft(find.byKey(Key('seat_$n'))).dy;
      expect(top(capacity - lastRow + 1), top(capacity), reason: layout);
      expect(top(capacity - lastRow), lessThan(top(capacity)), reason: layout);
    }
  });

  test('reads the registered route, type and a missing route', () {
    final registered = DriverComplianceProfile.fromJson({
      'vehicles': [
        {
          'id': 'v',
          'plateNo': 'ET-1',
          'seatCapacity': 15,
          'vehicleType': 'MinibusHighRoof',
          'seatRows': _rows('0+2/2+1/2+1/2+1/4'),
        },
      ],
      'assignedRoute': {
        'id': 'r',
        'origin': 'Addis Ababa',
        'destination': 'Hawassa',
      },
      'compliance': {'canAnnounceTrip': true, 'complianceErrors': <dynamic>[]},
    });
    expect(registered.assignedRouteLabel, 'Addis Ababa ↔ Hawassa');
    expect(registered.hasNoRoute, isFalse);
    expect(registered.primaryVehicle?.seatRows, hasLength(5));
    expect(
      vehicleTypeLabelKey(registered.primaryVehicle?.vehicleType),
      'vehicle_type_high_roof',
    );

    final without = DriverComplianceProfile.fromJson({
      'assignedRoute': null,
      'compliance': {
        'canAnnounceTrip': false,
        'complianceErrors': [
          {'code': 'ROUTE_NOT_ASSIGNED', 'message': 'English text'},
          {'code': 'PERMIT_EXPIRED', 'message': 'Permit expired'},
        ],
      },
    });
    final am = LanguageController('AM').tr;
    expect(without.localizedComplianceMessages(am), [
      am('error_route_not_assigned'),
      'Permit expired',
    ]);
  });
}
