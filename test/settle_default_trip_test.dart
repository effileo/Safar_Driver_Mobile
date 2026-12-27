import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/features/earnings/screens/checkout_summary_screen.dart';
import 'package:safar_driver_mobile/features/earnings/services/earnings_service.dart';

import 'tall_window.dart';

Map<String, dynamic> _trip(int day, int pax, num received) => <String, dynamic>{
      'tripId': 'T$day',
      'origin': 'Addis Ababa',
      'destination': 'Hawassa',
      'routeLabel': 'Addis Ababa → Hawassa',
      'stationName': 'Mercato',
      'plateNo': 'ET-3',
      'plannedDeparture': '2026-12-${day}T09:00:00Z',
      'tripStatus': 'Boarding',
      'officialFareEtb': 650,
      'paidPassengers': pax,
      'grossFaresEtb': pax * 650,
      'walkInCashPax': pax,
      'walkInCashEtb': pax * 650,
      'netDriverPayoutEtb': pax * 650,
      'cashHandoverEtb': pax * 650,
      'settledTotalEtb': received,
      'outstandingEtb': pax * 650 - received,
      'settlementStatus': received == 0
          ? 'PENDING'
          : (received < pax * 650 ? 'PARTIALLY_SETTLED' : 'SETTLED'),
    };

Future<String> _selectedChip(
  WidgetTester tester,
  List<Map<String, dynamic>> trips,
) async {
  useTallWindow(tester);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: CheckoutSummaryScreen(
        key: UniqueKey(),
        languageController: LanguageController(),
        initialData: SettlementsResponse.fromJson(
          <String, dynamic>{'summary': <String, dynamic>{}, 'settlements': trips},
        ),
      ),
    ),
  ));
  await tester.pump(const Duration(seconds: 2));
  final chip = tester
      .widgetList<ChoiceChip>(find.byType(ChoiceChip))
      .singleWhere((c) => c.selected);
  return (chip.label as Text).data!;
}

void main() {
  testWidgets('Settle opens the newest trip that is still owed money', (tester) async {
    expect(
      await _selectedChip(tester, [
        _trip(28, 0, 0),
        _trip(23, 2, 0),
        _trip(27, 15, 5000),
        _trip(21, 2, 1300),
      ]),
      contains('Dec 27 · 9,750 ETB'),
    );
  });

  testWidgets('Settle opens the newest paid trip when nothing is owed', (tester) async {
    expect(
      await _selectedChip(tester, [
        _trip(28, 0, 0),
        _trip(21, 2, 1300),
        _trip(25, 4, 2600),
      ]),
      contains('Dec 25 · 2,600 ETB'),
    );
  });
}
