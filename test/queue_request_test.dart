import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/l10n/oromo_material_localizations.dart';
import 'package:safar_driver_mobile/core/network/api_client.dart';
import 'package:safar_driver_mobile/core/storage/local_cache.dart';
import 'package:safar_driver_mobile/core/theme/app_theme.dart';
import 'package:safar_driver_mobile/features/alerts/models/driver_alert.dart';
import 'package:safar_driver_mobile/features/dashboard/screens/driver_home_screen.dart';
import 'package:safar_driver_mobile/features/dashboard/services/dashboard_service.dart';
import 'package:safar_driver_mobile/features/dashboard/widgets/queue_request_sheet.dart';
import 'package:safar_driver_mobile/features/trips/models/trip_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Loads the app's bundled fonts including Outfit so layout tests use real metrics.
Future<void> _loadAppFonts() async {
  const families = <String, List<String>>{
    'Outfit': <String>[
      'Outfit-Light',
      'Outfit-Regular',
      'Outfit-Medium',
      'Outfit-SemiBold',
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

/// 28 December 2026, 10:00 in Ethiopia.
final DateTime _now = DateTime.utc(2026, 12, 28, 7);

/// A server with 14 people waiting to Hawassa between 14:00 and 16:00.
class _Server {
  final bool hasQueueRequests;
  final List<Map<String, dynamic>> requests = <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> sent = <Map<String, dynamic>>[];
  String? refuseWith;

  _Server({this.hasQueueRequests = true});

  Map<String, dynamic> request(String status, {String? reason, int hour = 14}) =>
      <String, dynamic>{
        'id': 'q-$status-$hour',
        'status': status,
        'routeId': 'rt-out',
        'origin': 'Addis Ababa',
        'destination': 'Hawassa',
        'plateNo': 'ET-3-B4821',
        'plannedDeparture':
            DateTime.utc(2026, 12, 28, hour - 3).toIso8601String(),
        'waitingSeats': 14,
        'rejectionReason': reason,
      };

  Map<String, dynamic> _direction(String id, String from, String to, int seats) =>
      <String, dynamic>{
        'routeId': id,
        'origin': from,
        'originStationName': '$from Terminal',
        'destination': to,
        'destinationStationName': '$to Terminal',
        'officialFareEtb': 650,
        'reservedSeats': 0,
        'requestedSeats': seats,
        'totalWaiting': seats,
        'timeWindows': <dynamic>[
          if (seats > 0)
            <String, dynamic>{
              'windowKey': '14-16',
              'label': '14–16h',
              'reservedSeats': 0,
              'requestedSeats': seats,
              'totalWaiting': seats,
            },
        ],
      };

  http.Response _ok(Object data) => http.Response(
        jsonEncode(<String, dynamic>{'success': true, 'data': data}),
        200,
        headers: const {'content-type': 'application/json; charset=utf-8'},
      );

  http.Response _error(int status, String code) => http.Response(
        jsonEncode(<String, dynamic>{
          'success': false,
          'error': {'code': code, 'message': code},
        }),
        status,
      );

  Future<http.Response> handle(http.Request req) async {
    final path = req.url.path;
    if (path == '/api/drivers/me') {
      return _ok(<String, dynamic>{
        'driver': <String, dynamic>{
          'id': 'drv-1',
          'name': 'Fita Alemayehu',
          'phone': '+251911482910',
          'preferredLang': 'EN',
          'isActive': true,
          'nationalId': 'NID-1',
          'licenseNo': 'LIC-1',
          'licenseExpiry': '2027-12-01T00:00:00.000Z',
          'registeredByOperatorId': 'op-1',
        },
        'vehicles': <dynamic>[
          <String, dynamic>{
            'id': 'veh-1',
            'plateNo': 'ET-3-B4821',
            'seatCapacity': 15,
            'permitExpiry': '2027-12-01T00:00:00.000Z',
            'isPermitValid': true,
            'complianceStatus': 'VERIFIED',
          },
        ],
        'compliance': <String, dynamic>{
          'isLicenseValid': true,
          'hasValidVehicle': true,
          'canAnnounceTrip': true,
          'aprStatus': 'APR_READY',
          'complianceErrors': <dynamic>[],
        },
      });
    }
    if (path == '/api/drivers/demand') {
      return _ok(<String, dynamic>{
        'date': req.url.queryParameters['date'],
        'readOnly': true,
        'isEmpty': false,
        'corridors': <dynamic>[
          <String, dynamic>{
            'corridorKey': 'aa-hw',
            'label': 'Addis Ababa ↔ Hawassa',
            'officialFareEtb': 650,
            'distanceKm': 275,
            'totalWaiting': 14,
            'outbound': _direction('rt-out', 'Addis Ababa', 'Hawassa', 14),
            'returnDirection': _direction('rt-ret', 'Hawassa', 'Addis Ababa', 0),
          },
        ],
      });
    }
    if (hasQueueRequests && path == '/api/queue-requests') {
      if (req.method == 'GET') return _ok({'requests': requests});
      final code = refuseWith;
      if (code != null) return _error(409, code);
      sent.add(jsonDecode(req.body) as Map<String, dynamic>);
      requests.add(request('Pending'));
      return _ok({'request': requests.last});
    }
    if (hasQueueRequests && path.endsWith('/cancel')) {
      requests.removeWhere((r) => path.contains(r['id'] as String));
      return _ok(<String, dynamic>{});
    }
    return _error(404, 'ROUTE_NOT_FOUND');
  }
}

Future<void> _open(
  WidgetTester tester,
  _Server server, {
  String lang = 'EN',
  Size size = const Size(360, 2600),
  double textScale = 1,
  ValueNotifier<bool>? offline,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final language = LanguageController(lang);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      locale: AppLocalizations.localeFor(lang),
      supportedLocales: const <Locale>[Locale('en'), Locale('am'), Locale('om')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        OromoMaterialLocalizationsDelegate(),
        OromoWidgetsLocalizationsDelegate(),
        OromoCupertinoLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: DriverHomeScreen(
          dashboardService: DashboardService(
            apiClient: ApiClient(client: MockClient(server.handle)),
            localCache: LocalCache(),
          ),
          languageController: language,
          clock: () => _now,
          isOfflineListenable: offline,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

const _take = Key('queue_take_outbound');
const _send = Key('queue_send_btn');

void main() {
  setUpAll(_loadAppFonts);
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('asks for the queue at its busiest time and shows it as waiting',
      (tester) async {
    final server = _Server();
    await _open(tester, server);
    expect(find.byKey(const Key('queue_take_return')), findsNothing,
        reason: 'nobody waits there');

    await tester.tap(find.byKey(_take));
    await tester.pumpAndSettle();
    expect(find.text('14:00'), findsOneWidget);
    await tester.tap(find.byKey(_send));
    await tester.pumpAndSettle();

    expect(server.sent, [
      {
        'routeId': 'rt-out',
        'vehicleId': 'veh-1',
        'plannedDeparture': '2026-12-28T11:00:00.000Z',
        'channel': 'Mobile',
      },
    ]);
    expect(find.byType(QueueRequestSheet), findsNothing);
    expect(find.text('Request sent. Waiting for the station operator.'),
        findsOneWidget);
    expect(find.text('Waiting for operator'), findsOneWidget);
    expect(find.byKey(const Key('queue_asked_outbound')), findsOneWidget);
    expect(find.byKey(_take), findsNothing);
    expect(find.byKey(const Key('open_announce_trip_btn')), findsOneWidget,
        reason: 'normal announcing stays');
  });

  testWidgets('keeps the form open and explains a refused request',
      (tester) async {
    final server = _Server()..refuseWith = 'QUEUE_REQUEST_OVERLAP';
    await _open(tester, server);
    await tester.tap(find.byKey(_take));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_send));
    await tester.pumpAndSettle();
    expect(find.text('You already asked for another queue at that time.'),
        findsOneWidget);
    expect(find.byType(QueueRequestSheet), findsOneWidget);
  });

  testWidgets('cancels a waiting request only after confirming', (tester) async {
    final server = _Server();
    server.requests.add(server.request('Pending'));
    await _open(tester, server);
    final cancel = find.byKey(const Key('queue_cancel_q-Pending-14'));

    await tester.tap(cancel);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep request'));
    await tester.pumpAndSettle();
    expect(server.requests, hasLength(1));

    await tester.tap(cancel);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('queue_cancel_confirm_btn')));
    await tester.pumpAndSettle();
    expect(server.requests, isEmpty);
    expect(find.byKey(const Key('queue_requests_card')), findsNothing);
    expect(find.byKey(_take), findsOneWidget);
  });

  testWidgets('shows answers, and hides cancelled and past requests',
      (tester) async {
    final server = _Server();
    server.requests.addAll([
      server.request('Rejected', reason: 'Enough minibuses', hour: 13),
      server.request('Approved', hour: 18),
      server.request('Cancelled', hour: 19),
      server.request('Expired', hour: 8),
    ]);
    await _open(tester, server);
    expect(find.text('Reason: Enough minibuses'), findsOneWidget);
    expect(find.text('Approved'), findsOneWidget);
    expect(find.text('Cancelled'), findsNothing);
    expect(find.text('No answer in time'), findsNothing);
    expect(find.byKey(_take), findsOneWidget, reason: 'can ask again');
  });

  testWidgets('offers nothing on a server without queue requests',
      (tester) async {
    await _open(tester, _Server(hasQueueRequests: false));
    expect(find.byKey(const Key('demand_queue_card')), findsOneWidget);
    expect(find.byKey(_take), findsNothing);
  });

  testWidgets('cannot ask or cancel while offline', (tester) async {
    final offline = ValueNotifier<bool>(false);
    addTearDown(offline.dispose);
    final server = _Server();
    await _open(tester, server, offline: offline);
    await tester.tap(find.byKey(_take));
    await tester.pumpAndSettle();
    offline.value = true;
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_send), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(server.sent, isEmpty);
  });

  test('suggests the busiest time, but never one that is too soon', () {
    DirectionDemand queue(String window) => DirectionDemand.fromJson({
          'timeWindows': [
            {'windowKey': '06-08', 'requestedSeats': 2},
            {'windowKey': window, 'requestedSeats': 9},
          ],
        });
    final today = DateTime(2026, 12, 28);
    expect(QueueRequestSheet.defaultTime(queue('14-16'), today, _now),
        const TimeOfDay(hour: 14, minute: 0));
    expect(QueueRequestSheet.defaultTime(queue('08-10'), today, _now),
        const TimeOfDay(hour: 12, minute: 0));
    expect(
        QueueRequestSheet.defaultTime(
            queue('08-10'), DateTime(2026, 12, 29), _now),
        const TimeOfDay(hour: 8, minute: 0));
  });

  test('reads the answers to queue requests from the alerts', () {
    for (final (wire, type) in [
      ('QUEUE_APPROVED', DriverAlertType.queueApproved),
      ('QUEUE_REJECTED', DriverAlertType.queueRejected),
    ]) {
      final alert = DriverAlert.tryFromJson({
        'id': 'queue:1',
        'type': wire,
        'at': '2026-12-28T07:00:00.000Z',
        'origin': 'Addis Ababa',
        'destination': 'Hawassa',
      });
      expect(alert?.type, type);
    }
  });

  for (final lang in ['EN', 'AM', 'AO']) {
    testWidgets('fits a small phone with large text ($lang)', (tester) async {
      final server = _Server();
      server.requests.addAll([
        server.request('Rejected', reason: 'Enough minibuses', hour: 13),
        server.request('Pending', hour: 16),
      ]);
      await _open(tester, server,
          lang: lang, size: const Size(320, 3400), textScale: 1.3);
      expect(tester.takeException(), isNull);
      server.requests.clear();
      await tester.pumpWidget(const SizedBox());
      await _open(tester, server, lang: lang, size: const Size(320, 740));
      await tester.scrollUntilVisible(find.byKey(_take), 200,
          scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.byKey(_take));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_take));
      await tester.pumpAndSettle();
      expect(find.byKey(_send), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
