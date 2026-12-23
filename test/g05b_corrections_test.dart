import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/network/api_client.dart';
import 'package:safar_driver_mobile/core/storage/local_cache.dart';
import 'package:safar_driver_mobile/features/auth/screens/login_screen.dart';
import 'package:safar_driver_mobile/features/auth/services/auth_service.dart';
import 'package:safar_driver_mobile/features/dashboard/screens/driver_home_screen.dart';
import 'package:safar_driver_mobile/features/dashboard/services/dashboard_service.dart';
import 'package:safar_driver_mobile/features/earnings/screens/checkout_summary_screen.dart';
import 'package:safar_driver_mobile/features/earnings/services/earnings_service.dart';
import 'package:safar_driver_mobile/features/trips/models/trip_model.dart';
import 'package:safar_driver_mobile/features/trips/screens/assigned_trips_screen.dart';
import 'package:safar_driver_mobile/features/trips/screens/trip_manifest_screen.dart';
import 'package:safar_driver_mobile/features/vehicle/models/vehicle_model.dart';
import 'package:safar_driver_mobile/features/vehicle/screens/vehicle_status_screen.dart';
import 'package:safar_driver_mobile/shared/models/driver_model.dart';
import 'package:safar_driver_mobile/shared/widgets/status_badge.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _LockingAuthService extends AuthService {
  _LockingAuthService()
      : super(apiClient: ApiClient(), localCache: LocalCache());

  @override
  Future<AuthSessionResult> login({
    required String phone,
    required String password,
    bool keepShiftActive = true,
  }) async {
    throw const ApiException(
      statusCode: 423,
      code: 'ACCOUNT_LOCKED',
      message: 'Account locked',
      details: <String, dynamic>{'remainingSeconds': 900},
    );
  }

  @override
  Future<void> updateLanguage(String preferredLang) async {}
}

DriverModel _buildDriver({bool validLicense = true}) {
  return DriverModel(
    id: 'drv-1',
    name: 'Abebe Kebede',
    phone: '+251911482910',
    preferredLang: 'EN',
    isActive: true,
    nationalId: 'NID-123456',
    licenseNo: 'LIC-9988',
    licenseExpiry: validLicense
        ? DateTime.now().add(const Duration(days: 180))
        : DateTime.now().subtract(const Duration(days: 30)),
    registeredByOperatorId: 'op-1',
  );
}

DriverVehicleSummary _buildVehicle({
  required String id,
  required String plateNo,
  int seatCapacity = 44,
  bool isPermitValid = true,
  String? decision,
  String? approvalCode,
  String? approvalReason,
}) {
  return DriverVehicleSummary(
    id: id,
    plateNo: plateNo,
    seatCapacity: seatCapacity,
    permitExpiry: isPermitValid
        ? DateTime.now().add(const Duration(days: 120))
        : DateTime.now().subtract(const Duration(days: 10)),
    isPermitValid: isPermitValid,
    complianceStatus: isPermitValid ? 'ACTIVE' : 'FLAGGED',
    latestApprovalCode: approvalCode,
    latestApprovalDecision: decision,
    latestApprovalReason: approvalReason,
  );
}

DemandResponse _buildDemand({
  int outboundWaiting = 15,
  int returnWaiting = 10,
}) {
  return DemandResponse(
    date: '2026-12-23',
    isEmpty: outboundWaiting == 0 && returnWaiting == 0,
    corridors: [
      CorridorDemand(
        corridorKey: 'aa-adama',
        label: 'Addis → Adama',
        officialFareEtb: 250,
        distanceKm: 100,
        totalWaiting: outboundWaiting + returnWaiting,
        outbound: DirectionDemand(
          routeId: 'rt-out',
          origin: 'Addis Ababa',
          originStationName: 'Main Terminal',
          destination: 'Adama',
          destinationStationName: 'Adama Terminal',
          officialFareEtb: 250,
          reservedSeats: outboundWaiting,
          requestedSeats: 0,
          totalWaiting: outboundWaiting,
          timeWindows: const [
            DemandTimeSlot(
              windowKey: 'morning',
              label: '08:00',
              reservedSeats: 10,
              requestedSeats: 5,
              totalWaiting: 15,
            ),
          ],
        ),
        returnDirection: DirectionDemand(
          routeId: 'rt-ret',
          origin: 'Adama',
          originStationName: 'Adama Terminal',
          destination: 'Addis Ababa',
          destinationStationName: 'Main Terminal',
          officialFareEtb: 250,
          reservedSeats: returnWaiting,
          requestedSeats: 0,
          totalWaiting: returnWaiting,
          timeWindows: const [],
        ),
      ),
    ],
  );
}

StatusBadge _findStatusBadgeByLabel(WidgetTester tester, String label) {
  final finder = find.ancestor(
    of: find.text(label),
    matching: find.byType(StatusBadge),
  );
  expect(finder, findsOneWidget);
  return tester.widget<StatusBadge>(finder);
}

void _setTallViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Model defaults avoid invented values', () {
    test('stationName defaults to empty string and capacity defaults to 0', () {
      final settlement = TripSettlementModel.fromJson(<String, dynamic>{});
      final profile = DriverComplianceProfile.fromJson(<String, dynamic>{});
      final trip = DriverTripModel.fromJson(<String, dynamic>{});
      final vehicle = DriverVehicleSummary.fromJson(<String, dynamic>{});
      final manifest = TripManifestResponse.fromJson(<String, dynamic>{});

      expect(settlement.stationName, '');
      expect(profile.stationName, '');
      expect(trip.capacity, 0);
      expect(vehicle.seatCapacity, 0);
      expect(manifest.trip.capacity, 0);
    });
  });

  group('VehicleStatusScreen compliance per selected vehicle', () {
    testWidgets(
      'switches both ways between Approved and Rejected vehicles using normal view and checklist',
      (WidgetTester tester) async {
        _setTallViewport(tester);
        final lang = LanguageController('EN');
        final approved = _buildVehicle(
          id: 'v-1',
          plateNo: 'ET-11111',
          decision: 'Approved',
          approvalCode: 'APR-7788',
        );
        final rejected = _buildVehicle(
          id: 'v-2',
          plateNo: 'ET-22222',
          decision: 'Rejected',
          approvalReason: 'Brake check failed',
        );
        final profile = DriverComplianceProfile(
          driver: _buildDriver(),
          stationName: 'Adama',
          operatorName: 'Operator One',
          vehicles: [approved, rejected],
          canAnnounceTrip: true,
          aprStatus: 'READY',
          complianceMessages: const [],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: VehicleStatusScreen(
                languageController: lang,
                initialState: VehicleComplianceState.fromProfile(profile),
              ),
            ),
          ),
        );

        // Initially Approved vehicle is selected.
        final verifiedBadge = _findStatusBadgeByLabel(tester, 'Verified');
        expect(verifiedBadge.tone, StatusTone.success);
        expect(find.byKey(const Key('apr_blocked_card')), findsNothing);
        expect(find.byKey(const Key('rejected_inspection_note')), findsNothing);
        expect(find.byKey(const Key('apr_checklist_card')), findsOneWidget);
        expect(find.text('APR-7788'), findsOneWidget);
        expect(find.text('Passed'), findsOneWidget);

        // Switch to Rejected vehicle: stays in normal view with Failed badge, never Verified.
        await tester.tap(find.text('ET-22222'));
        await tester.pump();

        final failedBadge = _findStatusBadgeByLabel(tester, 'Failed');
        expect(failedBadge.tone, StatusTone.danger);
        expect(find.text('Verified'), findsNothing);
        expect(find.byKey(const Key('apr_blocked_card')), findsNothing);
        expect(find.byKey(const Key('rejected_inspection_note')), findsOneWidget);
        expect(
          find.text(AppLocalizations.translate('EN', 'rejected_inspection_note')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('apr_checklist_card')), findsOneWidget);
        expect(find.text('Route Operating Permit'), findsOneWidget);
        expect(find.text('Driver License (LIC-9988)'), findsOneWidget);
        expect(find.text('Last station check'), findsOneWidget);
        expect(find.text('Failed'), findsWidgets);

        // Switch back to Approved vehicle.
        await tester.tap(find.text('ET-11111'));
        await tester.pump();

        final restoredBadge = _findStatusBadgeByLabel(tester, 'Verified');
        expect(restoredBadge.tone, StatusTone.success);
        expect(find.byKey(const Key('apr_blocked_card')), findsNothing);
        expect(find.byKey(const Key('rejected_inspection_note')), findsNothing);
        expect(find.byKey(const Key('apr_checklist_card')), findsOneWidget);
        expect(find.text('APR-7788'), findsOneWidget);
      },
    );

    testWidgets(
      'never-inspected vehicle stays in normal view and never shows Verified badge',
      (WidgetTester tester) async {
        _setTallViewport(tester);
        final lang = LanguageController('EN');
        final profile = DriverComplianceProfile(
          driver: _buildDriver(),
          stationName: 'Adama',
          operatorName: 'Operator One',
          vehicles: [
            _buildVehicle(
              id: 'v-new',
              plateNo: 'ET-33333',
              decision: null,
              approvalCode: null,
            ),
          ],
          canAnnounceTrip: true,
          aprStatus: 'READY',
          complianceMessages: const [],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: VehicleStatusScreen(
                languageController: lang,
                initialState: VehicleComplianceState.fromProfile(profile),
              ),
            ),
          ),
        );

        expect(find.byKey(const Key('apr_blocked_card')), findsNothing);
        expect(find.byKey(const Key('apr_checklist_card')), findsOneWidget);
        expect(find.text('Verified'), findsNothing);

        final badge = _findStatusBadgeByLabel(tester, 'Not inspected');
        expect(
          badge.tone == StatusTone.neutral || badge.tone == StatusTone.warning,
          isTrue,
        );
      },
    );

    testWidgets(
      'handles missing station name and 0 seat capacity cleanly in blocked view',
      (WidgetTester tester) async {
        _setTallViewport(tester);
        final lang = LanguageController('EN');
        final profile = DriverComplianceProfile(
          driver: _buildDriver(validLicense: false),
          stationName: '',
          operatorName: 'Operator One',
          vehicles: [
            _buildVehicle(
              id: 'v-zero',
              plateNo: 'ET-44444',
              seatCapacity: 0,
              isPermitValid: false,
              decision: 'Rejected',
            ),
          ],
          canAnnounceTrip: false,
          aprStatus: 'BLOCKED',
          complianceMessages: const [],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: VehicleStatusScreen(
                languageController: lang,
                initialState: VehicleComplianceState.fromProfile(profile),
              ),
            ),
          ),
        );

        expect(find.byKey(const Key('apr_blocked_card')), findsOneWidget);
        expect(find.byKey(const Key('apr_checklist_card')), findsOneWidget);
        expect(find.textContaining('0 Seats'), findsNothing);
        expect(find.textContaining('Max 0'), findsNothing);
        expect(find.textContaining('ET-44444 •'), findsNothing);
        expect(find.textContaining('  '), findsNothing);
        expect(find.text('Contact your Station Operator'), findsOneWidget);
        expect(find.text('Expired'), findsNWidgets(2));
        expect(find.text('Failed'), findsWidgets);

        await tester.tap(find.text('Contact your Station Operator'));
        await tester.pump();
        expect(find.text('Station Operator'), findsOneWidget);
      },
    );
  });

  group('Missing station name and capacity across screens', () {
    testWidgets(
      'DriverHomeScreen hides progress bar, omits stray separator, and blocks announce sheet when capacity is 0',
      (WidgetTester tester) async {
        _setTallViewport(tester);
        final lang = LanguageController('EN');
        final profile = DriverComplianceProfile(
          driver: _buildDriver(),
          stationName: '',
          operatorName: 'Operator One',
          vehicles: [
            _buildVehicle(
              id: 'v-0',
              plateNo: 'ET-55555',
              seatCapacity: 0,
              decision: 'Approved',
            ),
          ],
          canAnnounceTrip: true,
          aprStatus: 'READY',
          complianceMessages: const [],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: DriverHomeScreen(
                dashboardService: DashboardService(
                  apiClient: ApiClient(),
                  localCache: LocalCache(),
                ),
                languageController: lang,
                initialProfile: profile,
                initialDemand: _buildDemand(outboundWaiting: 15, returnWaiting: 10),
              ),
            ),
          ),
        );

        expect(find.text('ET-55555'), findsOneWidget);
        expect(find.textContaining('ET-55555 •'), findsNothing);
        expect(find.textContaining('0 Seats'), findsNothing);
        expect(find.byType(LinearProgressIndicator), findsNothing);

        await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
        await tester.pump();

        expect(
          find.text(
            AppLocalizations.translate('EN', 'announce_unknown_capacity'),
          ),
          findsOneWidget,
        );
        expect(find.byKey(const Key('publish_trip_confirm_btn')), findsNothing);
      },
    );

    testWidgets(
      'DriverHomeScreen scales demand progress bar using primary vehicle seat capacity',
      (WidgetTester tester) async {
        _setTallViewport(tester);
        final lang = LanguageController('EN');
        final profile = DriverComplianceProfile(
          driver: _buildDriver(),
          stationName: 'Adama',
          operatorName: 'Operator One',
          vehicles: [
            _buildVehicle(
              id: 'v-30',
              plateNo: 'ET-66666',
              seatCapacity: 30,
              decision: 'Approved',
            ),
          ],
          canAnnounceTrip: true,
          aprStatus: 'READY',
          complianceMessages: const [],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: DriverHomeScreen(
                languageController: lang,
                initialProfile: profile,
                initialDemand: _buildDemand(outboundWaiting: 15, returnWaiting: 6),
              ),
            ),
          ),
        );

        final bars = tester
            .widgetList<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .toList();
        expect(bars.length, 2);
        expect(bars[0].value, closeTo(15 / 30, 0.001));
        expect(bars[1].value, closeTo(6 / 30, 0.001));
      },
    );

    testWidgets(
      'AssignedTripsScreen and TripManifestScreen omit seat total and percentage when capacity is 0',
      (WidgetTester tester) async {
        _setTallViewport(tester);
        final lang = LanguageController('EN');
        const trip = DriverTripModel(
          id: 'trip-1',
          origin: 'Addis',
          destination: 'Adama',
          route: 'Addis → Adama',
          departureTime: '08:00',
          plateNo: 'ET-77777',
          bookedSeats: 12,
          capacity: 0,
          officialFareEtb: 250,
          status: 'Announced',
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AssignedTripsScreen(
                trips: const [trip],
                languageController: lang,
                onOpenManifest: (_) {},
              ),
            ),
          ),
        );

        expect(find.byType(LinearProgressIndicator), findsNothing);
        expect(find.textContaining('/0'), findsNothing);
        expect(find.textContaining('%'), findsNothing);
        expect(find.textContaining('12 seats'), findsWidgets);

        await tester.pumpWidget(
          MaterialApp(
            home: TripManifestScreen(
              tripId: trip.id,
              languageController: lang,
              initialManifest: const TripManifestResponse(
                trip: trip,
                manifest: [],
              ),
            ),
          ),
        );

        expect(find.text('12 Seats'), findsOneWidget);
        expect(find.textContaining('/ 0'), findsNothing);
      },
    );

    testWidgets(
      'CheckoutSummaryScreen formats empty stationName naturally for pending and settled trips',
      (WidgetTester tester) async {
        _setTallViewport(tester);
        final lang = LanguageController('EN');

        const pendingItem = TripSettlementModel(
          tripId: 'trip-p',
          origin: 'Addis',
          destination: 'Adama',
          routeLabel: 'Addis → Adama',
          stationName: '',
          plateNo: 'ET-88888',
          tripStatus: 'Arrived',
          officialFareEtb: 250,
          paidPassengers: 4,
          grossFaresEtb: 1000,
          mobileMoneyPax: 2,
          mobileMoneyEtb: 500,
          walkInCashPax: 2,
          walkInCashEtb: 500,
          netDriverPayoutEtb: 1000,
          cashHandoverEtb: 500,
          settlementStatus: 'PENDING',
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CheckoutSummaryScreen(
                key: const ValueKey('checkout-empty-station-pending'),
                languageController: lang,
                initialData: const SettlementsResponse(
                  totalNetPayoutEtb: 1000,
                  settledTripsCount: 0,
                  pendingTripsCount: 1,
                  settlements: [pendingItem],
                ),
              ),
            ),
          ),
        );

        expect(
          find.text('Visit your station desk to finalize cash checkout.'),
          findsOneWidget,
        );
        expect(find.textContaining('Mercato'), findsNothing);
        expect(find.textContaining('  '), findsNothing);

        const settledItem = TripSettlementModel(
          tripId: 'trip-s',
          origin: 'Addis',
          destination: 'Adama',
          routeLabel: 'Addis → Adama',
          stationName: '',
          plateNo: 'ET-88888',
          tripStatus: 'Arrived',
          officialFareEtb: 250,
          paidPassengers: 4,
          grossFaresEtb: 1000,
          mobileMoneyPax: 2,
          mobileMoneyEtb: 500,
          walkInCashPax: 2,
          walkInCashEtb: 500,
          netDriverPayoutEtb: 1000,
          cashHandoverEtb: 500,
          settlementStatus: 'SETTLED',
          settlementId: 'STL-123',
          verifiedByOperatorName: 'Abebe Operator',
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CheckoutSummaryScreen(
                key: const ValueKey('checkout-empty-station-settled'),
                languageController: lang,
                initialData: const SettlementsResponse(
                  totalNetPayoutEtb: 1000,
                  settledTripsCount: 1,
                  pendingTripsCount: 0,
                  settlements: [settledItem],
                ),
              ),
            ),
          ),
        );

        expect(find.text('Confirmed by Abebe Operator.'), findsOneWidget);
        expect(find.textContaining('()'), findsNothing);
        expect(find.textContaining('Mercato'), findsNothing);
      },
    );
  });

  group('Locked login screen has no Mercato text in any language', () {
    for (final langCode in const ['EN', 'AM', 'AO']) {
      testWidgets(
        'no Mercato reference on locked login screen or operator dialog in $langCode',
        (WidgetTester tester) async {
          _setTallViewport(tester);
          final lang = LanguageController(langCode);
          final authService = _LockingAuthService();

          await tester.pumpWidget(
            MaterialApp(
              home: LoginScreen(
                authService: authService,
                languageController: lang,
                onAuthenticated: (_) {},
              ),
            ),
          );

          await tester.enterText(
            find.byKey(const Key('login_phone_field')),
            '+251911482910',
          );
          await tester.enterText(
            find.byKey(const Key('login_pin_field')),
            '000000',
          );
          await tester.tap(find.byKey(const Key('login_submit_button')));
          await tester.pump();
          await tester.pump();

          expect(find.byKey(const Key('login_lockout_card')), findsOneWidget);

          void expectNoMercato() {
            final allTexts = tester
                .widgetList<Text>(find.byType(Text))
                .map((w) => w.data ?? w.textSpan?.toPlainText() ?? '')
                .toList();
            for (final text in allTexts) {
              final lower = text.toLowerCase();
              expect(lower.contains('mercato'), isFalse, reason: text);
              expect(lower.contains('markaaatoo'), isFalse, reason: text);
              expect(lower.contains('markaato'), isFalse, reason: text);
              expect(text.contains('መርካቶ'), isFalse, reason: text);
            }
          }

          expectNoMercato();

          await tester.tap(find.text(lang.tr('contact_operator')));
          await tester.pump();

          expect(find.text(lang.tr('operator_desk_title')), findsOneWidget);
          expectNoMercato();
        },
      );
    }
  });

  group('LoginScreen fits at 320 and 420 wide in all languages', () {
    for (final langCode in const ['EN', 'AM', 'AO']) {
      for (final width in const [320.0, 420.0]) {
        testWidgets(
          'no overflow on normal or locked login screen in $langCode at ${width.toInt()}px',
          (WidgetTester tester) async {
            tester.view.physicalSize = Size(width, 900);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            final lang = LanguageController(langCode);
            final authService = _LockingAuthService();

            await tester.pumpWidget(
              MaterialApp(
                home: LoginScreen(
                  authService: authService,
                  languageController: lang,
                  onAuthenticated: (_) {},
                  onBackToLanding: () {},
                ),
              ),
            );
            await tester.pump();
            expect(tester.takeException(), isNull);

            await tester.enterText(
              find.byKey(const Key('login_phone_field')),
              '+251911482910',
            );
            await tester.enterText(
              find.byKey(const Key('login_pin_field')),
              '000000',
            );
            await tester.ensureVisible(
              find.byKey(const Key('login_submit_button')),
            );
            await tester.pump();
            await tester.tap(find.byKey(const Key('login_submit_button')));
            await tester.pump();
            await tester.pump();

            expect(find.byKey(const Key('login_lockout_card')), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  });
}
