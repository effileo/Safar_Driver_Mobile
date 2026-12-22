import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:connectivity_plus_platform_interface/connectivity_plus_platform_interface.dart'
    show ConnectivityPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/network/api_client.dart';
import 'package:safar_driver_mobile/core/storage/local_cache.dart';
import 'package:safar_driver_mobile/features/auth/services/auth_service.dart';
import 'package:safar_driver_mobile/features/ussd/screens/ussd_simulator_screen.dart';
import 'package:safar_driver_mobile/features/ussd/services/ussd_service.dart';
import 'package:safar_driver_mobile/main.dart';
import 'package:safar_driver_mobile/shared/models/driver_model.dart';
import 'package:safar_driver_mobile/shared/widgets/offline_banner.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Map<String, String> _utf8Headers = {'content-type': 'application/json; charset=utf-8'};

DriverModel _sampleDriver() => DriverModel(
      id: 'drv-1',
      name: 'Fita Alemayehu',
      phone: '+251911482910',
      preferredLang: 'EN',
      isActive: true,
      nationalId: 'NID-8842-1903',
      licenseNo: 'PSV-ETH-A-49201',
      licenseExpiry: DateTime.now().add(const Duration(days: 180)),
      registeredByOperatorId: 'op-14',
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('UssdService calls POST /api/ussd/session on live backend', () async {
    late Uri capturedUri;
    late Map<String, dynamic> capturedBody;

    final mockClient = MockClient((req) async {
      capturedUri = req.url;
      capturedBody = jsonDecode(req.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode(<String, dynamic>{
          'success': true,
          'data': <String, dynamic>{
            'sessionId': 'mob-live-1',
            'type': 'CON',
            'lang': 'EN',
            'response': 'Safar Driver Menu\n1. View Demand (Out/Return)',
          },
        }),
        200,
        headers: _utf8Headers,
      );
    });

    final service = UssdService(apiClient: ApiClient(client: mockClient));
    final reply = await service.sendSessionStep(
      sessionId: 'mob-live-1',
      phoneNumber: '+251911482910',
      text: '',
      serviceCode: '*842*4#',
    );

    expect(capturedUri.path, '/api/ussd/session');
    expect(capturedBody['serviceCode'], '*842*4#');
    expect(reply.isLocalFallback, isFalse);
    expect(reply.isContinue, isTrue);
    expect(reply.response, contains('Safar Driver Menu'));
  });

  test('UssdService falls back locally when network fails for *842# and *842*4#', () async {
    final offlineClient = MockClient(
      (_) async => throw http.ClientException('Connection refused'),
    );
    final service = UssdService(apiClient: ApiClient(client: offlineClient));

    final welcome = await service.sendSessionStep(
      sessionId: 'mob-off-1',
      phoneNumber: '+251911482910',
      text: '',
      serviceCode: '*842#',
    );
    expect(welcome.isLocalFallback, isTrue);
    expect(welcome.isContinue, isTrue);
    expect(welcome.response, contains('Welcome to Safar (*842#)'));

    final mainMenuDriver = await service.sendSessionStep(
      sessionId: 'mob-off-1',
      phoneNumber: '+251911482910',
      text: '1*4',
      serviceCode: '*842#',
    );
    expect(mainMenuDriver.isLocalFallback, isTrue);
    expect(mainMenuDriver.isContinue, isTrue);
    expect(mainMenuDriver.response, contains('Safar Driver Menu'));

    final shortcutDemand = await service.sendSessionStep(
      sessionId: 'mob-off-2',
      phoneNumber: '+251911482910',
      text: '1',
      serviceCode: '*842*4#',
    );
    expect(shortcutDemand.isLocalFallback, isTrue);
    expect(shortcutDemand.isContinue, isFalse);
    expect(shortcutDemand.response, contains('Demand (Cached *842#)'));
  });

  testWidgets('OfflineBanner renders status subtitle and fires *842# action', (tester) async {
    var tapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OfflineBanner(
            title: 'Offline Mode — Cached Data',
            onOpenUssd: () => tapped = true,
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('offline_mode_banner')), findsOneWidget);
    expect(find.text('Offline Mode — Cached Data'), findsOneWidget);
    expect(find.text('Showing cached state • Dial *842# for live USSD'), findsOneWidget);

    await tester.tap(find.byKey(const Key('offline_banner_ussd_btn')));
    await tester.pump();
    expect(tapped, isTrue);
  });

  testWidgets('UssdSimulatorScreen dials *842*4#, views demand, and dismisses dialog',
      (tester) async {
    final offlineClient = MockClient(
      (_) async => throw http.ClientException('Offline'),
    );
    final ussdService = UssdService(apiClient: ApiClient(client: offlineClient));

    await tester.pumpWidget(
      MaterialApp(
        home: UssdSimulatorScreen(
          ussdService: ussdService,
          languageController: LanguageController(),
        ),
      ),
    );

    expect(find.byKey(const Key('ussd_dial_display')), findsOneWidget);
    expect(find.text('*842#'), findsOneWidget);

    await tester.tap(find.text('*842*4# Driver'));
    await tester.pump();
    expect(find.text('*842*4#'), findsOneWidget);

    final dialBtn = find.byKey(const Key('ussd_dial_btn'));
    await tester.ensureVisible(dialBtn);
    await tester.tap(dialBtn);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ussd_prompt_text')), findsOneWidget);
    expect(find.textContaining('Safar Driver Menu'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('ussd_reply_field')), '1');
    await tester.tap(find.byKey(const Key('ussd_send_btn')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Demand (Cached *842#)'), findsOneWidget);
    expect(find.byKey(const Key('ussd_ok_btn')), findsOneWidget);

    await tester.tap(find.byKey(const Key('ussd_ok_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ussd_prompt_text')), findsNothing);
  });

  testWidgets('SafarDriverApp shows OfflineBanner when offline and opens UssdSimulatorScreen',
      (tester) async {
    final mockClient = MockClient((req) async {
      if (req.url.path.endsWith('/api/drivers/demand')) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <String, dynamic>{
              'date': '2026-12-20',
              'corridors': const <dynamic>[],
              'isEmpty': true,
            },
          }),
          200,
          headers: _utf8Headers,
        );
      }
      if (req.url.path.endsWith('/api/drivers/settlements')) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <String, dynamic>{
              'summary': <String, dynamic>{
                'totalNetPayoutEtb': 0,
                'settledTripsCount': 0,
                'pendingTripsCount': 0,
              },
              'settlements': const <dynamic>[],
            },
          }),
          200,
          headers: _utf8Headers,
        );
      }
      return http.Response('{"success":true,"data":{"trips":[]}}', 200, headers: _utf8Headers);
    });

    await tester.pumpWidget(
      SafarDriverApp(
        apiClient: ApiClient(client: mockClient),
        localCache: LocalCache(),
        initialSession: AuthSessionResult(
          token: 'jwt-offline-test',
          driver: _sampleDriver(),
        ),
        forceOffline: true,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('offline_mode_banner')), findsOneWidget);
    expect(find.text('Offline Mode — Cached Data'), findsOneWidget);

    await tester.tap(find.byKey(const Key('offline_banner_ussd_btn')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ussd_dial_display')), findsOneWidget);
  });

  testWidgets('SafarDriverApp re-syncs all tabs and clears the banner on reconnect (FR-17)',
      (tester) async {
    // Fake the connectivity platform so the app's real watcher can be driven
    // through offline → online without a platform channel.
    final previousPlatform = ConnectivityPlatform.instance;
    final fake = _FakeConnectivityPlatform(
      initial: const [ConnectivityResult.wifi],
    );
    ConnectivityPlatform.instance = fake;
    addTearDown(() async {
      ConnectivityPlatform.instance = previousPlatform;
      await fake.dispose();
    });

    // Count live API requests to prove every tab re-fetches on reconnect.
    var demandHits = 0;
    var tripsHits = 0;
    var settlementsHits = 0;
    var meHits = 0;

    String mePayload() => jsonEncode(<String, dynamic>{
          'success': true,
          'data': <String, dynamic>{
            'driver': <String, dynamic>{
              'id': 'drv-1',
              'name': 'Fita Alemayehu',
              'phone': '+251911482910',
              'preferredLang': 'EN',
              'nationalId': 'NID-8842-1903',
              'licenseNo': 'PSV-ETH-A-49201',
              'licenseExpiry': '2027-12-21T00:00:00Z',
            },
            'registeredByOperator': <String, dynamic>{
              'name': 'Olit Oljira',
              'assignedStation': <String, dynamic>{'name': 'Mercato'},
            },
            'vehicles': <dynamic>[],
            'compliance': <String, dynamic>{
              'canAnnounceTrip': true,
              'aprStatus': 'APR_READY',
            },
          },
        });

    final mockClient = MockClient((req) async {
      final path = req.url.path;
      if (path.endsWith('/api/drivers/demand')) {
        demandHits++;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <String, dynamic>{
              'date': '2026-12-20',
              'corridors': <dynamic>[
                <String, dynamic>{
                  'corridorKey': 'route-out-0<->route-ret-0',
                  'label': 'Mercato ↔ Hawassa',
                  'officialFareEtb': 650,
                  'outbound': <String, dynamic>{
                    'routeId': 'route-out-0',
                    'origin': 'Mercato',
                    'originStationName': 'Mercato Terminal',
                    'destination': 'Hawassa',
                    'destinationStationName': 'Hawassa Central',
                    'officialFareEtb': 650,
                    'reservedSeats': 38,
                    'requestedSeats': 14,
                    'totalWaiting': 52,
                    'timeWindows': <dynamic>[],
                  },
                  'returnDirection': <String, dynamic>{
                    'routeId': 'route-ret-0',
                    'origin': 'Hawassa',
                    'originStationName': 'Hawassa Central',
                    'destination': 'Mercato',
                    'destinationStationName': 'Mercato Terminal',
                    'officialFareEtb': 650,
                    'reservedSeats': 29,
                    'requestedSeats': 19,
                    'totalWaiting': 48,
                    'timeWindows': <dynamic>[],
                  },
                },
              ],
            },
          }),
          200,
          headers: _utf8Headers,
        );
      }
      if (path.endsWith('/api/drivers/trips')) {
        tripsHits++;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <String, dynamic>{
              'trips': <dynamic>[
                <String, dynamic>{
                  'id': 'TRP-2026-0842',
                  'origin': 'Mercato',
                  'destination': 'Hawassa',
                  'plateNo': 'ET-3-B4821',
                  'bookedSeats': 38,
                  'capacity': 44,
                  'officialFareEtb': 650,
                  'status': 'Boarding',
                  'approvalCode': 'APR-1904',
                },
              ],
            },
          }),
          200,
          headers: _utf8Headers,
        );
      }
      if (path.endsWith('/api/drivers/settlements')) {
        settlementsHits++;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <String, dynamic>{
              'summary': <String, dynamic>{
                'totalNetPayoutEtb': 22230,
                'settledTripsCount': 1,
                'pendingTripsCount': 0,
              },
              'settlements': <dynamic>[
                <String, dynamic>{
                  'tripId': 'TRP-2026-0842',
                  'routeLabel': 'Mercato → Hawassa',
                  'netDriverPayoutEtb': 22230,
                  'grossFaresEtb': 24700,
                  'stationFeeEtb': 2470,
                  'settlementStatus': 'SETTLED',
                },
              ],
            },
          }),
          200,
          headers: _utf8Headers,
        );
      }
      if (path.endsWith('/api/drivers/me')) {
        meHits++;
        return http.Response(mePayload(), 200, headers: _utf8Headers);
      }
      return http.Response('{"success":true,"data":{}}', 200, headers: _utf8Headers);
    });

    // Start online: initial loads hit the API (demand tab is active).
    await tester.pumpWidget(
      SafarDriverApp(
        apiClient: ApiClient(client: mockClient),
        localCache: LocalCache(),
        initialSession: AuthSessionResult(
          token: 'jwt-reconnect-test',
          driver: _sampleDriver(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('offline_mode_banner')), findsNothing);
    final demandBaseline = demandHits;
    final tripsBaseline = tripsHits;
    final settlementsBaseline = settlementsHits;
    final meBaseline = meHits;
    expect(demandBaseline, greaterThan(0));

    // Go offline: the banner appears and no extra fetches happen.
    fake.emit(const [ConnectivityResult.none]);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('offline_mode_banner')), findsOneWidget);
    expect(demandHits, demandBaseline);
    expect(tripsHits, tripsBaseline);

    // Reconnect: FR-17 resync clears the banner, shows the refresh toast,
    // and re-fetches every tab (active tab via the refresh signal, the other
    // three via the background cache warm-up).
    fake.emit(const [ConnectivityResult.wifi]);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('offline_mode_banner')), findsNothing);
    expect(find.text('Reconnected — data refreshed'), findsOneWidget);

    // Let the snackbar auto-dismiss, then let the background warm-up settle.
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    expect(demandHits, demandBaseline + 2); // warm-up + active-tab reload
    expect(tripsHits, tripsBaseline + 1); // warm-up
    expect(settlementsHits, settlementsBaseline + 1); // warm-up
    expect(meHits, meBaseline + 2); // warm-up + active-tab profile
  });
}

/// Drives the app's real `Connectivity` watcher without a platform channel.
class _FakeConnectivityPlatform extends ConnectivityPlatform {
  _FakeConnectivityPlatform({required List<ConnectivityResult> initial})
      : _results = List.of(initial);

  List<ConnectivityResult> _results;
  final StreamController<List<ConnectivityResult>> _controller =
      StreamController<List<ConnectivityResult>>();

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => List.of(_results);

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged => _controller.stream;

  void emit(List<ConnectivityResult> results) {
    _results = List.of(results);
    _controller.add(results);
  }

  Future<void> dispose() => _controller.close();
}
