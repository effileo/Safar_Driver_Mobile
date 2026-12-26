import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safar_driver_mobile/core/config/app_config.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/l10n/oromo_material_localizations.dart';
import 'package:safar_driver_mobile/core/network/api_client.dart';
import 'package:safar_driver_mobile/core/storage/local_cache.dart';
import 'package:safar_driver_mobile/core/storage/token_store.dart';
import 'package:safar_driver_mobile/core/theme/app_theme.dart';
import 'package:safar_driver_mobile/features/auth/services/auth_service.dart';
import 'package:safar_driver_mobile/features/dashboard/screens/driver_home_screen.dart';
import 'package:safar_driver_mobile/features/dashboard/services/dashboard_service.dart';
import 'package:safar_driver_mobile/features/dashboard/widgets/busy_hills.dart';
import 'package:safar_driver_mobile/features/trips/models/trip_model.dart';
import 'package:safar_driver_mobile/features/trips/models/trip_sections.dart';
import 'package:safar_driver_mobile/features/trips/screens/assigned_trips_screen.dart';
import 'package:safar_driver_mobile/features/trips/services/trip_service.dart';
import 'package:safar_driver_mobile/main.dart';
import 'package:safar_driver_mobile/shared/models/driver_model.dart';
import 'package:safar_driver_mobile/shared/widgets/status_badge.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryTokenStore implements TokenStore {
  String? _token;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async {
    _token = token;
  }

  @override
  Future<void> delete() async {
    _token = null;
  }
}

Future<LocalCache> _createCache() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final prefs = await SharedPreferences.getInstance();
  return LocalCache(prefs, _MemoryTokenStore());
}

Future<void> _useTallScreen(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(420, 1800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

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

http.Response _jsonResponse(Map<String, dynamic> body, [int status = 200]) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    status,
    headers: const <String, String>{
      'content-type': 'application/json; charset=utf-8',
    },
  );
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

DriverModel _driver() => DriverModel(
      id: 'drv-1',
      name: 'Abebe Bikila',
      phone: '+251911000111',
      preferredLang: 'EN',
      isActive: true,
      nationalId: '1234567890',
      licenseNo: 'ETH-DL-9988',
      licenseExpiry: DateTime.utc(2028, 1, 1),
      registeredByOperatorId: 'op-1',
    );

DriverComplianceProfile _profile() => DriverComplianceProfile(
      driver: _driver(),
      stationName: 'Mercato',
      operatorName: 'Olit Oljira',
      vehicles: <DriverVehicleSummary>[
        DriverVehicleSummary(
          id: 'v1',
          plateNo: 'ET-3-B4821',
          seatCapacity: 44,
          permitExpiry: DateTime.utc(2028, 1, 1),
          isPermitValid: true,
          complianceStatus: 'VERIFIED',
        ),
      ],
      canAnnounceTrip: true,
      aprStatus: 'VERIFIED',
      complianceMessages: const <String>[],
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
          'id': 'v1',
          'plateNo': 'ET-3-B4821',
          'seatCapacity': 44,
          'permitExpiry': '2028-01-01T00:00:00.000Z',
          'isPermitValid': true,
          'complianceStatus': 'VERIFIED',
        },
      ],
      'compliance': <String, dynamic>{
        'canAnnounceTrip': true,
        'aprStatus': 'VERIFIED',
        'complianceErrors': const <dynamic>[],
      },
    };

DriverTripModel _trip({
  required String id,
  required String status,
  DateTime? plannedDeparture,
  DateTime? estimatedDeparture,
  int totalDelayMinutes = 0,
  String origin = 'Addis Ababa',
  String destination = 'Hawassa',
  bool isFlagged = false,
  String? approvalDecision,
  String? approvalCode,
}) {
  return DriverTripModel(
    id: id,
    routeId: 'r-1',
    origin: origin,
    destination: destination,
    route: '$origin → $destination',
    departureTime: '',
    plannedDeparture: plannedDeparture,
    estimatedDeparture: estimatedDeparture,
    totalDelayMinutes: totalDelayMinutes,
    plateNo: 'ET-3-B4821',
    bookedSeats: 5,
    capacity: 44,
    officialFareEtb: 650,
    status: status,
    isFlagged: isFlagged,
    approvalDecision: approvalDecision,
    approvalCode: approvalCode,
  );
}

Map<String, dynamic> _tripJson({
  required String id,
  required String status,
  DateTime? plannedDeparture,
  String origin = 'Addis Ababa',
  String destination = 'Hawassa',
  bool isFlagged = false,
}) {
  return <String, dynamic>{
    'id': id,
    'routeId': 'r-1',
    'origin': origin,
    'destination': destination,
    if (plannedDeparture != null)
      'plannedDeparture': plannedDeparture.toUtc().toIso8601String(),
    'plateNo': 'ET-3-B4821',
    'bookedSeats': 4,
    'capacity': 44,
    'officialFareEtb': 650,
    'status': status,
    'isFlagged': isFlagged,
  };
}

DemandTimeSlot _slot(String key, String label, int total) => DemandTimeSlot(
      windowKey: key,
      label: label,
      reservedSeats: total,
      requestedSeats: 0,
      totalWaiting: total,
    );

DirectionDemand _dir({
  required String origin,
  required String destination,
  required int totalWaiting,
  List<DemandTimeSlot> windows = const <DemandTimeSlot>[],
}) =>
    DirectionDemand(
      routeId: '$origin-$destination',
      origin: origin,
      originStationName: origin,
      destination: destination,
      destinationStationName: destination,
      officialFareEtb: 650,
      reservedSeats: totalWaiting,
      requestedSeats: 0,
      totalWaiting: totalWaiting,
      timeWindows: windows,
    );

DemandResponse _demandResponse({
  String date = '2026-12-23',
  required DirectionDemand outbound,
  required DirectionDemand returnDirection,
  int? corridorTotalOverride,
}) {
  final total = corridorTotalOverride ??
      (outbound.totalWaiting + returnDirection.totalWaiting);
  return DemandResponse(
    date: date,
    isEmpty: total == 0,
    corridors: <CorridorDemand>[
      CorridorDemand(
        corridorKey: 'aa-hawassa',
        label: '${outbound.origin} ↔ ${outbound.destination}',
        officialFareEtb: 650,
        distanceKm: 275,
        estimatedDurationMinutes: 180,
        outbound: outbound,
        returnDirection: returnDirection,
        totalWaiting: total,
      ),
    ],
  );
}

Map<String, dynamic> _demandJson({
  required String date,
  required int outboundWaiting,
  required List<Map<String, dynamic>> outboundWindows,
  required int returnWaiting,
  required List<Map<String, dynamic>> returnWindows,
}) =>
    <String, dynamic>{
      'date': date,
      'isEmpty': outboundWaiting == 0 && returnWaiting == 0,
      'corridors': <Map<String, dynamic>>[
        <String, dynamic>{
          'corridorKey': 'aa-hawassa',
          'label': 'Mercato ↔ Hawassa',
          'officialFareEtb': 650,
          'distanceKm': 275,
          'estimatedDurationMinutes': 180,
          'totalWaiting': outboundWaiting + returnWaiting,
          'outbound': <String, dynamic>{
            'routeId': 'rt-out',
            'origin': 'Mercato',
            'originStationName': 'Mercato',
            'destination': 'Hawassa',
            'destinationStationName': 'Hawassa',
            'officialFareEtb': 650,
            'reservedSeats': outboundWaiting,
            'requestedSeats': 0,
            'totalWaiting': outboundWaiting,
            'timeWindows': outboundWindows,
          },
          'returnDirection': <String, dynamic>{
            'routeId': 'rt-ret',
            'origin': 'Hawassa',
            'originStationName': 'Hawassa',
            'destination': 'Mercato',
            'destinationStationName': 'Mercato',
            'officialFareEtb': 650,
            'reservedSeats': returnWaiting,
            'requestedSeats': 0,
            'totalWaiting': returnWaiting,
            'timeWindows': returnWindows,
          },
        },
      ],
    };

Map<String, dynamic> _windowJson(String key, String label, int waiting) =>
    <String, dynamic>{
      'windowKey': key,
      'label': label,
      'reservedSeats': waiting,
      'requestedSeats': 0,
      'totalWaiting': waiting,
    };

void main() {
  setUpAll(_loadAppFonts);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('isHistoryTrip pure rule and ordering', () {
    final now = DateTime.utc(2026, 12, 23, 12, 0);

    test('Arrived and Cancelled are always History, even without time or in future', () {
      expect(
        isHistoryTrip(
          _trip(
            id: 'a1',
            status: 'Arrived',
            plannedDeparture: now.add(const Duration(hours: 2)),
          ),
          now,
        ),
        isTrue,
      );
      expect(
        isHistoryTrip(
          _trip(
            id: 'c1',
            status: 'Cancelled',
            plannedDeparture: now.add(const Duration(hours: 2)),
          ),
          now,
        ),
        isTrue,
      );
      expect(
        isHistoryTrip(_trip(id: 'a2', status: 'Arrived'), now),
        isTrue,
      );
      expect(
        isHistoryTrip(_trip(id: 'c2', status: 'Cancelled'), now),
        isTrue,
      );
    });

    test('Departed stays in Coming until 24h after departure, then History', () {
      expect(
        isHistoryTrip(
          _trip(
            id: 'd-before',
            status: 'Departed',
            plannedDeparture:
                now.subtract(const Duration(hours: 23, minutes: 59)),
          ),
          now,
        ),
        isFalse,
      );
      expect(
        isHistoryTrip(
          _trip(
            id: 'd-after',
            status: 'Departed',
            plannedDeparture:
                now.subtract(const Duration(hours: 24, minutes: 1)),
          ),
          now,
        ),
        isTrue,
      );
    });

    test('Other statuses including rejected and late approved use 12h boundary with effectiveEstimatedDeparture', () {
      for (final status in <String>[
        'Announced',
        'Boarding',
        'Approved',
        'Delayed',
        'Rejected',
      ]) {
        expect(
          isHistoryTrip(
            _trip(
              id: '$status-before',
              status: status,
              plannedDeparture:
                  now.subtract(const Duration(hours: 11, minutes: 59)),
            ),
            now,
          ),
          isFalse,
          reason: '$status just before 12h',
        );
        expect(
          isHistoryTrip(
            _trip(
              id: '$status-after',
              status: status,
              plannedDeparture:
                  now.subtract(const Duration(hours: 12, minutes: 1)),
            ),
            now,
          ),
          isTrue,
          reason: '$status just after 12h',
        );
      }

      // Rejected via approvalDecision while status is Announced.
      expect(
        isHistoryTrip(
          _trip(
            id: 'rej-dec-before',
            status: 'Announced',
            approvalDecision: 'Rejected',
            plannedDeparture:
                now.subtract(const Duration(hours: 11, minutes: 59)),
          ),
          now,
        ),
        isFalse,
      );
      expect(
        isHistoryTrip(
          _trip(
            id: 'rej-dec-after',
            status: 'Announced',
            approvalDecision: 'Rejected',
            plannedDeparture:
                now.subtract(const Duration(hours: 12, minutes: 1)),
          ),
          now,
        ),
        isTrue,
      );

      // Late approved trip that has not left yet (3h past departure) stays in Coming.
      expect(
        isHistoryTrip(
          _trip(
            id: 'late-approved',
            status: 'Approved',
            plannedDeparture: now.subtract(const Duration(hours: 3)),
          ),
          now,
        ),
        isFalse,
      );

      // Delayed trip uses effectiveEstimatedDeparture instead of plannedDeparture.
      expect(
        isHistoryTrip(
          _trip(
            id: 'delayed-ext',
            status: 'Delayed',
            plannedDeparture: now.subtract(const Duration(hours: 14)),
            totalDelayMinutes: 180,
          ),
          now,
        ),
        isFalse,
      );
      expect(
        isHistoryTrip(
          _trip(
            id: 'delayed-expired',
            status: 'Delayed',
            plannedDeparture: now.subtract(const Duration(hours: 14)),
            estimatedDeparture:
                now.subtract(const Duration(hours: 12, minutes: 1)),
          ),
          now,
        ),
        isTrue,
      );
    });

    test('Trips without a departure time stay in Coming unless Arrived or Cancelled', () {
      for (final status in <String>[
        'Announced',
        'Boarding',
        'Approved',
        'Delayed',
        'Departed',
        'Rejected',
      ]) {
        expect(
          isHistoryTrip(_trip(id: 'notime-$status', status: status), now),
          isFalse,
        );
      }
    });

    test('Coming is soonest first, History is newest first, no-time last, and input list is unchanged', () {
      final tLate = _trip(
        id: 't-late',
        status: 'Approved',
        plannedDeparture: now.subtract(const Duration(hours: 2)),
      );
      final tSoon = _trip(
        id: 't-soon',
        status: 'Approved',
        plannedDeparture: now.add(const Duration(hours: 1)),
      );
      final tFar = _trip(
        id: 't-far',
        status: 'Announced',
        plannedDeparture: now.add(const Duration(hours: 5)),
      );
      final tNoTime = _trip(id: 't-none', status: 'Announced');

      final hOld = _trip(
        id: 'h-old',
        status: 'Arrived',
        plannedDeparture: now.subtract(const Duration(hours: 20)),
      );
      final hNew = _trip(
        id: 'h-new',
        status: 'Cancelled',
        plannedDeparture: now.subtract(const Duration(hours: 1)),
      );
      final hNoTime = _trip(id: 'h-none', status: 'Arrived');

      final original = <DriverTripModel>[
        tFar,
        hOld,
        tNoTime,
        tSoon,
        hNoTime,
        tLate,
        hNew,
      ];
      final snapshotIds = original.map((t) => t.id).toList();

      final coming = comingTripsInOrder(original, now);
      final history = historyTripsInOrder(original, now);

      expect(
        coming.map((t) => t.id).toList(),
        equals(<String>['t-late', 't-soon', 't-far', 't-none']),
      );
      expect(
        history.map((t) => t.id).toList(),
        equals(<String>['h-new', 'h-old', 'h-none']),
      );
      expect(original.map((t) => t.id).toList(), equals(snapshotIds));
    });
  });

  group('AssignedTripsScreen Coming & History UI', () {
    testWidgets('shows counts, order in both views, Next trip in Coming, filter sets and reset', (
      tester,
    ) async {
      await _useTallScreen(tester);
      final fixedNow = DateTime.utc(2026, 12, 23, 9, 0);

      final trips = <DriverTripModel>[
        _trip(
          id: 'c-later',
          status: 'Announced',
          destination: 'Bahir Dar',
          plannedDeparture: fixedNow.add(const Duration(hours: 5)),
        ),
        _trip(
          id: 'c-next',
          status: 'Approved',
          destination: 'Hawassa',
          plannedDeparture: fixedNow.add(const Duration(hours: 2)),
        ),
        _trip(
          id: 'c-notime',
          status: 'Boarding',
          destination: 'Adama',
        ),
        _trip(
          id: 'h-older',
          status: 'Arrived',
          destination: 'Gondar',
          plannedDeparture: fixedNow.subtract(const Duration(hours: 10)),
        ),
        _trip(
          id: 'h-newer',
          status: 'Cancelled',
          destination: 'Jimma',
          plannedDeparture: fixedNow.subtract(const Duration(hours: 1)),
        ),
        _trip(
          id: 'h-notime',
          status: 'Arrived',
          destination: 'Mekelle',
        ),
      ];

      await tester.pumpWidget(
        _localizedApp(
          lang: 'EN',
          home: AssignedTripsScreen(
            trips: trips,
            languageController: LanguageController('EN'),
            clock: () => fixedNow,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Counts and Coming selected first.
      expect(
        find.descendant(
          of: find.byKey(const Key('trips_view_coming')),
          matching: find.text('Coming'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('trips_view_coming')),
          matching: find.text('3'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('trips_view_history')),
          matching: find.text('History'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('trips_view_history')),
          matching: find.text('3'),
        ),
        findsOneWidget,
      );

      // Coming filters present; History-only filters absent.
      for (final label in <String>[
        'All',
        'Announced',
        'Boarding',
        'Approved',
        'Delayed',
        'Departed',
        'Flagged',
      ]) {
        expect(find.widgetWithText(ChoiceChip, label), findsOneWidget);
      }
      expect(find.widgetWithText(ChoiceChip, 'Arrived'), findsNothing);
      expect(find.widgetWithText(ChoiceChip, 'Cancelled'), findsNothing);

      // Next trip is c-next (Hawassa); Other trips order is Bahir Dar then Adama (no-time last).
      expect(
        find.descendant(
          of: find.byKey(const Key('next_trip_pass')),
          matching: find.text('Hawassa'),
        ),
        findsOneWidget,
      );
      final bahirDy = tester.getTopLeft(find.text('Addis Ababa → Bahir Dar')).dy;
      final adamaDy = tester.getTopLeft(find.text('Addis Ababa → Adama')).dy;
      expect(bahirDy, lessThan(adamaDy));

      // Choosing a specific filter hides Next trip and filters list.
      await tester.tap(find.widgetWithText(ChoiceChip, 'Announced'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('next_trip_pass')), findsNothing);
      expect(find.text('Addis Ababa → Bahir Dar'), findsOneWidget);
      expect(find.text('Addis Ababa → Adama'), findsNothing);

      // Switching to History resets filter to All and shows History filters + newest first order.
      await tester.tap(find.byKey(const Key('trips_view_history')));
      await tester.pumpAndSettle();

      final allChip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'All'),
      );
      expect(allChip.selected, isTrue);
      for (final label in <String>['All', 'Arrived', 'Cancelled', 'Flagged']) {
        expect(find.widgetWithText(ChoiceChip, label), findsOneWidget);
      }
      expect(find.widgetWithText(ChoiceChip, 'Announced'), findsNothing);
      expect(find.widgetWithText(ChoiceChip, 'Departed'), findsNothing);
      expect(find.byKey(const Key('next_trip_pass')), findsNothing);

      final jimmaDy = tester.getTopLeft(find.text('Addis Ababa → Jimma')).dy;
      final gondarDy = tester.getTopLeft(find.text('Addis Ababa → Gondar')).dy;
      final mekelleDy =
          tester.getTopLeft(find.text('Addis Ababa → Mekelle')).dy;
      expect(jimmaDy, lessThan(gondarDy));
      expect(gondarDy, lessThan(mekelleDy));

      // Choosing Arrived in History, then switching back to Coming resets filter to All.
      await tester.tap(find.widgetWithText(ChoiceChip, 'Arrived'));
      await tester.pumpAndSettle();
      expect(find.text('Addis Ababa → Jimma'), findsNothing);

      await tester.tap(find.byKey(const Key('trips_view_coming')));
      await tester.pumpAndSettle();
      final comingAllChip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'All'),
      );
      expect(comingAllChip.selected, isTrue);
      expect(find.byKey(const Key('next_trip_pass')), findsOneWidget);
    });

    testWidgets('chosen view and filter survive a live tick', (tester) async {
      await _useTallScreen(tester);
      final fixedNow = DateTime.utc(2026, 12, 23, 9, 0);
      final tick = ValueNotifier<int>(0);
      addTearDown(tick.dispose);

      var serverTrips = <Map<String, dynamic>>[
        _tripJson(
          id: 'h-arr-1',
          status: 'Arrived',
          destination: 'ሀዋሳ',
          plannedDeparture: fixedNow.subtract(const Duration(hours: 3)),
        ),
        _tripJson(
          id: 'h-can-1',
          status: 'Cancelled',
          destination: 'Jimma',
          plannedDeparture: fixedNow.subtract(const Duration(hours: 2)),
        ),
      ];

      final cache = await _createCache();
      final tripService = TripService(
        apiClient: ApiClient(
          baseUrl: 'http://localhost:3000',
          client: MockClient((req) async {
            if (req.url.path == '/api/drivers/trips') {
              return _jsonResponse(<String, dynamic>{
                'data': <String, dynamic>{'trips': serverTrips},
              });
            }
            return _jsonResponse(<String, dynamic>{}, 404);
          }),
        ),
        localCache: cache,
      );

      await tester.pumpWidget(
        _localizedApp(
          lang: 'EN',
          home: AssignedTripsScreen(
            tripService: tripService,
            languageController: LanguageController('EN'),
            clock: () => fixedNow,
            liveTick: tick,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('trips_view_history')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Arrived'));
      await tester.pumpAndSettle();

      expect(find.text('Addis Ababa → ሀዋሳ'), findsOneWidget);
      expect(find.text('Addis Ababa → Jimma'), findsNothing);

      // Update server trips and fire live tick.
      serverTrips = <Map<String, dynamic>>[
        ...serverTrips,
        _tripJson(
          id: 'h-arr-2',
          status: 'Arrived',
          destination: 'ባህር ዳር',
          plannedDeparture: fixedNow.subtract(const Duration(hours: 1)),
        ),
      ];
      tick.value++;
      await tester.pumpAndSettle();

      final arrivedChip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'Arrived'),
      );
      expect(arrivedChip.selected, isTrue);
      expect(find.text('Addis Ababa → ባህር ዳር'), findsOneWidget);
      expect(find.text('Addis Ababa → ሀዋሳ'), findsOneWidget);
      expect(find.text('Addis Ababa → Jimma'), findsNothing);
    });

    testWidgets('waiting outside every window names no busy time', (
      tester,
    ) async {
      await _useTallScreen(tester);
      DirectionDemand direction(String from, String to, int waiting) =>
          DirectionDemand(
            routeId: '$from-$to',
            origin: from,
            originStationName: from,
            destination: to,
            destinationStationName: to,
            officialFareEtb: 650,
            reservedSeats: 0,
            requestedSeats: waiting,
            totalWaiting: waiting,
            timeWindows: const <DemandTimeSlot>[
              DemandTimeSlot(
                windowKey: '08-10',
                label: '08–10h',
                reservedSeats: 0,
                requestedSeats: 0,
                totalWaiting: 0,
              ),
              DemandTimeSlot(
                windowKey: '10-12',
                label: '10–12h',
                reservedSeats: 0,
                requestedSeats: 0,
                totalWaiting: 0,
              ),
            ],
          );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DriverHomeScreen(
              languageController: LanguageController('EN'),
              clock: () => DateTime.utc(2026, 12, 23, 9, 0),
              initialDemand: DemandResponse(
                date: '2026-12-23',
                isEmpty: false,
                corridors: <CorridorDemand>[
                  CorridorDemand(
                    corridorKey: 'c',
                    label: 'c',
                    officialFareEtb: 650,
                    distanceKm: 275,
                    totalWaiting: 6,
                    outbound: direction('Addis Ababa', 'Hawassa', 6),
                    returnDirection: direction('Hawassa', 'Addis Ababa', 0),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final outbound = find.byKey(const Key('peak_outbound'));
      expect(
        find.descendant(of: outbound, matching: find.text('6 waiting')),
        findsOneWidget,
      );
      expect(find.text('08–10h'), findsNothing);
      expect(find.byType(BusyHills), findsNothing);
    });

    testWidgets('empty texts in EN, AM, AO for All and specific filter', (
      tester,
    ) async {
      await _useTallScreen(tester);
      final fixedNow = DateTime.utc(2026, 12, 23, 9, 0);

      for (final lang in AppConfig.supportedLanguages) {
        final langCtrl = LanguageController(lang);
        await tester.pumpWidget(
          _localizedApp(
            key: ValueKey('empty-$lang'),
            lang: lang,
            home: AssignedTripsScreen(
              trips: const <DriverTripModel>[],
              languageController: langCtrl,
              clock: () => fixedNow,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(AppLocalizations.translate(lang, 'no_coming_trips')),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.widgetWithText(
            ChoiceChip,
            AppLocalizations.translate(lang, 'filter_flagged'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(
            ChoiceChip,
            AppLocalizations.translate(lang, 'filter_flagged'),
          ),
        );
        await tester.pumpAndSettle();

        final flaggedLabel = AppLocalizations.translate(lang, 'filter_flagged');
        expect(
          find.text(
            '${AppLocalizations.translate(lang, 'no_trips_filter_prefix')} "$flaggedLabel" ${AppLocalizations.translate(lang, 'no_trips_filter_suffix')}',
          ),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('trips_view_history')));
        await tester.pumpAndSettle();

        expect(
          find.text(AppLocalizations.translate(lang, 'no_past_trips')),
          findsOneWidget,
        );
      }
    });

    testWidgets('opening a trip from an alert goes straight to the trip manifest', (
      tester,
    ) async {
      final cache = await _createCache();
      final historyTrip = _tripJson(
        id: 'trip-hist-1',
        status: 'Arrived',
        destination: 'Hawassa',
        plannedDeparture: DateTime.utc(2026, 12, 20, 6, 0),
      );

      final client = ApiClient(
        baseUrl: 'http://localhost:3000',
        client: MockClient((req) async {
          final path = req.url.path;
          if (path == '/api/drivers/alerts') {
            return _jsonResponse(<String, dynamic>{
              'data': <String, dynamic>{
                'generatedAt': '2026-12-23T09:00:00.000Z',
                'alerts': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'id': 'approval:h1',
                    'type': 'TRIP_APPROVED',
                    'at': '2026-12-23T08:30:00.000Z',
                    'tripId': 'trip-hist-1',
                    'origin': 'Addis Ababa',
                    'destination': 'Hawassa',
                    'plannedDeparture': '2026-12-20T06:00:00.000Z',
                    'approvalCode': 'APR-55',
                  },
                ],
              },
            });
          }
          if (path == '/api/drivers/me') {
            return _jsonResponse(<String, dynamic>{'data': _meJson()});
          }
          if (path == '/api/drivers/demand') {
            return _jsonResponse(<String, dynamic>{
              'data': <String, dynamic>{
                'date': '2026-12-23',
                'isEmpty': true,
                'corridors': <dynamic>[],
              },
            });
          }
          if (path == '/api/drivers/trips') {
            return _jsonResponse(<String, dynamic>{
              'data': <String, dynamic>{
                'trips': <Map<String, dynamic>>[historyTrip],
              },
            });
          }
          if (path == '/api/trips/trip-hist-1/manifest') {
            return _jsonResponse(<String, dynamic>{
              'data': <String, dynamic>{
                'trip': historyTrip,
                'manifest': <dynamic>[],
              },
            });
          }
          return _jsonResponse(<String, dynamic>{}, 404);
        }),
      );

      await tester.pumpWidget(
        SafarDriverApp(
          apiClient: client,
          localCache: cache,
          initialSession: AuthSessionResult(
            token: 'tok',
            driver: _driver(),
          ),
          forceOffline: false,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('alerts_bell')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('alert_item_approval:h1')));
      await tester.pumpAndSettle();

      expect(find.text('PASSENGER MANIFEST (0)'), findsOneWidget);
      expect(find.byKey(const Key('manifest_view_seats_btn')), findsOneWidget);
    });
  });

  group('DriverHomeScreen peak window card for both directions', () {
    testWidgets('shows both busy sections with different peaks, earliest on tie, seats and fare once', (
      tester,
    ) async {
      await _useTallScreen(tester);
      final fixedNow = DateTime.utc(2026, 12, 23, 9, 0);

      final demand = _demandResponse(
        outbound: _dir(
          origin: 'Mercato',
          destination: 'Hawassa',
          totalWaiting: 24,
          windows: <DemandTimeSlot>[
            _slot('06-09', '06–09h', 6),
            _slot('09-12', '09–12h', 14),
            _slot('12-15', '12–15h', 4),
          ],
        ),
        returnDirection: _dir(
          origin: 'Hawassa',
          destination: 'Mercato',
          totalWaiting: 16,
          windows: <DemandTimeSlot>[
            _slot('07-10', '07–10h', 8),
            _slot('10-13', '10–13h', 8),
          ],
        ),
      );

      await tester.pumpWidget(
        _localizedApp(
          lang: 'EN',
          home: DriverHomeScreen(
            languageController: LanguageController('EN'),
            initialProfile: _profile(),
            initialDemand: demand,
            clock: () => fixedNow,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final peakCard = find.byKey(const Key('peak_card'));
      final outboundSec = find.byKey(const Key('peak_outbound'));
      final returnSec = find.byKey(const Key('peak_return'));

      expect(peakCard, findsOneWidget);
      expect(outboundSec, findsOneWidget);
      expect(returnSec, findsOneWidget);

      // Seats and fare shown once inside peak_card.
      expect(
        find.descendant(of: peakCard, matching: find.text('44 Seats')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: peakCard, matching: find.text('650 ETB')),
        findsOneWidget,
      );

      // Same day -> no day chip inside peak sections.
      expect(
        find.descendant(of: outboundSec, matching: find.text('Today')),
        findsNothing,
      );
      expect(
        find.descendant(of: returnSec, matching: find.text('Today')),
        findsNothing,
      );

      // Outbound peak: 09-12h (index 1), 14 waiting.
      expect(
        find.descendant(
            of: outboundSec, matching: find.text('Mercato → Hawassa')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: outboundSec, matching: find.text('14 waiting')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<BusyHills>(
              find.descendant(
                  of: outboundSec, matching: find.byType(BusyHills)),
            )
            .peakIndex,
        1,
      );

      // Return tie (8 vs 8) -> earliest (index 0, 07-10h), 8 waiting.
      expect(
        find.descendant(
            of: returnSec, matching: find.text('Hawassa → Mercato')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: returnSec, matching: find.text('8 waiting')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<BusyHills>(
              find.descendant(of: returnSec, matching: find.byType(BusyHills)),
            )
            .peakIndex,
        0,
      );
    });

    testWidgets('return on another day shows day chips and keeps old return while loading', (
      tester,
    ) async {
      await _useTallScreen(tester);
      final fixedNow = DateTime.utc(2026, 12, 23, 9, 0);
      final dec25Completer = Completer<http.Response>();

      final cache = await _createCache();
      final service = DashboardService(
        apiClient: ApiClient(
          baseUrl: 'http://localhost:3000',
          client: MockClient((req) async {
            if (req.url.path == '/api/drivers/me') {
              return _jsonResponse(<String, dynamic>{'data': _meJson()});
            }
            if (req.url.path == '/api/drivers/demand') {
              final date = req.url.queryParameters['date'] ?? '';
              if (date == '2026-12-25') {
                return dec25Completer.future;
              }
              return _jsonResponse(<String, dynamic>{
                'data': _demandJson(
                  date: date,
                  outboundWaiting: 12,
                  outboundWindows: <Map<String, dynamic>>[
                    _windowJson('06-09', '06–09h', 12),
                  ],
                  returnWaiting: 7,
                  returnWindows: <Map<String, dynamic>>[
                    _windowJson('08-11', '08–11h', 7),
                  ],
                ),
              });
            }
            return _jsonResponse(<String, dynamic>{}, 404);
          }),
        ),
        localCache: cache,
      );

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

      // Open return date picker and select Dec 25 (which stays in flight).
      await tester.tap(find.byKey(const Key('demand_return_day')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('25'));
      await tester.tap(find.text('OK'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // While Dec 25 is loading, return section keeps old waiting (7), never Nobody waiting.
      final returnSec = find.byKey(const Key('peak_return'));
      expect(
        find.descendant(of: returnSec, matching: find.text('7 waiting')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: returnSec, matching: find.text('Nobody waiting')),
        findsNothing,
      );

      // Complete Dec 25 with different return peaks.
      dec25Completer.complete(
        _jsonResponse(<String, dynamic>{
          'data': _demandJson(
            date: '2026-12-25',
            outboundWaiting: 2,
            outboundWindows: <Map<String, dynamic>>[
              _windowJson('06-09', '06–09h', 2),
            ],
            returnWaiting: 15,
            returnWindows: <Map<String, dynamic>>[
              _windowJson('07-10', '07–10h', 5),
              _windowJson('14-17', '14–17h', 10),
            ],
          ),
        }),
      );
      await tester.pumpAndSettle();

      final outboundSec = find.byKey(const Key('peak_outbound'));
      expect(
        find.descendant(of: outboundSec, matching: find.text('Today')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: returnSec, matching: find.text('Dec 25')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: returnSec, matching: find.text('10 waiting')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<BusyHills>(
              find.descendant(of: returnSec, matching: find.byType(BusyHills)),
            )
            .peakIndex,
        1,
      );
    });

    testWidgets('nobody waiting in one and in both directions, and badge at 0, 1, 19, 20', (
      tester,
    ) async {
      await _useTallScreen(tester);
      final fixedNow = DateTime.utc(2026, 12, 23, 9, 0);

      // Nobody waiting in return direction only (total = 1 -> Moderate).
      await tester.pumpWidget(
        _localizedApp(
          key: const ValueKey('one-empty'),
          lang: 'EN',
          home: DriverHomeScreen(
            languageController: LanguageController('EN'),
            initialProfile: _profile(),
            initialDemand: _demandResponse(
              outbound: _dir(
                origin: 'Mercato',
                destination: 'Hawassa',
                totalWaiting: 1,
                windows: <DemandTimeSlot>[_slot('06-09', '06–09h', 1)],
              ),
              returnDirection: _dir(
                origin: 'Hawassa',
                destination: 'Mercato',
                totalWaiting: 0,
              ),
            ),
            clock: () => fixedNow,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final peakCard = find.byKey(const Key('peak_card'));
      final returnSec = find.byKey(const Key('peak_return'));
      expect(
        find.descendant(of: returnSec, matching: find.text('Nobody waiting')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: returnSec, matching: find.byType(BusyHills)),
        findsNothing,
      );
      expect(
        find.descendant(of: returnSec, matching: find.text('—')),
        findsNothing,
      );
      var badge = tester.widget<StatusBadge>(
        find.descendant(of: peakCard, matching: find.byType(StatusBadge)),
      );
      expect(badge.label, 'Moderate');
      expect(badge.tone, StatusTone.neutral);

      // Total = 19 -> Moderate.
      await tester.pumpWidget(
        _localizedApp(
          key: const ValueKey('total-19'),
          lang: 'EN',
          home: DriverHomeScreen(
            languageController: LanguageController('EN'),
            initialProfile: _profile(),
            initialDemand: _demandResponse(
              outbound: _dir(
                origin: 'Mercato',
                destination: 'Hawassa',
                totalWaiting: 10,
                windows: <DemandTimeSlot>[_slot('06-09', '06–09h', 10)],
              ),
              returnDirection: _dir(
                origin: 'Hawassa',
                destination: 'Mercato',
                totalWaiting: 9,
                windows: <DemandTimeSlot>[_slot('10-13', '10–13h', 9)],
              ),
            ),
            clock: () => fixedNow,
          ),
        ),
      );
      await tester.pumpAndSettle();
      badge = tester.widget<StatusBadge>(
        find.descendant(of: peakCard, matching: find.byType(StatusBadge)),
      );
      expect(badge.label, 'Moderate');
      expect(badge.tone, StatusTone.neutral);

      // Total = 20 -> High Demand.
      await tester.pumpWidget(
        _localizedApp(
          key: const ValueKey('total-20'),
          lang: 'EN',
          home: DriverHomeScreen(
            languageController: LanguageController('EN'),
            initialProfile: _profile(),
            initialDemand: _demandResponse(
              outbound: _dir(
                origin: 'Mercato',
                destination: 'Hawassa',
                totalWaiting: 12,
                windows: <DemandTimeSlot>[_slot('06-09', '06–09h', 12)],
              ),
              returnDirection: _dir(
                origin: 'Hawassa',
                destination: 'Mercato',
                totalWaiting: 8,
                windows: <DemandTimeSlot>[_slot('10-13', '10–13h', 8)],
              ),
            ),
            clock: () => fixedNow,
          ),
        ),
      );
      await tester.pumpAndSettle();
      badge = tester.widget<StatusBadge>(
        find.descendant(of: peakCard, matching: find.byType(StatusBadge)),
      );
      expect(badge.label, 'High Demand');
      expect(badge.tone, StatusTone.info);

      // Nobody waiting in BOTH directions (effectiveTotalWaiting == 0 via different return day).
      final cache = await _createCache();
      final zeroService = DashboardService(
        apiClient: ApiClient(
          baseUrl: 'http://localhost:3000',
          client: MockClient((req) async {
            if (req.url.path == '/api/drivers/me') {
              return _jsonResponse(<String, dynamic>{'data': _meJson()});
            }
            if (req.url.path == '/api/drivers/demand') {
              final date = req.url.queryParameters['date'] ?? '';
              if (date == '2026-12-25') {
                return _jsonResponse(<String, dynamic>{
                  'data': _demandJson(
                    date: date,
                    outboundWaiting: 0,
                    outboundWindows: const <Map<String, dynamic>>[],
                    returnWaiting: 0,
                    returnWindows: const <Map<String, dynamic>>[],
                  ),
                });
              }
              return _jsonResponse(<String, dynamic>{
                'data': _demandJson(
                  date: date,
                  outboundWaiting: 0,
                  outboundWindows: const <Map<String, dynamic>>[],
                  returnWaiting: 5,
                  returnWindows: <Map<String, dynamic>>[
                    _windowJson('08-11', '08–11h', 5),
                  ],
                ),
              });
            }
            return _jsonResponse(<String, dynamic>{}, 404);
          }),
        ),
        localCache: cache,
      );

      await tester.pumpWidget(
        _localizedApp(
          key: const ValueKey('both-empty'),
          lang: 'EN',
          home: DriverHomeScreen(
            dashboardService: zeroService,
            languageController: LanguageController('EN'),
            clock: () => fixedNow,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('demand_return_day')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('25'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      badge = tester.widget<StatusBadge>(
        find.descendant(of: peakCard, matching: find.byType(StatusBadge)),
      );
      expect(badge.label, 'Nobody waiting');
      expect(badge.tone, StatusTone.neutral);
      expect(
        find.descendant(
          of: find.byKey(const Key('peak_outbound')),
          matching: find.text('Nobody waiting'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('peak_return')),
          matching: find.text('Nobody waiting'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: peakCard, matching: find.byType(BusyHills)),
        findsNothing,
      );
      expect(
        find.descendant(of: peakCard, matching: find.text('—')),
        findsNothing,
      );
    });
  });

  group('Responsive layout without overflow', () {
    testWidgets('peak card and Coming/History trips fit at 320, 360 and 1280 in EN, AM, AO', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      final fixedNow = DateTime.utc(2026, 12, 23, 9, 0);

      final demand = _demandResponse(
        outbound: _dir(
          origin: 'Addis Ababa',
          destination: 'Hawassa',
          totalWaiting: 24,
          windows: <DemandTimeSlot>[
            _slot('06-09', '06–09h', 6),
            _slot('09-12', '09–12h', 14),
            _slot('12-15', '12–15h', 4),
          ],
        ),
        returnDirection: _dir(
          origin: 'Hawassa',
          destination: 'Addis Ababa',
          totalWaiting: 12,
          windows: <DemandTimeSlot>[
            _slot('07-10', '07–10h', 5),
            _slot('13-16', '13–16h', 7),
          ],
        ),
      );

      final trips = <DriverTripModel>[
        _trip(
          id: 't-coming',
          status: 'Approved',
          plannedDeparture: fixedNow.add(const Duration(hours: 2)),
        ),
        _trip(
          id: 't-hist',
          status: 'Arrived',
          plannedDeparture: fixedNow.subtract(const Duration(hours: 4)),
        ),
      ];

      for (final width in <double>[320, 360, 1280]) {
        tester.view.physicalSize = Size(width, 1800);
        tester.view.devicePixelRatio = 1.0;

        for (final lang in AppConfig.supportedLanguages) {
          await tester.pumpWidget(
            _localizedApp(
              key: ValueKey('demand-$width-$lang'),
              lang: lang,
              textScale: 1.2,
              home: DriverHomeScreen(
                languageController: LanguageController(lang),
                initialProfile: _profile(),
                initialDemand: demand,
                clock: () => fixedNow,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'demand peak card $lang at width $width',
          );

          await tester.pumpWidget(
            _localizedApp(
              key: ValueKey('trips-$width-$lang'),
              lang: lang,
              textScale: 1.2,
              home: AssignedTripsScreen(
                trips: trips,
                languageController: LanguageController(lang),
                clock: () => fixedNow,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'trips Coming $lang at width $width',
          );

          await tester.tap(find.byKey(const Key('trips_view_history')));
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'trips History $lang at width $width',
          );
        }
      }
    });
  });
}
