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
import 'package:safar_driver_mobile/features/earnings/screens/checkout_summary_screen.dart';
import 'package:safar_driver_mobile/features/earnings/services/earnings_service.dart';
import 'package:safar_driver_mobile/shared/widgets/status_badge.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'tall_window.dart';

Map<String, dynamic> _tripJson({
  required String tripId,
  required String routeLabel,
  String stationName = 'Addis Merkato',
  String plateNo = 'AA-12345',
  double officialFareEtb = 200,
  int paidPassengers = 5,
  int? unpaidPassengers,
  double grossFaresEtb = 1000,
  int mobileMoneyPax = 2,
  double mobileMoneyEtb = 400,
  int walkInCashPax = 3,
  double walkInCashEtb = 600,
  double netDriverPayoutEtb = 1000,
  double cashHandoverEtb = 600,
  double? settledTotalEtb,
  double? outstandingEtb,
  String settlementStatus = 'PENDING',
  Map<String, dynamic>? settlement,
}) {
  return <String, dynamic>{
    'tripId': tripId,
    'origin': 'Addis Ababa',
    'destination': 'Hawassa',
    'routeLabel': routeLabel,
    'stationName': stationName,
    'plateNo': plateNo,
    'plannedDeparture': '2026-12-24T08:00:00.000Z',
    'tripStatus': 'Arrived',
    'officialFareEtb': officialFareEtb,
    'paidPassengers': paidPassengers,
    if (unpaidPassengers != null) 'unpaidPassengers': unpaidPassengers,
    'grossFaresEtb': grossFaresEtb,
    'mobileMoneyPax': mobileMoneyPax,
    'mobileMoneyEtb': mobileMoneyEtb,
    'walkInCashPax': walkInCashPax,
    'walkInCashEtb': walkInCashEtb,
    'netDriverPayoutEtb': netDriverPayoutEtb,
    'cashHandoverEtb': cashHandoverEtb,
    if (settledTotalEtb != null) 'settledTotalEtb': settledTotalEtb,
    if (outstandingEtb != null) 'outstandingEtb': outstandingEtb,
    'settlementStatus': settlementStatus,
    if (settlement != null) 'settlement': settlement,
  };
}

TripSettlementModel _tripModel({
  String tripId = 'trip-1',
  String routeLabel = 'Addis → Hawassa',
  String stationName = 'Addis Merkato',
  String plateNo = 'AA-12345',
  int paidPassengers = 5,
  int unpaidPassengers = 0,
  double netDriverPayoutEtb = 1000,
  double settledTotalEtb = 0,
  double outstandingEtb = 1000,
  String settlementStatus = 'PENDING',
  String? settlementId,
  String? verifiedByOperatorName,
}) {
  return TripSettlementModel(
    tripId: tripId,
    origin: 'Addis Ababa',
    destination: 'Hawassa',
    routeLabel: routeLabel,
    stationName: stationName,
    plateNo: plateNo,
    plannedDeparture: DateTime.utc(2026, 12, 24, 8),
    tripStatus: 'Arrived',
    officialFareEtb: 200,
    paidPassengers: paidPassengers,
    unpaidPassengers: unpaidPassengers,
    grossFaresEtb: 1000,
    mobileMoneyPax: 2,
    mobileMoneyEtb: 400,
    walkInCashPax: 3,
    walkInCashEtb: 600,
    netDriverPayoutEtb: netDriverPayoutEtb,
    cashHandoverEtb: 600,
    settledTotalEtb: settledTotalEtb,
    outstandingEtb: outstandingEtb,
    settlementStatus: settlementStatus,
    settlementId: settlementId,
    verifiedByOperatorName: verifiedByOperatorName,
  );
}

Widget _wrapScreen({
  required SettlementsResponse data,
  required LanguageController languageController,
  double? textScale,
}) {
  return MaterialApp(
    theme: AppTheme.light,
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

Future<void> _scrollToAndExpect(
  WidgetTester tester,
  Finder finder,
) async {
  await tester.scrollUntilVisible(
    finder,
    150,
    scrollable: _verticalListScrollable(),
  );
  await tester.pumpAndSettle();
  expect(finder, findsOneWidget);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('EarningsService settlement contract and fallbacks', () {
    test('parses new item and summary fields when present', () {
      final response = SettlementsResponse.fromJson(<String, dynamic>{
        'summary': <String, dynamic>{
          'totalNetPayoutEtb': 2200,
          'totalOutstandingEtb': 1400,
          'settledTripsCount': 1,
          'partialTripsCount': 1,
          'pendingTripsCount': 1,
        },
        'settlements': <Map<String, dynamic>>[
          _tripJson(
            tripId: 'trip-partial',
            routeLabel: 'Addis → Adama',
            netDriverPayoutEtb: 1000,
            unpaidPassengers: 2,
            settledTotalEtb: 600,
            outstandingEtb: 400,
            settlementStatus: 'PARTIAL',
            settlement: <String, dynamic>{
              'id': 'stl-part-1',
              'settledAmountEtb': 600,
              'verifiedByOperatorName': 'Selam',
            },
          ),
          _tripJson(
            tripId: 'trip-pending',
            routeLabel: 'Addis → Jimma',
            netDriverPayoutEtb: 1000,
            unpaidPassengers: 0,
            settledTotalEtb: 0,
            outstandingEtb: 1000,
            settlementStatus: 'PENDING',
          ),
        ],
      });

      expect(response.totalNetPayoutEtb, 2200);
      expect(response.totalOutstandingEtb, 1400);
      expect(response.settledTripsCount, 1);
      expect(response.partialTripsCount, 1);
      expect(response.pendingTripsCount, 1);

      final partial = response.settlements.first;
      expect(partial.unpaidPassengers, 2);
      expect(partial.settledTotalEtb, 600);
      expect(partial.outstandingEtb, 400);
      expect(partial.settlementStatus, 'PARTIAL');
    });

    test('applies fallbacks when new fields are missing in older answers', () {
      final response = SettlementsResponse.fromJson(<String, dynamic>{
        'summary': <String, dynamic>{
          'totalNetPayoutEtb': 2500,
          'settledTripsCount': 1,
          'pendingTripsCount': 1,
        },
        'settlements': <Map<String, dynamic>>[
          _tripJson(
            tripId: 'trip-old-settled',
            routeLabel: 'Addis → Hawassa',
            netDriverPayoutEtb: 1000,
            settlementStatus: 'SETTLED',
            settlement: <String, dynamic>{
              'id': 'stl-1',
              'settledAmountEtb': 1000,
              'verifiedByOperatorName': 'Abebe',
            },
          ),
          _tripJson(
            tripId: 'trip-old-partial-amount',
            routeLabel: 'Addis → Adama',
            netDriverPayoutEtb: 900,
            settlementStatus: 'PARTIAL',
            settlement: <String, dynamic>{
              'id': 'stl-2',
              'settledAmountEtb': 350,
            },
          ),
          _tripJson(
            tripId: 'trip-old-no-settlement',
            routeLabel: 'Addis → Jimma',
            netDriverPayoutEtb: 600,
            settlementStatus: 'PENDING',
          ),
          _tripJson(
            tripId: 'trip-overpaid-clamped',
            routeLabel: 'Addis → Dire Dawa',
            netDriverPayoutEtb: 400,
            settlementStatus: 'SETTLED',
            settlement: <String, dynamic>{
              'id': 'stl-3',
              'settledAmountEtb': 550,
            },
          ),
        ],
      });

      final settledItem = response.settlements[0];
      expect(settledItem.unpaidPassengers, 0);
      expect(settledItem.settledTotalEtb, 1000);
      expect(settledItem.outstandingEtb, 0);

      final partialAmountKey = response.settlements[1];
      expect(partialAmountKey.unpaidPassengers, 0);
      expect(partialAmountKey.settledTotalEtb, 350);
      expect(partialAmountKey.outstandingEtb, 550);

      final pendingNoObj = response.settlements[2];
      expect(pendingNoObj.unpaidPassengers, 0);
      expect(pendingNoObj.settledTotalEtb, 0);
      expect(pendingNoObj.outstandingEtb, 600);

      final overpaidClamped = response.settlements[3];
      expect(overpaidClamped.settledTotalEtb, 550);
      expect(overpaidClamped.outstandingEtb, 0);

      expect(response.partialTripsCount, 1);
      expect(response.totalOutstandingEtb, 1150);
    });

    test('reads cached old snapshot offline with fallbacks', () async {
      final cache = LocalCache();
      await cache.saveSettlementsSnapshot(<String, dynamic>{
        'summary': <String, dynamic>{
          'totalNetPayoutEtb': 750,
          'settledTripsCount': 0,
          'pendingTripsCount': 1,
        },
        'settlements': <Map<String, dynamic>>[
          _tripJson(
            tripId: 'trip-cached',
            routeLabel: 'Addis → Bahir Dar',
            netDriverPayoutEtb: 750,
            settlementStatus: 'PENDING',
            settlement: <String, dynamic>{
              'id': 'stl-cached',
              'settledAmountEtb': 250,
            },
          ),
        ],
      });

      final client = MockClient((_) async {
        throw const SocketException('offline');
      });
      final service = EarningsService(
        apiClient: ApiClient(client: client, baseUrl: 'http://localhost:3000'),
        localCache: cache,
      );

      final result = await service.fetchSettlements();
      expect(result.isFromCache, isTrue);
      expect(result.settlements.single.unpaidPassengers, 0);
      expect(result.settlements.single.settledTotalEtb, 250);
      expect(result.settlements.single.outstandingEtb, 500);
      expect(result.totalOutstandingEtb, 500);
      expect(result.partialTripsCount, 0);
    });

    test('fetches live payload from API and caches it', () async {
      final cache = LocalCache();
      final client = MockClient((_) async {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <String, dynamic>{
              'summary': <String, dynamic>{
                'totalNetPayoutEtb': 1500,
                'totalOutstandingEtb': 900,
                'settledTripsCount': 0,
                'partialTripsCount': 1,
                'pendingTripsCount': 0,
              },
              'settlements': <Map<String, dynamic>>[
                _tripJson(
                  tripId: 'trip-live-partial',
                  routeLabel: 'Addis → Hawassa',
                  netDriverPayoutEtb: 1500,
                  unpaidPassengers: 3,
                  settledTotalEtb: 600,
                  outstandingEtb: 900,
                  settlementStatus: 'PARTIAL',
                ),
              ],
            },
          }),
          200,
          headers: <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      });
      final service = EarningsService(
        apiClient: ApiClient(client: client, baseUrl: 'http://localhost:3000'),
        localCache: cache,
      );

      final result = await service.fetchSettlements();
      expect(result.isFromCache, isFalse);
      expect(result.partialTripsCount, 1);
      expect(result.totalOutstandingEtb, 900);
      expect(result.settlements.single.unpaidPassengers, 3);
      expect(result.settlements.single.settledTotalEtb, 600);
      expect(result.settlements.single.outstandingEtb, 900);
    });
  });

  group('CheckoutSummaryScreen settlement states', () {
    testWidgets('renders PARTIAL state with warning badge, received and outstanding amounts',
        (WidgetTester tester) async {
      final lang = LanguageController('EN');
      final data = SettlementsResponse(
        totalNetPayoutEtb: 1000,
        totalOutstandingEtb: 360,
        settledTripsCount: 0,
        partialTripsCount: 1,
        pendingTripsCount: 0,
        settlements: [
          _tripModel(
            tripId: 'trip-partial-1',
            netDriverPayoutEtb: 1000,
            settledTotalEtb: 640,
            outstandingEtb: 360,
            settlementStatus: 'PARTIAL',
            settlementId: 'STL-PART-01',
            verifiedByOperatorName: 'Dawit',
          ),
        ],
      );

      await tester.pumpWidget(_wrapScreen(data: data, languageController: lang));
      await tester.pumpAndSettle();

      final badgeFinder = find.byKey(const Key('settlement_status_badge'));
      expect(badgeFinder, findsOneWidget);
      final badge = tester.widget<StatusBadge>(badgeFinder);
      expect(badge.label, 'Partly settled');
      expect(badge.tone, StatusTone.warning);

      expect(find.text('Settled'), findsNothing);
      expect(find.text('Already received'), findsOneWidget);
      expect(find.text('640.00 ETB'), findsOneWidget);
      expect(find.text('Still to be paid'), findsOneWidget);
      expect(find.text('360.00 ETB'), findsOneWidget);
      expect(find.byKey(const Key('unpaid_passengers_notice')), findsNothing);

      final verifCard = find.byKey(const Key('verification_status_card'));
      await _scrollToAndExpect(tester, verifCard);
      expect(find.text('STL-PART-01 • Partly settled'), findsOneWidget);
      expect(find.textContaining('Operator Verified'), findsNothing);

      final receiptBtn = find.byKey(const Key('download_receipt_btn'));
      await _scrollToAndExpect(tester, receiptBtn);
      await tester.tap(receiptBtn);
      await tester.pumpAndSettle();

      final dialog = find.byType(AlertDialog);
      expect(dialog, findsOneWidget);
      expect(find.text('Settlement Receipt Summary'), findsOneWidget);
      expect(
        find.descendant(
          of: dialog,
          matching: find.textContaining('Partly settled'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: dialog, matching: find.text('Already received')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: dialog, matching: find.text('Still to be paid')),
        findsOneWidget,
      );
    });

    testWidgets('renders SETTLED state without partial amounts',
        (WidgetTester tester) async {
      final lang = LanguageController('EN');
      final data = SettlementsResponse(
        totalNetPayoutEtb: 1200,
        totalOutstandingEtb: 0,
        settledTripsCount: 1,
        partialTripsCount: 0,
        pendingTripsCount: 0,
        settlements: [
          _tripModel(
            tripId: 'trip-settled-1',
            netDriverPayoutEtb: 1200,
            settledTotalEtb: 1200,
            outstandingEtb: 0,
            settlementStatus: 'SETTLED',
            settlementId: 'STL-SET-01',
            verifiedByOperatorName: 'Abebe',
          ),
        ],
      );

      await tester.pumpWidget(_wrapScreen(data: data, languageController: lang));
      await tester.pumpAndSettle();

      final badge = tester.widget<StatusBadge>(
        find.byKey(const Key('settlement_status_badge')),
      );
      expect(badge.label, 'Settled');
      expect(badge.tone, StatusTone.success);

      expect(find.text('Partly settled'), findsNothing);
      expect(find.text('Already received'), findsNothing);
      expect(find.text('Still to be paid'), findsNothing);

      final verifCard = find.byKey(const Key('verification_status_card'));
      await _scrollToAndExpect(tester, verifCard);
      expect(find.text('STL-SET-01 • Operator Verified'), findsOneWidget);
    });

    testWidgets('renders PENDING state as pending',
        (WidgetTester tester) async {
      final lang = LanguageController('EN');
      final data = SettlementsResponse(
        totalNetPayoutEtb: 800,
        totalOutstandingEtb: 800,
        settledTripsCount: 0,
        partialTripsCount: 0,
        pendingTripsCount: 1,
        settlements: [
          _tripModel(
            tripId: 'trip-pending-1',
            netDriverPayoutEtb: 800,
            settledTotalEtb: 0,
            outstandingEtb: 800,
            settlementStatus: 'PENDING',
          ),
        ],
      );

      await tester.pumpWidget(_wrapScreen(data: data, languageController: lang));
      await tester.pumpAndSettle();

      final badge = tester.widget<StatusBadge>(
        find.byKey(const Key('settlement_status_badge')),
      );
      expect(badge.label, 'Pending');
      expect(badge.tone, StatusTone.warning);
      expect(find.text('Already received'), findsNothing);
      expect(find.text('Still to be paid'), findsNothing);

      final verifCard = find.byKey(const Key('verification_status_card'));
      await _scrollToAndExpect(tester, verifCard);
      expect(
        find.text('Awaiting Station Operator Verification'),
        findsOneWidget,
      );
    });

    testWidgets('treats unknown settlementStatus as pending, never as settled',
        (WidgetTester tester) async {
      final lang = LanguageController('EN');
      final data = SettlementsResponse(
        totalNetPayoutEtb: 950,
        totalOutstandingEtb: 950,
        settledTripsCount: 0,
        partialTripsCount: 0,
        pendingTripsCount: 1,
        settlements: [
          _tripModel(
            tripId: 'trip-unknown-1',
            netDriverPayoutEtb: 950,
            settledTotalEtb: 0,
            outstandingEtb: 950,
            settlementStatus: 'IN_REVIEW',
          ),
        ],
      );

      await tester.pumpWidget(_wrapScreen(data: data, languageController: lang));
      await tester.pumpAndSettle();

      final badge = tester.widget<StatusBadge>(
        find.byKey(const Key('settlement_status_badge')),
      );
      expect(badge.label, 'Pending');
      expect(badge.tone, StatusTone.warning);
      expect(find.text('Settled'), findsNothing);
      expect(find.text('Partly settled'), findsNothing);

      final verifCard = find.byKey(const Key('verification_status_card'));
      await _scrollToAndExpect(tester, verifCard);
      expect(
        find.text('Awaiting Station Operator Verification'),
        findsOneWidget,
      );
      expect(find.textContaining('Operator Verified'), findsNothing);

      final receiptBtn = find.byKey(const Key('download_receipt_btn'));
      await _scrollToAndExpect(tester, receiptBtn);
      await tester.tap(receiptBtn);
      await tester.pumpAndSettle();

      expect(find.textContaining('• Pending'), findsOneWidget);
      expect(find.textContaining('• Settled'), findsNothing);
    });

    testWidgets('shows unpaid passengers notice when > 0 and hides when 0',
        (WidgetTester tester) async {
    useTallWindow(tester);
      final lang = LanguageController('EN');
      final data = SettlementsResponse(
        totalNetPayoutEtb: 2000,
        totalOutstandingEtb: 1400,
        settledTripsCount: 0,
        partialTripsCount: 1,
        pendingTripsCount: 1,
        settlements: [
          _tripModel(
            tripId: 'trip-unpaid',
            routeLabel: 'Addis → Adama',
            netDriverPayoutEtb: 1000,
            settledTotalEtb: 600,
            outstandingEtb: 400,
            unpaidPassengers: 3,
            settlementStatus: 'PARTIAL',
          ),
          _tripModel(
            tripId: 'trip-all-paid',
            routeLabel: 'Addis → Jimma',
            netDriverPayoutEtb: 1000,
            settledTotalEtb: 0,
            outstandingEtb: 1000,
            unpaidPassengers: 0,
            settlementStatus: 'PENDING',
          ),
        ],
      );

      await tester.pumpWidget(_wrapScreen(data: data, languageController: lang));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('unpaid_passengers_notice')), findsOneWidget);
      expect(
        find.text(
          '3 confirmed passenger(s) have not paid and are not included in the amount.',
        ),
        findsOneWidget,
      );

      // Summary bar shows new summary fields too.
      expect(find.text('OUTSTANDING'), findsOneWidget);
      expect(find.text('1,400.00 ETB'), findsOneWidget);
      expect(find.text('1 Partly settled'), findsOneWidget);

      await tester.ensureVisible(find.textContaining('Addis → Jimma'));
      await tester.pump();
      await tester.tap(find.textContaining('Addis → Jimma'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('unpaid_passengers_notice')), findsNothing);
    });

    testWidgets('renders older JSON missing new fields without errors',
        (WidgetTester tester) async {
      final lang = LanguageController('EN');
      final legacyResponse = SettlementsResponse.fromJson(<String, dynamic>{
        'summary': <String, dynamic>{
          'totalNetPayoutEtb': 1000,
          'settledTripsCount': 0,
          'pendingTripsCount': 1,
        },
        'settlements': <Map<String, dynamic>>[
          _tripJson(
            tripId: 'legacy-1',
            routeLabel: 'Addis → Hawassa',
            netDriverPayoutEtb: 1000,
            settlementStatus: 'PARTIAL',
            settlement: <String, dynamic>{
              'id': 'stl-legacy',
              'settledAmountEtb': 450,
            },
          ),
        ],
      });

      await tester.pumpWidget(
        _wrapScreen(data: legacyResponse, languageController: lang),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('unpaid_passengers_notice')), findsNothing);
      expect(find.text('Already received'), findsOneWidget);
      expect(find.text('450.00 ETB'), findsOneWidget);
      expect(find.text('Still to be paid'), findsOneWidget);
      expect(find.text('550.00 ETB'), findsOneWidget);
    });

    for (final langCode in ['EN', 'AM', 'AO']) {
      testWidgets('fits at 320px wide and 1.3 text scale in $langCode',
          (WidgetTester tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final lang = LanguageController(langCode);
        final data = SettlementsResponse(
          totalNetPayoutEtb: 2450,
          totalOutstandingEtb: 1850,
          settledTripsCount: 0,
          partialTripsCount: 1,
          pendingTripsCount: 1,
          settlements: [
            _tripModel(
              tripId: 'trip-narrow-partial',
              routeLabel: 'Addis Ababa → Hawassa',
              stationName: 'Addis Merkato Terminal',
              netDriverPayoutEtb: 1450,
              settledTotalEtb: 600,
              outstandingEtb: 850,
              unpaidPassengers: 2,
              settlementStatus: 'PARTIAL',
              settlementId: 'STL-NARROW-01',
              verifiedByOperatorName: 'Abebe',
            ),
            _tripModel(
              tripId: 'trip-narrow-pending',
              routeLabel: 'Addis Ababa → Adama',
              netDriverPayoutEtb: 1000,
              settledTotalEtb: 0,
              outstandingEtb: 1000,
              settlementStatus: 'PENDING',
            ),
          ],
        );

        await tester.pumpWidget(
          _wrapScreen(
            data: data,
            languageController: lang,
            textScale: 1.3,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        for (final part in [
          find.text(lang.tr('partly_settled_status')),
          find.text(lang.tr('already_received_label')),
          find.text(lang.tr('still_to_be_paid_label')),
          find.byKey(const Key('unpaid_passengers_notice')),
        ]) {
          await _scrollToAndExpect(tester, part);
        }

        final verifCard = find.byKey(const Key('verification_status_card'));
        await _scrollToAndExpect(tester, verifCard);
        expect(tester.takeException(), isNull);

        final receiptBtn = find.byKey(const Key('download_receipt_btn'));
        await _scrollToAndExpect(tester, receiptBtn);
        await tester.tap(receiptBtn);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text(lang.tr('receipt_summary_title')), findsOneWidget);
        await tester.tap(find.text(lang.tr('done_btn')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });
}
