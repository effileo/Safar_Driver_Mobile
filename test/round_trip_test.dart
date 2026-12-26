import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safar_driver_mobile/shared/widgets/highland.dart';
import 'package:safar_driver_mobile/core/config/app_config.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/l10n/oromo_material_localizations.dart';
import 'package:safar_driver_mobile/core/network/api_client.dart';
import 'package:safar_driver_mobile/core/storage/local_cache.dart';
import 'package:safar_driver_mobile/core/theme/app_theme.dart';
import 'package:safar_driver_mobile/features/dashboard/screens/driver_home_screen.dart';
import 'package:safar_driver_mobile/features/dashboard/services/dashboard_service.dart';
import 'package:safar_driver_mobile/features/dashboard/widgets/demand_scene.dart';
import 'package:safar_driver_mobile/features/trips/models/trip_model.dart';
import 'package:safar_driver_mobile/shared/models/driver_model.dart';
import 'package:safar_driver_mobile/shared/widgets/saved_data_notice.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tall_window.dart';

const Map<String, String> _utf8Headers = {
  'content-type': 'application/json; charset=utf-8',
};

const List<Size> _layoutSizes = <Size>[
  Size(320, 640),
  Size(360, 640),
  Size(420, 900),
  Size(1280, 800),
];

/// Loads the app's bundled fonts so layout tests use real metrics.
Future<void> _loadAppFonts() async {
  const families = <String, List<String>>{
    'Outfit': <String>[
      'Outfit-Light',
      'Outfit-Regular',
      'Outfit-Medium',
      'Outfit-SemiBold',
      'Outfit-Bold',
      'Outfit-ExtraBold',
    ],
    'Roboto': <String>['Roboto-Regular', 'Roboto-Medium', 'Roboto-Bold'],
    'NotoSansEthiopic': <String>[
      'NotoSansEthiopic-Regular',
      'NotoSansEthiopic-Bold',
    ],
    'SafarSymbols': <String>['SafarSymbols'],
  };
  for (final entry in families.entries) {
    final loader = FontLoader(entry.key);
    for (final file in entry.value) {
      final bytes = File('assets/fonts/$file.ttf').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
}

DriverModel _driver({DateTime? licenseExpiry}) => DriverModel(
      id: 'drv-1',
      name: 'Abebe Kebede',
      phone: '+251911482910',
      preferredLang: 'EN',
      isActive: true,
      nationalId: 'NID-123456',
      licenseNo: 'LIC-9988',
      licenseExpiry: licenseExpiry ?? DateTime.utc(2027, 6, 1),
      registeredByOperatorId: 'op-1',
    );

DriverVehicleSummary _vehicle({
  String id = 'veh-1',
  String plateNo = 'ET-3-B4821',
  int seatCapacity = 44,
  DateTime? permitExpiry,
}) =>
    DriverVehicleSummary(
      id: id,
      plateNo: plateNo,
      seatCapacity: seatCapacity,
      permitExpiry: permitExpiry ?? DateTime.utc(2027, 6, 1),
      isPermitValid: true,
      complianceStatus: 'ACTIVE',
    );

DriverComplianceProfile _profile({
  DateTime? licenseExpiry,
  DateTime? permitExpiry,
  List<DriverVehicleSummary>? vehicles,
}) =>
    DriverComplianceProfile(
      driver: _driver(licenseExpiry: licenseExpiry),
      stationName: 'Mercato',
      operatorName: 'Olit Oljira',
      vehicles: vehicles ?? [_vehicle(permitExpiry: permitExpiry)],
      canAnnounceTrip: true,
      aprStatus: 'APR_READY',
      complianceMessages: const [],
    );

Map<String, dynamic> _meJson() => <String, dynamic>{
      'driver': _driver().toJson(),
      'registeredByOperator': <String, dynamic>{
        'id': 'op-1',
        'name': 'Olit Oljira',
        'assignedStation': <String, dynamic>{
          'id': 'stn-1',
          'name': 'Mercato',
        },
      },
      'vehicles': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'veh-1',
          'plateNo': 'ET-3-B4821',
          'seatCapacity': 44,
          'permitExpiry': DateTime.utc(2027, 6, 1).toIso8601String(),
          'isPermitValid': true,
          'complianceStatus': 'VERIFIED',
        },
      ],
      'compliance': <String, dynamic>{
        'canAnnounceTrip': true,
        'aprStatus': 'APR_READY',
        'complianceErrors': const <dynamic>[],
      },
    };

Map<String, dynamic> _demandJson({
  required String date,
  int outboundWaiting = 20,
  int returnReserved = 8,
  int returnRequested = 2,
  int? estimatedDurationMinutes = 180,
  bool includeCorridor = true,
}) =>
    <String, dynamic>{
      'date': date,
      'isEmpty': !includeCorridor ||
          (outboundWaiting == 0 && returnReserved + returnRequested == 0),
      'corridors': includeCorridor
          ? <Map<String, dynamic>>[
              <String, dynamic>{
                'corridorKey': 'aa-hawassa',
                'label': 'Mercato ↔ Hawassa',
                'officialFareEtb': 650,
                'distanceKm': 275,
                if (estimatedDurationMinutes != null)
                  'estimatedDurationMinutes': estimatedDurationMinutes,
                'totalWaiting':
                    outboundWaiting + returnReserved + returnRequested,
                'outbound': <String, dynamic>{
                  'routeId': 'rt-out-1',
                  'origin': 'Mercato',
                  'originStationName': 'Mercato Terminal',
                  'destination': 'Hawassa',
                  'destinationStationName': 'Hawassa Central',
                  'officialFareEtb': 650,
                  'reservedSeats': outboundWaiting,
                  'requestedSeats': 0,
                  'totalWaiting': outboundWaiting,
                  'timeWindows': <Map<String, dynamic>>[
                    <String, dynamic>{
                      'windowKey': '08-10',
                      'label': '08–10h',
                      'reservedSeats': outboundWaiting,
                      'requestedSeats': 0,
                      'totalWaiting': outboundWaiting,
                    },
                  ],
                },
                'returnDirection': <String, dynamic>{
                  'routeId': 'rt-ret-1',
                  'origin': 'Hawassa',
                  'originStationName': 'Hawassa Central',
                  'destination': 'Mercato',
                  'destinationStationName': 'Mercato Terminal',
                  'officialFareEtb': 650,
                  'reservedSeats': returnReserved,
                  'requestedSeats': returnRequested,
                  'totalWaiting': returnReserved + returnRequested,
                  'timeWindows': const <dynamic>[],
                },
              },
            ]
          : const <dynamic>[],
    };

DemandResponse _demandModel({
  int? estimatedDurationMinutes = 180,
  String? outboundRouteId = 'rt-out-1',
  String? returnRouteId = 'rt-ret-1',
}) =>
    DemandResponse(
      date: '2026-12-23',
      isEmpty: false,
      corridors: [
        CorridorDemand(
          corridorKey: 'aa-hawassa',
          label: 'Mercato ↔ Hawassa',
          officialFareEtb: 650,
          distanceKm: 275,
          estimatedDurationMinutes: estimatedDurationMinutes,
          totalWaiting: 30,
          outbound: DirectionDemand(
            routeId: outboundRouteId,
            origin: 'Mercato',
            originStationName: 'Mercato Terminal',
            destination: 'Hawassa',
            destinationStationName: 'Hawassa Central',
            officialFareEtb: 650,
            reservedSeats: 18,
            requestedSeats: 2,
            totalWaiting: 20,
            timeWindows: const [],
          ),
          returnDirection: DirectionDemand(
            routeId: returnRouteId,
            origin: 'Hawassa',
            originStationName: 'Hawassa Central',
            destination: 'Mercato',
            destinationStationName: 'Mercato Terminal',
            officialFareEtb: 650,
            reservedSeats: 8,
            requestedSeats: 2,
            totalWaiting: 10,
            timeWindows: const [],
          ),
        ),
      ],
    );

Future<void> _setTimeViaPicker(
  WidgetTester tester, {
  required String hour,
  required String minute,
}) async {
  await tester.tap(
    find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(IconButton),
    ),
  );
  await tester.pumpAndSettle();
  final fields = find.descendant(
    of: find.byType(Dialog),
    matching: find.byType(TextField),
  );
  expect(fields, findsNWidgets(2));
  await tester.enterText(fields.at(0), hour);
  await tester.enterText(fields.at(1), minute);
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

Future<void> _pickDayFromDialog(
  WidgetTester tester,
  String dayNumber, {
  bool settle = true,
}) async {
  await tester.tap(find.text(dayNumber));
  await tester.tap(find.text('OK'));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Widget _localizedApp({
  required Widget home,
  required String lang,
  double textScale = 1.0,
  Key? key,
}) {
  return MaterialApp(
    key: key,
    theme: AppTheme.light,
    locale: AppLocalizations.localeFor(lang),
    supportedLocales: const <Locale>[
      Locale('en'),
      Locale('am'),
      Locale('om'),
    ],
    localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
      OromoMaterialLocalizationsDelegate(),
      OromoWidgetsLocalizationsDelegate(),
      OromoCupertinoLocalizationsDelegate(),
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: child!,
    ),
    home: Scaffold(body: home),
  );
}

Future<void> _addReturn(WidgetTester tester) async {
  final toggle = find.byKey(const Key('announce_add_return'));
  await tester.ensureVisible(toggle);
  await tester.pumpAndSettle();
  await tester.tap(toggle);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(_loadAppFonts);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Round-trip announce sheet', () {
    testWidgets('return is sent and later than going, and both trips appear in confirmation dialog',
        (tester) async {
      useTallWindow(tester);
      // 2026-12-23 06:00 EAT (03:00 UTC) -> default going 08:00 EAT (05:00 UTC)
      final fixedNow = DateTime.utc(2026, 12, 23, 3, 0);
      final sentBodies = <Map<String, dynamic>>[];
      final publishedTrips = <DriverTripModel>[];

      final service = DashboardService(
        apiClient: ApiClient(
          client: MockClient((req) async {
            if (req.url.path.endsWith('/api/trips/round-trip') &&
                req.method == 'POST') {
              final body = jsonDecode(req.body) as Map<String, dynamic>;
              sentBodies.add(body);
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': <String, dynamic>{
                    'trip': <String, dynamic>{
                      'id': 'TRP-OUT-1',
                      'routeId': body['routeId'],
                      'origin': 'Mercato',
                      'destination': 'Hawassa',
                      'plannedDeparture': body['plannedDeparture'],
                      'plateNo': 'ET-3-B4821',
                      'bookedSeats': 0,
                      'capacity': 44,
                      'officialFareEtb': 650,
                      'status': 'Announced',
                    },
                    'returnTrip': <String, dynamic>{
                      'id': 'TRP-RET-1',
                      'routeId': 'rt-ret-1',
                      'origin': 'Hawassa',
                      'destination': 'Mercato',
                      'plannedDeparture': body['returnDeparture'],
                      'plateNo': 'ET-3-B4821',
                      'bookedSeats': 0,
                      'capacity': 44,
                      'officialFareEtb': 650,
                      'status': 'Announced',
                    },
                  },
                }),
                201,
                headers: _utf8Headers,
              );
            }
            return http.Response('{"success":true,"data":{}}', 200,
                headers: _utf8Headers);
          }),
        ),
        localCache: LocalCache(),
      );

      await tester.pumpWidget(
        _localizedApp(
          lang: 'EN',
          home: DriverHomeScreen(
            dashboardService: service,
            languageController: LanguageController('EN'),
            initialProfile: _profile(),
            initialDemand: _demandModel(estimatedDurationMinutes: 180),
            onTripPublished: publishedTrips.add,
            clock: () => fixedNow,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
      await tester.pumpAndSettle();
      await _addReturn(tester);

      expect(find.text('Going'), findsOneWidget);
      expect(find.text('Add a return trip'), findsOneWidget);
      expect(find.text('Return date'), findsOneWidget);
      expect(find.text('Return time'), findsOneWidget);
      expect(find.text('Arrives about 11:00 (estimate)'), findsOneWidget);

      await tester.tap(find.byKey(const Key('publish_trip_confirm_btn')));
      await tester.pumpAndSettle();

      expect(sentBodies, hasLength(1));
      final goingDep =
          DateTime.parse(sentBodies.first['plannedDeparture'] as String);
      final returnDep =
          DateTime.parse(sentBodies.first['returnDeparture'] as String);
      expect(goingDep, DateTime.utc(2026, 12, 23, 5, 0));
      expect(returnDep, DateTime.utc(2026, 12, 23, 10, 0));
      expect(returnDep.isAfter(goingDep), isTrue);

      expect(publishedTrips, hasLength(2));
      expect(publishedTrips[0].id, 'TRP-OUT-1');
      expect(publishedTrips[1].id, 'TRP-RET-1');

      expect(find.text('Both trips are announced'), findsOneWidget);
      expect(find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Mercato → Hawassa'),
        ), findsOneWidget);
      expect(find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Hawassa → Mercato'),
        ), findsOneWidget);
      expect(find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Today, 08:00'),
        ), findsOneWidget);
      expect(find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Today, 13:00'),
        ), findsOneWidget);
    });

    testWidgets('without a return, or after switching it off, only the going trip is sent',
        (tester) async {
      useTallWindow(tester);
      final fixedNow = DateTime.utc(2026, 12, 23, 3, 0);
      final paths = <String>[];
      final bodies = <Map<String, dynamic>>[];
      final published = <DriverTripModel>[];
      final service = DashboardService(
        apiClient: ApiClient(
          client: MockClient((req) async {
            if (req.method == 'POST') {
              final body = jsonDecode(req.body) as Map<String, dynamic>;
              paths.add(req.url.path);
              bodies.add(body);
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': <String, dynamic>{
                    'id': 'TRP-${paths.length}',
                    'origin': 'Mercato',
                    'destination': 'Hawassa',
                    'plannedDeparture': body['plannedDeparture'],
                    'plateNo': 'ET-3-B4821',
                    'capacity': 44,
                    'officialFareEtb': 650,
                    'status': 'Announced',
                  },
                }),
                201,
                headers: _utf8Headers,
              );
            }
            return http.Response('{"success":true,"data":{}}', 200,
                headers: _utf8Headers);
          }),
        ),
        localCache: LocalCache(),
      );
      for (final toggled in <bool>[false, true]) {
        await tester.pumpWidget(
          _localizedApp(
            key: ValueKey('return-toggled-$toggled'),
            lang: 'EN',
            home: DriverHomeScreen(
              dashboardService: service,
              languageController: LanguageController('EN'),
              initialProfile: _profile(),
              initialDemand: _demandModel(estimatedDurationMinutes: 180),
              onTripPublished: published.add,
              clock: () => fixedNow,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('announce_return_date')), findsNothing);
        if (toggled) {
          await _addReturn(tester);
          expect(find.byKey(const Key('announce_return_date')), findsOneWidget);
          await _addReturn(tester); // switches it off again
          expect(find.byKey(const Key('announce_return_date')), findsNothing);
        }
        await tester.tap(find.byKey(const Key('publish_trip_confirm_btn')));
        await tester.pumpAndSettle();
        expect(paths.last, endsWith('/api/trips'));
        expect(bodies.last.containsKey('returnDeparture'), isFalse);
        expect(find.text('Trip Announced!'), findsOneWidget);
        expect(find.text('Both trips are announced'), findsNothing);
        await tester.tap(find.text('Back to Demand'));
        await tester.pumpAndSettle();
      }
      expect(paths, hasLength(2));
      expect(published, hasLength(2));
    });

    testWidgets('default return same day (with rounding) and next morning after 18:00 / before 05:00 / null duration',
        (tester) async {
      useTallWindow(tester);
      final service = DashboardService(
        apiClient: ApiClient(
          client: MockClient((_) async => http.Response('{"success":true,"data":{}}', 200)),
        ),
        localCache: LocalCache(),
      );

      // 1. Same day: 06:00 EAT -> going 08:00 EAT, duration 135m -> arrival 10:15 EAT, +2h = 12:15 -> 12:30 EAT same day
      final morningNow = DateTime.utc(2026, 12, 23, 3, 0);
      await tester.pumpWidget(
        _localizedApp(
          key: const ValueKey('same-day'),
          lang: 'EN',
          home: DriverHomeScreen(
            dashboardService: service,
            languageController: LanguageController('EN'),
            initialProfile: _profile(),
            initialDemand: _demandModel(estimatedDurationMinutes: 135),
            clock: () => morningNow,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
      await tester.pumpAndSettle();
      await _addReturn(tester);

      expect(
        find.descendant(
          of: find.byKey(const Key('announce_return_date')),
          matching: find.text('2026-12-23'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('announce_return_time')),
          matching: find.text('12:30'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // 2. After 18:00: 12:00 EAT -> going 14:00 EAT, duration 180m -> arrival 17:00 EAT, +2h = 19:00 (> 18:00) -> Dec 24 07:00 EAT
      final afternoonNow = DateTime.utc(2026, 12, 23, 9, 0);
      await tester.pumpWidget(
        _localizedApp(
          key: const ValueKey('next-morning-after-18'),
          lang: 'EN',
          home: DriverHomeScreen(
            dashboardService: service,
            languageController: LanguageController('EN'),
            initialProfile: _profile(),
            initialDemand: _demandModel(estimatedDurationMinutes: 180),
            clock: () => afternoonNow,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
      await tester.pumpAndSettle();
      await _addReturn(tester);

      expect(
        find.descendant(
          of: find.byKey(const Key('announce_return_date')),
          matching: find.text('2026-12-24'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('announce_return_time')),
          matching: find.text('07:00'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // 3. Before 05:00: 18:00 EAT -> going 20:00 EAT, duration 180m -> arrival 23:00 EAT, +2h = 01:00 (< 05:00) -> Dec 24 07:00 EAT
      final eveningNow = DateTime.utc(2026, 12, 23, 15, 0);
      await tester.pumpWidget(
        _localizedApp(
          key: const ValueKey('next-morning-before-05'),
          lang: 'EN',
          home: DriverHomeScreen(
            dashboardService: service,
            languageController: LanguageController('EN'),
            initialProfile: _profile(),
            initialDemand: _demandModel(estimatedDurationMinutes: 180),
            clock: () => eveningNow,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
      await tester.pumpAndSettle();
      await _addReturn(tester);

      expect(
        find.descendant(
          of: find.byKey(const Key('announce_return_date')),
          matching: find.text('2026-12-24'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('announce_return_time')),
          matching: find.text('07:00'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // 4. Null duration: hides arrives_about and defaults to 07:00 next day
      await tester.pumpWidget(
        _localizedApp(
          key: const ValueKey('null-duration'),
          lang: 'EN',
          home: DriverHomeScreen(
            dashboardService: service,
            languageController: LanguageController('EN'),
            initialProfile: _profile(),
            initialDemand: _demandModel(estimatedDurationMinutes: null),
            clock: () => morningNow,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
      await tester.pumpAndSettle();
      await _addReturn(tester);

      expect(find.byKey(const Key('announce_arrives_about')), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const Key('announce_return_date')),
          matching: find.text('2026-12-24'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('announce_return_time')),
          matching: find.text('07:00'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('too-early return, license/permit expiry at return, and missing routeId block publishing',
        (tester) async {
      useTallWindow(tester);
      // 2026-12-23 06:00 EAT -> default going 08:00 EAT, duration 180m -> arrival 11:00 EAT
      final fixedNow = DateTime.utc(2026, 12, 23, 3, 0);
      var postCount = 0;

      final service = DashboardService(
        apiClient: ApiClient(
          client: MockClient((req) async {
            if (req.url.path.endsWith('/api/trips/round-trip') &&
                req.method == 'POST') {
              postCount++;
              final body = jsonDecode(req.body) as Map<String, dynamic>;
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': <String, dynamic>{
                    'trip': <String, dynamic>{
                      'id': 'TRP-1',
                      'origin': 'Mercato',
                      'destination': 'Hawassa',
                      'plannedDeparture': body['plannedDeparture'],
                      'bookedSeats': 0,
                      'capacity': 44,
                      'officialFareEtb': 650,
                      'status': 'Announced',
                    },
                    'returnTrip': <String, dynamic>{
                      'id': 'TRP-2',
                      'origin': 'Hawassa',
                      'destination': 'Mercato',
                      'plannedDeparture': body['returnDeparture'],
                      'bookedSeats': 0,
                      'capacity': 44,
                      'officialFareEtb': 650,
                      'status': 'Announced',
                    },
                  },
                }),
                201,
                headers: _utf8Headers,
              );
            }
            return http.Response('{"success":true,"data":{}}', 200,
                headers: _utf8Headers);
          }),
        ),
        localCache: LocalCache(),
      );

      // Case A: known duration -> return before arrival (10:30 < 11:00) blocks with return_after_arrival
      await tester.pumpWidget(
        _localizedApp(
          key: const ValueKey('too-early-known'),
          lang: 'EN',
          home: DriverHomeScreen(
            dashboardService: service,
            languageController: LanguageController('EN'),
            initialProfile: _profile(),
            initialDemand: _demandModel(estimatedDurationMinutes: 180),
            clock: () => fixedNow,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
      await tester.pumpAndSettle();
      await _addReturn(tester);

      await tester.tap(find.byKey(const Key('announce_return_time')));
      await tester.pumpAndSettle();
      await _setTimeViaPicker(tester, hour: '10', minute: '30');

      expect(
        find.text('The return must be after you arrive, about 11:00.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('publish_trip_confirm_btn')));
      await tester.pumpAndSettle();
      expect(postCount, 0);

      // Return == arrival (11:00 == 11:00) is allowed
      await tester.tap(find.byKey(const Key('announce_return_time')));
      await tester.pumpAndSettle();
      await _setTimeViaPicker(tester, hour: '11', minute: '00');
      expect(find.byKey(const Key('announce_sheet_error')), findsNothing);
      await tester.tap(find.byKey(const Key('publish_trip_confirm_btn')));
      await tester.pumpAndSettle();
      expect(postCount, 1);

      await tester.tap(find.text('Back to Demand'));
      await tester.pumpAndSettle();

      // Case B: unknown duration -> return equal to going (Dec 23 08:00) shows error_return_too_early
      await tester.pumpWidget(
        _localizedApp(
          key: const ValueKey('too-early-null'),
          lang: 'EN',
          home: DriverHomeScreen(
            dashboardService: service,
            languageController: LanguageController('EN'),
            initialProfile: _profile(),
            initialDemand: _demandModel(estimatedDurationMinutes: null),
            clock: () => fixedNow,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
      await tester.pumpAndSettle();
      await _addReturn(tester);

      await tester.tap(find.byKey(const Key('announce_return_date')));
      await tester.pumpAndSettle();
      await _pickDayFromDialog(tester, '23');

      await tester.tap(find.byKey(const Key('announce_return_time')));
      await tester.pumpAndSettle();
      await _setTimeViaPicker(tester, hour: '08', minute: '00');

      expect(
        find.text(AppLocalizations.translate('EN', 'error_return_too_early')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('publish_trip_confirm_btn')));
      await tester.pumpAndSettle();
      expect(postCount, 1);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // Case C: permit valid at going (Dec 23 08:00 EAT = 05:00Z) but expired before return (Dec 24 07:00 EAT = 04:00Z)
      await tester.pumpWidget(
        _localizedApp(
          key: const ValueKey('permit-exp-return'),
          lang: 'EN',
          home: DriverHomeScreen(
            dashboardService: service,
            languageController: LanguageController('EN'),
            initialProfile: _profile(permitExpiry: DateTime.utc(2026, 12, 23, 18, 0)),
            initialDemand: _demandModel(estimatedDurationMinutes: null),
            clock: () => fixedNow,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
      await tester.pumpAndSettle();
      await _addReturn(tester);

      expect(
        find.text(AppLocalizations.translate(
            'EN', 'error_permit_expires_before_departure')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('publish_trip_confirm_btn')));
      await tester.pumpAndSettle();
      expect(postCount, 1);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // Case D: a direction without a return route cannot add a return
      await tester.pumpWidget(
        _localizedApp(
          key: const ValueKey('missing-return-route'),
          lang: 'EN',
          home: DriverHomeScreen(
            dashboardService: service,
            languageController: LanguageController('EN'),
            initialProfile: _profile(),
            initialDemand: _demandModel(returnRouteId: null),
            clock: () => fixedNow,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
      await tester.pumpAndSettle();
      final toggle = tester.widget<SwitchListTile>(
        find.byKey(const Key('announce_add_return')),
      );
      expect(toggle.value, isFalse);
      expect(toggle.onChanged, isNull);
      expect(find.byKey(const Key('announce_return_date')), findsNothing);
      expect(postCount, 1);
    });

    testWidgets('edited return stays when going changes, while unedited return follows going',
        (tester) async {
      useTallWindow(tester);
      // 2026-12-23 06:00 EAT -> going 08:00 EAT, duration 120m -> arrival 10:00 -> return 12:00 EAT
      final fixedNow = DateTime.utc(2026, 12, 23, 3, 0);
      final service = DashboardService(
        apiClient: ApiClient(
          client: MockClient((_) async => http.Response('{"success":true,"data":{}}', 200)),
        ),
        localCache: LocalCache(),
      );

      await tester.pumpWidget(
        _localizedApp(
          lang: 'EN',
          home: DriverHomeScreen(
            dashboardService: service,
            languageController: LanguageController('EN'),
            initialProfile: _profile(),
            initialDemand: _demandModel(estimatedDurationMinutes: 120),
            clock: () => fixedNow,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
      await tester.pumpAndSettle();
      await _addReturn(tester);

      expect(
        find.descendant(
          of: find.byKey(const Key('announce_return_time')),
          matching: find.text('12:00'),
        ),
        findsOneWidget,
      );

      // Change going time to 09:15 -> unedited return updates to 09:15 + 2h + 2h = 13:15 -> 13:30
      await tester.tap(find.byKey(const Key('announce_time_picker_btn')));
      await tester.pumpAndSettle();
      await _setTimeViaPicker(tester, hour: '09', minute: '15');

      expect(
        find.descendant(
          of: find.byKey(const Key('announce_return_time')),
          matching: find.text('13:30'),
        ),
        findsOneWidget,
      );

      // Now driver manually edits return time to 15:45
      await tester.tap(find.byKey(const Key('announce_return_time')));
      await tester.pumpAndSettle();
      await _setTimeViaPicker(tester, hour: '15', minute: '45');

      expect(
        find.descendant(
          of: find.byKey(const Key('announce_return_time')),
          matching: find.text('15:45'),
        ),
        findsOneWidget,
      );

      // Change going time again to 10:00 -> edited return stays at 15:45
      await tester.tap(find.byKey(const Key('announce_time_picker_btn')));
      await tester.pumpAndSettle();
      await _setTimeViaPicker(tester, hour: '10', minute: '00');

      expect(
        find.descendant(
          of: find.byKey(const Key('announce_return_time')),
          matching: find.text('15:45'),
        ),
        findsOneWidget,
      );
    });
  });

  group('Demand return day', () {
    testWidgets(
        'fetches return day only when different, updates tile/scene/semantics, handles missing corridor, refresh, offline notice and late answers',
        (tester) async {
      useTallWindow(tester);
      final fixedNow = DateTime.utc(2026, 12, 23, 9, 0); // 12:00 EAT
      final requestedDates = <String>[];
      Completer<http.Response>? delayedReturnCompleter;
      var returnDayCacheMode = false;
      var missingCorridorOnReturn = false;
      var dec25ReturnReserved = 19;
      var dec25ReturnRequested = 6;

      final cache = LocalCache();
      await cache.saveDemandSnapshot(
        _demandJson(
          date: '2026-12-26',
          outboundWaiting: 0,
          returnReserved: 11,
          returnRequested: 3,
        ),
        date: '2026-12-26',
      );

      final client = ApiClient(
        client: MockClient((req) async {
          if (req.url.path.endsWith('/api/drivers/me')) {
            return http.Response(
              jsonEncode(<String, dynamic>{'success': true, 'data': _meJson()}),
              200,
              headers: _utf8Headers,
            );
          }
          if (req.url.path.endsWith('/api/drivers/demand')) {
            final date = req.url.queryParameters['date'] ?? '';
            requestedDates.add(date);
            if (date == '2026-12-24' && delayedReturnCompleter != null) {
              return delayedReturnCompleter.future;
            }
            if (date == '2026-12-26' && returnDayCacheMode) {
              throw const SocketException('offline');
            }
            if (date == '2026-12-27') {
              return http.Response('{"success":false}', 500,
                  headers: _utf8Headers);
            }
            if (date == '2026-12-25') {
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': _demandJson(
                    date: date,
                    outboundWaiting: 12,
                    returnReserved: dec25ReturnReserved,
                    returnRequested: dec25ReturnRequested,
                    includeCorridor: !missingCorridorOnReturn,
                  ),
                }),
                200,
                headers: _utf8Headers,
              );
            }
            return http.Response(
              jsonEncode(<String, dynamic>{
                'success': true,
                'data': _demandJson(
                  date: date,
                  outboundWaiting: 20,
                  returnReserved: 8,
                  returnRequested: 2,
                ),
              }),
              200,
              headers: _utf8Headers,
            );
          }
          return http.Response('{"success":true,"data":{}}', 200,
              headers: _utf8Headers);
        }),
      );

      final service = DashboardService(apiClient: client, localCache: cache);

      await tester.pumpWidget(
        _localizedApp(
          lang: 'EN',
          home: DriverHomeScreen(
            dashboardService: service,
            languageController: LanguageController('EN'),
            clock: () => fixedNow,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Same day: only 1 demand request (no second request when days are equal).
      expect(requestedDates, equals(<String>['2026-12-23']));
      expect(find.byKey(const Key('demand_return_day')), findsOneWidget);
      expect(find.text('10'), findsOneWidget);

      // Pick Dec 24 (delayed) then immediately switch to Dec 25 -> late Dec 24 answer must be ignored.
      delayedReturnCompleter = Completer<http.Response>();
      await tester.tap(find.byKey(const Key('demand_return_day')));
      await tester.pumpAndSettle();
      await _pickDayFromDialog(tester, '24', settle: false);

      await tester.tap(find.byKey(const Key('demand_return_day')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await _pickDayFromDialog(tester, '25', settle: false);

      // Now complete the older Dec 24 request late with a bogus count (99).
      delayedReturnCompleter.complete(
        http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': _demandJson(
              date: '2026-12-24',
              returnReserved: 90,
              returnRequested: 9,
            ),
          }),
          200,
          headers: _utf8Headers,
        ),
      );
      delayedReturnCompleter = null;
      await tester.pumpAndSettle();

      expect(find.text('99'), findsNothing);
      expect(find.text('25'), findsOneWidget);
      expect(find.text('19 reserved · 6 open'), findsOneWidget);
      final sceneAfterDec25 =
          tester.widget<DemandScene>(find.byType(DemandScene));
      expect(sceneAfterDec25.outboundWaiting, 20);
      expect(sceneAfterDec25.returnWaiting, 25);
      expect(
        sceneAfterDec25.semanticLabel,
        '20 passengers wait in Mercato, 25 wait in Hawassa',
      );

      // Refresh reloads both Dec 23 and Dec 25.
      requestedDates.clear();
      dec25ReturnReserved = 22;
      dec25ReturnRequested = 8;
      await tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pumpAndSettle();
      expect(requestedDates, equals(<String>['2026-12-23', '2026-12-25']));
      expect(find.text('30'), findsOneWidget);

      // A failed answer keeps the shown day and its number, never a false 0.
      await tester.tap(find.byKey(const Key('demand_return_day')));
      await tester.pumpAndSettle();
      await _pickDayFromDialog(tester, '27');
      expect(find.text('30'), findsOneWidget);
      expect(find.text('0 reserved · 0 open'), findsNothing);

      // Missing corridor on return day shows 0.
      missingCorridorOnReturn = true;
      await tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pumpAndSettle();
      missingCorridorOnReturn = false;
      expect(find.text('0 reserved · 0 open'), findsOneWidget);
      final sceneMissing = tester.widget<DemandScene>(find.byType(DemandScene));
      expect(sceneMissing.returnWaiting, 0);
      expect(
        sceneMissing.semanticLabel,
        '20 passengers wait in Mercato, 0 wait in Hawassa',
      );

      // Cached return response triggers SavedDataNotice and disables announce button.
      returnDayCacheMode = true;
      await tester.tap(find.byKey(const Key('demand_return_day')));
      await tester.pumpAndSettle();
      await _pickDayFromDialog(tester, '26');
      expect(find.byType(SavedDataNotice), findsOneWidget);
      expect(find.text('14'), findsOneWidget);
      final announceBtn = tester.widget<ElevatedButton>(
        find.descendant(
          of: find.byKey(const Key('open_announce_trip_btn')),
          matching: find.byType(ElevatedButton),
        ),
      );
      expect(announceBtn.onPressed, isNull);
      returnDayCacheMode = false;

      // Selecting Tomorrow on top moves _selectedDate to Dec 24 (<= Dec 26), then picking Dec 27 moves _returnDate forward to Dec 27!
      requestedDates.clear();
      await tester.tap(find.byKey(const Key('demand_date_picker')));
      await tester.pumpAndSettle();
      await _pickDayFromDialog(tester, '27');
      // _returnDate moved forward from Dec 26 to Dec 27, so days are equal -> 1 request only!
      expect(requestedDates, equals(<String>['2026-12-27']));
      expect(find.byType(SavedDataNotice), findsNothing);
    });
  });

  group('Responsive layout without overflow', () {
    testWidgets(
        'demand page, round-trip sheet, and success dialog fit without overflow at 320/360/420/1280 in EN/AM/AO at 1.3x text scale',
        (tester) async {
      addTearDown(tester.view.reset);
      final fixedNow = DateTime.utc(2026, 12, 23, 6, 0);

      final service = DashboardService(
        apiClient: ApiClient(
          client: MockClient((req) async {
            if (req.url.path.endsWith('/api/trips/round-trip') &&
                req.method == 'POST') {
              final body = jsonDecode(req.body) as Map<String, dynamic>;
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': <String, dynamic>{
                    'trip': <String, dynamic>{
                      'id': 'TRP-1',
                      'origin': 'Addis Ababa',
                      'destination': 'Hawassa',
                      'plannedDeparture': body['plannedDeparture'],
                      'bookedSeats': 0,
                      'capacity': 44,
                      'officialFareEtb': 650,
                      'status': 'Announced',
                    },
                    'returnTrip': <String, dynamic>{
                      'id': 'TRP-2',
                      'origin': 'Hawassa',
                      'destination': 'Addis Ababa',
                      'plannedDeparture': body['returnDeparture'],
                      'bookedSeats': 0,
                      'capacity': 44,
                      'officialFareEtb': 650,
                      'status': 'Announced',
                    },
                  },
                }),
                201,
                headers: _utf8Headers,
              );
            }
            return http.Response('{"success":true,"data":{}}', 200,
                headers: _utf8Headers);
          }),
        ),
        localCache: LocalCache(),
      );

      final profile = _profile(
        vehicles: [
          _vehicle(id: 'v-1', plateNo: 'ET-3-B4821', seatCapacity: 44),
          _vehicle(id: 'v-2', plateNo: 'ET-3-B9900', seatCapacity: 22),
        ],
      );

      for (final size in _layoutSizes) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        for (final lang in AppConfig.supportedLanguages) {
          await tester.pumpWidget(
            _localizedApp(
              key: ValueKey('layout-$size-$lang'),
              lang: lang,
              textScale: 1.3,
              home: DriverHomeScreen(
                dashboardService: service,
                languageController: LanguageController(lang),
                initialProfile: profile,
                initialDemand: _demandModel(estimatedDurationMinutes: 180),
                clock: () => fixedNow,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'demand page $lang at $size',
          );

          final openBtn = find.byKey(const Key('open_announce_trip_btn'));
          await tester.dragUntilVisible(
            openBtn,
            find.byType(HighlandPage),
            const Offset(0, -150),
          );
          await tester.ensureVisible(openBtn);
          await tester.pumpAndSettle();
          await tester.tap(openBtn);
          await tester.pumpAndSettle();
      await _addReturn(tester);
          expect(
            tester.takeException(),
            isNull,
            reason: 'announce sheet $lang at $size',
          );

          final confirmBtn = find.byKey(const Key('publish_trip_confirm_btn'));
          await tester.ensureVisible(confirmBtn);
          await tester.pumpAndSettle();
          await tester.tap(confirmBtn);
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'success dialog $lang at $size',
          );
          expect(
            find.text(AppLocalizations.translate(lang, 'both_trips_announced')),
            findsOneWidget,
            reason: 'dialog title $lang at $size',
          );

          final backBtn = find.text(
            AppLocalizations.translate(lang, 'back_to_demand_btn'),
          );
          await tester.ensureVisible(backBtn);
          await tester.pumpAndSettle();
          await tester.tap(backBtn);
          await tester.pumpAndSettle();
        }
      }
    });
  });
}
