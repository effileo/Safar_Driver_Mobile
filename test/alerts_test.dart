import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/network/api_client.dart';
import 'package:safar_driver_mobile/core/storage/local_cache.dart';
import 'package:safar_driver_mobile/core/storage/token_store.dart';
import 'package:safar_driver_mobile/core/theme/app_theme.dart';
import 'package:safar_driver_mobile/features/dashboard/screens/driver_home_screen.dart';
import 'package:safar_driver_mobile/features/alerts/models/driver_alert.dart';
import 'package:safar_driver_mobile/features/alerts/screens/alerts_screen.dart';
import 'package:safar_driver_mobile/features/alerts/services/alerts_controller.dart';
import 'package:safar_driver_mobile/features/alerts/services/alerts_service.dart';
import 'package:safar_driver_mobile/features/auth/services/auth_service.dart';
import 'package:safar_driver_mobile/main.dart';
import 'package:safar_driver_mobile/shared/models/driver_model.dart';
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

Future<LocalCache> _createCache([
  Map<String, Object> initialPrefs = const <String, Object>{},
]) async {
  SharedPreferences.setMockInitialValues(initialPrefs);
  final prefs = await SharedPreferences.getInstance();
  return LocalCache(prefs, _MemoryTokenStore());
}

AuthSessionResult _sampleSession({String preferredLang = 'EN'}) {
  return AuthSessionResult(
    token: 'driver-token-123',
    driver: DriverModel(
      id: 'drv-1',
      name: 'Abebe Bikila',
      phone: '+251911000111',
      preferredLang: preferredLang,
      isActive: true,
      nationalId: '1234567890',
      licenseNo: 'ETH-DL-9988',
      licenseExpiry: DateTime.utc(2028, 1, 1),
      registeredByOperatorId: 'op-1',
    ),
  );
}

Map<String, dynamic> _approvedAlertJson({
  String id = 'approval:a1',
  String at = '2026-12-26T22:00:00.000Z',
  String? tripId = 'trip-1',
  String origin = 'Addis Ababa',
  String destination = 'Hawassa',
  String? plannedDeparture = '2026-12-27T06:00:00.000Z',
  String? approvalCode = 'APR-1904',
}) {
  return <String, dynamic>{
    'id': id,
    'type': 'TRIP_APPROVED',
    'at': at,
    'tripId': tripId,
    'origin': origin,
    'destination': destination,
    'plannedDeparture': plannedDeparture,
    'approvalCode': approvalCode,
    'reason': null,
    'amountEtb': null,
    'seats': null,
    'date': null,
  };
}

Map<String, dynamic> _rejectedAlertJson({
  String id = 'approval:a2',
  String at = '2026-12-26T21:00:00.000Z',
  String? tripId = 'trip-2',
  String origin = 'Addis Ababa',
  String destination = 'Adama',
  String? plannedDeparture = '2026-12-27T09:00:00.000Z',
  String? reason = 'Brake check needed',
}) {
  return <String, dynamic>{
    'id': id,
    'type': 'TRIP_REJECTED',
    'at': at,
    'tripId': tripId,
    'origin': origin,
    'destination': destination,
    'plannedDeparture': plannedDeparture,
    'approvalCode': null,
    'reason': reason,
    'amountEtb': null,
    'seats': null,
    'date': null,
  };
}

Map<String, dynamic> _paidAlertJson({
  String id = 'settlement:s1',
  String at = '2026-12-26T20:00:00.000Z',
  String? tripId = 'trip-1',
  String origin = 'Addis Ababa',
  String destination = 'Hawassa',
  num amountEtb = 1500,
}) {
  return <String, dynamic>{
    'id': id,
    'type': 'SETTLEMENT_PAID',
    'at': at,
    'tripId': tripId,
    'origin': origin,
    'destination': destination,
    'plannedDeparture': null,
    'approvalCode': null,
    'reason': null,
    'amountEtb': amountEtb,
    'seats': null,
    'date': null,
  };
}

Map<String, dynamic> _demandAlertJson({
  String id = 'demand:r1:2026-12-27:20',
  String at = '2026-12-26T19:00:00.000Z',
  String origin = 'Addis Ababa',
  String destination = 'Bahir Dar',
  int seats = 22,
  String date = '2026-12-27',
}) {
  return <String, dynamic>{
    'id': id,
    'type': 'DEMAND_HIGH',
    'at': at,
    'tripId': null,
    'origin': origin,
    'destination': destination,
    'plannedDeparture': null,
    'approvalCode': null,
    'reason': null,
    'amountEtb': null,
    'seats': seats,
    'date': date,
  };
}

Map<String, dynamic> _directionJson(String from, String to, int waiting) =>
    <String, dynamic>{
      'routeId': '$from-$to',
      'origin': from,
      'originStationName': from,
      'destination': to,
      'destinationStationName': to,
      'officialFareEtb': 650,
      'reservedSeats': 0,
      'requestedSeats': waiting,
      'totalWaiting': waiting,
      'timeWindows': <dynamic>[],
    };

Map<String, dynamic> _corridorJson(String city, int returnWaiting) =>
    <String, dynamic>{
      'corridorKey': city,
      'label': 'Addis Ababa - $city',
      'officialFareEtb': 650,
      'distanceKm': 275,
      'totalWaiting': returnWaiting,
      'outbound': _directionJson('Addis Ababa', city, 0),
      'returnDirection': _directionJson(city, 'Addis Ababa', returnWaiting),
    };

MockClient _buildFakeServer({
  required List<Map<String, dynamic>> Function() alertsProvider,
  int Function()? alertsStatusCode,
  VoidCallback? onAlertsRequested,
  List<Map<String, dynamic>>? trips,
  List<Map<String, dynamic>> Function(String date)? corridorsFor,
}) {
  final driverTrips = trips ??
      <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'trip-1',
          'routeId': 'r1',
          'origin': 'Addis Ababa',
          'destination': 'Hawassa',
          'plannedDeparture': '2026-12-27T06:00:00.000Z',
          'plateNo': 'AA-12345',
          'bookedSeats': 4,
          'capacity': 14,
          'officialFareEtb': 450,
          'status': 'Approved',
          'approvalCode': 'APR-1904',
          'approvalDecision': 'Approved',
        },
      ];

  return MockClient((request) async {
    final path = request.url.path;
    if (path == '/api/drivers/alerts') {
      onAlertsRequested?.call();
      final status = alertsStatusCode?.call() ?? 200;
      if (status != 200) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'error': <String, dynamic>{
              'code': 'SERVER_ERROR',
              'message': 'Alerts failed',
            },
          }),
          status,
        );
      }
      return http.Response(
        jsonEncode(<String, dynamic>{
          'data': <String, dynamic>{
            'generatedAt': '2026-12-26T23:00:00.000Z',
            'alerts': alertsProvider(),
          },
        }),
        200,
      );
    }

    if (path == '/api/drivers/me') {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'data': <String, dynamic>{
            'driver': _sampleSession().driver.toJson(),
            'vehicles': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'v1',
                'plateNo': 'AA-12345',
                'seatCapacity': 14,
                'permitExpiry': '2028-01-01T00:00:00.000Z',
                'isPermitValid': true,
                'complianceStatus': 'VERIFIED',
              },
            ],
            'compliance': <String, dynamic>{
              'canAnnounceTrip': true,
              'aprStatus': 'VERIFIED',
              'complianceErrors': <dynamic>[],
            },
          },
        }),
        200,
      );
    }

    if (path == '/api/drivers/demand') {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'data': <String, dynamic>{
            'date': request.url.queryParameters['date'] ?? '2026-12-27',
            'isEmpty': corridorsFor == null,
            'corridors': corridorsFor
                    ?.call(request.url.queryParameters['date'] ?? '') ??
                <Map<String, dynamic>>[],
          },
        }),
        200,
      );
    }

    if (path == '/api/drivers/trips') {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'data': <String, dynamic>{'trips': driverTrips},
        }),
        200,
      );
    }

    if (path == '/api/trips/trip-1/manifest') {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'data': <String, dynamic>{
            'trip': driverTrips.first,
            'manifest': <dynamic>[],
          },
        }),
        200,
      );
    }

    if (path == '/api/drivers/settlements') {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'data': <String, dynamic>{
            'summary': <String, dynamic>{
              'totalNetPayoutEtb': 0,
              'settledTripsCount': 0,
              'pendingTripsCount': 0,
            },
            'settlements': <dynamic>[],
          },
        }),
        200,
      );
    }

    return http.Response(
      jsonEncode(<String, dynamic>{
        'error': <String, dynamic>{
          'code': 'NOT_FOUND',
          'message': 'Unhandled $path',
        },
      }),
      404,
    );
  });
}

void main() {
  group('DriverAlertsResponse parsing and skipping', () {
    test('parses valid alerts newest first and skips unknown/broken items', () {
      final response = DriverAlertsResponse.fromJson(<String, dynamic>{
        'generatedAt': '2026-12-26T23:00:00.000Z',
        'alerts': <dynamic>[
          'not-a-map',
          <String, dynamic>{
            'id': 'unknown:1',
            'type': 'SOMETHING_NEW',
            'at': '2026-12-26T22:30:00.000Z',
            'origin': 'Addis Ababa',
            'destination': 'Hawassa',
          },
          <String, dynamic>{
            'id': '',
            'type': 'TRIP_APPROVED',
            'at': '2026-12-26T22:30:00.000Z',
            'origin': 'Addis Ababa',
            'destination': 'Hawassa',
          },
          <String, dynamic>{
            'id': 'bad-date',
            'type': 'TRIP_APPROVED',
            'at': 'not-an-iso-date',
            'origin': 'Addis Ababa',
            'destination': 'Hawassa',
          },
          <String, dynamic>{
            'id': 'bad-settlement',
            'type': 'SETTLEMENT_PAID',
            'at': '2026-12-26T21:00:00.000Z',
            'origin': 'Addis Ababa',
            'destination': 'Hawassa',
            'amountEtb': null,
          },
          <String, dynamic>{
            'id': 'bad-demand-seats',
            'type': 'DEMAND_HIGH',
            'at': '2026-12-26T21:00:00.000Z',
            'origin': 'Addis Ababa',
            'destination': 'Hawassa',
            'seats': 0,
            'date': '2026-12-27',
          },
          <String, dynamic>{
            'id': 'bad-demand-date',
            'type': 'DEMAND_HIGH',
            'at': '2026-12-26T21:00:00.000Z',
            'origin': 'Addis Ababa',
            'destination': 'Hawassa',
            'seats': 20,
            'date': '2026-02-30',
          },
          _demandAlertJson(at: '2026-12-26T18:00:00.000Z'),
          _approvedAlertJson(at: '2026-12-26T22:00:00.000Z'),
          _paidAlertJson(at: '2026-12-26T20:00:00.000Z'),
          _rejectedAlertJson(at: '2026-12-26T21:00:00.000Z'),
        ],
      });

      expect(response.alerts.length, 4);
      expect(
        response.alerts.map((a) => a.type).toList(),
        <DriverAlertType>[
          DriverAlertType.tripApproved,
          DriverAlertType.tripRejected,
          DriverAlertType.settlementPaid,
          DriverAlertType.demandHigh,
        ],
      );
      expect(response.alerts.first.route, 'Addis Ababa → Hawassa');
    });
  });

  group('AlertsController and LocalCache', () {
    test('unread count and markAllRead survive a new controller', () async {
      final cache = await _createCache();
      final client = ApiClient(
        baseUrl: 'http://localhost:3000',
        client: _buildFakeServer(
          alertsProvider: () => <Map<String, dynamic>>[
            _approvedAlertJson(),
            _paidAlertJson(),
          ],
        ),
      );
      final service = AlertsService(apiClient: client, localCache: cache);
      final now = DateTime.utc(2026, 12, 26, 23, 0);

      final c1 = AlertsController(alertsService: service, clock: () => now);
      await c1.refresh();
      expect(c1.unreadCount, 2);
      expect(c1.isUnread('approval:a1'), isTrue);
      expect(c1.isUnread('settlement:s1'), isTrue);

      await c1.markAllRead();
      expect(c1.unreadCount, 0);
      expect(c1.isUnread('approval:a1'), isFalse);
      c1.dispose();

      final c2 = AlertsController(alertsService: service, clock: () => now);
      await c2.refresh();
      expect(c2.alerts.length, 2);
      expect(c2.unreadCount, 0);
      expect(c2.isUnread('approval:a1'), isFalse);
      expect(c2.isUnread('settlement:s1'), isFalse);
      c2.dispose();
    });

    test('first run treats alerts older than 24 hours as read', () async {
      final cache = await _createCache();
      final now = DateTime.utc(2026, 12, 26, 23, 0);
      final client = ApiClient(
        baseUrl: 'http://localhost:3000',
        client: _buildFakeServer(
          alertsProvider: () => <Map<String, dynamic>>[
            _approvedAlertJson(
              id: 'recent-1',
              at: '2026-12-26T20:00:00.000Z',
            ),
            _paidAlertJson(
              id: 'old-1',
              at: '2026-12-25T22:00:00.000Z',
            ),
          ],
        ),
      );
      final service = AlertsService(apiClient: client, localCache: cache);
      final controller = AlertsController(
        alertsService: service,
        clock: () => now,
      );

      await controller.refresh();
      expect(controller.unreadCount, 1);
      expect(controller.isUnread('recent-1'), isTrue);
      expect(controller.isUnread('old-1'), isFalse);
      controller.dispose();
    });

    test('failed refresh keeps the old list and single-flight deduplicates', () async {
      final cache = await _createCache();
      var statusCode = 200;
      var callCount = 0;
      final gate = Completer<void>();
      var blockWithGate = false;

      final mockClient = MockClient((request) async {
        callCount++;
        if (blockWithGate) {
          await gate.future;
        }
        if (statusCode != 200) {
          return http.Response('{"error":{"code":"ERR","message":"fail"}}', statusCode);
        }
        return http.Response(
          jsonEncode(<String, dynamic>{
            'data': <String, dynamic>{
              'generatedAt': '2026-12-26T23:00:00.000Z',
              'alerts': <Map<String, dynamic>>[_approvedAlertJson()],
            },
          }),
          200,
        );
      });

      final client = ApiClient(
        baseUrl: 'http://localhost:3000',
        client: mockClient,
      );
      final service = AlertsService(apiClient: client, localCache: cache);
      final controller = AlertsController(
        alertsService: service,
        clock: () => DateTime.utc(2026, 12, 26, 23, 0),
      );

      await controller.refresh();
      expect(controller.alerts.length, 1);
      expect(callCount, 1);

      statusCode = 500;
      await controller.refresh();
      expect(controller.alerts.length, 1);
      expect(controller.alerts.first.id, 'approval:a1');

      statusCode = 200;
      blockWithGate = true;
      final f1 = controller.refresh();
      final f2 = controller.refresh();
      // Let the single shared request reach the server.
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(callCount, 3);
      gate.complete();
      await Future.wait(<Future<void>>[f1, f2]);

      controller.dispose();
      // Calling refresh after dispose must not notify or throw.
      await controller.refresh();
    });

    test('LocalCache keeps newest 200 read IDs and sign-out clears alerts', () async {
      final cache = await _createCache();
      final ids = List<String>.generate(250, (i) => 'id_$i');
      await cache.saveReadAlertIds(ids);
      final readIds = await cache.readReadAlertIds();
      expect(readIds, isNotNull);
      expect(readIds!.length, 200);
      expect(readIds.first, 'id_50');
      expect(readIds.last, 'id_249');

      await cache.saveAlertsSnapshot(<String, dynamic>{
        'generatedAt': '2026-12-26T23:00:00.000Z',
        'alerts': <Map<String, dynamic>>[_approvedAlertJson()],
      });
      expect(await cache.readAlertsSnapshot(), isNotNull);

      final apiClient = ApiClient(
        baseUrl: 'http://localhost:3000',
        initialToken: 'token',
        client: MockClient((_) async => http.Response('{}', 200)),
      );
      final authService = AuthService(apiClient: apiClient, localCache: cache);
      await authService.signOut();

      expect(await cache.readAlertsSnapshot(), isNull);
      expect(await cache.readReadAlertIds(), isNull);
    });
  });

  group('Shell bell, AlertsScreen UI, localization, and lifecycle timer', () {
    testWidgets('the *842# button opens the simulator from every main page', (
      WidgetTester tester,
    ) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      for (final size in const [Size(320, 640), Size(360, 740), Size(1280, 800)]) {
        tester.view.physicalSize = size;
        for (final lang in const ['EN', 'AM', 'AO']) {
          await tester.pumpWidget(
            MediaQuery(
              data: MediaQueryData(
                size: size,
                textScaler: TextScaler.linear(size.width == 320 ? 1.3 : 1),
              ),
              child: SafarDriverApp(
                key: UniqueKey(),
                apiClient: ApiClient(
                  baseUrl: 'http://localhost:3000',
                  client: _buildFakeServer(alertsProvider: () => const []),
                ),
                localCache: await _createCache({'safar_driver_lang': lang}),
                initialSession: _sampleSession(preferredLang: lang),
                forceOffline: false,
              ),
            ),
          );
          await tester.pumpAndSettle();
          final tr = LanguageController(lang).tr;
          for (final tab in const ['tab_demand', 'tab_trips', 'tab_settle', 'tab_vehicle']) {
            await tester.tap(find.text(tr(tab)).last);
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(const Key('shell_ussd_btn')));
            await tester.pumpAndSettle();
            expect(find.byKey(const Key('ussd_dial_display')), findsOneWidget,
                reason: '$size $lang $tab');
            await tester.tap(find.byType(BackButton));
            await tester.pumpAndSettle();
          }
          expect(find.bySemanticsLabel(tr('launch_ussd_btn')), findsOneWidget);
          expect(tester.takeException(), isNull, reason: '$size $lang');
        }
      }
    });

    testWidgets('bell badge shows count, 9+, hides at 0, and fits at 360px', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final cache = await _createCache();
      final now = DateTime.now().toUtc();
      final manyAlerts = List<Map<String, dynamic>>.generate(
        12,
        (i) => _approvedAlertJson(
          id: 'approval:many_$i',
          at: now.subtract(Duration(minutes: i + 1)).toIso8601String(),
        ),
      );
      final apiClient = ApiClient(
        baseUrl: 'http://localhost:3000',
        client: _buildFakeServer(alertsProvider: () => manyAlerts),
      );

      await tester.pumpWidget(
        SafarDriverApp(
          apiClient: apiClient,
          localCache: cache,
          initialSession: _sampleSession(),
          forceOffline: false,
        ),
      );
      await tester.pumpAndSettle();

      final bellFinder = find.byKey(const Key('alerts_bell'));
      expect(bellFinder, findsOneWidget);
      final bellSize = tester.getSize(bellFinder);
      expect(bellSize.width, greaterThanOrEqualTo(44));
      expect(bellSize.height, greaterThanOrEqualTo(44));
      expect(find.byTooltip('Alerts'), findsOneWidget);
      expect(find.bySemanticsLabel('Alerts'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('alerts_badge')),
          matching: find.text('9+'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.tap(bellFinder);
      await tester.pumpAndSettle();

      expect(find.text('Alerts'), findsOneWidget);
      expect(find.byKey(const Key('alert_unread_dot_approval:many_0')), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('alerts_badge')), findsNothing);
    });

    testWidgets('renders all alert types in EN, AM, AO at 360px without overflow', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(360, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final cache = await _createCache();
      final fixedNow = DateTime.utc(2026, 12, 26, 23, 0);
      final client = ApiClient(
        baseUrl: 'http://localhost:3000',
        client: _buildFakeServer(
          alertsProvider: () => <Map<String, dynamic>>[
            _approvedAlertJson(
              at: '2026-12-26T22:00:00.000Z',
              plannedDeparture: '2026-12-27T06:00:00.000Z',
            ),
            _rejectedAlertJson(
              at: '2026-12-26T21:00:00.000Z',
              plannedDeparture: '2026-12-27T09:00:00.000Z',
              reason: 'Brake check needed',
            ),
            _paidAlertJson(
              at: '2026-12-26T20:00:00.000Z',
              amountEtb: 1500,
            ),
            _demandAlertJson(
              at: '2026-12-26T19:00:00.000Z',
              seats: 22,
              date: '2026-12-27',
            ),
          ],
        ),
      );
      final service = AlertsService(apiClient: client, localCache: cache);
      final controller = AlertsController(
        alertsService: service,
        clock: () => fixedNow,
      );
      await controller.refresh();
      final languageController = LanguageController('EN');

      await tester.pumpWidget(
        MaterialApp(
          home: AlertsScreen(
            controller: controller,
            languageController: languageController,
            clock: () => fixedNow,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Alerts'), findsOneWidget);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.check_circle_outline_rounded)).color,
        AppTheme.successFg,
      );
      expect(
        tester.widget<Icon>(find.byIcon(Icons.cancel_outlined)).color,
        AppTheme.dangerFg,
      );
      expect(
        tester.widget<Icon>(find.byIcon(Icons.payments_outlined)).color,
        AppTheme.brandTeal,
      );
      expect(
        tester.widget<Icon>(find.byIcon(Icons.trending_up_rounded)).color,
        AppTheme.warningFg,
      );
      expect(
        find.text('Your trip Addis Ababa → Hawassa on Dec 27 was approved.'),
        findsOneWidget,
      );
      expect(
        find.text('Your trip Addis Ababa → Adama on Dec 27 was rejected.'),
        findsOneWidget,
      );
      expect(find.text('Reason: Brake check needed'), findsOneWidget);
      expect(
        find.text('The station sent 1,500 ETB to your account for Addis Ababa → Hawassa.'),
        findsOneWidget,
      );
      expect(
        find.text('22 seats requested for Addis Ababa → Bahir Dar on Dec 27.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      languageController.setLanguage('AM');
      await tester.pumpAndSettle();
      expect(find.text('ማሳወቂያዎች'), findsOneWidget);
      expect(
        find.text('የዲሴም 27 የAddis Ababa → Hawassa ጉዞዎ ጸድቋል።'),
        findsOneWidget,
      );
      expect(
        find.text('የዲሴም 27 የAddis Ababa → Adama ጉዞዎ ውድቅ ተደርጓል።'),
        findsOneWidget,
      );
      expect(find.text('ምክንያት: Brake check needed'), findsOneWidget);
      expect(
        find.text('ጣቢያው ለAddis Ababa → Hawassa 1,500 ብር ወደ ሂሳብዎ ልኳል።'),
        findsOneWidget,
      );
      expect(
        find.text('ለAddis Ababa → Bahir Dar 22 መቀመጫዎች ተጠይቀዋል (ዲሴም 27)።'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      languageController.setLanguage('AO');
      await tester.pumpAndSettle();
      expect(find.text('Beeksisoota'), findsOneWidget);
      expect(
        find.text('Imalli keessan Addis Ababa → Hawassa kan Mud 27 mirkanaa\'eera.'),
        findsOneWidget,
      );
      expect(
        find.text('Imalli keessan Addis Ababa → Adama kan Mud 27 kuffifameera.'),
        findsOneWidget,
      );
      expect(find.text('Sababa: Brake check needed'), findsOneWidget);
      expect(
        find.text('Buufanni Addis Ababa → Hawassaf ETB 1,500 herrega keessanitti ergeera.'),
        findsOneWidget,
      );
      expect(
        find.text('Addis Ababa → Bahir Darf guyyaa Mud 27 teessoo 22 gaafatameera.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      controller.dispose();
    });

    testWidgets('empty state and saved-data notice render properly', (
      WidgetTester tester,
    ) async {
      final cache = await _createCache();
      final client = ApiClient(
        baseUrl: 'http://localhost:3000',
        client: _buildFakeServer(alertsProvider: () => <Map<String, dynamic>>[]),
      );
      final service = AlertsService(apiClient: client, localCache: cache);
      final controller = AlertsController(alertsService: service);
      await controller.refresh();
      final languageController = LanguageController('EN');

      await tester.pumpWidget(
        MaterialApp(
          home: AlertsScreen(
            controller: controller,
            languageController: languageController,
            isOffline: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('alerts_empty_state')), findsOneWidget);
      expect(
        find.text(
          'No alerts yet. Approvals, payments and busy routes appear here.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('alerts_saved_data_notice')), findsOneWidget);
      expect(find.byKey(const Key('alerts_refresh_btn')), findsOneWidget);
      controller.dispose();
    });

    testWidgets('a busy route alert opens that day and route', (tester) async {
      final requestedDates = <String>[];
      await tester.pumpWidget(
        SafarDriverApp(
          apiClient: ApiClient(
            baseUrl: 'http://localhost:3000',
            client: _buildFakeServer(
              alertsProvider: () => <Map<String, dynamic>>[
                _demandAlertJson(
                  id: 'demand:x',
                  origin: 'Hawassa',
                  destination: 'Addis Ababa',
                  seats: 24,
                  date: '2027-03-05',
                ),
              ],
              corridorsFor: (date) {
                requestedDates.add(date);
                return <Map<String, dynamic>>[
                  _corridorJson('Adama', 0),
                  _corridorJson('Hawassa', date == '2027-03-05' ? 24 : 0),
                ];
              },
            ),
          ),
          localCache: await _createCache(),
          initialSession: _sampleSession(),
          forceOffline: false,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(RegExp('24 wait in Hawassa')),
        findsNothing,
      );

      await tester.tap(find.byKey(const Key('alerts_bell')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('alert_item_demand:x')));
      await tester.pumpAndSettle();

      expect(requestedDates.last, '2027-03-05');
      expect(
        find.bySemanticsLabel(RegExp('24 wait in Hawassa')),
        findsWidgets,
      );
    });

    testWidgets('each alert tap target navigates to the right screen or tab', (
      WidgetTester tester,
    ) async {
      final cache = await _createCache();
      final now = DateTime.now().toUtc();
      final alerts = <Map<String, dynamic>>[
        _approvedAlertJson(
          id: 'approval:known',
          at: now.subtract(const Duration(minutes: 1)).toIso8601String(),
          tripId: 'trip-1',
        ),
        _rejectedAlertJson(
          id: 'approval:missing',
          at: now.subtract(const Duration(minutes: 2)).toIso8601String(),
          tripId: 'trip-missing',
        ),
        _paidAlertJson(
          id: 'settlement:s1',
          at: now.subtract(const Duration(minutes: 3)).toIso8601String(),
        ),
        _demandAlertJson(
          id: 'demand:r1:2026-12-27:20',
          at: now.subtract(const Duration(minutes: 4)).toIso8601String(),
        ),
      ];

      final apiClient = ApiClient(
        baseUrl: 'http://localhost:3000',
        client: _buildFakeServer(alertsProvider: () => alerts),
      );

      await tester.pumpWidget(
        SafarDriverApp(
          apiClient: apiClient,
          localCache: cache,
          initialSession: _sampleSession(),
          forceOffline: false,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('alerts_badge')),
          matching: find.text('4'),
        ),
        findsOneWidget,
      );

      // 1. Payment alert -> Settle tab.
      await tester.tap(find.byKey(const Key('alerts_bell')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('alert_item_settlement:s1')));
      await tester.pumpAndSettle();
      expect(find.text('Trip Payment'), findsOneWidget);

      // 2. Demand alert -> Demand tab.
      await tester.tap(find.byKey(const Key('alerts_bell')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('alert_item_demand:r1:2026-12-27:20')));
      await tester.pumpAndSettle();
      expect(find.text('Trip Payment'), findsNothing);
      expect(find.byType(DriverHomeScreen).hitTestable(), findsOneWidget);

      // 3. Rejected alert with trip not in list -> Trips tab.
      await tester.tap(find.byKey(const Key('alerts_bell')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('alert_item_approval:missing')));
      await tester.pumpAndSettle();
      expect(find.text('My Trips & Manifest'), findsOneWidget);

      // 4. Approved alert with known trip -> opens TripManifestScreen.
      await tester.tap(find.byKey(const Key('alerts_bell')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('alert_item_approval:known')));
      await tester.pumpAndSettle();
      expect(find.text('PASSENGER MANIFEST (0)'), findsOneWidget);
      expect(find.byKey(const Key('manifest_view_seats_btn')), findsOneWidget);
    });

    testWidgets(
      '60 second timer refreshes in foreground, pauses in background, and stops on dispose',
      (WidgetTester tester) async {
        final cache = await _createCache();
        var alertRequests = 0;
        final apiClient = ApiClient(
          baseUrl: 'http://localhost:3000',
          client: _buildFakeServer(
            alertsProvider: () => <Map<String, dynamic>>[],
            onAlertsRequested: () => alertRequests++,
          ),
        );

        await tester.pumpWidget(
          SafarDriverApp(
            apiClient: apiClient,
            localCache: cache,
            initialSession: _sampleSession(),
            forceOffline: false,
          ),
        );
        await tester.pumpAndSettle();
        expect(alertRequests, 1);

        // Foreground 60s tick refreshes.
        await tester.pump(const Duration(seconds: 60));
        expect(alertRequests, 2);

        // Background pauses timer.
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        await tester.pump(const Duration(seconds: 120));
        expect(alertRequests, 2);

        // Returning to foreground refreshes immediately and restarts timer.
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pump();
        expect(alertRequests, 3);

        await tester.pump(const Duration(seconds: 60));
        expect(alertRequests, 4);

        // Dispose cancels timer so future time passes without refreshing.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.pump(const Duration(seconds: 120));
        expect(alertRequests, 4);
      },
    );
  });
}
