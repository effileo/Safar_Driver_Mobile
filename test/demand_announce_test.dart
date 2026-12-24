import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/network/api_client.dart';
import 'package:safar_driver_mobile/core/storage/local_cache.dart';
import 'package:safar_driver_mobile/features/dashboard/screens/driver_home_screen.dart';
import 'package:safar_driver_mobile/features/dashboard/services/dashboard_service.dart';
import 'package:safar_driver_mobile/features/trips/models/trip_model.dart';
import 'package:safar_driver_mobile/shared/widgets/highland.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tall_window.dart';

Map<String, dynamic> _sampleMeJson() => <String, dynamic>{
      'driver': <String, dynamic>{
        'id': 'drv-1',
        'name': 'Fita Alemayehu',
        'phone': '+251911482910',
        'preferredLang': 'EN',
        'isActive': true,
        'nationalId': 'NID-8842-1903',
        'licenseNo': 'PSV-ETH-A-49201',
        'licenseExpiry': DateTime.now().add(const Duration(days: 180)).toUtc().toIso8601String(),
        'registeredByOperatorId': 'op-14',
      },
      'registeredByOperator': <String, dynamic>{
        'id': 'op-14',
        'name': 'Olit Oljira',
        'assignedStation': <String, dynamic>{
          'id': 'stn-1',
          'name': 'Mercato',
          'city': 'Addis Ababa',
        },
      },
      'vehicles': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'veh-1',
          'plateNo': 'ET-3-B4821',
          'seatCapacity': 44,
          'permitExpiry': DateTime.now().add(const Duration(days: 180)).toUtc().toIso8601String(),
          'isPermitValid': true,
          'complianceStatus': 'VERIFIED',
          'latestApproval': null,
        },
      ],
      'compliance': <String, dynamic>{
        'isLicenseValid': true,
        'hasValidVehicle': true,
        'canAnnounceTrip': true,
        'aprStatus': 'APR_READY',
        'complianceErrors': const <dynamic>[],
      },
    };

Map<String, dynamic> _sampleDemandJson({bool empty = false}) => <String, dynamic>{
      'date': '2026-12-17',
      'readOnly': true,
      'isEmpty': empty,
      'corridors': <Map<String, dynamic>>[
        <String, dynamic>{
          'corridorKey': 'aa-hawassa',
          'label': 'AA ↔ Hawassa',
          'officialFareEtb': 650,
          'distanceKm': 275,
          'totalWaiting': empty ? 0 : 55,
          'outbound': <String, dynamic>{
            'routeId': 'rt-out-1',
            'origin': 'Mercato',
            'originStationName': 'Mercato Bus Terminal',
            'destination': 'Hawassa',
            'destinationStationName': 'Hawassa Central',
            'officialFareEtb': 650,
            'reservedSeats': empty ? 0 : 15,
            'requestedSeats': empty ? 0 : 19,
            'totalWaiting': empty ? 0 : 34,
            'timeWindows': <Map<String, dynamic>>[
              <String, dynamic>{
                'windowKey': '08-10',
                'label': '08–10h',
                'reservedSeats': empty ? 0 : 15,
                'requestedSeats': empty ? 0 : 19,
                'totalWaiting': empty ? 0 : 34,
              },
            ],
          },
          'returnDirection': <String, dynamic>{
            'routeId': 'rt-ret-1',
            'origin': 'Hawassa',
            'originStationName': 'Hawassa Central',
            'destination': 'Mercato',
            'destinationStationName': 'Mercato Bus Terminal',
            'officialFareEtb': 650,
            'reservedSeats': empty ? 0 : 8,
            'requestedSeats': empty ? 0 : 13,
            'totalWaiting': empty ? 0 : 21,
            'timeWindows': const <dynamic>[],
          },
        },
      ],
    };

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('DashboardService caches demand and falls back when offline', () async {
    final cache = LocalCache();
    final onlineService = DashboardService(
      apiClient: ApiClient(
        client: MockClient((_) async {
          return http.Response(
            jsonEncode(<String, dynamic>{'success': true, 'data': _sampleDemandJson()}),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      ),
      localCache: cache,
    );

    final live = await onlineService.fetchDemand();
    expect(live.isFromCache, isFalse);
    expect(live.corridors.first.outbound.totalWaiting, 34);

    final offlineService = DashboardService(
      apiClient: ApiClient(
        client: MockClient((_) async => throw const SocketException('offline')),
      ),
      localCache: cache,
    );

    final cached = await offlineService.fetchDemand();
    expect(cached.isFromCache, isTrue);
    expect(cached.corridors.first.returnDirection.totalWaiting, 21);
  });

  testWidgets('DriverHomeScreen renders empty demand state when totalWaiting is 0', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DriverHomeScreen(
            languageController: LanguageController(),
            initialProfile: DriverComplianceProfile.fromJson(_sampleMeJson()),
            initialDemand: DemandResponse.fromJson(_sampleDemandJson(empty: true)),
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('empty_demand_card')), findsOneWidget);
    expect(find.text('No recorded demand for this period'), findsOneWidget);
  });

  testWidgets('DriverHomeScreen announces round trip via sheet and shows confirmation', (tester) async {
    useTallWindow(tester);
    const utf8JsonHeaders = {'content-type': 'application/json; charset=utf-8'};
    Map<String, dynamic>? sentBody;
    final apiClient = ApiClient(
      client: MockClient((req) async {
        if (req.url.path.endsWith('/api/drivers/me')) {
          return http.Response(
            jsonEncode(<String, dynamic>{'success': true, 'data': _sampleMeJson()}),
            200,
            headers: utf8JsonHeaders,
          );
        }
        if (req.url.path.endsWith('/api/drivers/demand')) {
          return http.Response(
            jsonEncode(<String, dynamic>{'success': true, 'data': _sampleDemandJson()}),
            200,
            headers: utf8JsonHeaders,
          );
        }
        if (req.url.path.endsWith('/api/trips/round-trip') && req.method == 'POST') {
          sentBody = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'data': <String, dynamic>{
                'trip': <String, dynamic>{
                  'id': 'TRP-2026-0842',
                  'routeId': 'rt-out-1',
                  'origin': 'Mercato',
                  'destination': 'Hawassa',
                  'plannedDeparture': sentBody!['plannedDeparture'],
                  'plateNo': 'ET-3-B4821',
                  'bookedSeats': 0,
                  'lockedSeats': 0,
                  'capacity': 44,
                  'officialFareEtb': 650,
                  'status': 'Announced',
                },
                'returnTrip': <String, dynamic>{
                  'id': 'TRP-2026-0843',
                  'routeId': 'rt-ret-1',
                  'origin': 'Hawassa',
                  'destination': 'Mercato',
                  'plannedDeparture': sentBody!['returnDeparture'],
                  'plateNo': 'ET-3-B4821',
                  'bookedSeats': 0,
                  'lockedSeats': 0,
                  'capacity': 44,
                  'officialFareEtb': 650,
                  'status': 'Announced',
                },
              },
            }),
            201,
            headers: utf8JsonHeaders,
          );
        }
        return http.Response('{"success":true,"data":{}}', 200, headers: utf8JsonHeaders);
      }),
    );

    final service = DashboardService(apiClient: apiClient, localCache: LocalCache());
    final publishedTrips = <DriverTripModel>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DriverHomeScreen(
            dashboardService: service,
            languageController: LanguageController(),
            onTripPublished: publishedTrips.add,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('34'), findsOneWidget);
    expect(find.text('21'), findsOneWidget);

    await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
    await tester.pumpAndSettle();

    expect(find.byType(TibebBand), findsOneWidget);
    expect(find.text('650.00 ETB'), findsOneWidget);
    await tester.tap(find.byKey(const Key('publish_trip_confirm_btn')));
    await tester.pumpAndSettle();

    expect(sentBody, isNotNull);
    expect(sentBody!['returnDeparture'], isNotNull);
    final goingDep = DateTime.parse(sentBody!['plannedDeparture'] as String);
    final returnDep = DateTime.parse(sentBody!['returnDeparture'] as String);
    expect(returnDep.isAfter(goingDep), isTrue);

    expect(publishedTrips, hasLength(2));
    expect(publishedTrips[0].origin, 'Mercato');
    expect(publishedTrips[1].origin, 'Hawassa');
    expect(publishedTrips[0].status, 'Announced');
    expect(publishedTrips[1].status, 'Announced');
    expect(find.text('Both trips are announced'), findsOneWidget);
    expect(find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Mercato → Hawassa'),
        ), findsOneWidget);
    expect(find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Hawassa → Mercato'),
        ), findsOneWidget);
  });

  test('DashboardService caches compliance profile and returns snapshot offline', () async {
    final cache = LocalCache();
    final onlineService = DashboardService(
      apiClient: ApiClient(
        client: MockClient((_) async {
          return http.Response(
            jsonEncode(<String, dynamic>{'success': true, 'data': _sampleMeJson()}),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      ),
      localCache: cache,
    );

    final live = await onlineService.fetchComplianceProfile();
    expect(live.isFromCache, isFalse);

    final offlineService = DashboardService(
      apiClient: ApiClient(
        client: MockClient((_) async => throw const SocketException('Offline')),
      ),
      localCache: cache,
    );

    final compliance = await offlineService.fetchComplianceProfile();
    expect(compliance.isFromCache, isTrue);
    expect(compliance.cachedAt, isNotNull);
    expect(compliance.driver.name, 'Fita Alemayehu');
    expect(compliance.canAnnounceTrip, isTrue);
  });

  testWidgets('DriverHomeScreen date selector fetches demand for Tomorrow without mock flash',
      (tester) async {
    final requestedDates = <String>[];
    final firstLoadGate = Completer<void>();
    var firstDemandCall = true;
    final apiClient = ApiClient(
      client: MockClient((req) async {
        if (req.url.path.endsWith('/api/drivers/me')) {
          return http.Response(
            jsonEncode(<String, dynamic>{'success': true, 'data': _sampleMeJson()}),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (req.url.path.endsWith('/api/drivers/demand')) {
          if (firstDemandCall) {
            firstDemandCall = false;
            await firstLoadGate.future;
          }
          requestedDates.add(req.url.queryParameters['date'] ?? '');
          return http.Response(
            jsonEncode(<String, dynamic>{'success': true, 'data': _sampleDemandJson()}),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{"success":true,"data":{}}', 200);
      }),
    );

    final service = DashboardService(apiClient: apiClient, localCache: LocalCache());

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DriverHomeScreen(
            dashboardService: service,
            languageController: LanguageController(),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('loading_demand_card')), findsOneWidget);
    expect(find.text('34'), findsNothing);

    firstLoadGate.complete();
    await tester.pumpAndSettle();
    expect(requestedDates, hasLength(1));

    await tester.tap(find.byKey(const Key('demand_date_tomorrow')));
    await tester.pumpAndSettle();

    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final expectedTomorrow =
        '${tomorrow.year.toString().padLeft(4, '0')}-'
        '${tomorrow.month.toString().padLeft(2, '0')}-'
        '${tomorrow.day.toString().padLeft(2, '0')}';
    expect(requestedDates.last, expectedTomorrow);
  });

  testWidgets(
      'DriverHomeScreen keeps sheet open, shows error and sends nothing when direction has no routeId',
      (tester) async {
    useTallWindow(tester);
    const utf8JsonHeaders = {'content-type': 'application/json; charset=utf-8'};
    var tripPostCount = 0;
    final demandJson = _sampleDemandJson();
    final corridors = demandJson['corridors'] as List<Map<String, dynamic>>;
    (corridors.first['returnDirection'] as Map<String, dynamic>)['routeId'] = null;

    final apiClient = ApiClient(
      client: MockClient((req) async {
        if (req.url.path.endsWith('/api/drivers/me')) {
          return http.Response(
            jsonEncode(<String, dynamic>{'success': true, 'data': _sampleMeJson()}),
            200,
            headers: utf8JsonHeaders,
          );
        }
        if (req.url.path.endsWith('/api/drivers/demand')) {
          return http.Response(
            jsonEncode(<String, dynamic>{'success': true, 'data': demandJson}),
            200,
            headers: utf8JsonHeaders,
          );
        }
        if (req.url.path.endsWith('/api/trips/round-trip') && req.method == 'POST') {
          tripPostCount++;
          return http.Response('{"success":false}', 500, headers: utf8JsonHeaders);
        }
        return http.Response('{"success":true,"data":{}}', 200, headers: utf8JsonHeaders);
      }),
    );

    final service = DashboardService(apiClient: apiClient, localCache: LocalCache());
    DriverTripModel? published;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DriverHomeScreen(
            dashboardService: service,
            languageController: LanguageController(),
            onTripPublished: (trip) => published = trip,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('From Hawassa'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('publish_trip_confirm_btn')));
    await tester.pumpAndSettle();

    expect(tripPostCount, 0);
    expect(published, isNull);
    expect(find.byKey(const Key('publish_trip_confirm_btn')), findsOneWidget);
    expect(find.text('This direction is not available for announcing.'), findsOneWidget);
  });

  testWidgets('DriverHomeScreen without a service shows error state and no demo data',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DriverHomeScreen(
            languageController: LanguageController(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('demand_error_card')), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Demand data is unavailable right now.'), findsWidgets);
    expect(find.textContaining('Fita Alemayehu'), findsNothing);
    expect(find.textContaining('Olit Oljira'), findsNothing);
    expect(find.textContaining('ET-3-B4821'), findsNothing);
    expect(find.textContaining('Hawassa'), findsNothing);
    expect(find.textContaining('Adama'), findsNothing);
    expect(find.textContaining('650'), findsNothing);
    expect(find.textContaining('220'), findsNothing);
    expect(find.textContaining('24,700'), findsNothing);
  });

  testWidgets('DriverHomeScreen does not open announce sheet without a vehicle',
      (tester) async {
    useTallWindow(tester);
    final profileWithoutVehicle = DriverComplianceProfile.fromJson(<String, dynamic>{
      ..._sampleMeJson(),
      'vehicles': const <dynamic>[],
    });
    final demand = DemandResponse.fromJson(_sampleDemandJson());
    final service = DashboardService(
      apiClient: ApiClient(
        client: MockClient((_) async => http.Response('{"success":true,"data":{}}', 200)),
      ),
      localCache: LocalCache(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DriverHomeScreen(
            dashboardService: service,
            languageController: LanguageController(),
            initialProfile: profileWithoutVehicle,
            initialDemand: demand,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('publish_trip_confirm_btn')), findsNothing);
    expect(
      find.text('No vehicle is assigned to your account. Contact your Station Operator.'),
      findsOneWidget,
    );
  });

  testWidgets('DriverHomeScreen does not open announce sheet without a service',
      (tester) async {
    useTallWindow(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DriverHomeScreen(
            languageController: LanguageController(),
            initialProfile: DriverComplianceProfile.fromJson(_sampleMeJson()),
            initialDemand: DemandResponse.fromJson(_sampleDemandJson()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('publish_trip_confirm_btn')), findsNothing);
    expect(
      find.text('Trip announcing is currently unavailable. Please try again when connected.'),
      findsOneWidget,
    );
  });
}
