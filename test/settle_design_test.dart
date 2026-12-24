import 'dart:io';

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
import 'package:safar_driver_mobile/shared/widgets/highland.dart';
import 'package:shared_preferences/shared_preferences.dart';

const List<Size> _testSizes = <Size>[
  Size(360, 740),
  Size(420, 900),
  Size(1280, 800),
];

/// Loads bundled fonts including Outfit so layout tests use real metrics.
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

TripSettlementModel _settlement({
  required String tripId,
  required String status,
  required double settledTotalEtb,
  required double outstandingEtb,
  int unpaidPassengers = 0,
  String? settlementId,
  String? verifiedByOperatorName,
}) {
  return TripSettlementModel(
    tripId: tripId,
    origin: 'Addis Ababa',
    destination: 'Hawassa',
    routeLabel: 'Addis Ababa → Hawassa',
    stationName: 'Mercato Bus Terminal',
    plateNo: 'ET 3-B48210',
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
    netDriverPayoutEtb: 1300,
    cashHandoverEtb: 650,
    settledTotalEtb: settledTotalEtb,
    outstandingEtb: outstandingEtb,
    settlementStatus: status,
    settlementId: settlementId,
    verifiedByOperatorName: verifiedByOperatorName,
  );
}

Widget _buildHarness({
  required SettlementsResponse data,
  required LanguageController languageController,
  double? textScale,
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
    builder: textScale == null
        ? null
        : (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
              ),
              child: child!,
            ),
    home: Scaffold(
      body: CheckoutSummaryScreen(
        initialData: data,
        languageController: languageController,
      ),
    ),
  );
}

Finder _verticalListScrollable() => find.descendant(
      of: find.byType(ListView),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );

Future<void> _openAndCloseReceiptDialog(
  WidgetTester tester,
  LanguageController langCtrl, {
  required String reason,
}) async {
  final receiptBtn = find.byKey(const Key('download_receipt_btn'));
  await tester.scrollUntilVisible(
    receiptBtn,
    150,
    scrollable: _verticalListScrollable(),
  );
  await tester.ensureVisible(receiptBtn);
  await tester.pumpAndSettle();

  await tester.tap(receiptBtn);
  await tester.pumpAndSettle();

  expect(find.byType(AlertDialog), findsOneWidget, reason: reason);
  expect(
    find.text(langCtrl.tr('receipt_summary_title')),
    findsOneWidget,
    reason: reason,
  );
  expect(tester.takeException(), isNull, reason: reason);

  await tester.tap(find.text(langCtrl.tr('done_btn')));
  await tester.pumpAndSettle();
  expect(find.byType(AlertDialog), findsNothing, reason: reason);
  expect(tester.takeException(), isNull, reason: reason);
}

void main() {
  setUpAll(_loadAppFonts);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('ClimbScene pure positioning & widget', () {
    test('climbPoint is monotonic in x and keeps bus inside [0, width] at 0, 0.38, and 1', () {
      const double busHalfW = 100 * climbBusScale;
      const double busMaxH = 107 * climbBusScale;
      for (final width in <double>[320, 360, 420, 640, 1280]) {
        final size = Size(width, 330);
        final p0 = climbPoint(size, 0.0);
        final p38 = climbPoint(size, 0.38);
        final p100 = climbPoint(size, 1.0);

        expect(p0.dx, lessThan(p38.dx));
        expect(p38.dx, lessThan(p100.dx));

        expect(p0.dx - busHalfW, greaterThanOrEqualTo(0));
        expect(p0.dx + busHalfW, lessThanOrEqualTo(width));
        expect(p38.dx - busHalfW, greaterThanOrEqualTo(0));
        expect(p38.dx + busHalfW, lessThanOrEqualTo(width));
        expect(p100.dx - busHalfW, greaterThanOrEqualTo(0));
        expect(p100.dx + busHalfW, lessThanOrEqualTo(width));

        for (final p in <Offset>[p0, p38, p100]) {
          expect(p.dy - busMaxH, greaterThanOrEqualTo(0));
          expect(p.dy, lessThanOrEqualTo(330));
        }

        expect(climbPoint(size, -0.5), equals(p0));
        expect(climbPoint(size, 1.5), equals(p100));
      }
    });

    testWidgets('ClimbScene hides label when showProgress is false and exposes Semantics when true',
        (tester) async {
      final semantics = tester.ensureSemantics();

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                SizedBox(
                  height: 160,
                  child: ClimbScene(0, showProgress: false),
                ),
                SizedBox(
                  height: 160,
                  child: ClimbScene(
                    500 / 1300,
                    semanticLabel: '500 of 1,300 ETB received',
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      final climbFinder = find.byType(ClimbScene);
      expect(climbFinder, findsNWidgets(2));
      expect(
        find.descendant(
          of: climbFinder.at(0),
          matching: find.byType(HighlandScene),
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('500 of 1,300 ETB received'),
        findsOneWidget,
      );
      expect(tester.getSize(climbFinder.at(1)).height, 160);
      semantics.dispose();
    });
  });

  group('Settle screen design matrix', () {
    final scenarios = <({
      String name,
      SettlementsResponse data,
      String paidText,
      String totalText,
    })>[
      (
        name: 'settled',
        data: SettlementsResponse(
          totalNetPayoutEtb: 1300,
          totalOutstandingEtb: 0,
          settledTripsCount: 1,
          partialTripsCount: 0,
          pendingTripsCount: 0,
          settlements: [
            _settlement(
              tripId: 'TRP-SETTLED-01',
              status: 'SETTLED',
              settledTotalEtb: 1300,
              outstandingEtb: 0,
              settlementId: 'STL-SET-01',
              verifiedByOperatorName: 'Olit Oljira',
            ),
          ],
        ),
        paidText: '1,300',
        totalText: '1,300',
      ),
      (
        name: 'partial_500_of_1300',
        data: SettlementsResponse(
          totalNetPayoutEtb: 1300,
          totalOutstandingEtb: 800,
          settledTripsCount: 0,
          partialTripsCount: 1,
          pendingTripsCount: 0,
          settlements: [
            _settlement(
              tripId: 'TRP-PARTIAL-01',
              status: 'PARTIAL',
              settledTotalEtb: 500,
              outstandingEtb: 800,
              settlementId: 'STL-PART-01',
              verifiedByOperatorName: 'Selam',
            ),
          ],
        ),
        paidText: '500',
        totalText: '1,300',
      ),
      (
        name: 'pending',
        data: SettlementsResponse(
          totalNetPayoutEtb: 1300,
          totalOutstandingEtb: 1300,
          settledTripsCount: 0,
          partialTripsCount: 0,
          pendingTripsCount: 1,
          settlements: [
            _settlement(
              tripId: 'TRP-PENDING-01',
              status: 'PENDING',
              settledTotalEtb: 0,
              outstandingEtb: 1300,
            ),
          ],
        ),
        paidText: '0',
        totalText: '1,300',
      ),
    ];

    for (final scenario in scenarios) {
      testWidgets(
          '${scenario.name} renders and opens receipt dialog across sizes and languages',
          (tester) async {
        final semantics = tester.ensureSemantics();
        addTearDown(tester.view.reset);

        for (final size in _testSizes) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          for (final lang in AppConfig.supportedLanguages) {
            final langCtrl = LanguageController(lang);
            final reason =
                '${scenario.name} $lang at ${size.width}x${size.height}';

            await tester.pumpWidget(const SizedBox());
            await tester.pumpWidget(
              _buildHarness(
                data: scenario.data,
                languageController: langCtrl,
              ),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull, reason: reason);
            expect(
              find.byKey(const Key('payout_hero_card')),
              findsOneWidget,
              reason: reason,
            );

            final expectedRoadLabel = langCtrl
                .tr('money_road_label')
                .replaceAll('{paid}', scenario.paidText)
                .replaceAll('{total}', scenario.totalText);
            expect(
              find.bySemanticsLabel(expectedRoadLabel),
              findsOneWidget,
              reason: reason,
            );

            await _openAndCloseReceiptDialog(
              tester,
              langCtrl,
              reason: reason,
            );
          }
        }
        semantics.dispose();
      });
    }

    testWidgets(
        'multi-trip summary strip and 1.3x text scale fit at 360x740 in EN, AM, AO',
        (tester) async {
      addTearDown(tester.view.reset);
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;

      final data = SettlementsResponse(
        totalNetPayoutEtb: 2600,
        totalOutstandingEtb: 2100,
        settledTripsCount: 0,
        partialTripsCount: 1,
        pendingTripsCount: 1,
        settlements: [
          _settlement(
            tripId: 'TRP-MULTI-PART',
            status: 'PARTIAL',
            settledTotalEtb: 500,
            outstandingEtb: 800,
            unpaidPassengers: 2,
            settlementId: 'STL-MULTI-01',
            verifiedByOperatorName: 'Selam',
          ),
          _settlement(
            tripId: 'TRP-MULTI-PEND',
            status: 'PENDING',
            settledTotalEtb: 0,
            outstandingEtb: 1300,
          ),
        ],
      );

      for (final lang in AppConfig.supportedLanguages) {
        final langCtrl = LanguageController(lang);
        final reason = 'multi-trip 1.3x $lang at 360x740';

        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          _buildHarness(
            data: data,
            languageController: langCtrl,
            textScale: 1.3,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull, reason: reason);
        expect(
          find.byKey(const Key('settlements_summary_bar')),
          findsOneWidget,
          reason: reason,
        );
        await _openAndCloseReceiptDialog(tester, langCtrl, reason: reason);
      }
    });
  });
}
