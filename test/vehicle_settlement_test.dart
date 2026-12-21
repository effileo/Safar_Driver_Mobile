import 'dart:convert';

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

    expect(find.text('22,230.00 ETB'), findsOneWidget);
    expect(find.text('2,730.00 ETB'), findsOneWidget);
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
                'totalNetPayoutEtb': 1170,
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
                  'totalNetPayoutEtb': 22230,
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
                    'stationFeeRate': 0.10,
                    'stationFeeEtb': 2470,
                    'netDriverPayoutEtb': 22230,
                    'cashHandoverEtb': 1430,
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
    expect(live.totalNetPayoutEtb, 22230);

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
    expect(cached.settlements.first.netDriverPayoutEtb, 22230);
  });
}
