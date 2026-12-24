import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_driver_mobile/core/config/app_config.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/l10n/oromo_material_localizations.dart';
import 'package:safar_driver_mobile/core/theme/app_theme.dart';
import 'package:safar_driver_mobile/features/earnings/screens/checkout_summary_screen.dart';
import 'package:safar_driver_mobile/features/earnings/services/earnings_service.dart';
import 'package:safar_driver_mobile/features/earnings/widgets/climb_scene.dart';
import 'package:safar_driver_mobile/features/trips/models/trip_model.dart';
import 'package:safar_driver_mobile/features/vehicle/models/vehicle_model.dart';
import 'package:safar_driver_mobile/features/vehicle/screens/vehicle_status_screen.dart';
import 'package:safar_driver_mobile/features/vehicle/widgets/check_stamp.dart';
import 'package:safar_driver_mobile/features/vehicle/widgets/seat_plan.dart';
import 'package:safar_driver_mobile/shared/widgets/highland.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/sample_data.dart';
import 'tall_window.dart';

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

Widget _wrapApp({
  required LanguageController languageController,
  required Widget child,
  double textScale = 1.0,
}) {
  return MaterialApp(
    theme: AppTheme.light,
    locale: AppLocalizations.localeFor(languageController.lang),
    supportedLocales: const <Locale>[
      Locale('en'),
      Locale('am'),
      Locale('om'),
    ],
    localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
      OromoMaterialLocalizationsDelegate(),
      OromoWidgetsLocalizationsDelegate(),
      OromoCupertinoLocalizationsDelegate(),
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    builder: (context, widget) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: widget!,
    ),
    home: Scaffold(body: child),
  );
}

TripSettlementModel _sampleSettlement({
  String tripId = 'TRP-2026-0842',
  String status = 'PARTIAL',
  double netDriverPayoutEtb = 1300,
  double settledTotalEtb = 500,
  double outstandingEtb = 800,
  int unpaidPassengers = 0,
}) {
  return TripSettlementModel(
    tripId: tripId,
    origin: 'Addis Ababa',
    destination: 'Hawassa',
    routeLabel: 'Addis Ababa → Hawassa',
    stationName: 'Mercato Bus Terminal',
    plateNo: 'ET-3-B4821',
    plannedDeparture: DateTime.utc(2026, 12, 24, 8),
    tripStatus: 'Arrived',
    officialFareEtb: 650,
    paidPassengers: 2,
    unpaidPassengers: unpaidPassengers,
    grossFaresEtb: 1300,
    mobileMoneyPax: 1,
    mobileMoneyEtb: 650,
    walkInCashPax: 1,
    walkInCashEtb: 650,
    netDriverPayoutEtb: netDriverPayoutEtb,
    cashHandoverEtb: 650,
    settledTotalEtb: settledTotalEtb,
    outstandingEtb: outstandingEtb,
    settlementStatus: status,
    settlementId: 'STL-2026-0418',
    verifiedByOperatorName: 'Olit Oljira',
  );
}

void main() {
  setUpAll(_loadAppFonts);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Highland Vehicle', () {
    testWidgets('uses noon HighlandPage with sceneHeight 330, plate first, horizontal SeatPlan, and CheckStamps',
        (tester) async {
      useTallWindow(tester);
      final semantics = tester.ensureSemantics();
      final langCtrl = LanguageController('EN');
      final state = VehicleComplianceState.fromProfile(
        sampleComplianceProfile(
          vehicles: <DriverVehicleSummary>[
            sampleVehicle(
              plateNo: 'ET-3-B4821',
              seatCapacity: 15,
              latestApprovalCode: 'APR-1904',
              latestApprovalDecision: 'Approved',
            ),
          ],
        ),
      );

      await tester.pumpWidget(
        _wrapApp(
          languageController: langCtrl,
          child: VehicleStatusScreen(
            languageController: langCtrl,
            initialState: state,
            onOpenProfile: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      final page = tester.widget<HighlandPage>(find.byType(HighlandPage));
      expect(page.sceneHeight, 330);

      final scene = tester.widget<HighlandScene>(find.byType(HighlandScene));
      expect(scene.time, DayTime.noon);

      final plateRect = tester.getRect(find.text('ET-3-B4821'));
      final seatsRect = tester.getRect(find.text('15 Seats'));
      expect(plateRect.bottom, lessThan(seatsRect.top));

      final planSize = tester.getSize(find.byType(SeatPlan));
      expect(planSize.height, SeatPlan.planHeight);
      expect(planSize.width, greaterThan(planSize.height));
      expect(planSize.width, lessThanOrEqualTo(SeatPlan.maxPlanWidth));
      expect(
        find.bySemanticsLabel('Seat plan of the vehicle: 15 seats'),
        findsOneWidget,
      );

      final stamps = find.byType(CheckStamp);
      expect(stamps, findsNWidgets(3));
      for (var i = 0; i < 3; i++) {
        expect(tester.getSize(stamps.at(i)).width, 92);
      }

      semantics.dispose();
    });

    testWidgets('uses 56 px stamps in vertical list under 340 px and fits EN, AM, AO at 1.3x scale',
        (tester) async {
      addTearDown(tester.view.reset);
      final sizes = <Size>[
        const Size(320, 640),
        const Size(360, 740),
        const Size(1280, 800),
      ];
      final state = VehicleComplianceState.fromProfile(
        sampleComplianceProfile(
          vehicles: <DriverVehicleSummary>[
            sampleVehicle(
              seatCapacity: 44,
              latestApprovalDecision: 'Rejected',
            ),
          ],
        ),
      );

      for (final size in sizes) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        for (final lang in AppConfig.supportedLanguages) {
          final langCtrl = LanguageController(lang);
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            _wrapApp(
              languageController: langCtrl,
              textScale: size.width <= 360 ? 1.3 : 1.0,
              child: VehicleStatusScreen(
                key: ValueKey<String>('veh-$size-$lang'),
                languageController: langCtrl,
                initialState: state,
                onOpenProfile: () {},
              ),
            ),
          );
          await tester.pumpAndSettle();

          final checklist = find.byKey(const Key('apr_checklist_card'));
          await tester.scrollUntilVisible(
            checklist,
            150,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();

          final stamps = find.byType(CheckStamp);
          expect(stamps, findsNWidgets(3));
          final expectedStampSize = size.width < 340 ? 56.0 : 92.0;
          for (var i = 0; i < 3; i++) {
            expect(
              tester.getSize(stamps.at(i)).width,
              expectedStampSize,
              reason: '$lang at $size',
            );
          }

          final requestBtn = find.text(langCtrl.tr('request_reinspection_btn'));
          await tester.scrollUntilVisible(
            requestBtn,
            150,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'VehicleStatusScreen overflow $lang at $size',
          );
        }
      }
    });
  });

  group('Highland Settle', () {
    test('climbPoint stays monotonic in x and rotated bus stays within scene across 320..1280', () {
      const eps = 0.004;
      const w = 200 * climbBusScale;
      const h = 112 * climbBusScale; // -9..103 local y bounds

      for (final width in <double>[320, 360, 390, 420, 640, 1280]) {
        final size = Size(width, 330);
        final p0 = climbPoint(size, 0.0);
        final p38 = climbPoint(size, 0.38);
        final p100 = climbPoint(size, 1.0);

        expect(p0.dx, lessThan(p38.dx));
        expect(p38.dx, lessThan(p100.dx));

        for (final f in <double>[0.0, 0.38, 1.0]) {
          final p = climbPoint(size, f);
          final pA = climbPoint(size, math.max(0.0, f - eps));
          final pB = climbPoint(size, math.min(1.0, f + eps));
          final angle = math.atan2(pB.dy - pA.dy, pB.dx - pA.dx);
          final cosA = math.cos(angle);
          final sinA = math.sin(angle);

          // Corners of local [0, 200] x [-9, 103] relative to pivot (100, 98).
          const corners = <Offset>[
            Offset(-w / 2, -h + 5 * climbBusScale),
            Offset(w / 2, -h + 5 * climbBusScale),
            Offset(-w / 2, 5 * climbBusScale),
            Offset(w / 2, 5 * climbBusScale),
          ];
          for (final c in corners) {
            final rx = p.dx + c.dx * cosA - c.dy * sinA;
            final ry = (p.dy - 2) + c.dx * sinA + c.dy * cosA;
            expect(rx, greaterThanOrEqualTo(0), reason: 'width $width f=$f');
            expect(rx, lessThanOrEqualTo(width), reason: 'width $width f=$f');
            expect(ry, greaterThanOrEqualTo(0), reason: 'width $width f=$f');
            expect(ry, lessThanOrEqualTo(330), reason: 'width $width f=$f');
          }
        }
      }
    });

    testWidgets('uses dusk HighlandPage with ClimbScene, TibebBand ledger, and no semantics when total is 0',
        (tester) async {
      useTallWindow(tester);
      final semantics = tester.ensureSemantics();
      final langCtrl = LanguageController('EN');

      await tester.pumpWidget(
        _wrapApp(
          languageController: langCtrl,
          child: CheckoutSummaryScreen(
            languageController: langCtrl,
            initialData: SettlementsResponse(
              totalNetPayoutEtb: 0,
              settledTripsCount: 0,
              pendingTripsCount: 1,
              settlements: <TripSettlementModel>[
                _sampleSettlement(
                  status: 'PENDING',
                  netDriverPayoutEtb: 0,
                  settledTotalEtb: 0,
                  outstandingEtb: 0,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final page = tester.widget<HighlandPage>(find.byType(HighlandPage));
      expect(page.sceneHeight, 330);

      final scene = tester.widget<HighlandScene>(find.byType(HighlandScene));
      expect(scene.time, DayTime.dusk);
      expect(scene.semanticLabel, isNull);
      expect(find.bySemanticsLabel(RegExp('ETB received')), findsNothing);
      expect(find.byType(TibebBand), findsOneWidget);

      semantics.dispose();
    });

    testWidgets('partial tiles sit side by side at >= 340 and stack under 340 without overflow',
        (tester) async {
      addTearDown(tester.view.reset);
      final data = SettlementsResponse(
        totalNetPayoutEtb: 1300,
        totalOutstandingEtb: 800,
        settledTripsCount: 0,
        partialTripsCount: 1,
        pendingTripsCount: 0,
        settlements: <TripSettlementModel>[
          _sampleSettlement(unpaidPassengers: 1),
        ],
      );

      for (final size in <Size>[const Size(320, 640), const Size(360, 740)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        for (final lang in AppConfig.supportedLanguages) {
          final langCtrl = LanguageController(lang);
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            _wrapApp(
              languageController: langCtrl,
              textScale: 1.3,
              child: CheckoutSummaryScreen(
                key: ValueKey<String>('settle-$size-$lang'),
                languageController: langCtrl,
                initialData: data,
              ),
            ),
          );
          await tester.pumpAndSettle();

          final receivedRect = tester.getRect(
            find.text(langCtrl.tr('already_received_label')),
          );
          final pendingRect = tester.getRect(
            find.text(langCtrl.tr('still_to_be_paid_label')),
          );
          if (size.width < 340) {
            expect(
              receivedRect.bottom,
              lessThan(pendingRect.top),
              reason: 'stacked under 340 ($lang)',
            );
          } else {
            expect(
              receivedRect.right,
              lessThan(pendingRect.left),
              reason: 'side by side at >= 340 ($lang)',
            );
          }

          final receiptBtn = find.byKey(const Key('download_receipt_btn'));
          await tester.scrollUntilVisible(
            receiptBtn,
            150,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'CheckoutSummaryScreen overflow $lang at $size',
          );
        }
      }
    });
  });
}
