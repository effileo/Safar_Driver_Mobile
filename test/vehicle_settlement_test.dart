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
import 'package:safar_driver_mobile/features/auth/services/auth_service.dart';
import 'package:safar_driver_mobile/features/earnings/screens/checkout_summary_screen.dart';
import 'package:safar_driver_mobile/features/earnings/services/earnings_service.dart';
import 'package:safar_driver_mobile/features/vehicle/models/vehicle_model.dart';
import 'package:safar_driver_mobile/features/vehicle/screens/vehicle_status_screen.dart';
import 'package:safar_driver_mobile/features/vehicle/services/vehicle_service.dart';
import 'package:safar_driver_mobile/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/sample_data.dart';

import 'tall_window.dart';

const Map<String, String> _utf8Headers = {'content-type': 'application/json; charset=utf-8'};

Finder _spaceBetweenRowFor(String text) => find.ancestor(
      of: find.text(text),
      matching: find.byWidgetPredicate(
        (w) => w is Row && w.mainAxisAlignment == MainAxisAlignment.spaceBetween,
      ),
    );

Finder _checklistItemFor(String label) => find
    .ancestor(
      of: find.text(label),
      matching: find.byType(Column),
    )
    .first;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('VehicleStatusScreen renders APR Check Failed and blocks publish when non-compliant',
      (tester) async {
    useTallWindow(tester);
    final blockedProfile = sampleComplianceProfile(
      expiredLicense: true,
      vehicles: [
        sampleVehicle(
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
    useTallWindow(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CheckoutSummaryScreen(
            languageController: LanguageController(),
            initialData: sampleSettlementsResponse(),
          ),
        ),
      ),
    );

    final payoutHeroCard = find.byKey(const Key('payout_hero_card'));
    expect(payoutHeroCard, findsOneWidget);
    expect(
      find.descendant(
        of: payoutHeroCard,
        matching: find.text('24,700.00 ETB'),
      ),
      findsOneWidget,
    );

    final handoverRow = find.ancestor(
      of: find.textContaining('Cash paid at the station'),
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
    expect(find.text('20,995 ETB sent to your account'), findsOneWidget);

    await tester.tap(find.byKey(const Key('download_receipt_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Payment Summary'), findsOneWidget);
  });

  testWidgets('Authenticated 4-tab DriverShell navigates tabs and signs out via ProfileScreen',
      (tester) async {
    useTallWindow(tester);
    final mockClient = MockClient((req) async {
      if (req.url.path.endsWith('/api/drivers/me')) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <String, dynamic>{
              'driver': sampleDriverModel().toJson(),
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
          driver: sampleDriverModel(),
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
                'driver': sampleDriverModel().toJson(),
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

    expect(find.text('Mercato'), findsOneWidget);
    expect(find.text('22 Seats'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'ET-3-A9012'));
    await tester.pumpAndSettle();
    expect(find.text('Mercato'), findsOneWidget);
    expect(find.text('14 Seats'), findsOneWidget);
  });

  testWidgets('CheckoutSummaryScreen displays multi-trip summary bar, distinct chips, and smart-selects settled trip',
      (tester) async {
    useTallWindow(tester);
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
            'settledAmountEtb': 1300,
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
    expect(find.text('1 Sent'), findsOneWidget);
    expect(find.text('2 Not sent yet'), findsOneWidget);
    final summaryBar = find.byKey(const Key('settlements_summary_bar'));
    final payoutHeroCard = find.byKey(const Key('payout_hero_card'));
    final handoverRow = find.ancestor(
      of: find.textContaining('Cash paid at the station'),
      matching: find.byType(Row),
    );
    // Smart-selected the non-zero SETTLED trip instead of index 0 (0.00 ETB).
    // 1,300.00 ETB appears in the scene overlay, summary bar, payout hero card, and gross fares row.
    expect(find.text('1,300.00 ETB'), findsNWidgets(4));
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
    expect(find.text('View Payment Summary'), findsOneWidget);

    await tester.tap(receiptBtn);
    await tester.pumpAndSettle();
    expect(find.text('Payment Summary'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    final dec23Chip = find.textContaining('Dec 23 · 0 ETB');
    await tester.scrollUntilVisible(dec23Chip, -200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(dec23Chip);
    await tester.pumpAndSettle();
    expect(find.text('0.00 ETB'), findsAtLeastNWidgets(1));
  });

  testWidgets('VehicleStatusScreen shows exact three inspection rows for approved, rejected and never-inspected vehicles',
      (tester) async {
    useTallWindow(tester);
    final cases = <({
      String name,
      String? decision,
      String? code,
      String expectedSlipHeader,
      String expectedCheckStatus,
      Color expectedCheckColor,
      String? forbiddenCode,
    })>[
      (
        name: 'approved',
        decision: 'Approved',
        code: 'APR-1904',
        expectedSlipHeader: 'APR-1904',
        expectedCheckStatus: 'Passed',
        expectedCheckColor: AppTheme.successFg,
        forbiddenCode: null,
      ),
      (
        name: 'rejected',
        decision: 'Rejected',
        code: 'APR-9999',
        expectedSlipHeader: 'Failed',
        expectedCheckStatus: 'Failed',
        expectedCheckColor: AppTheme.dangerFg,
        forbiddenCode: 'APR-9999',
      ),
      (
        name: 'never-inspected',
        decision: null,
        code: 'APR-8888',
        expectedSlipHeader: 'Not inspected',
        expectedCheckStatus: 'Not inspected',
        expectedCheckColor: AppTheme.textMuted,
        forbiddenCode: 'APR-8888',
      ),
      (
        name: 'unknown-decision',
        decision: 'Pending',
        code: 'APR-7777',
        expectedSlipHeader: 'Not inspected',
        expectedCheckStatus: 'Not inspected',
        expectedCheckColor: AppTheme.textMuted,
        forbiddenCode: 'APR-7777',
      ),
    ];

    for (final c in cases) {
      final profile = sampleComplianceProfile(
        vehicles: [
          sampleVehicle(
            isPermitValid: true,
            latestApprovalCode: c.code,
            latestApprovalDecision: c.decision,
          ),
        ],
      );
      final state = VehicleComplianceState.fromProfile(profile);
      expect(state.checklist, hasLength(3), reason: c.name);

      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey('vehicle-${c.name}'),
          home: Scaffold(
            body: VehicleStatusScreen(
              languageController: LanguageController(),
              initialState: state,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Tires'), findsNothing, reason: c.name);
      expect(find.textContaining('First Aid'), findsNothing, reason: c.name);
      expect(find.text('APR-READY'), findsNothing, reason: c.name);
      if (c.forbiddenCode != null) {
        expect(find.text(c.forbiddenCode!), findsNothing, reason: c.name);
      }

      final slipRow = _spaceBetweenRowFor('APR CAPABILITY SLIP');
      expect(
        find.descendant(of: slipRow, matching: find.text(c.expectedSlipHeader)),
        findsOneWidget,
        reason: c.name,
      );

      final permitRow = _checklistItemFor('Route Operating Permit');
      expect(
        find.descendant(of: permitRow, matching: find.text('Active')),
        findsOneWidget,
        reason: c.name,
      );

      final licenseRow = _checklistItemFor('Driver License (PSV-ETH-A-49201)');
      expect(
        find.descendant(of: licenseRow, matching: find.text('Valid')),
        findsOneWidget,
        reason: c.name,
      );

      final checkRow = _checklistItemFor('Last station check');
      final statusFinder = find.descendant(
        of: checkRow,
        matching: find.text(c.expectedCheckStatus),
      );
      expect(statusFinder, findsOneWidget, reason: c.name);
      final statusText = tester.widget<Text>(statusFinder);
      expect(statusText.style?.color, equals(c.expectedCheckColor), reason: c.name);
      if (c.expectedCheckColor == AppTheme.textMuted) {
        expect(statusText.style?.color, isNot(equals(AppTheme.successFg)), reason: c.name);
        expect(statusText.style?.color, isNot(equals(AppTheme.dangerFg)), reason: c.name);
      }
    }
  });

  testWidgets('VehicleStatusScreen switching vehicle updates all three inspection rows and approval code',
      (tester) async {
    useTallWindow(tester);
    final profile = sampleComplianceProfile(
      vehicles: [
        sampleVehicle(
          id: 'veh-1',
          plateNo: 'ET-3-B4821',
          seatCapacity: 22,
          isPermitValid: true,
          latestApprovalCode: 'APR-1904',
          latestApprovalDecision: 'Approved',
        ),
        sampleVehicle(
          id: 'veh-2',
          plateNo: 'ET-3-A9012',
          seatCapacity: 14,
          isPermitValid: false,
          complianceStatus: 'FLAGGED',
          latestApprovalCode: 'APR-9999',
          latestApprovalDecision: 'Rejected',
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VehicleStatusScreen(
            languageController: LanguageController(),
            initialState: VehicleComplianceState.fromProfile(profile),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: _spaceBetweenRowFor('APR CAPABILITY SLIP'), matching: find.text('APR-1904')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _checklistItemFor('Route Operating Permit'), matching: find.text('Active')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _checklistItemFor('Last station check'), matching: find.text('Passed')),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithText(ChoiceChip, 'ET-3-A9012'));
    await tester.pumpAndSettle();

    expect(find.text('APR-1904'), findsNothing);
    expect(find.text('APR-9999'), findsNothing);
    expect(
      find.descendant(
        of: _spaceBetweenRowFor('APR CAPABILITY SLIP'),
        matching: find.text('Failed'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _checklistItemFor('Route Operating Permit'), matching: find.text('Expired')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _checklistItemFor('Driver License (PSV-ETH-A-49201)'), matching: find.text('Valid')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _checklistItemFor('Last station check'), matching: find.text('Failed')),
      findsOneWidget,
    );
  });

  testWidgets('VehicleStatusScreen handles no vehicle without showing expired permit or fake seat limit',
      (tester) async {
    useTallWindow(tester);
    final verifiedNoVehicle = sampleComplianceProfile(vehicles: const []);
    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('verified-no-vehicle'),
        home: Scaffold(
          body: VehicleStatusScreen(
            languageController: LanguageController(),
            initialState: VehicleComplianceState.fromProfile(verifiedNoVehicle),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: _checklistItemFor('Route Operating Permit'), matching: find.text('No Vehicle')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _checklistItemFor('Route Operating Permit'), matching: find.text('Expired')),
      findsNothing,
    );
    expect(
      find.descendant(of: _checklistItemFor('Last station check'), matching: find.text('Not inspected')),
      findsOneWidget,
    );

    final blockedNoVehicle = sampleComplianceProfile(
      vehicles: const [],
      canAnnounceTrip: false,
      aprStatus: 'BLOCKED',
      complianceMessages: const [],
    );
    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('blocked-no-vehicle'),
        home: Scaffold(
          body: VehicleStatusScreen(
            languageController: LanguageController(),
            initialState: VehicleComplianceState.fromProfile(blockedNoVehicle),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Trip announcements and departures are locked until renewed by your Station Operator.'),
      findsOneWidget,
    );
    expect(find.text('Seat Limit Check'), findsNothing);
    expect(find.textContaining('Max '), findsNothing);
    expect(find.textContaining('44'), findsNothing);
  });

  testWidgets('CheckoutSummaryScreen without a service shows empty state and no demo data',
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
    await tester.pumpAndSettle();

    expect(find.text('No trip payments yet.'), findsOneWidget);
    expect(find.textContaining('Olit Oljira'), findsNothing);
    expect(find.textContaining('Fita Alemayehu'), findsNothing);
    expect(find.textContaining('ET-3-B4821'), findsNothing);
    expect(find.textContaining('24,700'), findsNothing);
    expect(find.textContaining('5,200'), findsNothing);
    expect(find.textContaining('STL-2026-0418'), findsNothing);
  });
}
