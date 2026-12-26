import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/network/api_client.dart';
import 'package:safar_driver_mobile/core/storage/local_cache.dart';
import 'package:safar_driver_mobile/features/auth/services/auth_service.dart';
import 'package:safar_driver_mobile/features/trips/models/trip_model.dart';
import 'package:safar_driver_mobile/features/trips/screens/assigned_trips_screen.dart';
import 'package:safar_driver_mobile/features/trips/screens/trip_manifest_screen.dart';
import 'package:safar_driver_mobile/features/trips/services/trip_service.dart';
import 'package:safar_driver_mobile/main.dart';
import 'package:safar_driver_mobile/shared/models/driver_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tall_window.dart';

const Map<String, String> _utf8Headers = {'content-type': 'application/json; charset=utf-8'};

Map<String, dynamic> _sampleTripsJson() => <String, dynamic>{
      'trips': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'TRP-2026-0842',
          'routeId': 'rt-1',
          'origin': 'Mercato',
          'destination': 'Hawassa',
          'plannedDeparture': DateTime.now().add(const Duration(hours: 2)).toUtc().toIso8601String(),
          'plateNo': 'ET-3-B4821',
          'bookedSeats': 38,
          'lockedSeats': 1,
          'capacity': 44,
          'officialFareEtb': 650,
          'status': 'Boarding',
          'isFlagged': false,
          'approvalCode': 'APR-1904',
        },
        <String, dynamic>{
          'id': 'TRP-2026-0840',
          'routeId': 'rt-2',
          'origin': 'Hawassa',
          'destination': 'Mercato',
          'plannedDeparture': DateTime.now().add(const Duration(hours: 5)).toUtc().toIso8601String(),
          'plateNo': 'ET-3-B4821',
          'bookedSeats': 12,
          'lockedSeats': 0,
          'capacity': 44,
          'officialFareEtb': 650,
          'status': 'Delayed',
          'isFlagged': true,
          'delayOrCancelNote': 'Delayed +30m: Traffic near Modjo',
        },
      ],
    };

Map<String, dynamic> _sampleManifestJson({String status = 'Boarding'}) => <String, dynamic>{
      'trip': <String, dynamic>{
        'id': 'TRP-2026-0842',
        'origin': 'Mercato',
        'originStationName': 'Mercato Bus Terminal',
        'destination': 'Hawassa',
        'destinationStationName': 'Hawassa Central',
        'stationName': 'Mercato Bus Terminal',
        'plateNo': 'ET-3-B4821',
        'plannedDeparture': DateTime.now().add(const Duration(hours: 2)).toUtc().toIso8601String(),
        'status': status,
        'isFlagged': false,
        'officialFareEtb': 650,
        'capacity': 44,
        'confirmedSeats': 2,
        'lockedSeats': 0,
        'availableSeats': 42,
        'approvalCode': 'APR-1904',
      },
      'manifest': <Map<String, dynamic>>[
        <String, dynamic>{
          'reservationId': 'res-1',
          'seatNo': 1,
          'passengerName': 'Abebe Bikila',
          'bookingCode': 'SFR-9012',
          'channel': 'Mobile',
          'status': 'Confirmed',
          'lockedUntil': null,
        },
        <String, dynamic>{
          'reservationId': 'res-2',
          'seatNo': 2,
          'passengerName': 'Tigist Hailu',
          'bookingCode': 'SFR-9018',
          'channel': 'USSD',
          'status': 'Confirmed',
          'lockedUntil': null,
        },
      ],
    };

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('TripService caches driver trips and falls back when offline', () async {
    final cache = LocalCache();
    final onlineService = TripService(
      apiClient: ApiClient(
        client: MockClient((_) async {
          return http.Response(
            jsonEncode(<String, dynamic>{'success': true, 'data': _sampleTripsJson()}),
            200,
            headers: _utf8Headers,
          );
        }),
      ),
      localCache: cache,
    );

    final live = await onlineService.fetchDriverTrips();
    expect(live.isFromCache, isFalse);
    expect(live.trips.length, 2);

    final offlineService = TripService(
      apiClient: ApiClient(
        client: MockClient((_) async => throw const SocketException('offline')),
      ),
      localCache: cache,
    );

    final cached = await offlineService.fetchDriverTrips();
    expect(cached.isFromCache, isTrue);
    expect(cached.trips.first.approvalCode, 'APR-1904');
  });

  testWidgets('AssignedTripsScreen filters trips and opens manifest on tap', (tester) async {
    useTallWindow(tester);
    final trips = (_sampleTripsJson()['trips'] as List<Map<String, dynamic>>)
        .map(DriverTripModel.fromJson)
        .toList();
    DriverTripModel? opened;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AssignedTripsScreen(
            trips: trips,
            languageController: LanguageController(),
            onOpenManifest: (trip) => opened = trip,
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('next_trip_pass')), findsOneWidget);
    expect(find.text('Mercato'), findsOneWidget);
    expect(find.text('Hawassa'), findsOneWidget);
    expect(find.text('Hawassa → Mercato'), findsOneWidget);

    final flaggedChip = find.widgetWithText(ChoiceChip, 'Flagged');
    await tester.ensureVisible(flaggedChip);
    await tester.pumpAndSettle();
    await tester.tap(flaggedChip);
    await tester.pumpAndSettle();

    expect(find.text('Mercato → Hawassa'), findsNothing);
    expect(find.text('Hawassa → Mercato'), findsOneWidget);

    await tester.tap(find.text('Hawassa → Mercato'));
    await tester.pumpAndSettle();
    expect(opened?.id, 'TRP-2026-0840');
  });

  testWidgets('TripManifestScreen renders manifest and sends delay alert', (tester) async {
    useTallWindow(tester);
    var currentStatus = 'Boarding';
    String? sentReason;

    final service = TripService(
      apiClient: ApiClient(
        client: MockClient((req) async {
          if (req.url.path.endsWith('/manifest')) {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'success': true,
                'data': _sampleManifestJson(status: currentStatus),
              }),
              200,
              headers: _utf8Headers,
            );
          }
          if (req.url.path.endsWith('/status') && req.method == 'PATCH') {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            currentStatus = body['status'] as String;
            sentReason = body['reason'] as String?;
            return http.Response(
              jsonEncode(<String, dynamic>{
                'success': true,
                'data': <String, dynamic>{
                  'tripId': 'TRP-2026-0842',
                  'status': currentStatus,
                  'delayOrCancelNote': 'Delayed +30m: $sentReason',
                  'notificationsSent': 2,
                  'refundsInitiated': 0,
                },
              }),
              200,
              headers: _utf8Headers,
            );
          }
          return http.Response('{"success":true,"data":{}}', 200, headers: _utf8Headers);
        }),
      ),
      localCache: LocalCache(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: TripManifestScreen(
          tripId: 'TRP-2026-0842',
          tripService: service,
          languageController: LanguageController(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Abebe Bikila'), findsOneWidget);
    expect(find.text('SFR-9018 • *842# USSD'), findsOneWidget);
    expect(find.text('APR-1904'), findsOneWidget);

    await tester.tap(find.byKey(const Key('manifest_report_delay_btn')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('confirm_send_delay_btn')));
    await tester.pumpAndSettle();

    expect(currentStatus, 'Delayed');
    expect(sentReason, 'Traffic / Highway');
  });

  testWidgets('TripManifestScreen cancels trip and hides payment credentials (SRS 3.5 #4)',
      (tester) async {
    useTallWindow(tester);
    var currentStatus = 'Boarding';
    String? cancelReason;

    final service = TripService(
      apiClient: ApiClient(
        client: MockClient((req) async {
          if (req.url.path.endsWith('/manifest')) {
            final payload = _sampleManifestJson(status: currentStatus);
            final manifestList = payload['manifest'] as List<Map<String, dynamic>>;
            manifestList[0]['txRef'] = 'CHAPA-TX-SECRET-991';
            manifestList[0]['paymentMethod'] = 'Telebirr-Private';
            return http.Response(
              jsonEncode(<String, dynamic>{'success': true, 'data': payload}),
              200,
              headers: _utf8Headers,
            );
          }
          if (req.url.path.endsWith('/status') && req.method == 'PATCH') {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            currentStatus = body['status'] as String;
            cancelReason = body['reason'] as String?;
            return http.Response(
              jsonEncode(<String, dynamic>{
                'success': true,
                'data': <String, dynamic>{
                  'tripId': 'TRP-2026-0842',
                  'status': currentStatus,
                  'delayOrCancelNote': 'Cancelled: $cancelReason',
                  'notificationsSent': 2,
                  'refundsInitiated': 2,
                },
              }),
              200,
              headers: _utf8Headers,
            );
          }
          return http.Response('{"success":true,"data":{}}', 200, headers: _utf8Headers);
        }),
      ),
      localCache: LocalCache(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: TripManifestScreen(
          tripId: 'TRP-2026-0842',
          tripService: service,
          languageController: LanguageController(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // SRS 3.5 #4 inverse requirement: payment txRef / gateway credentials never appear in driver manifest.
    expect(find.textContaining('CHAPA-TX-SECRET-991'), findsNothing);
    expect(find.textContaining('Telebirr-Private'), findsNothing);
    expect(find.text('Abebe Bikila'), findsOneWidget);
    expect(find.textContaining('SFR-9012'), findsOneWidget);

    await tester.tap(find.byKey(const Key('manifest_cancel_trip_btn')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('cancel_reason_field')), 'Mechanical check');
    final cancelConfirmBtn = find.byKey(const Key('confirm_cancel_trip_btn'));
    await tester.ensureVisible(cancelConfirmBtn);
    await tester.tap(cancelConfirmBtn);
    await tester.pumpAndSettle();

    expect(currentStatus, 'Boarding');
    await tester.tap(find.byKey(const Key('confirm_cancel_dialog_btn')));
    await tester.pumpAndSettle();

    expect(currentStatus, 'Cancelled');
    expect(cancelReason, 'Mechanical check');
    expect(find.byKey(const Key('manifest_cancel_trip_btn')), findsNothing);
  });

  testWidgets('cancel message names the new time of a delayed trip in EN, AM, AO',
      (tester) async {
    useTallWindow(tester);
    for (final lang in <String>['EN', 'AM', 'AO']) {
      for (final delay in <int>[0, 30]) {
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            home: TripManifestScreen(
              tripId: 'trip-1',
              tripService: TripService(
                apiClient: ApiClient(
                  baseUrl: 'https://api.example.com',
                  client: MockClient(
                    (_) async => throw StateError('nothing may be sent'),
                  ),
                ),
                localCache: LocalCache(),
              ),
              languageController: LanguageController(lang),
              clock: () => DateTime.utc(2026, 12, 27, 9),
              initialManifest: TripManifestResponse(
                trip: DriverTripModel(
                  id: 'trip-1',
                  routeId: 'r1',
                  origin: 'Hawassa',
                  originStationName: 'Hawassa',
                  destination: 'Addis Ababa',
                  destinationStationName: 'Mercato',
                  route: 'Hawassa → Addis Ababa',
                  departureTime: '',
                  plannedDeparture: DateTime.utc(2026, 12, 30, 8),
                  totalDelayMinutes: delay,
                  plateNo: 'ET-3-B4821',
                  bookedSeats: 0,
                  capacity: 15,
                  officialFareEtb: 650,
                  status: delay > 0 ? 'Delayed' : 'Announced',
                ),
                manifest: const <ManifestPassengerItem>[],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('manifest_cancel_trip_btn')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('cancel_reason_field')),
          'Vehicle problem',
        );
        await tester.tap(find.byKey(const Key('confirm_cancel_trip_btn')));
        await tester.pumpAndSettle();

        Finder inDialog(String time) => find.descendant(
              of: find.byType(AlertDialog),
              matching: find.textContaining(time),
            );
        final shown = delay > 0 ? '11:30' : '11:00';
        final hidden = delay > 0 ? '11:00' : '11:30';
        expect(inDialog(shown), findsOneWidget, reason: '$lang +$delay');
        expect(inDialog(hidden), findsNothing, reason: '$lang +$delay');
      }
    }
  });

  testWidgets('DriverShell preserves tab state and refreshes Trips after manifest update',
      (tester) async {
    useTallWindow(tester);
    var tripStatus = 'Boarding';
    var tripsFetchCount = 0;

    final mockClient = MockClient((req) async {
      final path = req.url.path;
      if (path.endsWith('/api/drivers/me')) {
        return http.Response(
          jsonEncode(<String, dynamic>{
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
              'vehicles': const <dynamic>[],
              'compliance': <String, dynamic>{
                'canAnnounceTrip': true,
                'aprStatus': 'APR_READY',
              },
            },
          }),
          200,
          headers: _utf8Headers,
        );
      }
      if (path.endsWith('/api/drivers/demand')) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <String, dynamic>{
              'date': '2026-12-23',
              'corridors': const <dynamic>[],
              'isEmpty': true,
            },
          }),
          200,
          headers: _utf8Headers,
        );
      }
      if (path.endsWith('/api/drivers/trips')) {
        tripsFetchCount++;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <String, dynamic>{
              'trips': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 'TRP-2026-0842',
                  'routeId': 'rt-1',
                  'origin': 'Mercato',
                  'destination': 'Hawassa',
                  'plannedDeparture': DateTime.now().add(const Duration(hours: 2)).toUtc().toIso8601String(),
                  'plateNo': 'ET-3-B4821',
                  'bookedSeats': 12,
                  'lockedSeats': 0,
                  'capacity': 44,
                  'officialFareEtb': 650,
                  'status': tripStatus,
                  'isFlagged': false,
                },
              ],
            },
          }),
          200,
          headers: _utf8Headers,
        );
      }
      if (path.endsWith('/manifest')) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': _sampleManifestJson(status: tripStatus),
          }),
          200,
          headers: _utf8Headers,
        );
      }
      if (path.endsWith('/status') && req.method == 'PATCH') {
        tripStatus = 'Delayed';
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <String, dynamic>{
              'tripId': 'TRP-2026-0842',
              'status': 'Delayed',
              'delayOrCancelNote': 'Delayed +30m: Traffic / Highway',
              'notificationsSent': 2,
              'refundsInitiated': 0,
            },
          }),
          200,
          headers: _utf8Headers,
        );
      }
      if (path.endsWith('/api/drivers/settlements')) {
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
      return http.Response('{"success":true,"data":{}}', 200, headers: _utf8Headers);
    });

    await tester.pumpWidget(
      SafarDriverApp(
        apiClient: ApiClient(client: mockClient),
        localCache: LocalCache(),
        initialSession: AuthSessionResult(
          token: 'jwt-f1-test',
          driver: DriverModel(
            id: 'drv-1',
            name: 'Fita Alemayehu',
            phone: '+251911482910',
            preferredLang: 'EN',
            isActive: true,
            nationalId: 'NID-8842-1903',
            licenseNo: 'PSV-ETH-A-49201',
            licenseExpiry: DateTime.now().add(const Duration(days: 180)),
            registeredByOperatorId: 'op-14',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final baselineTripsFetches = tripsFetchCount;
    expect(baselineTripsFetches, 1);

    // Switch to Trips, choose 'Boarding' filter, switch away to Settle, then back.
    await tester.tap(find.text('Trips'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Boarding'));
    await tester.pumpAndSettle();
    expect(find.text('Mercato → Hawassa'), findsOneWidget);

    await tester.tap(find.text('Settle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trips'));
    await tester.pumpAndSettle();

    // Tab state preserved and no duplicate trips fetch on tab switch.
    expect(tripsFetchCount, baselineTripsFetches);
    final boardingChip = tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Boarding'));
    expect(boardingChip.selected, isTrue);

    // Open manifest, report delay, return to Trips -> trips auto-refreshes.
    await tester.tap(find.text('Mercato → Hawassa'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('manifest_report_delay_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm_send_delay_btn')));
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(tripsFetchCount, baselineTripsFetches + 1);
    final delayedChip = find.widgetWithText(ChoiceChip, 'Delayed');
    await tester.ensureVisible(delayedChip);
    await tester.pumpAndSettle();
    await tester.tap(delayedChip);
    await tester.pumpAndSettle();
    expect(find.text('Mercato → Hawassa'), findsOneWidget);
  });

  testWidgets('TripManifestScreen displays delayOrCancelNote and offers Retry/*842# on fetch failure',
      (tester) async {
    useTallWindow(tester);
    var shouldFail = true;
    var ussdTapped = false;
    final service = TripService(
      apiClient: ApiClient(
        client: MockClient((req) async {
          if (shouldFail) {
            throw const SocketException('offline');
          }
          final payload = _sampleManifestJson(status: 'Delayed');
          (payload['trip'] as Map<String, dynamic>)['delayOrCancelNote'] =
              'Delayed +30m: Road / Weather';
          return http.Response(
            jsonEncode(<String, dynamic>{'success': true, 'data': payload}),
            200,
            headers: _utf8Headers,
          );
        }),
      ),
      localCache: LocalCache(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: TripManifestScreen(
          tripId: 'TRP-2026-0842',
          tripService: service,
          languageController: LanguageController(),
          onOpenUssdSimulator: () => ussdTapped = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('manifest_retry_btn')), findsOneWidget);
    expect(find.byKey(const Key('manifest_ussd_fallback_btn')), findsOneWidget);

    await tester.tap(find.byKey(const Key('manifest_ussd_fallback_btn')));
    expect(ussdTapped, isTrue);

    shouldFail = false;
    await tester.tap(find.byKey(const Key('manifest_retry_btn')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('manifest_delay_cancel_note')), findsOneWidget);
    expect(find.text('Delayed +30 min: Road / Weather'), findsOneWidget);
  });
}
