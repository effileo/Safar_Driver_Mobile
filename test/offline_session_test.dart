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
import 'package:safar_driver_mobile/core/theme/app_theme.dart';
import 'package:safar_driver_mobile/features/auth/screens/login_screen.dart';
import 'package:safar_driver_mobile/features/auth/services/auth_service.dart';
import 'package:safar_driver_mobile/features/dashboard/widgets/busy_hills.dart';
import 'package:safar_driver_mobile/features/dashboard/screens/driver_home_screen.dart';
import 'package:safar_driver_mobile/features/dashboard/services/dashboard_service.dart';
import 'package:safar_driver_mobile/features/earnings/screens/checkout_summary_screen.dart';
import 'package:safar_driver_mobile/features/earnings/services/earnings_service.dart';
import 'package:safar_driver_mobile/features/profile/screens/profile_screen.dart';
import 'package:safar_driver_mobile/features/trips/models/trip_model.dart';
import 'package:safar_driver_mobile/features/trips/screens/assigned_trips_screen.dart';
import 'package:safar_driver_mobile/features/trips/screens/trip_manifest_screen.dart';
import 'package:safar_driver_mobile/features/trips/services/trip_service.dart';
import 'package:safar_driver_mobile/features/vehicle/screens/vehicle_status_screen.dart';
import 'package:safar_driver_mobile/features/vehicle/services/vehicle_service.dart';
import 'package:safar_driver_mobile/main.dart';
import 'package:safar_driver_mobile/shared/models/driver_model.dart';
import 'package:safar_driver_mobile/shared/widgets/language_switcher.dart';
import 'package:safar_driver_mobile/shared/widgets/saved_data_notice.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tall_window.dart';

String _apiDate(DateTime dt) =>
    '${dt.year.toString().padLeft(4, '0')}-'
    '${dt.month.toString().padLeft(2, '0')}-'
    '${dt.day.toString().padLeft(2, '0')}';

Map<String, dynamic> _driverJson({String preferredLang = 'EN'}) =>
    <String, dynamic>{
      'id': 'drv-1',
      'name': 'Abebe Kebede',
      'phone': '+251911000111',
      'preferredLang': preferredLang,
      'isActive': true,
      'nationalId': 'NID-123456',
      'licenseNo': 'LIC-9988',
      'licenseExpiry': DateTime.now()
          .add(const Duration(days: 365))
          .toUtc()
          .toIso8601String(),
      'registeredByOperatorId': 'op-1',
    };

Map<String, dynamic> _complianceJson({String preferredLang = 'EN'}) =>
    <String, dynamic>{
      'driver': _driverJson(preferredLang: preferredLang),
      'registeredByOperator': <String, dynamic>{
        'name': 'Station Op',
        'assignedStation': <String, dynamic>{'name': 'Kaliti Station'},
      },
      'vehicles': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'veh-1',
          'plateNo': 'ET-3-12345',
          'seatCapacity': 24,
          'permitExpiry': DateTime.now()
              .add(const Duration(days: 180))
              .toUtc()
              .toIso8601String(),
          'isPermitValid': true,
          'complianceStatus': 'READY',
          'latestApproval': <String, dynamic>{
            'approvalCode': 'APR-101',
            'decision': 'Approved',
            'reason': null,
          },
        },
      ],
      'compliance': <String, dynamic>{
        'canAnnounceTrip': true,
        'aprStatus': 'READY',
        'complianceErrors': <Map<String, dynamic>>[],
      },
    };

Map<String, dynamic> _demandJson({
  required String date,
  int outboundWaiting = 12,
  int returnWaiting = 5,
  String label = 'Addis → Adama',
  bool includeTimeWindows = true,
}) =>
    <String, dynamic>{
      'date': date,
      'isEmpty': outboundWaiting == 0 && returnWaiting == 0,
      'corridors': <Map<String, dynamic>>[
        <String, dynamic>{
          'corridorKey': 'addis-adama',
          'label': label,
          'officialFareEtb': 250,
          'distanceKm': 99,
          'totalWaiting': outboundWaiting + returnWaiting,
          'outbound': <String, dynamic>{
            'routeId': 'route-out',
            'origin': 'Addis Ababa',
            'originStationName': 'Kaliti',
            'destination': 'Adama',
            'destinationStationName': 'Adama Main',
            'officialFareEtb': 250,
            'reservedSeats': outboundWaiting,
            'requestedSeats': 0,
            'totalWaiting': outboundWaiting,
            'timeWindows': includeTimeWindows
                ? <Map<String, dynamic>>[
                    <String, dynamic>{
                      'windowKey': '14:00',
                      'label': '14:00',
                      'reservedSeats': outboundWaiting,
                      'requestedSeats': 0,
                      'totalWaiting': outboundWaiting,
                    },
                  ]
                : <Map<String, dynamic>>[],
          },
          'returnDirection': <String, dynamic>{
            'routeId': 'route-ret',
            'origin': 'Adama',
            'originStationName': 'Adama Main',
            'destination': 'Addis Ababa',
            'destinationStationName': 'Kaliti',
            'officialFareEtb': 250,
            'reservedSeats': returnWaiting,
            'requestedSeats': 0,
            'totalWaiting': returnWaiting,
            'timeWindows': <Map<String, dynamic>>[],
          },
        },
      ],
    };

Map<String, dynamic> _tripsJson() => <String, dynamic>{
      'trips': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'trip-1',
          'routeId': 'route-out',
          'origin': 'Addis Ababa',
          'originStationName': 'Kaliti',
          'destination': 'Adama',
          'destinationStationName': 'Adama Main',
          'plannedDeparture': DateTime.now()
              .add(const Duration(hours: 2))
              .toUtc()
              .toIso8601String(),
          'plateNo': 'ET-3-12345',
          'bookedSeats': 4,
          'lockedSeats': 0,
          'capacity': 24,
          'officialFareEtb': 250,
          'status': 'Announced',
          'isFlagged': false,
          'approvalCode': 'APR-101',
          'approvalDecision': 'Approved',
        },
      ],
    };

Map<String, dynamic> _manifestJson() => <String, dynamic>{
      'trip': <String, dynamic>{
        'id': 'trip-1',
        'origin': 'Addis Ababa',
        'originStationName': 'Kaliti',
        'destination': 'Adama',
        'destinationStationName': 'Adama Main',
        'plannedDeparture': DateTime.now()
            .add(const Duration(hours: 2))
            .toUtc()
            .toIso8601String(),
        'plateNo': 'ET-3-12345',
        'confirmedSeats': 4,
        'lockedSeats': 0,
        'capacity': 24,
        'officialFareEtb': 250,
        'status': 'Announced',
        'isFlagged': false,
        'approvalCode': 'APR-101',
        'approvalDecision': 'Approved',
      },
      'manifest': <Map<String, dynamic>>[
        <String, dynamic>{
          'reservationId': 'res-1',
          'seatNo': 1,
          'passengerName': 'Hanna Tadesse',
          'bookingCode': 'BK-101',
          'channel': 'Mobile',
          'status': 'Confirmed',
        },
      ],
    };

Map<String, dynamic> _settlementsJson() => <String, dynamic>{
      'summary': <String, dynamic>{
        'totalNetPayoutEtb': 1000,
        'settledTripsCount': 1,
        'pendingTripsCount': 0,
      },
      'settlements': <Map<String, dynamic>>[
        <String, dynamic>{
          'tripId': 'trip-1',
          'origin': 'Addis Ababa',
          'destination': 'Adama',
          'routeLabel': 'Addis Ababa → Adama',
          'stationName': 'Kaliti Station',
          'plateNo': 'ET-3-12345',
          'plannedDeparture': DateTime.now()
              .subtract(const Duration(days: 1))
              .toUtc()
              .toIso8601String(),
          'tripStatus': 'Arrived',
          'officialFareEtb': 250,
          'paidPassengers': 4,
          'grossFaresEtb': 1000,
          'mobileMoneyPax': 2,
          'mobileMoneyEtb': 500,
          'walkInCashPax': 2,
          'walkInCashEtb': 500,
          'netDriverPayoutEtb': 1000,
          'cashHandoverEtb': 500,
          'settlementStatus': 'SETTLED',
          'settlement': <String, dynamic>{
            'id': 'stl-1',
            'verifiedByOperatorName': 'Op Name',
          },
        },
      ],
    };

http.Response _jsonOk(Map<String, dynamic> data) => http.Response(
      jsonEncode(<String, dynamic>{'data': data}),
      200,
      headers: const <String, String>{'content-type': 'application/json'},
    );

http.Response _jsonErr(int status, String code, String message) => http.Response(
      jsonEncode(<String, dynamic>{
        'error': <String, dynamic>{'code': code, 'message': message},
      }),
      status,
      headers: const <String, String>{'content-type': 'application/json'},
    );

Widget _wrapScreen(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Saved-data notice on all five screens', () {
    testWidgets('demand screen shows saved notice when offline and drops it on refresh',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final cache = LocalCache();
      final today = _apiDate(DateTime.now());
      await cache.saveVehicleSnapshot(_complianceJson());
      await cache.saveDemandSnapshot(_demandJson(date: today), date: today);

      var serverDown = true;
      final client = ApiClient(
        baseUrl: 'https://api.example.com',
        initialToken: 'tok-1',
        client: MockClient((request) async {
          if (serverDown) throw const SocketException('down');
          if (request.url.path == '/api/drivers/me') {
            return _jsonOk(_complianceJson());
          }
          if (request.url.path == '/api/drivers/demand') {
            return _jsonOk(_demandJson(date: today));
          }
          return _jsonErr(404, 'NOT_FOUND', 'missing');
        }),
      );

      final service = DashboardService(apiClient: client, localCache: cache);
      final lang = LanguageController('EN');
      await tester.pumpWidget(
        _wrapScreen(
          DriverHomeScreen(dashboardService: service, languageController: lang),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SavedDataNotice), findsOneWidget);
      expect(find.textContaining('Saved data. Last updated'), findsOneWidget);
      expect(find.textContaining(_apiDate(DateTime.now())), findsWidgets);

      serverDown = false;
      await tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pumpAndSettle();

      expect(find.byType(SavedDataNotice), findsNothing);
    });

    testWidgets('trips screen shows saved notice when offline and drops it on refresh',
        (WidgetTester tester) async {
      final cache = LocalCache();
      await cache.saveTripsSnapshot(_tripsJson());

      var serverDown = true;
      final client = ApiClient(
        baseUrl: 'https://api.example.com',
        initialToken: 'tok-1',
        client: MockClient((request) async {
          if (serverDown) throw const SocketException('down');
          return _jsonOk(_tripsJson());
        }),
      );

      final service = TripService(apiClient: client, localCache: cache);
      await tester.pumpWidget(
        _wrapScreen(
          AssignedTripsScreen(
            tripService: service,
            languageController: LanguageController('EN'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SavedDataNotice), findsOneWidget);
      expect(find.textContaining('Saved data. Last updated'), findsOneWidget);

      serverDown = false;
      await tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pumpAndSettle();

      expect(find.byType(SavedDataNotice), findsNothing);
    });

    testWidgets('manifest screen shows saved notice when offline and drops it on refresh',
        (WidgetTester tester) async {
      final cache = LocalCache();
      await cache.saveManifestSnapshot('trip-1', _manifestJson());

      var serverDown = true;
      final client = ApiClient(
        baseUrl: 'https://api.example.com',
        initialToken: 'tok-1',
        client: MockClient((request) async {
          if (serverDown) throw const SocketException('down');
          return _jsonOk(_manifestJson());
        }),
      );

      final service = TripService(apiClient: client, localCache: cache);
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: TripManifestScreen(
            tripId: 'trip-1',
            tripService: service,
            languageController: LanguageController('EN'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SavedDataNotice), findsOneWidget);
      expect(find.textContaining('Saved data. Last updated'), findsOneWidget);

      serverDown = false;
      await tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pumpAndSettle();

      expect(find.byType(SavedDataNotice), findsNothing);
    });

    testWidgets(
        'settlement screen shows saved notice when offline and drops it on refresh',
        (WidgetTester tester) async {
      final cache = LocalCache();
      await cache.saveSettlementsSnapshot(_settlementsJson());

      var serverDown = true;
      final client = ApiClient(
        baseUrl: 'https://api.example.com',
        initialToken: 'tok-1',
        client: MockClient((request) async {
          if (serverDown) throw const SocketException('down');
          return _jsonOk(_settlementsJson());
        }),
      );

      final service = EarningsService(apiClient: client, localCache: cache);
      await tester.pumpWidget(
        _wrapScreen(
          CheckoutSummaryScreen(
            earningsService: service,
            languageController: LanguageController('EN'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SavedDataNotice), findsOneWidget);
      expect(find.textContaining('Saved data. Last updated'), findsOneWidget);

      serverDown = false;
      await tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pumpAndSettle();

      expect(find.byType(SavedDataNotice), findsNothing);
    });

    testWidgets(
        'vehicle screen shows saved notice when offline and drops it on refresh',
        (WidgetTester tester) async {
      final cache = LocalCache();
      await cache.saveVehicleSnapshot(_complianceJson());

      var serverDown = true;
      final client = ApiClient(
        baseUrl: 'https://api.example.com',
        initialToken: 'tok-1',
        client: MockClient((request) async {
          if (serverDown) throw const SocketException('down');
          return _jsonOk(_complianceJson());
        }),
      );

      final service = VehicleService(apiClient: client, localCache: cache);
      await tester.pumpWidget(
        _wrapScreen(
          VehicleStatusScreen(
            vehicleService: service,
            languageController: LanguageController('EN'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SavedDataNotice), findsOneWidget);
      expect(find.textContaining('Saved data. Last updated'), findsOneWidget);

      serverDown = false;
      await tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pumpAndSettle();

      expect(find.byType(SavedDataNotice), findsNothing);
    });
  });

  group('Demand cache per date and route', () {
    test('day B offline never returns day A, enforces 14 limit, ignores legacy key, clears on clearSession',
        () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'safar_cache_demand',
        jsonEncode(<String, dynamic>{
          'cachedAt': DateTime.now().toUtc().toIso8601String(),
          'data': _demandJson(date: '2026-01-01', outboundWaiting: 99),
        }),
      );

      final cache = LocalCache(prefs);
      expect(await cache.readDemandSnapshot(date: '2026-01-01'), isNull);
      expect(prefs.getString('safar_cache_demand'), isNull);

      for (var i = 1; i <= 15; i++) {
        final day = '2026-12-${i.toString().padLeft(2, '0')}';
        await cache.saveDemandSnapshot(
          _demandJson(date: day, outboundWaiting: i),
          date: day,
          routeId: 'route-1',
        );
      }

      expect(
        await cache.readDemandSnapshot(date: '2026-12-01', routeId: 'route-1'),
        isNull,
      );
      expect(
        await cache.readDemandSnapshot(date: '2026-12-02', routeId: 'route-1'),
        isNotNull,
      );
      expect(
        await cache.readDemandSnapshot(date: '2026-12-15', routeId: 'route-1'),
        isNotNull,
      );
      expect(
        await cache.readDemandSnapshot(date: '2026-12-15', routeId: 'route-2'),
        isNull,
      );

      await cache.clearSession();
      expect(
        await cache.readDemandSnapshot(date: '2026-12-15', routeId: 'route-1'),
        isNull,
      );
    });

    testWidgets('switching to day B offline clears day A numbers and shows error',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final today = _apiDate(DateTime.now());
      final tomorrow = _apiDate(DateTime.now().add(const Duration(days: 1)));
      final cache = LocalCache();
      await cache.saveVehicleSnapshot(_complianceJson());
      await cache.saveDemandSnapshot(
        _demandJson(date: today, outboundWaiting: 37, returnWaiting: 8),
        date: today,
      );

      final client = ApiClient(
        baseUrl: 'https://api.example.com',
        initialToken: 'tok-1',
        client: MockClient((request) async {
          if (request.url.path == '/api/drivers/me') {
            return _jsonOk(_complianceJson());
          }
          if (request.url.path == '/api/drivers/demand' &&
              request.url.queryParameters['date'] == today) {
            return _jsonOk(_demandJson(date: today, outboundWaiting: 37, returnWaiting: 8));
          }
          throw const SocketException('offline');
        }),
      );

      final service = DashboardService(apiClient: client, localCache: cache);
      await tester.pumpWidget(
        _wrapScreen(
          DriverHomeScreen(
            dashboardService: service,
            languageController: LanguageController('EN'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('37'), findsOneWidget);

      await tester.tap(find.byKey(const Key('demand_date_tomorrow')));
      await tester.pumpAndSettle();

      expect(find.text('37'), findsNothing);
      expect(find.byKey(const Key('demand_error_card')), findsOneWidget);
      expect(tomorrow, isNot(equals(today)));
    });
  });

  group('Actions disabled offline and on saved data', () {
    testWidgets('announce button disabled offline and on saved data and sends no request',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      var postCount = 0;
      final today = _apiDate(DateTime.now());
      final cache = LocalCache();
      await cache.saveVehicleSnapshot(_complianceJson());
      await cache.saveDemandSnapshot(_demandJson(date: today), date: today);

      final offlineNotifier = ValueNotifier<bool>(false);
      addTearDown(offlineNotifier.dispose);

      var failNetwork = true;
      final client = ApiClient(
        baseUrl: 'https://api.example.com',
        initialToken: 'tok-1',
        client: MockClient((request) async {
          if (request.method == 'POST') {
            postCount++;
          }
          if (failNetwork) throw const SocketException('down');
          if (request.url.path == '/api/drivers/me') {
            return _jsonOk(_complianceJson());
          }
          return _jsonOk(_demandJson(date: today));
        }),
      );

      final service = DashboardService(apiClient: client, localCache: cache);
      await tester.pumpWidget(
        _wrapScreen(
          DriverHomeScreen(
            dashboardService: service,
            languageController: LanguageController('EN'),
            isOfflineListenable: offlineNotifier,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Disabled on saved data even when shell says online.
      ElevatedButton announceBtn() => tester.widget<ElevatedButton>(
            find.descendant(
              of: find.byKey(const Key('open_announce_trip_btn')),
              matching: find.byType(ElevatedButton),
            ),
          );
      expect(announceBtn().onPressed, isNull);
      expect(find.byKey(const Key('announce_disabled_reason')), findsOneWidget);

      // Refresh with live data enables it.
      failNetwork = false;
      await tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pumpAndSettle();
      expect(announceBtn().onPressed, isNotNull);

      // Dropping offline disables it again without sending requests.
      offlineNotifier.value = true;
      await tester.pump();
      expect(announceBtn().onPressed, isNull);
      await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
      await tester.pump();
      expect(postCount, 0);
    });

    testWidgets('delay and cancel buttons disabled offline and on saved data',
        (WidgetTester tester) async {
      var patchCount = 0;
      final cache = LocalCache();
      await cache.saveManifestSnapshot('trip-1', _manifestJson());

      final offlineNotifier = ValueNotifier<bool>(false);
      addTearDown(offlineNotifier.dispose);

      var failNetwork = true;
      final client = ApiClient(
        baseUrl: 'https://api.example.com',
        initialToken: 'tok-1',
        client: MockClient((request) async {
          if (request.method == 'PATCH') {
            patchCount++;
          }
          if (failNetwork) throw const SocketException('down');
          return _jsonOk(_manifestJson());
        }),
      );

      final service = TripService(apiClient: client, localCache: cache);
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: TripManifestScreen(
            tripId: 'trip-1',
            tripService: service,
            languageController: LanguageController('EN'),
            isOfflineListenable: offlineNotifier,
          ),
        ),
      );
      await tester.pumpAndSettle();

      OutlinedButton delayBtn() => tester.widget<OutlinedButton>(
            find.byKey(const Key('manifest_report_delay_btn')),
          );
      OutlinedButton cancelBtn() => tester.widget<OutlinedButton>(
            find.byKey(const Key('manifest_cancel_trip_btn')),
          );

      // Saved data disables both buttons.
      expect(delayBtn().onPressed, isNull);
      expect(cancelBtn().onPressed, isNull);
      expect(find.byKey(const Key('manifest_actions_disabled_reason')), findsOneWidget);

      // Live refresh enables both buttons.
      failNetwork = false;
      await tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pumpAndSettle();
      expect(delayBtn().onPressed, isNotNull);
      expect(cancelBtn().onPressed, isNotNull);

      // Going offline disables both while manifest stays open.
      offlineNotifier.value = true;
      await tester.pump();
      expect(delayBtn().onPressed, isNull);
      expect(cancelBtn().onPressed, isNull);
      expect(patchCount, 0);
    });
  });

  group('Expired login handling', () {
    test('ApiClient calls onUnauthorized once for current token, ignores login/403/500/network/late old token',
        () async {
      var unauthorizedCalls = 0;
      final delayedOldCompleter = Completer<http.Response>();

      late ApiClient client;
      client = ApiClient(
        baseUrl: 'https://api.example.com',
        initialToken: 'token-old',
        onUnauthorized: () => unauthorizedCalls++,
        client: MockClient((request) async {
          if (request.url.path == '/api/auth/driver/login') {
            return _jsonErr(401, 'INVALID_CREDENTIALS', 'Wrong PIN');
          }
          if (request.url.path == '/api/late') {
            return delayedOldCompleter.future;
          }
          if (request.url.path == '/api/403') {
            return _jsonErr(403, 'FORBIDDEN', 'Forbidden');
          }
          if (request.url.path == '/api/500') {
            return _jsonErr(500, 'SERVER_ERROR', 'Server error');
          }
          if (request.url.path == '/api/net') {
            throw const SocketException('offline');
          }
          return _jsonErr(401, 'UNAUTHORIZED', 'Expired');
        }),
      );

      // Wrong PIN must not trigger onUnauthorized.
      await expectLater(
        client.post('/api/auth/driver/login', body: <String, dynamic>{
          'phone': '+251911000111',
          'password': 'bad',
        }),
        throwsA(isA<ApiException>()),
      );
      expect(unauthorizedCalls, 0);

      // 403, 500, network errors must not trigger onUnauthorized.
      await expectLater(client.get('/api/403'), throwsA(isA<ApiException>()));
      await expectLater(client.get('/api/500'), throwsA(isA<ApiException>()));
      await expectLater(client.get('/api/net'), throwsA(isA<ApiException>()));
      expect(unauthorizedCalls, 0);

      // Late 401 from an old token must not sign out the new session.
      final lateFuture = client.get('/api/late');
      client.setToken('token-new');
      delayedOldCompleter.complete(_jsonErr(401, 'UNAUTHORIZED', 'Old token'));
      await expectLater(lateFuture, throwsA(isA<ApiException>()));
      expect(unauthorizedCalls, 0);

      // Multiple concurrent 401s for the current token trigger onUnauthorized once.
      await Future.wait<void>([
        client.get('/api/a').then<void>((_) {}, onError: (Object _) {}),
        client.get('/api/b').then<void>((_) {}, onError: (Object _) {}),
      ]);
      expect(unauthorizedCalls, 1);
    });

    testWidgets('expired token with manifest open pops back to login once with message',
        (WidgetTester tester) async {
    useTallWindow(tester);
      final prefs = await SharedPreferences.getInstance();
      final cache = LocalCache(prefs);
      await cache.saveToken('tok-expired');
      await cache.saveDriverProfile(_driverJson());

      var return401 = false;
      final client = ApiClient(
        baseUrl: 'https://api.example.com',
        initialToken: 'tok-expired',
        client: MockClient((request) async {
          if (return401) {
            return _jsonErr(401, 'UNAUTHORIZED', 'Token expired');
          }
          if (request.url.path == '/api/drivers/me') {
            return _jsonOk(_complianceJson());
          }
          if (request.url.path == '/api/drivers/demand') {
            return _jsonOk(_demandJson(date: _apiDate(DateTime.now())));
          }
          if (request.url.path == '/api/drivers/trips') {
            return _jsonOk(_tripsJson());
          }
          if (request.url.path == '/api/trips/trip-1/manifest') {
            return _jsonOk(_manifestJson());
          }
          if (request.url.path == '/api/drivers/settlements') {
            return _jsonOk(_settlementsJson());
          }
          return _jsonOk(<String, dynamic>{});
        }),
      );

      final session = AuthSessionResult(
        token: 'tok-expired',
        driver: DriverModel.fromJson(_driverJson()),
      );

      await tester.pumpWidget(
        SafarDriverApp(
          apiClient: client,
          localCache: cache,
          initialSession: session,
          skipAutoRestore: true,
        ),
      );
      await tester.pumpAndSettle();

      // Open Trips tab, then push Manifest screen.
      await tester.tap(find.text('Trips'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('next_trip_pass')));
      await tester.pumpAndSettle();
      expect(find.byType(TripManifestScreen), findsOneWidget);

      // Fire several concurrent 401 requests.
      return401 = true;
      await Future.wait<void>([
        client.get('/api/drivers/trips').then<void>((_) {}, onError: (Object _) {}),
        client.get('/api/drivers/demand').then<void>((_) {}, onError: (Object _) {}),
      ]);
      await tester.pumpAndSettle();

      expect(find.byType(TripManifestScreen), findsNothing);
      expect(find.byKey(const Key('login_submit_button')), findsOneWidget);
      expect(
        find.text('Your session has expired. Please sign in again.'),
        findsOneWidget,
      );
      expect(await cache.readToken(), isNull);
    });
  });

  group('Safe trip cancellation', () {
    testWidgets(
        'no reason sends nothing, declining confirmation sends nothing, confirming sends typed reason once',
        (WidgetTester tester) async {
      final sentBodies = <Map<String, dynamic>>[];
      final client = ApiClient(
        baseUrl: 'https://api.example.com',
        initialToken: 'tok-1',
        client: MockClient((request) async {
          if (request.method == 'PATCH' &&
              request.url.path == '/api/trips/trip-1/status') {
            sentBodies.add(jsonDecode(request.body) as Map<String, dynamic>);
            return _jsonOk(<String, dynamic>{
              'tripId': 'trip-1',
              'status': 'Cancelled',
              'delayOrCancelNote': 'Engine fault',
              'notificationsSent': 4,
              'refundsInitiated': 4,
            });
          }
          return _jsonOk(_manifestJson());
        }),
      );

      final service = TripService(apiClient: client, localCache: LocalCache());
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: TripManifestScreen(
            tripId: 'trip-1',
            tripService: service,
            languageController: LanguageController('EN'),
            initialManifest: TripManifestResponse.fromJson(_manifestJson()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open cancel sheet.
      await tester.tap(find.byKey(const Key('manifest_cancel_trip_btn')));
      await tester.pumpAndSettle();

      // Submitting with empty reason shows error and sends nothing.
      await tester.tap(find.byKey(const Key('confirm_cancel_trip_btn')));
      await tester.pump();
      expect(
        find.byKey(const Key('delay_cancel_sheet_error')),
        findsOneWidget,
      );
      expect(sentBodies, isEmpty);

      // Enter valid reason, then decline confirmation dialog -> sends nothing.
      await tester.enterText(
        find.byKey(const Key('cancel_reason_field')),
        '  Engine fault  ',
      );
      await tester.tap(find.byKey(const Key('confirm_cancel_trip_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('keep_trip_dialog_btn')), findsOneWidget);
      await tester.tap(find.byKey(const Key('keep_trip_dialog_btn')));
      await tester.pumpAndSettle();
      expect(sentBodies, isEmpty);

      // Submit again and confirm -> sends trimmed typed reason exactly once.
      await tester.tap(find.byKey(const Key('confirm_cancel_trip_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_cancel_dialog_btn')));
      await tester.pumpAndSettle();

      expect(sentBodies, hasLength(1));
      expect(sentBodies.first['status'], 'Cancelled');
      expect(sentBodies.first['reason'], 'Engine fault');
    });
  });

  group('Offline language persistence', () {
    test('offline language choice survives restart and is sent once when back online',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final cache = LocalCache(prefs);
      await cache.saveToken('tok-1');
      await cache.saveDriverProfile(_driverJson(preferredLang: 'EN'));

      var isOnline = false;
      final sentLangUpdates = <String>[];

      ApiClient makeClient() => ApiClient(
            baseUrl: 'https://api.example.com',
            initialToken: 'tok-1',
            client: MockClient((request) async {
              if (!isOnline) throw const SocketException('offline');
              if (request.url.path == '/api/auth/me') {
                // Server still has the older EN value until PATCH arrives.
                return _jsonOk(<String, dynamic>{
                  'user': _driverJson(preferredLang: 'EN'),
                });
              }
              if (request.method == 'PATCH' &&
                  request.url.path == '/api/auth/language') {
                final body = jsonDecode(request.body) as Map<String, dynamic>;
                final lang = body['preferredLang'] as String;
                sentLangUpdates.add(lang);
                return _jsonOk(<String, dynamic>{
                  'user': _driverJson(preferredLang: lang),
                });
              }
              return _jsonErr(404, 'NOT_FOUND', 'missing');
            }),
          );

      // 1. Choose AM while offline.
      final auth1 = AuthService(apiClient: makeClient(), localCache: cache);
      await auth1.updateLanguage('AM');
      expect(await cache.readPendingLanguage(), 'AM');
      expect(sentLangUpdates, isEmpty);

      // 2. Restart while still offline -> AM survives.
      final auth2 = AuthService(apiClient: makeClient(), localCache: cache);
      final offlineRestored = await auth2.restoreSession();
      expect(offlineRestored, isNotNull);
      expect(offlineRestored!.driver.preferredLang, 'AM');
      expect(await cache.readPendingLanguage(), 'AM');
      expect(sentLangUpdates, isEmpty);

      // 3. Restart back online -> AM wins over server EN and is sent once.
      isOnline = true;
      final auth3 = AuthService(apiClient: makeClient(), localCache: cache);
      final onlineRestored = await auth3.restoreSession();
      expect(onlineRestored, isNotNull);
      expect(onlineRestored!.driver.preferredLang, 'AM');
      expect(sentLangUpdates, equals(<String>['AM']));
      expect(await cache.readPendingLanguage(), isNull);

      // 4. Subsequent sync/restore sends nothing again.
      await auth3.syncPendingLanguage();
      expect(sentLangUpdates, equals(<String>['AM']));
    });
  });

  group('G-07b fixes', () {
    testWidgets(
        'Refresh button on all five screens loads live data, disables while loading, and re-enables actions',
        (WidgetTester tester) async {
      // 1. Demand screen (+ Retry when _demand is null after an error)
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final cache = LocalCache();
      final today = _apiDate(DateTime.now());
      await cache.saveVehicleSnapshot(_complianceJson());
      await cache.saveDemandSnapshot(_demandJson(date: today), date: today);

      var serverDown = true;
      Completer<http.Response>? pendingMeResponse;
      final demandClient = ApiClient(
        baseUrl: 'https://api.example.com',
        initialToken: 'tok-1',
        client: MockClient((request) async {
          if (serverDown) throw const SocketException('down');
          if (request.url.path == '/api/drivers/me') {
            if (pendingMeResponse != null) {
              return pendingMeResponse.future;
            }
            return _jsonOk(_complianceJson());
          }
          if (request.url.path == '/api/drivers/demand') {
            return _jsonOk(_demandJson(date: today));
          }
          return _jsonErr(404, 'NOT_FOUND', 'missing');
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: Scaffold(
            body: DriverHomeScreen(
              dashboardService: DashboardService(
                apiClient: demandClient,
                localCache: cache,
              ),
              languageController: LanguageController('EN'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      ElevatedButton announceBtn() => tester.widget<ElevatedButton>(
            find.descendant(
              of: find.byKey(const Key('open_announce_trip_btn')),
              matching: find.byType(ElevatedButton),
            ),
          );

      expect(find.byKey(const Key('saved_data_refresh_btn')), findsOneWidget);
      expect(announceBtn().onPressed, isNull);
      expect(find.textContaining('Pull to refresh'), findsNothing);

      serverDown = false;
      pendingMeResponse = Completer<http.Response>();
      await tester.tap(find.byKey(const Key('saved_data_refresh_btn')));
      await tester.pump();

      expect(
        tester
            .widget<TextButton>(find.byKey(const Key('saved_data_refresh_btn')))
            .onPressed,
        isNull,
      );

      pendingMeResponse.complete(_jsonOk(_complianceJson()));
      pendingMeResponse = null;
      await tester.pumpAndSettle();

      expect(find.byType(SavedDataNotice), findsNothing);
      expect(announceBtn().onPressed, isNotNull);

      // Demand screen with null _demand after error: Retry loads live data.
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final emptyCache = LocalCache();
      var emptyCacheDown = true;
      final retryClient = ApiClient(
        baseUrl: 'https://api.example.com',
        initialToken: 'tok-1',
        client: MockClient((request) async {
          if (emptyCacheDown) throw const SocketException('down');
          if (request.url.path == '/api/drivers/me') {
            return _jsonOk(_complianceJson());
          }
          if (request.url.path == '/api/drivers/demand') {
            return _jsonOk(_demandJson(date: today));
          }
          return _jsonErr(404, 'NOT_FOUND', 'missing');
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: Scaffold(
            body: DriverHomeScreen(
              dashboardService: DashboardService(
                apiClient: retryClient,
                localCache: emptyCache,
              ),
              languageController: LanguageController('EN'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('demand_error_card')), findsOneWidget);

      emptyCacheDown = false;
      await tester.tap(find.widgetWithText(OutlinedButton, 'Retry'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('demand_error_card')), findsNothing);
      expect(announceBtn().onPressed, isNotNull);

      // 2. Trips screen
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final tripsCache = LocalCache();
      await tripsCache.saveTripsSnapshot(_tripsJson());
      var tripsDown = true;
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: Scaffold(
            body: AssignedTripsScreen(
              tripService: TripService(
                apiClient: ApiClient(
                  baseUrl: 'https://api.example.com',
                  initialToken: 'tok-1',
                  client: MockClient((_) async {
                    if (tripsDown) throw const SocketException('down');
                    return _jsonOk(_tripsJson());
                  }),
                ),
                localCache: tripsCache,
              ),
              languageController: LanguageController('EN'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('saved_data_refresh_btn')), findsOneWidget);
      tripsDown = false;
      await tester.tap(find.byKey(const Key('saved_data_refresh_btn')));
      await tester.pumpAndSettle();
      expect(find.byType(SavedDataNotice), findsNothing);

      // 3. Manifest screen
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final manifestCache = LocalCache();
      await manifestCache.saveManifestSnapshot('trip-1', _manifestJson());
      var manifestDown = true;
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: TripManifestScreen(
            tripId: 'trip-1',
            tripService: TripService(
              apiClient: ApiClient(
                baseUrl: 'https://api.example.com',
                initialToken: 'tok-1',
                client: MockClient((_) async {
                  if (manifestDown) throw const SocketException('down');
                  return _jsonOk(_manifestJson());
                }),
              ),
              localCache: manifestCache,
            ),
            languageController: LanguageController('EN'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      OutlinedButton delayBtn() => tester.widget<OutlinedButton>(
            find.byKey(const Key('manifest_report_delay_btn')),
          );
      OutlinedButton cancelBtn() => tester.widget<OutlinedButton>(
            find.byKey(const Key('manifest_cancel_trip_btn')),
          );
      expect(find.byKey(const Key('saved_data_refresh_btn')), findsOneWidget);
      expect(delayBtn().onPressed, isNull);
      expect(cancelBtn().onPressed, isNull);
      manifestDown = false;
      await tester.tap(find.byKey(const Key('saved_data_refresh_btn')));
      await tester.pumpAndSettle();
      expect(find.byType(SavedDataNotice), findsNothing);
      expect(delayBtn().onPressed, isNotNull);
      expect(cancelBtn().onPressed, isNotNull);

      // 4. Settlement screen
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final settleCache = LocalCache();
      await settleCache.saveSettlementsSnapshot(_settlementsJson());
      var settleDown = true;
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: Scaffold(
            body: CheckoutSummaryScreen(
              earningsService: EarningsService(
                apiClient: ApiClient(
                  baseUrl: 'https://api.example.com',
                  initialToken: 'tok-1',
                  client: MockClient((_) async {
                    if (settleDown) throw const SocketException('down');
                    return _jsonOk(_settlementsJson());
                  }),
                ),
                localCache: settleCache,
              ),
              languageController: LanguageController('EN'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('saved_data_refresh_btn')), findsOneWidget);
      settleDown = false;
      await tester.tap(find.byKey(const Key('saved_data_refresh_btn')));
      await tester.pumpAndSettle();
      expect(find.byType(SavedDataNotice), findsNothing);

      // 5. Vehicle screen
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final vehicleCache = LocalCache();
      await vehicleCache.saveVehicleSnapshot(_complianceJson());
      var vehicleDown = true;
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: Scaffold(
            body: VehicleStatusScreen(
              vehicleService: VehicleService(
                apiClient: ApiClient(
                  baseUrl: 'https://api.example.com',
                  initialToken: 'tok-1',
                  client: MockClient((_) async {
                    if (vehicleDown) throw const SocketException('down');
                    return _jsonOk(_complianceJson());
                  }),
                ),
                localCache: vehicleCache,
              ),
              languageController: LanguageController('EN'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('saved_data_refresh_btn')), findsOneWidget);
      vehicleDown = false;
      await tester.tap(find.byKey(const Key('saved_data_refresh_btn')));
      await tester.pumpAndSettle();
      expect(find.byType(SavedDataNotice), findsNothing);
    });

    testWidgets(
        'corridor chip text is fully inside its row at 420 wide and text scales 1.0 and 1.3',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      const chipLabel = 'Addis Ababa ↔ Hawassa';
      final profile = DriverComplianceProfile.fromJson(_complianceJson());
      final demand = DemandResponse.fromJson(
        _demandJson(date: _apiDate(DateTime.now()), label: chipLabel),
      );

      for (final scale in <double>[1.0, 1.3]) {
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            theme: AppTheme.light.copyWith(platform: TargetPlatform.linux),
            home: Scaffold(
              body: MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                child: DriverHomeScreen(
                  initialProfile: profile,
                  initialDemand: demand,
                  languageController: LanguageController('EN'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final textFinder = find.text(chipLabel);
        final chipFinder = find
            .ancestor(
              of: textFinder,
              matching: find.byType(Material),
            )
            .first;
        final rowFinder = find
            .ancestor(of: chipFinder, matching: find.byType(Row))
            .first;
        final scrollFinder = find
            .ancestor(of: rowFinder, matching: find.byType(SingleChildScrollView))
            .first;

        final textRect = tester.getRect(textFinder);
        final chipRect = tester.getRect(chipFinder);
        final rowRect = tester.getRect(rowFinder);
        final scrollRect = tester.getRect(scrollFinder);

        expect(textRect.top, greaterThanOrEqualTo(chipRect.top));
        expect(textRect.bottom, lessThanOrEqualTo(chipRect.bottom));
        expect(textRect.top, greaterThanOrEqualTo(rowRect.top));
        expect(textRect.bottom, lessThanOrEqualTo(rowRect.bottom));
        expect(textRect.top, greaterThanOrEqualTo(scrollRect.top));
        expect(textRect.bottom, lessThanOrEqualTo(scrollRect.bottom));
      }
    });

    testWidgets('corridor with no time windows shows no 14:30',
        (WidgetTester tester) async {
      useTallWindow(tester);
      final profile = DriverComplianceProfile.fromJson(_complianceJson());
      final demand = DemandResponse.fromJson(
        _demandJson(
          date: _apiDate(DateTime.now()),
          includeTimeWindows: false,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: Scaffold(
            body: DriverHomeScreen(
              initialProfile: profile,
              initialDemand: demand,
              languageController: LanguageController('EN'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('NEXT PEAK WINDOW'), findsOneWidget);
      expect(find.text('14:30'), findsNothing);
      // No time is made up: only the number waiting is shown.
      expect(
        find.descendant(
          of: find.byKey(const Key('peak_outbound')),
          matching: find.text('12 waiting'),
        ),
        findsOneWidget,
      );
      expect(find.byType(BusyHills), findsNothing);
    });

    test('ApiClient uses one plain message for timeout, socket, and ClientException',
        () async {
      final timeoutClient = ApiClient(
        baseUrl: 'https://api.example.com',
        client: MockClient((_) async => throw TimeoutException('timeout')),
      );
      final socketClient = ApiClient(
        baseUrl: 'https://api.example.com',
        client: MockClient((_) async => throw const SocketException('offline')),
      );
      final rawClient = ApiClient(
        baseUrl: 'https://api.example.com',
        client: MockClient(
          (_) async => throw http.ClientException(
            'XMLHttpRequest error: http://192.168.1.55:3000/api/drivers/demand',
          ),
        ),
      );

      const expectedMsg =
          'Cannot reach the server. Check your connection and try again.';

      for (final (client, expectedCode) in [
        (timeoutClient, 'REQUEST_TIMEOUT'),
        (socketClient, 'NETWORK_OFFLINE'),
        (rawClient, 'NETWORK_ERROR'),
      ]) {
        ApiException? caught;
        try {
          await client.get('/api/drivers/demand');
        } on ApiException catch (e) {
          caught = e;
        }
        expect(caught, isNotNull);
        expect(caught!.code, expectedCode);
        expect(caught.isNetworkError, isTrue);
        expect(caught.message, expectedMsg);
        expect(caught.message, isNot(contains('192.168.1.55')));
        expect(caught.message, isNot(contains('Showing cached data')));
      }
    });

    testWidgets('ClientException never shows raw text or address on login or screens',
        (WidgetTester tester) async {
    useTallWindow(tester);
      final client = ApiClient(
        baseUrl: 'http://10.0.2.2:3000',
        client: MockClient(
          (_) async => throw http.ClientException(
            'Failed to fetch http://10.0.2.2:3000/api/auth/driver/login',
          ),
        ),
      );
      final authService = AuthService(
        apiClient: client,
        localCache: LocalCache(),
      );
      final loginLang = LanguageController('AM');

      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: LoginScreen(
            authService: authService,
            languageController: loginLang,
            onAuthenticated: (_) {},
          ),
        ),
      );
      await tester.enterText(
        find.byKey(const Key('login_phone_field')),
        '+251911000111',
      );
      await tester.enterText(
        find.byKey(const Key('login_pin_field')),
        '123456',
      );
      final submitBtn = find.byKey(const Key('login_submit_button'));
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.textContaining('10.0.2.2'), findsNothing);
      expect(find.textContaining('Failed to fetch'), findsNothing);
      expect(find.text(loginLang.tr('network_error_message')), findsOneWidget);

      final homeLang = LanguageController('EN');
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: Scaffold(
            body: DriverHomeScreen(
              dashboardService: DashboardService(
                apiClient: client,
                localCache: LocalCache(),
              ),
              languageController: homeLang,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('10.0.2.2'), findsNothing);
      expect(find.textContaining('Failed to fetch'), findsNothing);
      expect(find.text(homeLang.tr('network_error_message')), findsWidgets);
    });

    testWidgets('delay ignores text typed in the cancellation field',
        (WidgetTester tester) async {
      final sentBodies = <Map<String, dynamic>>[];
      final client = ApiClient(
        baseUrl: 'https://api.example.com',
        initialToken: 'tok-1',
        client: MockClient((request) async {
          if (request.method == 'PATCH' &&
              request.url.path == '/api/trips/trip-1/status') {
            sentBodies.add(jsonDecode(request.body) as Map<String, dynamic>);
            return _jsonOk(<String, dynamic>{
              'tripId': 'trip-1',
              'status': 'Delayed',
              'delayOrCancelNote': 'Delayed +30m: Road / Weather',
              'notificationsSent': 4,
              'refundsInitiated': 0,
            });
          }
          return _jsonOk(_manifestJson());
        }),
      );

      final service = TripService(apiClient: client, localCache: LocalCache());
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: TripManifestScreen(
            tripId: 'trip-1',
            tripService: service,
            languageController: LanguageController('EN'),
            initialManifest: TripManifestResponse.fromJson(_manifestJson()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final reportDelayBtn = find.byKey(const Key('manifest_report_delay_btn'));
      await tester.ensureVisible(reportDelayBtn);
      await tester.tap(reportDelayBtn);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('cancel_reason_field')),
        'Engine fault',
      );
      final roadWeatherChip = find.widgetWithText(ChoiceChip, 'Road / Weather');
      await tester.ensureVisible(roadWeatherChip);
      await tester.tap(roadWeatherChip);
      await tester.pump();
      final sendDelayBtn = find.byKey(const Key('confirm_send_delay_btn'));
      await tester.ensureVisible(sendDelayBtn);
      await tester.tap(sendDelayBtn);
      await tester.pumpAndSettle();

      expect(sentBodies, hasLength(1));
      expect(sentBodies.first['status'], 'Delayed');
      expect(sentBodies.first['reason'], 'Road / Weather');
    });

    testWidgets(
        'failed language update from profile and login pages causes no unhandled exception',
        (WidgetTester tester) async {
    useTallWindow(tester);
      // Profile page
      final profileAuth = AuthService(
        apiClient: ApiClient(
          baseUrl: 'https://api.example.com',
          initialToken: 'tok-1',
          client: MockClient(
            (_) async => _jsonErr(500, 'SERVER_ERROR', 'Language save failed'),
          ),
        ),
        localCache: LocalCache(),
      );
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: ProfileScreen(
            driver: DriverModel.fromJson(_driverJson()),
            authService: profileAuth,
            languageController: LanguageController('EN'),
            onSignedOut: () {},
          ),
        ),
      );
      await tester.tap(
        find.descendant(
          of: find.byType(LanguageSwitcher),
          matching: find.text('AM'),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // The switch has already changed the page to Amharic.
      expect(find.text('ጥያቄውን ማጠናቀቅ አልተቻለም። እባክዎ ድጋሚ ይሞክሩ።'), findsOneWidget);
      expect(find.text('Language save failed'), findsNothing);

      // Login page switcher tap
      final loginSwitcherAuth = AuthService(
        apiClient: ApiClient(
          baseUrl: 'https://api.example.com',
          initialToken: 'tok-1',
          client: MockClient(
            (_) async => _jsonErr(500, 'SERVER_ERROR', 'Login lang failed'),
          ),
        ),
        localCache: LocalCache(),
      );
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: LoginScreen(
            authService: loginSwitcherAuth,
            languageController: LanguageController('EN'),
            onAuthenticated: (_) {},
          ),
        ),
      );
      await tester.tap(
        find.descendant(
          of: find.byType(LanguageSwitcher),
          matching: find.text('AM'),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('ጥያቄውን ማጠናቀቅ አልተቻለም። እባክዎ ድጋሚ ይሞክሩ።'), findsOneWidget);
      expect(find.text('Login lang failed'), findsNothing);

      // Login page post-login language sync
      AuthSessionResult? authenticated;
      final postLoginAuth = AuthService(
        apiClient: ApiClient(
          baseUrl: 'https://api.example.com',
          client: MockClient((request) async {
            if (request.url.path == '/api/auth/driver/login') {
              return _jsonOk(<String, dynamic>{
                'token': 'tok-new',
                'user': _driverJson(preferredLang: 'EN'),
              });
            }
            if (request.url.path == '/api/auth/language') {
              return _jsonErr(500, 'SERVER_ERROR', 'Language sync failed');
            }
            return _jsonErr(404, 'NOT_FOUND', 'missing');
          }),
        ),
        localCache: LocalCache(),
      );
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: LoginScreen(
            authService: postLoginAuth,
            languageController: LanguageController('EN'),
            onAuthenticated: (res) => authenticated = res,
          ),
        ),
      );
      await tester.tap(
        find.descendant(
          of: find.byType(LanguageSwitcher),
          matching: find.text('AM'),
        ),
      );
      await tester.pump();
      await tester.enterText(
        find.byKey(const Key('login_phone_field')),
        '+251911000111',
      );
      await tester.enterText(
        find.byKey(const Key('login_pin_field')),
        '123456',
      );
      final submitBtn = find.byKey(const Key('login_submit_button'));
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(authenticated, isNotNull);
      expect(find.text('Language sync failed'), findsNothing);
      final generic = [for (final m in AppLocalizations.catalog.values) m['error_generic']];
      expect(
        find.byWidgetPredicate((w) => w is Text && generic.contains(w.data)),
        findsOneWidget,
      );
    });
  });
}
