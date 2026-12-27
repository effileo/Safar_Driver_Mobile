import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/features/dashboard/widgets/demand_queue.dart';
import 'package:safar_driver_mobile/features/trips/models/trip_model.dart';

DirectionDemand _direction(String from, String to, {int booked = 0, int queue = 0}) =>
    DirectionDemand(
      routeId: from,
      origin: from,
      originStationName: '',
      destination: to,
      destinationStationName: '',
      officialFareEtb: 650,
      reservedSeats: booked,
      requestedSeats: queue,
      totalWaiting: booked + queue,
      timeWindows: [
        DemandTimeSlot(
          windowKey: 'a',
          label: '08–10h',
          reservedSeats: booked,
          requestedSeats: queue,
          totalWaiting: booked + queue,
        ),
      ],
    );

Widget _app(int queue, int booked, {String lang = 'EN', double scale = 1}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: SingleChildScrollView(
            child: DemandQueueCard(
              outbound: _direction('Addis Ababa', 'Hawassa', booked: booked, queue: queue),
              returnDirection: _direction('Hawassa', 'Addis Ababa'),
              outboundDay: 'Today',
              returnDay: 'Tomorrow',
              seatCapacity: 15,
              lang: lang,
              tr: (key) => AppLocalizations.translate(lang, key),
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets('counts only people who still need a seat, per direction', (tester) async {
    await tester.pumpWidget(_app(9, 2));
    expect(find.text('9 in the queue'), findsOneWidget);
    expect(tester.widget<QueueLine>(find.byType(QueueLine)).people, 9);
    expect(find.text('2 already have a seat.'), findsOneWidget);
    expect(find.text('They would take 9 of your 15 seats.'), findsOneWidget);
    expect(find.text('08:00–10:00: 9'), findsOneWidget);
    expect(find.text('No one in the queue'), findsOneWidget);
    expect(find.text('Hawassa → Addis Ababa · Tomorrow'), findsOneWidget);
  });

  testWidgets('says when the queue is longer than the minibus', (tester) async {
    await tester.pumpWidget(_app(15, 0));
    expect(find.text('They would take 15 of your 15 seats.'), findsOneWidget);
    await tester.pumpWidget(_app(18, 0));
    expect(
      find.text('Fills your minibus (15 seats), and 3 more still need a seat.'),
      findsOneWidget,
    );
  });

  testWidgets('booked passengers alone make no queue', (tester) async {
    await tester.pumpWidget(_app(0, 4));
    expect(find.byType(QueueLine), findsNothing);
    expect(find.text('4 already have a seat.'), findsOneWidget);
  });

  testWidgets('long queues fit a small phone with large text in every language', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final lang in ['EN', 'AM', 'AO']) {
      await tester.pumpWidget(_app(1234, 1234, lang: lang, scale: 1.3));
      expect(find.text('+${1234 - QueueLine.maxDrawn}'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: lang);
    }
  });
}
