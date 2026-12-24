import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safar_driver_mobile/core/config/app_config.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/network/api_client.dart';
import 'package:safar_driver_mobile/core/storage/local_cache.dart';
import 'package:safar_driver_mobile/features/auth/services/auth_service.dart';
import 'package:safar_driver_mobile/features/trips/models/trip_model.dart';
import 'package:safar_driver_mobile/features/vehicle/models/vehicle_model.dart';
import 'package:safar_driver_mobile/features/vehicle/screens/vehicle_status_screen.dart';
import 'package:safar_driver_mobile/main.dart';
import 'package:safar_driver_mobile/shared/models/driver_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'tall_window.dart';

DriverModel _driver() => DriverModel(
      id: 'drv-1',
      name: 'Abebe Bikila',
      phone: '+251911000001',
      preferredLang: 'EN',
      isActive: true,
      nationalId: 'NID-1234',
      licenseNo: 'LIC-5678',
      licenseExpiry: DateTime.utc(2030, 1, 1),
      registeredByOperatorId: 'op-1',
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('7a. VehicleStatusScreen layout at 360px across EN, AM, AO', () {
    for (final blocked in [false, true]) {
      testWidgets(
        'no overflow at 360px width (blocked=$blocked) in EN, AM, AO',
        (tester) async {
          tester.view.physicalSize = const Size(360, 780);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          for (final lang in AppConfig.supportedLanguages) {
            final ctrl = LanguageController(lang);
            final profile = DriverComplianceProfile(
              driver: _driver(),
              stationName: 'Autobus Tera Main Terminal',
              operatorName: 'Station Operator',
              vehicles: [
                DriverVehicleSummary(
                  id: 'v1',
                  plateNo: 'ET-AA-12345',
                  seatCapacity: 45,
                  permitExpiry: DateTime.utc(2030, 1, 1),
                  isPermitValid: !blocked,
                  complianceStatus: blocked ? 'BLOCKED' : 'VERIFIED',
                  latestApprovalDecision: blocked ? 'Rejected' : 'Approved',
                  latestApprovalCode: blocked ? null : 'APR-2026-01',
                ),
              ],
              canAnnounceTrip: !blocked,
              aprStatus: blocked ? 'BLOCKED' : 'READY',
              complianceMessages: blocked
                  ? ['Permit renewal required before departure.']
                  : const [],
            );

            await tester.pumpWidget(
              MaterialApp(
                home: Scaffold(
                  body: VehicleStatusScreen(
                    languageController: ctrl,
                    initialState: VehicleComplianceState.fromProfile(profile),
                    onOpenProfile: () {},
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(
              tester.takeException(),
              isNull,
              reason: 'Overflow or layout exception in $lang (blocked=$blocked)',
            );
            expect(find.byKey(const Key('vehicle_profile_btn')), findsOneWidget);
          }
        },
      );
    }
  });

  group('7b. ApiClient reachability and cross-tab SavedDataNotice', () {
    test('ApiClient notifies reachable on HTTP error and unreachable on SocketException', () async {
      final events = <bool>[];
      var mode = 'ok';

      final client = ApiClient(
        baseUrl: 'http://localhost',
        onServerReachabilityChanged: events.add,
        client: MockClient((req) async {
          if (mode == 'down') {
            throw const SocketException('Connection refused');
          }
          if (mode == 'http_error') {
            return http.Response(
              jsonEncode({
                'error': {'code': 'VALIDATION_ERROR', 'message': 'Bad input'},
              }),
              400,
            );
          }
          return http.Response(jsonEncode({'data': {}}), 200);
        }),
      );

      await client.get('/api/drivers/me');
      mode = 'down';
      await expectLater(client.get('/api/drivers/me'), throwsA(isA<ApiException>()));
      mode = 'http_error';
      await expectLater(client.get('/api/drivers/me'), throwsA(isA<ApiException>()));

      expect(events, [true, false, true]);
    });

    testWidgets(
      'server stop shows SavedDataNotice on trips/settle/vehicle, recovery clears only after each tab loads new data',
      (tester) async {
    useTallWindow(tester);
        var serverMode = 'live';
        var tripsRequests = 0;
        var settlementsRequests = 0;
        var vehicleRequests = 0;

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/api/drivers/me')) {
            vehicleRequests++;
            if (serverMode == 'down') {
              throw const SocketException('Server down');
            }
            if (serverMode == 'http_500') {
              return http.Response(
                jsonEncode({'error': {'code': 'INTERNAL', 'message': 'err'}}),
                500,
              );
            }
            return http.Response(
              jsonEncode({
                'data': {
                  'driver': _driver().toJson(),
                  'registeredByOperator': {
                    'name': 'Op One',
                    'assignedStation': {'name': 'Autobus Tera'},
                  },
                  'vehicles': [
                    {
                      'id': 'v1',
                      'plateNo': 'ET-12345',
                      'seatCapacity': 45,
                      'permitExpiry': DateTime.utc(2030, 1, 1).toIso8601String(),
                      'isPermitValid': true,
                      'complianceStatus': 'VERIFIED',
                    },
                  ],
                  'compliance': {'canAnnounceTrip': true, 'aprStatus': 'READY'},
                },
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/api/drivers/demand')) {
            if (serverMode == 'down') {
              throw const SocketException('Server down');
            }
            if (serverMode == 'http_500') {
              return http.Response(
                jsonEncode({'error': {'code': 'INTERNAL', 'message': 'err'}}),
                500,
              );
            }
            return http.Response(
              jsonEncode({
                'data': {
                  'date': '2026-06-15',
                  'isEmpty': true,
                  'corridors': <dynamic>[],
                },
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/api/drivers/trips')) {
            tripsRequests++;
            if (serverMode == 'down') {
              throw const SocketException('Server down');
            }
            if (serverMode == 'http_500') {
              return http.Response(
                jsonEncode({'error': {'code': 'INTERNAL', 'message': 'err'}}),
                500,
              );
            }
            return http.Response(
              jsonEncode({'data': {'trips': <dynamic>[]}}),
              200,
            );
          }
          if (req.url.path.endsWith('/api/drivers/settlements')) {
            settlementsRequests++;
            if (serverMode == 'down') {
              throw const SocketException('Server down');
            }
            if (serverMode == 'http_500') {
              return http.Response(
                jsonEncode({'error': {'code': 'INTERNAL', 'message': 'err'}}),
                500,
              );
            }
            return http.Response(
              jsonEncode({
                'data': {
                  'summary': {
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
          return http.Response('{}', 404);
        });

        final apiClient = ApiClient(client: mockHttp, baseUrl: 'http://localhost');
        final session = AuthSessionResult(token: 'tok-1', driver: _driver());

        await tester.pumpWidget(
          SafarDriverApp(
            apiClient: apiClient,
            localCache: LocalCache(),
            initialSession: session,
            skipAutoRestore: true,
            forceOffline: false,
          ),
        );
        await tester.pumpAndSettle();

        // The refresh button has another name after an error or on saved data.
        Future<void> refreshDemand() async {
          for (final f in [
            find.byKey(const Key('saved_data_refresh_btn')),
            find.text('Retry'),
            find.text('Refresh Demand'),
          ]) {
            if (f.evaluate().isNotEmpty) {
              await tester.ensureVisible(f.first);
              await tester.tap(f.first);
              await tester.pumpAndSettle();
              return;
            }
          }
          fail('No refresh button on the demand page');
        }

        expect(find.byKey(const Key('demand_saved_data_notice')), findsNothing);

        // HTTP 500 while server is reachable does NOT mark other tabs as saved data
        serverMode = 'http_500';
        await refreshDemand();

        await tester.tap(find.byIcon(Icons.directions_bus_outlined));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('trips_saved_data_notice')), findsNothing);

        // Go back to Demand and simulate server stopping
        await tester.tap(find.byIcon(Icons.analytics_outlined));
        await tester.pumpAndSettle();
        serverMode = 'down';
        await refreshDemand();

        expect(find.byKey(const Key('demand_saved_data_notice')), findsOneWidget);

        // Server recovers and Demand refreshes successfully
        serverMode = 'live';
        await refreshDemand();
        expect(find.byKey(const Key('demand_saved_data_notice')), findsNothing);

        // Note: other tabs were NOT reloaded yet until opened; check request counts before opening
        final tripsBeforeOpen = tripsRequests;
        final settlementsBeforeOpen = settlementsRequests;
        final vehicleBeforeOpen = vehicleRequests;

        // Open Trips tab -> refreshes and clears trips_saved_data_notice after loading new data
        await tester.tap(find.byIcon(Icons.directions_bus_outlined));
        await tester.pumpAndSettle();
        expect(tripsRequests, greaterThan(tripsBeforeOpen));
        expect(find.byKey(const Key('trips_saved_data_notice')), findsNothing);

        // Open Settle tab -> refreshes and clears settlements_saved_data_notice
        await tester.tap(find.byIcon(Icons.payments_outlined));
        await tester.pumpAndSettle();
        expect(settlementsRequests, greaterThan(settlementsBeforeOpen));
        expect(find.byKey(const Key('settlements_saved_data_notice')), findsNothing);

        // Open Vehicle tab -> refreshes and clears vehicle_saved_data_notice
        await tester.tap(find.byIcon(Icons.verified_user_outlined));
        await tester.pumpAndSettle();
        expect(vehicleRequests, greaterThan(vehicleBeforeOpen));
        expect(find.byKey(const Key('vehicle_saved_data_notice')), findsNothing);

        // Stop server again while on Vehicle tab, then switch to Trips -> Trips shows SavedDataNotice!
        serverMode = 'down';
        await tester.tap(find.byIcon(Icons.analytics_outlined));
        await tester.pumpAndSettle();
        await refreshDemand();

        await tester.tap(find.byIcon(Icons.directions_bus_outlined));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('trips_saved_data_notice')), findsOneWidget);
        expect(find.byKey(const Key('saved_data_refresh_btn')), findsOneWidget);

        // Switching to Settle and Vehicle while server is still down also shows their SavedDataNotice
        await tester.tap(find.byIcon(Icons.payments_outlined));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('settlements_saved_data_notice')), findsOneWidget);

        await tester.tap(find.byIcon(Icons.verified_user_outlined));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('vehicle_saved_data_notice')), findsOneWidget);
      },
    );
  });
}
