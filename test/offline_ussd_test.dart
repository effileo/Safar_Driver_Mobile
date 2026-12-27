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

  test('UssdService calls POST /api/ussd/simulator on live backend', () async {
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
      text: '',
      serviceCode: '*842*4#',
    );

    expect(capturedUri.path, '/api/ussd/simulator');
    expect(capturedBody.keys.toSet(), <String>{'sessionId', 'text', 'serviceCode'});
    expect(capturedBody['sessionId'], 'mob-live-1');
    expect(capturedBody['text'], '');
    expect(capturedBody['serviceCode'], '*842*4#');
    expect(reply.isContinue, isTrue);
    expect(reply.response, contains('Safar Driver Menu'));
  });

  test('UssdService throws ApiException when network fails', () async {
    final offlineClient = MockClient(
      (_) async => throw http.ClientException('Connection refused'),
    );
    final service = UssdService(apiClient: ApiClient(client: offlineClient));

    UssdSessionResponse? reply;
    ApiException? caught;
    try {
      reply = await service.sendSessionStep(
        sessionId: 'mob-off-1',
        text: '',
        serviceCode: '*842#',
      );
    } on ApiException catch (e) {
      caught = e;
    }

    expect(reply, isNull);
    expect(caught, isNotNull);
    expect(caught!.isNetworkError, isTrue);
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
    expect(find.text('Showing saved data • Try *842# when signal is low'), findsOneWidget);

    await tester.tap(find.byKey(const Key('offline_banner_ussd_btn')));
    await tester.pump();
    expect(tapped, isTrue);
  });

  testWidgets('UssdSimulatorScreen dials *842*4#, views demand, and dismisses dialog',
      (tester) async {
    final mockClient = MockClient((req) async {
      expect(req.url.path, '/api/ussd/simulator');
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      expect(body.keys.toSet(), <String>{'sessionId', 'text', 'serviceCode'});
      final text = (body['text'] as String?) ?? '';
      if (text.isEmpty) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <String, dynamic>{
              'sessionId': body['sessionId'],
              'type': 'CON',
              'lang': 'EN',
              'response': 'Safar Driver Menu\n1. View Demand (Out/Return)',
            },
          }),
          200,
          headers: _utf8Headers,
        );
      }
      return http.Response(
        jsonEncode(<String, dynamic>{
          'success': true,
          'data': <String, dynamic>{
            'sessionId': body['sessionId'],
            'type': 'END',
            'lang': 'EN',
            'response':
                'Demand (Live *842#):\n1. Mercato <-> Hawassa: Out 34 | Ret 21 (650 ETB)',
          },
        }),
        200,
        headers: _utf8Headers,
      );
    });
    final ussdService = UssdService(apiClient: ApiClient(client: mockClient));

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

    expect(find.textContaining('Demand (Live *842#)'), findsOneWidget);
    expect(find.byKey(const Key('ussd_ok_btn')), findsOneWidget);

    await tester.tap(find.byKey(const Key('ussd_ok_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ussd_prompt_text')), findsNothing);
  });

  testWidgets('UssdSimulatorScreen shows error and opens no dialog when first step fails offline',
      (tester) async {
    final offlineClient = MockClient(
      (_) async => throw http.ClientException('Offline'),
    );
    final ussdService = UssdService(apiClient: ApiClient(client: offlineClient));
    final langCtrl = LanguageController();

    await tester.pumpWidget(
      MaterialApp(
        home: UssdSimulatorScreen(
          ussdService: ussdService,
          languageController: langCtrl,
        ),
      ),
    );

    final dialBtn = find.byKey(const Key('ussd_dial_btn'));
    await tester.ensureVisible(dialBtn);
    await tester.tap(dialBtn);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ussd_prompt_text')), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text(langCtrl.tr('ussd_connection_failed')), findsOneWidget);
  });

  testWidgets(
      'UssdSimulatorScreen reply failure offline shows error, offers only OK, and sends once',
      (tester) async {
    var requestCount = 0;
    var replyRequestCount = 0;

    final mockClient = MockClient((req) async {
      requestCount++;
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      final text = (body['text'] as String?) ?? '';
      if (text.isEmpty) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <String, dynamic>{
              'sessionId': body['sessionId'],
              'type': 'CON',
              'lang': 'EN',
              'response': 'Safar Driver Menu\n1. View Demand\n2. Announce Intended Trip',
            },
          }),
          200,
          headers: _utf8Headers,
        );
      }
      replyRequestCount++;
      throw http.ClientException('Connection lost');
    });

    final ussdService = UssdService(apiClient: ApiClient(client: mockClient));
    final langCtrl = LanguageController();

    await tester.pumpWidget(
      MaterialApp(
        home: UssdSimulatorScreen(
          ussdService: ussdService,
          languageController: langCtrl,
        ),
      ),
    );

    await tester.tap(find.text('*842*4# Driver'));
    await tester.pump();
    final dialBtn = find.byKey(const Key('ussd_dial_btn'));
    await tester.ensureVisible(dialBtn);
    await tester.tap(dialBtn);
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('ussd_reply_field')), '2');
    await tester.tap(find.byKey(const Key('ussd_send_btn')));
    await tester.pumpAndSettle();

    final promptText = tester.widget<Text>(find.byKey(const Key('ussd_prompt_text'))).data ?? '';
    expect(promptText, langCtrl.tr('ussd_connection_failed'));
    expect(promptText.toLowerCase(), isNot(contains('announced')));
    expect(promptText.toLowerCase(), isNot(contains('notified')));
    expect(find.byKey(const Key('ussd_ok_btn')), findsOneWidget);
    expect(find.byKey(const Key('ussd_send_btn')), findsNothing);
    expect(find.byKey(const Key('ussd_reply_field')), findsNothing);
    expect(find.text(langCtrl.tr('cancel_btn')), findsNothing);
    expect(replyRequestCount, 1);
    expect(requestCount, 2);

    await tester.tap(find.byKey(const Key('ussd_ok_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ussd_prompt_text')), findsNothing);
  });

  testWidgets('UssdSimulatorScreen shows server error message when reply fails on server',
      (tester) async {
    final mockClient = MockClient((req) async {
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      final text = (body['text'] as String?) ?? '';
      if (text.isEmpty) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <String, dynamic>{
              'sessionId': body['sessionId'],
              'type': 'CON',
              'lang': 'EN',
              'response': 'Safar Driver Menu\n1. View Demand',
            },
          }),
          200,
          headers: _utf8Headers,
        );
      }
      return http.Response(
        jsonEncode(<String, dynamic>{
          'success': false,
          'error': <String, dynamic>{
            'code': 'SESSION_EXPIRED',
            'message': 'USSD session expired. Please dial again.',
          },
        }),
        400,
        headers: _utf8Headers,
      );
    });

    final ussdService = UssdService(apiClient: ApiClient(client: mockClient));

    await tester.pumpWidget(
      MaterialApp(
        home: UssdSimulatorScreen(
          ussdService: ussdService,
          languageController: LanguageController(),
        ),
      ),
    );

    await tester.tap(find.text('*842*4# Driver'));
    await tester.pump();
    final dialBtn = find.byKey(const Key('ussd_dial_btn'));
    await tester.ensureVisible(dialBtn);
    await tester.tap(dialBtn);
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('ussd_reply_field')), '1');
    await tester.tap(find.byKey(const Key('ussd_send_btn')));
    await tester.pumpAndSettle();

    expect(find.text('The request could not be completed. Please try again.'), findsOneWidget);
    expect(find.text('USSD session expired. Please dial again.'), findsNothing);
    expect(find.byKey(const Key('ussd_ok_btn')), findsOneWidget);
    expect(find.byKey(const Key('ussd_send_btn')), findsNothing);
    expect(find.byKey(const Key('ussd_reply_field')), findsNothing);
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
                'totalNetPayoutEtb': 24700,
                'settledTripsCount': 1,
                'pendingTripsCount': 0,
              },
              'settlements': <dynamic>[
                <String, dynamic>{
                  'tripId': 'TRP-2026-0842',
                  'routeLabel': 'Mercato → Hawassa',
                  'netDriverPayoutEtb': 24700,
                  'grossFaresEtb': 24700,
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

  testWidgets('simulator offers Back and Menu only when the reply does, and sends their keys',
      (WidgetTester tester) async {
    final sent = <String>[];
    final mockClient = MockClient((http.Request request) async {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final text = (body['text'] as String?) ?? '';
      sent.add(text);
      final reply = switch (text) {
        '' || '2*00' => 'Menu\n1. Demand',
        _ => 'Which day?\n1. Today\n0. ተመለስ  00. ምናሌ',
      };
      return http.Response(
        jsonEncode(<String, dynamic>{
          'success': true,
          'data': <String, dynamic>{
            'sessionId': body['sessionId'],
            'type': 'CON',
            'lang': 'AM',
            'response': reply,
          },
        }),
        200,
        headers: _utf8Headers,
      );
    });
    await tester.pumpWidget(
      MaterialApp(
        home: UssdSimulatorScreen(
          ussdService: UssdService(apiClient: ApiClient(client: mockClient)),
          languageController: LanguageController(),
        ),
      ),
    );
    final dialBtn = find.byKey(const Key('ussd_dial_btn'));
    await tester.ensureVisible(dialBtn);
    await tester.tap(dialBtn);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ussd_nav_0')), findsNothing);
    expect(find.byKey(const Key('ussd_nav_00')), findsNothing);

    // Enter sends the answer, like the Send button.
    await tester.enterText(find.byKey(const Key('ussd_reply_field')), '2');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(OutlinedButton, 'ተመለስ'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'ምናሌ'));
    await tester.pumpAndSettle();
    expect(sent, <String>['', '2', '2*00']);
    expect(find.byKey(const Key('ussd_nav_0')), findsNothing);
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
