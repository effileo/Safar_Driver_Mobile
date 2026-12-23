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
import 'package:safar_driver_mobile/features/earnings/screens/checkout_summary_screen.dart';
import 'package:safar_driver_mobile/features/earnings/services/earnings_service.dart';
import 'package:safar_driver_mobile/features/trips/models/trip_model.dart';
import 'package:safar_driver_mobile/features/vehicle/models/vehicle_model.dart';
import 'package:safar_driver_mobile/features/vehicle/screens/vehicle_status_screen.dart';
import 'package:safar_driver_mobile/features/vehicle/services/vehicle_service.dart';
import 'package:safar_driver_mobile/main.dart';
import 'package:safar_driver_mobile/shared/models/driver_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Map<String, String> _utf8Headers = {'content-type': 'application/json; charset=utf-8'};

DriverModel _sampleDriver({bool expiredLicense = false}) => DriverModel(
      id: 'drv-1',
      name: 'Fita Alemayehu',
      phone: '+251911482910',
      preferredLang: 'EN',
      isActive: true,
      nationalId: 'NID-8842-1903',
      licenseNo: 'PSV-ETH-A-49201',
      licenseExpiry: expiredLicense
          ? DateTime.now().subtract(const Duration(days: 10))
          : DateTime.now().add(const Duration(days: 180)),
      registeredByOperatorId: 'op-14',
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('VehicleStatusScreen renders APR Check Failed and blocks publish when non-compliant',
      (tester) async {
    final blockedProfile = DriverComplianceProfile(
      driver: _sampleDriver(expiredLicense: true),
      stationName: 'Mercato',
      operatorName: 'Olit Oljira',
      vehicles: [
        DriverVehicleSummary(
          id: 'veh-1',
          plateNo: 'ET-3-B4821',
          seatCapacity: 44,
          permitExpiry: DateTime.now().subtract(const Duration(days: 5)),
          isPermitValid: false,
          complianceStatus: 'FLAGGED',
        ),
      ],
      canAnnounceTrip: false,
      aprStatus: 'BLOCKED',
      complianceMessages: const ['Vehicle permit expired on 2026-11-30.'],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VehicleStatusScreen(
            languageController: LanguageController(),
            initialState: VehicleComplianceState.fromProfile(blockedProfile),
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('apr_blocked_card')), findsOneWidget);
    expect(find.text('APR Check Failed'), findsOneWidget);
    expect(find.text('Publish Intended Trip (Blocked)'), findsOneWidget);
  });

  testWidgets('CheckoutSummaryScreen displays payout hero, ledger breakdown, and receipt dialog',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CheckoutSummaryScreen(
            languageController: LanguageController(),
          ),
        ),
      ),
    );

    final payoutHeroCard = find.ancestor(
      of: find.text('NET DRIVER PAYOUT'),
      matching: find.byType(Card),
    );
    expect(payoutHeroCard, findsOneWidget);
    expect(
      find.descendant(
        of: payoutHeroCard,
        matching: find.text('24,700.00 ETB'),
      ),
      findsOneWidget,
    );

    final handoverRow = find.ancestor(
      of: find.text('Cash Handover'),
      matching: find.byType(Row),
    );
    expect(handoverRow, findsOneWidget);
    expect(
      find.descendant(
        of: handoverRow,
        matching: find.text('5,200.00 ETB'),
      ),
      findsOneWidget,
    );
    expect(find.text('STL-2026-0418 • Operator Verified'), findsOneWidget);

    await tester.tap(find.byKey(const Key('download_receipt_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Settlement Receipt Summary'), findsOneWidget);
  });

  testWidgets('Authenticated 4-tab DriverShell navigates tabs and signs out via ProfileScreen',
      (tester) async {
    final mockClient = MockClient((req) async {
      if (req.url.path.endsWith('/api/drivers/me')) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <String, dynamic>{
              'driver': _sampleDriver().toJson(),
              'registeredByOperator': <String, dynamic>{
                'id': 'op-14',
                'name': 'Olit Oljira',
                'assignedStation': <String, dynamic>{'id': 'stn-1', 'name': 'Mercato'},
              },
              'vehicles': const <dynamic>[],
              'compliance': <String, dynamic>{
                'canAnnounceTrip': true,
                'aprStatus': 'APR_READY',
                'complianceErrors': const <dynamic>[],
              },
            },
          }),
          200,
          headers: _utf8Headers,
        );
      }
      if (req.url.path.endsWith('/api/drivers/demand')) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <String, dynamic>{
              'date': '2026-12-19',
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
                'totalNetPayoutEtb': 1300,
                'settledTripsCount': 1,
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
          token: 'jwt-shell-test',
          driver: _sampleDriver(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Demand'), findsOneWidget);
    expect(find.text('Trips'), findsOneWidget);
    expect(find.text('Settle'), findsOneWidget);
    expect(find.text('Vehicle'), findsOneWidget);

    await tester.tap(find.byKey(const Key('shell_profile_btn')));
    await tester.pumpAndSettle();

    expect(find.text('Driver Profile'), findsOneWidget);
    expect(find.text('NID-8842-1903'), findsOneWidget);

    await tester.tap(find.byKey(const Key('profile_sign_out_btn')));
    await tester.pumpAndSettle();

    expect(find.text('Welcome Back, Driver'), findsOneWidget);
  });

  test('EarningsService caches settlements and serves cached ledger when offline', () async {
    final cache = LocalCache();
    final onlineService = EarningsService(
      apiClient: ApiClient(
        client: MockClient((_) async {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'data': <String, dynamic>{
                'summary': <String, dynamic>{
                  'totalNetPayoutEtb': 24700,
                  'settledTripsCount': 1,
                  'pendingTripsCount': 0,
                },
                'settlements': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'tripId': 'TRP-2026-0842',
                    'origin': 'Mercato',
                    'destination': 'Hawassa',
                    'routeLabel': 'Mercato → Hawassa',
                    'stationName': 'Mercato',
                    'plateNo': 'ET-3-B4821',
                    'tripStatus': 'Departed',
                    'officialFareEtb': 650,
                    'paidPassengers': 38,
                    'grossFaresEtb': 24700,
                    'mobileMoneyPax': 32,
                    'mobileMoneyEtb': 20800,
                    'walkInCashPax': 6,
                    'walkInCashEtb': 3900,
                    'netDriverPayoutEtb': 24700,
                    'cashHandoverEtb': 3900,
                    'settlementStatus': 'VERIFIED',
                  },
                ],
              },
            }),
            200,
            headers: _utf8Headers,
          );
        }),
      ),
      localCache: cache,
    );

    final live = await onlineService.fetchSettlements();
    expect(live.isFromCache, isFalse);
    expect(live.totalNetPayoutEtb, 24700);

    final offlineService = EarningsService(
      apiClient: ApiClient(
        client: MockClient((_) async => throw http.ClientException('Network down')),
      ),
      localCache: cache,
    );

    final cached = await offlineService.fetchSettlements();
    expect(cached.isFromCache, isTrue);
    expect(cached.cachedAt, isNotNull);
    expect(cached.settlements, hasLength(1));
    expect(cached.settlements.first.netDriverPayoutEtb, 24700);
  });

  testWidgets('VehicleStatusScreen renders Retry on initial fetch failure and switches multiple vehicles',
      (tester) async {
    var shouldFail = true;
    final vehicleService = VehicleService(
      apiClient: ApiClient(
        client: MockClient((_) async {
          if (shouldFail) {
            throw const SocketException('offline');
          }
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'data': <String, dynamic>{
                'driver': _sampleDriver().toJson(),
                'registeredByOperator': <String, dynamic>{
                  'name': 'Olit Oljira',
                  'assignedStation': <String, dynamic>{'name': 'Mercato'},
                },
                'vehicles': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'id': 'veh-1',
                    'plateNo': 'ET-3-B4821',
                    'seatCapacity': 22,
                    'permitExpiry': '2027-12-21T00:00:00Z',
                    'isPermitValid': true,
                    'complianceStatus': 'VERIFIED',
                  },
                  <String, dynamic>{
                    'id': 'veh-2',
                    'plateNo': 'ET-3-A9012',
                    'seatCapacity': 14,
                    'permitExpiry': '2027-12-21T00:00:00Z',
                    'isPermitValid': true,
                    'complianceStatus': 'VERIFIED',
                  },
                ],
                'compliance': <String, dynamic>{
                  'canAnnounceTrip': true,
                  'aprStatus': 'APR_READY',
                  'complianceErrors': const <dynamic>[],
                },
              },
            }),
            200,
            headers: _utf8Headers,
          );
        }),
      ),
      localCache: LocalCache(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VehicleStatusScreen(
            vehicleService: vehicleService,
            languageController: LanguageController(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('vehicle_retry_btn')), findsOneWidget);

    shouldFail = false;
    await tester.tap(find.byKey(const Key('vehicle_retry_btn')));
    await tester.pumpAndSettle();

    expect(find.text('22 Seats • Mercato'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'ET-3-A9012'));
    await tester.pumpAndSettle();
    expect(find.text('14 Seats • Mercato'), findsOneWidget);
  });

  testWidgets('CheckoutSummaryScreen displays multi-trip summary bar, distinct chips, and smart-selects settled trip',
      (tester) async {
    final multiTripData = SettlementsResponse.fromJson(<String, dynamic>{
      'summary': <String, dynamic>{
        'totalNetPayoutEtb': 1300,
        'settledTripsCount': 1,
        'pendingTripsCount': 2,
      },
      'settlements': <Map<String, dynamic>>[
        <String, dynamic>{
          'tripId': 'TRP-NEW-1',
          'origin': 'Addis Ababa',
          'destination': 'Hawassa',
          'routeLabel': 'Addis Ababa → Hawassa',
          'stationName': 'Mercato Bus Terminal',
          'plateNo': 'ET-3-B4821',
          'plannedDeparture': '2026-12-23T12:00:00Z',
          'tripStatus': 'Announced',
          'officialFareEtb': 650,
          'paidPassengers': 0,
          'grossFaresEtb': 0,
          'mobileMoneyPax': 0,
          'mobileMoneyEtb': 0,
          'walkInCashPax': 0,
          'walkInCashEtb': 0,
          'netDriverPayoutEtb': 0,
          'cashHandoverEtb': 0,
          'settlementStatus': 'PENDING',
        },
        <String, dynamic>{
          'tripId': 'TRP-SETTLED-2',
          'origin': 'Addis Ababa',
          'destination': 'Hawassa',
          'routeLabel': 'Addis Ababa → Hawassa',
          'stationName': 'Mercato Bus Terminal',
          'plateNo': 'ET-3-B4821',
          'plannedDeparture': '2026-12-21T12:00:00Z',
          'tripStatus': 'Approved',
          'officialFareEtb': 650,
          'paidPassengers': 2,
          'grossFaresEtb': 1300,
          'mobileMoneyPax': 1,
          'mobileMoneyEtb': 650,
          'walkInCashPax': 1,
          'walkInCashEtb': 650,
          'netDriverPayoutEtb': 1300,
          'cashHandoverEtb': 650,
          'settlementStatus': 'SETTLED',
          'settlement': <String, dynamic>{
            'id': 'STL-2026-0418',
            'verifiedByOperatorName': 'Olit Oljira',
          },
        },
      ],
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CheckoutSummaryScreen(
            languageController: LanguageController(),
            initialData: multiTripData,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('settlements_summary_bar')), findsOneWidget);
    expect(find.text('1 Settled'), findsOneWidget);
    expect(find.text('2 Pending'), findsOneWidget);
    final summaryBar = find.byKey(const Key('settlements_summary_bar'));
    final payoutHeroCard = find.ancestor(
      of: find.text('NET DRIVER PAYOUT'),
      matching: find.byType(Card),
    );
    final handoverRow = find.ancestor(
      of: find.text('Cash Handover'),
      matching: find.byType(Row),
    );
    // Smart-selected the non-zero SETTLED trip instead of index 0 (0.00 ETB).
    // 1,300.00 ETB appears in the summary bar, payout hero card, and gross fares row.
    expect(find.text('1,300.00 ETB'), findsNWidgets(3));
    expect(
      find.descendant(of: summaryBar, matching: find.text('1,300.00 ETB')),
      findsOneWidget,
    );
    expect(payoutHeroCard, findsOneWidget);
    expect(
      find.descendant(of: payoutHeroCard, matching: find.text('1,300.00 ETB')),
      findsOneWidget,
    );
    expect(handoverRow, findsOneWidget);
    expect(
      find.descendant(of: handoverRow, matching: find.text('650.00 ETB')),
      findsOneWidget,
    );
    expect(find.textContaining('Dec 23 · 0 ETB'), findsOneWidget);
    expect(find.textContaining('Dec 21 · 1,300 ETB'), findsOneWidget);

    final receiptBtn = find.byKey(const Key('download_receipt_btn'));
    await tester.scrollUntilVisible(receiptBtn, 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(find.text('View Receipt Summary'), findsOneWidget);

    await tester.tap(receiptBtn);
    await tester.pumpAndSettle();
    expect(find.text('Settlement Receipt Summary'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    final dec23Chip = find.textContaining('Dec 23 · 0 ETB');
    await tester.scrollUntilVisible(dec23Chip, -200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(dec23Chip);
    await tester.pumpAndSettle();
    expect(find.text('0.00 ETB'), findsAtLeastNWidgets(1));
  });
}
