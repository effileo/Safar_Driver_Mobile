import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safar_driver_mobile/core/network/api_client.dart';
import 'package:safar_driver_mobile/core/storage/local_cache.dart';
import 'package:safar_driver_mobile/features/trips/models/trip_model.dart';
import 'package:safar_driver_mobile/features/trips/services/trip_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _now = DateTime.utc(2026, 12, 27, 9);

DriverTripModel _trip(
  String id, {
  String status = 'Announced',
  int inHours = 5,
  int booked = 1,
}) =>
    DriverTripModel(
      id: id,
      routeId: 'r1',
      origin: 'Addis Ababa',
      originStationName: 'Mercato',
      destination: 'Hawassa',
      destinationStationName: 'Hawassa',
      route: 'Addis Ababa → Hawassa',
      departureTime: '',
      plannedDeparture: _now.add(Duration(hours: inHours)),
      plateNo: 'ET-3-B4821',
      bookedSeats: booked,
      capacity: 15,
      officialFareEtb: 650,
      status: status,
    );

void main() {
  late List<String> asked;
  late bool online;
  late LocalCache cache;
  late TripService service;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    asked = <String>[];
    online = true;
    cache = LocalCache();
    service = TripService(
      apiClient: ApiClient(
        baseUrl: 'https://api.example.com',
        client: MockClient((request) async {
          if (!online) throw http.ClientException('no connection');
          final id = request.url.pathSegments[2];
          asked.add(id);
          return http.Response(
            jsonEncode(<String, dynamic>{
              'data': <String, dynamic>{
                'trip': <String, dynamic>{'id': id, 'status': 'Announced'},
                'manifest': <dynamic>[
                  <String, dynamic>{'passengerName': 'Hana', 'seatNo': 3},
                ],
              },
            }),
            200,
          );
        }),
      ),
      localCache: cache,
    );
  });

  test('a list the driver never opened can be read without internet', () async {
    await service.saveManifestsForOffline([_trip('t1')], now: _now);
    online = false;
    final result = await service.fetchTripManifest('t1');
    expect(result.isFromCache, isTrue);
    expect(result.manifest, hasLength(1));
  });

  test('only coming trips that can still leave are saved, soonest first',
      () async {
    await service.saveManifestsForOffline([
      _trip('later', inHours: 48),
      _trip('soon'),
      _trip('cancelled', status: 'Cancelled'),
      _trip('rejected', status: 'Rejected'),
      _trip('old', inHours: -30),
    ], now: _now);
    expect(asked, <String>['soon', 'later']);
  });

  test('at most ten lists are saved', () async {
    await service.saveManifestsForOffline(
      [for (var i = 0; i < 14; i++) _trip('t$i', inHours: i + 1)],
      now: _now,
    );
    expect(asked, hasLength(10));
  });

  test('a list is fetched again only after a change or ten minutes', () async {
    await service.saveManifestsForOffline([_trip('t1')], now: _now);
    await service.saveManifestsForOffline([_trip('t1')],
        now: _now.add(const Duration(minutes: 1)));
    expect(asked, hasLength(1));
    await service.saveManifestsForOffline([_trip('t1', booked: 2)],
        now: _now.add(const Duration(minutes: 2)));
    expect(asked, hasLength(2));
    await service.saveManifestsForOffline([_trip('t1', booked: 2)],
        now: _now.add(const Duration(minutes: 13)));
    expect(asked, hasLength(3));
  });

  test('without internet nothing is lost and nothing fails', () async {
    await service.saveManifestsForOffline([_trip('t1')], now: _now);
    online = false;
    await service.saveManifestsForOffline([_trip('t1', booked: 5), _trip('t2')],
        now: _now);
    expect((await service.fetchTripManifest('t1')).manifest, hasLength(1));
  });

  test('with "Keep shift active" off nothing is written to the device',
      () async {
    await cache.startSession(persist: false);
    await service.saveManifestsForOffline([_trip('t1')], now: _now);
    expect(asked, <String>['t1']);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), isEmpty);
  });
}
