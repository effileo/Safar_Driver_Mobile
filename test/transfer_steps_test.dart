import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/utils/time_window.dart';
import 'package:safar_driver_mobile/features/earnings/services/earnings_service.dart';
import 'package:safar_driver_mobile/features/earnings/widgets/transfer_steps.dart';
import 'package:safar_driver_mobile/features/trips/models/trip_model.dart';

TripSettlementModel _trip(num money, num sent, {bool? approved, String status = 'Boarding'}) =>
    TripSettlementModel.fromJson(<String, dynamic>{
      'tripId': 'T1',
      'origin': 'Addis Ababa',
      'destination': 'Hawassa',
      'tripStatus': status,
      'netDriverPayoutEtb': money,
      'settledTotalEtb': sent,
      'outstandingEtb': money - sent,
      if (approved != null) 'isApproved': approved,
      if (sent > 0)
        'settlement': <String, dynamic>{
          'id': 'S1',
          'settledAmountEtb': sent,
          'settledAt': '2026-12-27T09:32:00Z',
          'verifiedByOperatorName': 'Olit Oljira',
        },
    });

Widget _app(TripSettlementModel trip, {String lang = 'EN', double scale = 1}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: SingleChildScrollView(
            child: TransferSteps(
              trip: trip,
              formatAmount: (v) => v.toStringAsFixed(0),
              lang: lang,
              tr: (key) => AppLocalizations.translate(lang, key),
            ),
          ),
        ),
      ),
    );

int _done(WidgetTester tester) =>
    tester.widgetList(find.byIcon(Icons.check_circle_rounded)).length;

void main() {
  testWidgets('shows held, approved, partly sent and sent money', (tester) async {
    await tester.pumpWidget(_app(_trip(0, 0, approved: false)));
    expect(find.text('No passenger has paid yet'), findsOneWidget);
    expect(_done(tester), 0);

    await tester.pumpWidget(_app(_trip(9750, 0, approved: false)));
    expect(find.text('Passengers paid 9750 ETB'), findsOneWidget);
    expect(find.text('Held safely by the station'), findsOneWidget);
    expect(find.text('Waiting for approval to leave'), findsOneWidget);
    expect(_done(tester), 1);

    await tester.pumpWidget(_app(_trip(9750, 0, approved: true)));
    expect(find.text('You and your vehicle are approved to leave'), findsOneWidget);
    expect(find.text('Then the station sends the money to your account'), findsOneWidget);
    expect(_done(tester), 2);

    await tester.pumpWidget(_app(_trip(9750, 5000, approved: true)));
    expect(find.text('5000 of 9750 ETB sent to your account'), findsOneWidget);
    expect(_done(tester), 2);

    await tester.pumpWidget(_app(_trip(9750, 9750, approved: true)));
    expect(find.text('9750 ETB sent to your account'), findsOneWidget);
    expect(find.textContaining('12:32 · Confirmed by Olit Oljira'), findsOneWidget);
    expect(find.text('Held safely by the station'), findsNothing);
    expect(_done(tester), 3);
  });

  testWidgets('fits a small phone with large text in every language', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final lang in ['EN', 'AM', 'AO']) {
      await tester.pumpWidget(_app(_trip(9750, 5000, approved: true), lang: lang, scale: 1.3));
      expect(tester.takeException(), isNull, reason: lang);
    }
  });

  test('data saved before the server sent the approval still reads the trip status', () {
    expect(_trip(1, 0, status: 'Approved').isApproved, isTrue);
    expect(_trip(1, 0).isApproved, isFalse);
  });

  test('a passenger line says how they paid only when they paid', () {
    String line(String channel, String? paidWith) => ManifestPassengerItem.fromJson(
          <String, dynamic>{'bookingCode': 'B1', 'channel': channel, 'paidWith': paidWith},
        ).bookingLine((key) => AppLocalizations.translate('EN', key));
    expect(line('USSD', 'Digital'), 'B1 • *842# USSD • Paid digitally');
    expect(line('WalkIn', 'Cash'), 'B1 • At the station • Paid in cash');
    expect(line('Mobile', null), 'B1 • Mobile app');
  });

  test('time blocks read clearly, with the Ethiopian hours beside them', () {
    String full(String label, String lang) =>
        TimeWindow.full(label, lang, (key) => AppLocalizations.translate(lang, key));
    expect(full('06–08h', 'EN'), '06:00–08:00');
    expect(full('06–08h', 'AM'), '06:00–08:00 (ጠዋት 12–2 ሰዓት)');
    expect(full('14–16h', 'AM'), '14:00–16:00 (ከሰዓት 8–10 ሰዓት)');
    expect(full('18–20h', 'AO'), "18:00–20:00 (galgala sa'aatii 12–2)");
    expect(full('22–24h', 'AM'), '22:00–00:00 (ምሽት 4–6 ሰዓት)');
    expect(full('00–02h', 'AM'), '00:00–02:00 (ሌሊት 6–8 ሰዓት)');
    expect(full('soon', 'AM'), 'soon');
  });
}
