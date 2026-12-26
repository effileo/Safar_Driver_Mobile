import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/network/api_client.dart';
import 'package:safar_driver_mobile/core/storage/local_cache.dart';
import 'package:safar_driver_mobile/core/storage/token_store.dart';
import 'package:safar_driver_mobile/features/auth/services/auth_service.dart';
import 'package:safar_driver_mobile/features/trips/models/trip_model.dart';
import 'package:safar_driver_mobile/features/trips/screens/trip_seats_screen.dart';
import 'package:safar_driver_mobile/main.dart';
import 'package:safar_driver_mobile/shared/live_refresh.dart';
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

AuthSessionResult _sampleSession() {
  return AuthSessionResult(
    token: 'driver-token-123',
    driver: DriverModel(
      id: 'drv-1',
      name: 'Abebe Bikila',
      phone: '+251911000111',
      preferredLang: 'EN',
      isActive: true,
      nationalId: '1234567890',
      licenseNo: 'ETH-DL-9988',
      licenseExpiry: DateTime.utc(2028, 1, 1),
      registeredByOperatorId: 'op-1',
    ),
  );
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

Map<String, dynamic> _mePayload({
  String? approvalCode = 'APR-100',
  String plateNo = 'AA-12345',
}) {
  return <String, dynamic>{
    'driver': _sampleSession().driver.toJson(),
    'vehicles': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'v1',
        'plateNo': plateNo,
        'seatCapacity': 14,
        'permitExpiry': '2028-01-01T00:00:00.000Z',
        'isPermitValid': true,
        'complianceStatus': 'VERIFIED',
        if (approvalCode != null)
          'latestApproval': <String, dynamic>{
            'approvalCode': approvalCode,
            'decision': 'Approved',
          },
      },
    ],
    'compliance': <String, dynamic>{
      'canAnnounceTrip': true,
      'aprStatus': 'VERIFIED',
      'complianceErrors': <dynamic>[],
    },
  };
}

Map<String, dynamic> _directionJson(String from, String to, int waiting) {
  return <String, dynamic>{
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
}

Map<String, dynamic> _corridorJson(
  String city,
  int outboundWaiting,
  int returnWaiting,
) {
  return <String, dynamic>{
    'corridorKey': city,
    'label': 'Addis Ababa - $city',
    'officialFareEtb': 650,
    'distanceKm': 275,
    'totalWaiting': outboundWaiting + returnWaiting,
    'outbound': _directionJson('Addis Ababa', city, outboundWaiting),
    'returnDirection': _directionJson(city, 'Addis Ababa', returnWaiting),
  };
}

Map<String, dynamic> _tripJson({
  String id = 'trip-1',
  String origin = 'Addis Ababa',
  String destination = 'Hawassa',
  int bookedSeats = 4,
  int capacity = 14,
  String? plannedDeparture,
}) {
  return <String, dynamic>{
    'id': id,
    'routeId': 'r1',
    'origin': origin,
    'destination': destination,
    'plannedDeparture': plannedDeparture ??
        DateTime.now().toUtc().add(const Duration(hours: 6)).toIso8601String(),
    'plateNo': 'AA-12345',
    'bookedSeats': bookedSeats,
    'capacity': capacity,
    'officialFareEtb': 450,
    'status': 'Approved',
    'approvalCode': 'APR-1904',
    'approvalDecision': 'Approved',
  };
}

Map<String, dynamic> _passengerJson({
  required String id,
  required int seatNo,
  required String name,
  required String bookingCode,
  String status = 'Confirmed',
}) {
  return <String, dynamic>{
    'reservationId': id,
    'seatNo': seatNo,
    'passengerName': name,
    'bookingCode': bookingCode,
    'channel': 'Mobile',
    'status': status,
  };
}

Map<String, dynamic> _settlementJson({
  String tripId = 'trip-1',
  String routeLabel = 'Addis Ababa → Hawassa',
  double netDriverPayoutEtb = 1800,
  String settlementStatus = 'PENDING',
}) {
  return <String, dynamic>{
    'tripId': tripId,
    'origin': 'Addis Ababa',
    'destination': 'Hawassa',
    'routeLabel': routeLabel,
    'stationName': 'Addis Station',
    'plateNo': 'AA-12345',
    'tripStatus': 'Arrived',
    'officialFareEtb': 450,
    'paidPassengers': 4,
    'grossFaresEtb': 1800,
    'mobileMoneyPax': 4,
    'mobileMoneyEtb': 1800,
    'walkInCashPax': 0,
    'walkInCashEtb': 0,
    'netDriverPayoutEtb': netDriverPayoutEtb,
    'cashHandoverEtb': 0,
    'settledTotalEtb': settlementStatus == 'SETTLED' ? netDriverPayoutEtb : 0,
    'outstandingEtb': settlementStatus == 'SETTLED' ? 0 : netDriverPayoutEtb,
    'settlementStatus': settlementStatus,
  };
}

String _todayApiDate() {
  final now = DateTime.now();
  return '${now.year.toString().padLeft(4, '0')}-'
      '${now.month.toString().padLeft(2, '0')}-'
      '${now.day.toString().padLeft(2, '0')}';
}

/// Tall enough to build the whole page, so nothing needs scrolling first.
Future<void> _useTallScreen(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(420, 1800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

class _FakeServer {
  int alertsCalls = 0;
  int meCalls = 0;
  int demandCalls = 0;
  int tripsCalls = 0;
  int manifestCalls = 0;
  int settlementsCalls = 0;

  bool throwNetworkError = false;
  int tripsStatusCode = 200;
  int demandStatusCode = 200;
  Completer<void>? tripsGate;
  Completer<void>? demandGateForToday;

  List<Map<String, dynamic>> Function(String date) demandCorridors =
      (_) => <Map<String, dynamic>>[_corridorJson('Hawassa', 12, 3)];
  List<Map<String, dynamic>> Function() tripsProvider =
      () => <Map<String, dynamic>>[_tripJson()];
  List<Map<String, dynamic>> Function() manifestProvider =
      () => <Map<String, dynamic>>[
            _passengerJson(
              id: 'res-1',
              seatNo: 1,
              name: 'አበበ በቀለ',
              bookingCode: 'BK-101',
            ),
          ];
  Map<String, dynamic> Function()? manifestTripOverride;
  Map<String, dynamic> Function() settlementsProvider = () => <String, dynamic>{
        'summary': <String, dynamic>{
          'totalNetPayoutEtb': 1800,
          'settledTripsCount': 0,
          'pendingTripsCount': 1,
        },
        'settlements': <Map<String, dynamic>>[_settlementJson()],
      };
  Map<String, dynamic> Function() meProvider = () => _mePayload();

  void resetCounts() {
    alertsCalls = 0;
    meCalls = 0;
    demandCalls = 0;
    tripsCalls = 0;
    manifestCalls = 0;
    settlementsCalls = 0;
  }

  MockClient buildClient() {
    return MockClient((request) async {
      if (throwNetworkError) {
        throw const SocketException('Simulated unreachable server');
      }
      final path = request.url.path;
      if (path == '/api/drivers/alerts') {
        alertsCalls++;
        return _jsonResponse(<String, dynamic>{
          'data': <String, dynamic>{
            'generatedAt': '2026-12-26T23:00:00.000Z',
            'alerts': <dynamic>[],
          },
        });
      }
      if (path == '/api/drivers/me') {
        meCalls++;
        return _jsonResponse(<String, dynamic>{'data': meProvider()});
      }
      if (path == '/api/drivers/demand') {
        demandCalls++;
        final date = request.url.queryParameters['date'] ?? _todayApiDate();
        if (date == _todayApiDate() && demandGateForToday != null) {
          final gate = demandGateForToday!;
          demandGateForToday = null;
          await gate.future;
        }
        if (demandStatusCode != 200) {
          return _jsonResponse(<String, dynamic>{
            'error': <String, dynamic>{
              'code': 'SERVER_ERROR',
              'message': 'Demand failed',
            },
          }, demandStatusCode);
        }
        final corridors = demandCorridors(date);
        return _jsonResponse(<String, dynamic>{
          'data': <String, dynamic>{
            'date': date,
            'isEmpty': corridors.isEmpty,
            'corridors': corridors,
          },
        });
      }
      if (path == '/api/drivers/trips') {
        tripsCalls++;
        if (tripsGate != null) {
          final gate = tripsGate!;
          tripsGate = null;
          await gate.future;
        }
        if (tripsStatusCode != 200) {
          return _jsonResponse(<String, dynamic>{
            'error': <String, dynamic>{
              'code': 'SERVER_ERROR',
              'message': 'Trips failed',
            },
          }, tripsStatusCode);
        }
        return _jsonResponse(<String, dynamic>{
          'data': <String, dynamic>{'trips': tripsProvider()},
        });
      }
      if (path.startsWith('/api/trips/') && path.endsWith('/manifest')) {
        manifestCalls++;
        final trips = tripsProvider();
        final trip = manifestTripOverride?.call() ?? trips.first;
        return _jsonResponse(<String, dynamic>{
          'data': <String, dynamic>{
            'trip': trip,
            'manifest': manifestProvider(),
          },
        });
      }
      if (path == '/api/drivers/settlements') {
        settlementsCalls++;
        return _jsonResponse(<String, dynamic>{'data': settlementsProvider()});
      }
      return _jsonResponse(<String, dynamic>{
        'error': <String, dynamic>{
          'code': 'NOT_FOUND',
          'message': 'Unhandled $path',
        },
      }, 404);
    });
  }
}

class _MixinTestWidget extends StatefulWidget {
  final ValueNotifier<int>? liveTick;
  final Future<void> Function() onSilentRefresh;

  const _MixinTestWidget({
    this.liveTick,
    required this.onSilentRefresh,
  });

  @override
  State<_MixinTestWidget> createState() => _MixinTestWidgetState();
}

class _MixinTestWidgetState extends State<_MixinTestWidget>
    with LiveRefreshMixin<_MixinTestWidget> {
  @override
  ValueListenable<int>? get liveTickListenable => widget.liveTick;

  @override
  bool get isLoadingData => false;

  @override
  Future<void> refreshSilently() => widget.onSilentRefresh();

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

void main() {
  group('Live updates (T-26c)', () {
    testWidgets(
      'after 60s a new booking shows on Trips without a progress indicator',
      (WidgetTester tester) async {
        final cache = await _createCache();
        final server = _FakeServer();
        final apiClient = ApiClient(
          baseUrl: 'http://localhost:3000',
          client: server.buildClient(),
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

        await tester.tap(find.text('Trips'));
        await tester.pumpAndSettle();
        expect(find.text('4/14 seats'), findsOneWidget);

        server.resetCounts();
        final gate = Completer<void>();
        server.tripsGate = gate;
        server.tripsProvider = () => <Map<String, dynamic>>[
              _tripJson(bookedSeats: 9, destination: 'ሐዋሳ'),
            ];

        await tester.pump(const Duration(seconds: 60));
        await tester.pump();

        expect(server.tripsCalls, 1);
        expect(
          find.byWidgetPredicate(
            (w) => w is LinearProgressIndicator && w.value == null,
          ),
          findsNothing,
        );
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.text('4/14 seats'), findsOneWidget);

        gate.complete();
        await tester.pumpAndSettle();

        expect(find.text('9/14 seats'), findsOneWidget);
        expect(find.text('ሐዋሳ'), findsOneWidget);
      },
    );

    testWidgets(
      'only the open tab is requested on tick and another tab reloads when opened later',
      (WidgetTester tester) async {
        final cache = await _createCache();
        final server = _FakeServer();
        final apiClient = ApiClient(
          baseUrl: 'http://localhost:3000',
          client: server.buildClient(),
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

        // Open Trips tab so Demand, Settle, and Vehicle are background tabs.
        await tester.tap(find.text('Trips'));
        await tester.pumpAndSettle();

        server.resetCounts();
        server.settlementsProvider = () => <String, dynamic>{
              'summary': <String, dynamic>{
                'totalNetPayoutEtb': 2700,
                'settledTripsCount': 1,
                'pendingTripsCount': 0,
              },
              'settlements': <Map<String, dynamic>>[
                _settlementJson(
                  netDriverPayoutEtb: 2700,
                  settlementStatus: 'SETTLED',
                ),
              ],
            };

        await tester.pump(const Duration(seconds: 60));
        await tester.pumpAndSettle();

        expect(server.tripsCalls, 1);
        expect(server.demandCalls, 0);
        expect(server.settlementsCalls, 0);
        expect(server.meCalls, 0);

        // Switching to Settle reloads it because it was marked dirty on tick.
        await tester.tap(find.text('Settle'));
        await tester.pumpAndSettle();

        expect(server.settlementsCalls, 1);
        expect(find.text('2,700.00 ETB'), findsWidgets);

        // Switching to Vehicle also reloads it because it is dirty, whereas
        // switching back to Settle without another tick does not re-fetch.
        await tester.tap(find.text('Vehicle'));
        await tester.pumpAndSettle();
        expect(server.meCalls, 1);

        server.resetCounts();
        await tester.tap(find.text('Settle'));
        await tester.pumpAndSettle();
        expect(server.settlementsCalls, 0);
      },
    );

    testWidgets(
      'no request while a sheet is open, in the background, or offline',
      (WidgetTester tester) async {
        await _useTallScreen(tester);
        final cache = await _createCache();
        final server = _FakeServer();
        final apiClient = ApiClient(
          baseUrl: 'http://localhost:3000',
          client: server.buildClient(),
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

        // 1. Sheet open -> no tab refresh on 60s tick.
        await tester.ensureVisible(
          find.byKey(const Key('open_announce_trip_btn')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('announce_sheet_scroll')), findsOneWidget);

        server.resetCounts();
        await tester.pump(const Duration(seconds: 60));
        await tester.pump();
        expect(server.demandCalls, 0);
        expect(server.tripsCalls, 0);
        expect(server.settlementsCalls, 0);
        expect(server.meCalls, 0);

        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();

        // 2. Background -> no requests; returning to foreground refreshes once.
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        server.resetCounts();
        await tester.pump(const Duration(seconds: 120));
        expect(server.demandCalls, 0);
        expect(server.alertsCalls, 0);

        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();
        expect(server.demandCalls, 1);
        expect(server.alertsCalls, 1);
        expect(server.meCalls, 0);

        // 3. Offline -> no requests on 60s tick or foreground resume.
        final offlineCache = await _createCache();
        final offlineServer = _FakeServer();
        final offlineClient = ApiClient(
          baseUrl: 'http://localhost:3000',
          client: offlineServer.buildClient(),
        );
        await tester.pumpWidget(
          SafarDriverApp(
            apiClient: offlineClient,
            localCache: offlineCache,
            initialSession: _sampleSession(),
            forceOffline: true,
          ),
        );
        await tester.pumpAndSettle();

        offlineServer.resetCounts();
        await tester.pump(const Duration(seconds: 120));
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pump();

        expect(offlineServer.demandCalls, 0);
        expect(offlineServer.tripsCalls, 0);
        expect(offlineServer.settlementsCalls, 0);
        expect(offlineServer.meCalls, 0);
        expect(offlineServer.alertsCalls, 0);
      },
    );

    testWidgets(
      'failing silent refresh keeps the page and shows no error',
      (WidgetTester tester) async {
        final cache = await _createCache();
        final server = _FakeServer();
        final apiClient = ApiClient(
          baseUrl: 'http://localhost:3000',
          client: server.buildClient(),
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

        await tester.tap(find.text('Trips'));
        await tester.pumpAndSettle();
        expect(find.text('4/14 seats'), findsOneWidget);

        server.tripsStatusCode = 500;
        await tester.pump(const Duration(seconds: 60));
        await tester.pumpAndSettle();

        expect(find.text('4/14 seats'), findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);
        expect(
          find.text(AppLocalizations.translate('EN', 'error_generic')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'slow silent answer arriving after changing day on Demand is thrown away',
      (WidgetTester tester) async {
        await _useTallScreen(tester);
        final cache = await _createCache();
        final server = _FakeServer();
        final today = _todayApiDate();
        server.demandCorridors = (date) {
          if (date == today) {
            return <Map<String, dynamic>>[_corridorJson('Hawassa', 12, 3)];
          }
          return <Map<String, dynamic>>[_corridorJson('Hawassa', 27, 4)];
        };

        final apiClient = ApiClient(
          baseUrl: 'http://localhost:3000',
          client: server.buildClient(),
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
        expect(find.text('12'), findsOneWidget);

        // Start a slow silent refresh for Today that would return 99.
        final slowGate = Completer<void>();
        server.demandGateForToday = slowGate;
        server.demandCorridors = (date) {
          if (date == today) {
            return <Map<String, dynamic>>[_corridorJson('Hawassa', 99, 1)];
          }
          return <Map<String, dynamic>>[_corridorJson('Hawassa', 27, 4)];
        };

        await tester.pump(const Duration(seconds: 60));
        await tester.pump();

        // Driver switches to Tomorrow while Today's silent refresh is in flight.
        await tester.ensureVisible(
          find.byKey(const Key('demand_date_tomorrow')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('demand_date_tomorrow')));
        await tester.pumpAndSettle();
        expect(find.text('27'), findsOneWidget);

        // Late response for Today arrives and must be discarded.
        slowGate.complete();
        await tester.pumpAndSettle();

        expect(find.text('27'), findsOneWidget);
        expect(find.text('99'), findsNothing);
      },
    );

    testWidgets(
      'Demand keeps selected route by corridorKey and skips profile on silent refresh',
      (WidgetTester tester) async {
        final cache = await _createCache();
        final server = _FakeServer();
        server.demandCorridors = (_) => <Map<String, dynamic>>[
              _corridorJson('Adama', 6, 2),
              _corridorJson('Hawassa', 14, 5),
            ];
        final apiClient = ApiClient(
          baseUrl: 'http://localhost:3000',
          client: server.buildClient(),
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

        await tester.tap(find.text('Addis Ababa - Hawassa'));
        await tester.pumpAndSettle();
        expect(find.text('14'), findsOneWidget);

        server.resetCounts();
        // Reorder corridors so Hawassa is now first.
        server.demandCorridors = (_) => <Map<String, dynamic>>[
              _corridorJson('Hawassa', 19, 5),
              _corridorJson('Adama', 6, 2),
            ];

        await tester.pump(const Duration(seconds: 60));
        await tester.pumpAndSettle();

        expect(server.demandCalls, 1);
        expect(server.meCalls, 0);
        expect(find.text('19'), findsOneWidget);
      },
    );

    testWidgets(
      'passenger list and Seats update and clear seat selection when seat becomes free',
      (WidgetTester tester) async {
        await _useTallScreen(tester);
        final cache = await _createCache();
        final server = _FakeServer();
        server.manifestTripOverride = () => _tripJson(bookedSeats: 1);
        final apiClient = ApiClient(
          baseUrl: 'http://localhost:3000',
          client: server.buildClient(),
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

        await tester.tap(find.text('Trips'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('next_trip_pass')));
        await tester.pumpAndSettle();

        expect(find.text('PASSENGER MANIFEST (1)'), findsOneWidget);
        expect(find.text('አበበ በቀለ'), findsOneWidget);

        // Passenger list updates silently after 60s.
        server.manifestTripOverride = () => _tripJson(bookedSeats: 2);
        server.manifestProvider = () => <Map<String, dynamic>>[
              _passengerJson(
                id: 'res-1',
                seatNo: 1,
                name: 'አበበ በቀለ',
                bookingCode: 'BK-101',
              ),
              _passengerJson(
                id: 'res-2',
                seatNo: 2,
                name: 'ዳዊት ተስፋዬ',
                bookingCode: 'BK-102',
              ),
            ];

        await tester.pump(const Duration(seconds: 60));
        await tester.pumpAndSettle();

        expect(find.text('PASSENGER MANIFEST (2)'), findsOneWidget);
        expect(find.text('ዳዊት ተስፋዬ'), findsOneWidget);

        // Open Seats and select seat 2.
        await tester.ensureVisible(
          find.byKey(const Key('manifest_view_seats_btn')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('manifest_view_seats_btn')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('seat_2')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('seat_2')));
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byKey(const Key('seats_detail_card')),
            matching: find.text('ዳዊት ተስፋዬ'),
          ),
          findsOneWidget,
        );

        // Another seat becomes booked while seat 2 stays occupied -> selection kept.
        server.manifestTripOverride = () => _tripJson(bookedSeats: 3);
        server.manifestProvider = () => <Map<String, dynamic>>[
              _passengerJson(
                id: 'res-1',
                seatNo: 1,
                name: 'አበበ በቀለ',
                bookingCode: 'BK-101',
              ),
              _passengerJson(
                id: 'res-2',
                seatNo: 2,
                name: 'ዳዊት ተስፋዬ',
                bookingCode: 'BK-102',
              ),
              _passengerJson(
                id: 'res-3',
                seatNo: 3,
                name: 'ሰላም አለሙ',
                bookingCode: 'BK-103',
              ),
            ];

        await tester.pump(const Duration(seconds: 60));
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byKey(const Key('seats_counter_booked')),
            matching: find.text('3'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('seats_detail_card')),
            matching: find.text('ዳዊት ተስፋዬ'),
          ),
          findsOneWidget,
        );

        // Seat 2 becomes free -> selection cleared.
        server.manifestTripOverride = () => _tripJson(bookedSeats: 2);
        server.manifestProvider = () => <Map<String, dynamic>>[
              _passengerJson(
                id: 'res-1',
                seatNo: 1,
                name: 'አበበ በቀለ',
                bookingCode: 'BK-101',
              ),
              _passengerJson(
                id: 'res-3',
                seatNo: 3,
                name: 'ሰላም አለሙ',
                bookingCode: 'BK-103',
              ),
            ];

        await tester.pump(const Duration(seconds: 60));
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byKey(const Key('seats_detail_card')),
            matching: find.text(
              AppLocalizations.translate('EN', 'seat_tap_hint'),
            ),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('scroll position stays across silent refresh', (
      WidgetTester tester,
    ) async {
      final cache = await _createCache();
      final server = _FakeServer();
      var extraBooked = 1;
      server.tripsProvider = () => List<Map<String, dynamic>>.generate(
            12,
            (i) => _tripJson(
              id: 'trip-${i + 1}',
              destination: 'City ${i + 1}',
              bookedSeats: i == 0 ? extraBooked : 2,
              plannedDeparture: DateTime.now()
                  .toUtc()
                  .add(Duration(hours: 2 + i))
                  .toIso8601String(),
            ),
          );

      final apiClient = ApiClient(
        baseUrl: 'http://localhost:3000',
        client: server.buildClient(),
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

      await tester.tap(find.text('Trips'));
      await tester.pumpAndSettle();

      final scrollableFinder = find.descendant(
        of: find.byType(RefreshIndicator),
        matching: find.byType(Scrollable),
      );
      await tester.drag(scrollableFinder.first, const Offset(0, -300));
      await tester.pumpAndSettle();

      final beforePixels =
          tester.state<ScrollableState>(scrollableFinder.first).position.pixels;
      expect(beforePixels, greaterThan(0));

      extraBooked = 10;
      await tester.pump(const Duration(seconds: 60));
      await tester.pumpAndSettle();

      final afterPixels =
          tester.state<ScrollableState>(scrollableFinder.first).position.pixels;
      expect(afterPixels, beforePixels);
    });

    testWidgets(
      'saved data is replaced by live data when server becomes reachable again',
      (WidgetTester tester) async {
        final cache = await _createCache();
        final today = _todayApiDate();
        await cache.saveVehicleSnapshot(_mePayload());
        await cache.saveDemandSnapshot(<String, dynamic>{
          'date': today,
          'isEmpty': false,
          'corridors': <Map<String, dynamic>>[_corridorJson('Hawassa', 5, 2)],
        }, date: today);

        final server = _FakeServer()..throwNetworkError = true;
        server.demandCorridors =
            (_) => <Map<String, dynamic>>[_corridorJson('Hawassa', 18, 4)];
        final apiClient = ApiClient(
          baseUrl: 'http://localhost:3000',
          client: server.buildClient(),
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

        expect(find.byKey(const Key('demand_saved_data_notice')), findsOneWidget);
        expect(find.text('5'), findsOneWidget);

        // Server recovers; alerts probe succeeds -> ticks once -> live demand arrives.
        server.throwNetworkError = false;
        await tester.pump(const Duration(seconds: 60));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('demand_saved_data_notice')), findsNothing);
        expect(find.text('18'), findsOneWidget);
      },
    );

    testWidgets(
      'cached fallback during silent refresh keeps live data and shows notice',
      (WidgetTester tester) async {
        final cache = await _createCache();
        final server = _FakeServer();
        server.tripsProvider = () => <Map<String, dynamic>>[
              _tripJson(bookedSeats: 6),
            ];
        final apiClient = ApiClient(
          baseUrl: 'http://localhost:3000',
          client: server.buildClient(),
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

        await tester.tap(find.text('Trips'));
        await tester.pumpAndSettle();
        expect(find.text('6/14 seats'), findsOneWidget);
        expect(find.byKey(const Key('trips_saved_data_notice')), findsNothing);

        // Seed older cache, then make server unreachable.
        await cache.saveTripsSnapshot(<String, dynamic>{
          'trips': <Map<String, dynamic>>[_tripJson(bookedSeats: 1)],
        });
        server.throwNetworkError = true;

        await tester.pump(const Duration(seconds: 60));
        await tester.pumpAndSettle();

        // Live 6/14 stays on screen (not overwritten by 1/14 cache) + notice shows.
        expect(find.text('6/14 seats'), findsOneWidget);
        expect(find.text('1/14 seats'), findsNothing);
        expect(find.byKey(const Key('trips_saved_data_notice')), findsOneWidget);
      },
    );

    testWidgets(
      'Settle and Vehicle update silently on 60s tick',
      (WidgetTester tester) async {
        await _useTallScreen(tester);
        final cache = await _createCache();
        final server = _FakeServer();
        final apiClient = ApiClient(
          baseUrl: 'http://localhost:3000',
          client: server.buildClient(),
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

        await tester.tap(find.text('Settle'));
        await tester.pumpAndSettle();
        expect(find.text('1,800.00 ETB'), findsWidgets);

        server.settlementsProvider = () => <String, dynamic>{
              'summary': <String, dynamic>{
                'totalNetPayoutEtb': 3200,
                'settledTripsCount': 1,
                'pendingTripsCount': 0,
              },
              'settlements': <Map<String, dynamic>>[
                _settlementJson(
                  netDriverPayoutEtb: 3200,
                  settlementStatus: 'SETTLED',
                ),
              ],
            };
        await tester.pump(const Duration(seconds: 60));
        await tester.pumpAndSettle();
        expect(find.text('3,200.00 ETB'), findsWidgets);

        await tester.tap(find.text('Vehicle'));
        await tester.pumpAndSettle();
        expect(find.text('APR-100'), findsOneWidget);

        server.meProvider = () => _mePayload(approvalCode: 'APR-202');
        await tester.pump(const Duration(seconds: 60));
        await tester.pumpAndSettle();
        expect(find.text('APR-202'), findsOneWidget);
      },
    );

    testWidgets('nothing runs after dispose and mixin swaps listenable', (
      WidgetTester tester,
    ) async {
      final tickA = ValueNotifier<int>(0);
      final tickB = ValueNotifier<int>(0);
      addTearDown(tickA.dispose);
      addTearDown(tickB.dispose);

      var refreshCount = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: _MixinTestWidget(
            liveTick: tickA,
            onSilentRefresh: () async {
              refreshCount++;
            },
          ),
        ),
      );

      tickA.value++;
      await tester.pump();
      expect(refreshCount, 1);

      // Swap listenable in didUpdateWidget.
      await tester.pumpWidget(
        MaterialApp(
          home: _MixinTestWidget(
            liveTick: tickB,
            onSilentRefresh: () async {
              refreshCount++;
            },
          ),
        ),
      );

      tickA.value++;
      await tester.pump();
      expect(refreshCount, 1);

      tickB.value++;
      await tester.pump();
      expect(refreshCount, 2);

      // Dispose widget and verify further ticks do nothing.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      tickB.value++;
      await tester.pump();
      expect(refreshCount, 2);

      // Full shell stops its timer on dispose.
      final cache = await _createCache();
      final server = _FakeServer();
      final apiClient = ApiClient(
        baseUrl: 'http://localhost:3000',
        client: server.buildClient(),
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

      server.resetCounts();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pump(const Duration(seconds: 120));

      expect(server.alertsCalls, 0);
      expect(server.demandCalls, 0);
      expect(server.tripsCalls, 0);
      expect(server.settlementsCalls, 0);
      expect(server.meCalls, 0);
    });

    testWidgets(
      'TripSeatsScreen standalone falls back to onRefresh when onSilentRefresh is omitted',
      (WidgetTester tester) async {
        final tick = ValueNotifier<int>(0);
        addTearDown(tick.dispose);
        final currentTrip = TripManifestResponse.fromJson(<String, dynamic>{
          'trip': _tripJson(bookedSeats: 1),
          'manifest': <Map<String, dynamic>>[
            _passengerJson(
              id: 'res-1',
              seatNo: 1,
              name: 'አበበ በቀለ',
              bookingCode: 'BK-101',
            ),
          ],
        });

        await tester.pumpWidget(
          MaterialApp(
            home: TripSeatsScreen(
              trip: currentTrip.trip,
              manifest: currentTrip.manifest,
              languageController: LanguageController('EN'),
              liveTick: tick,
              onRefresh: () async => TripManifestResponse.fromJson(<String, dynamic>{
                'trip': _tripJson(bookedSeats: 2),
                'manifest': <Map<String, dynamic>>[
                  _passengerJson(
                    id: 'res-1',
                    seatNo: 1,
                    name: 'አበበ በቀለ',
                    bookingCode: 'BK-101',
                  ),
                  _passengerJson(
                    id: 'res-2',
                    seatNo: 4,
                    name: 'ሃና መስፍን',
                    bookingCode: 'BK-104',
                  ),
                ],
              }),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byKey(const Key('seats_counter_booked')),
            matching: find.text('1'),
          ),
          findsOneWidget,
        );

        tick.value++;
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byKey(const Key('seats_counter_booked')),
            matching: find.text('2'),
          ),
          findsOneWidget,
        );
      },
    );
  });
}
