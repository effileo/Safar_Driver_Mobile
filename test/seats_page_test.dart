import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safar_driver_mobile/core/config/app_config.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/l10n/oromo_material_localizations.dart';
import 'package:safar_driver_mobile/core/network/api_client.dart';
import 'package:safar_driver_mobile/core/storage/local_cache.dart';
import 'package:safar_driver_mobile/core/theme/app_theme.dart';
import 'package:safar_driver_mobile/features/trips/models/trip_model.dart';
import 'package:safar_driver_mobile/features/trips/screens/trip_manifest_screen.dart';
import 'package:safar_driver_mobile/features/trips/screens/trip_seats_screen.dart';
import 'package:safar_driver_mobile/features/trips/services/trip_service.dart';
import 'package:safar_driver_mobile/features/vehicle/widgets/seat_plan.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tall_window.dart';

const List<Size> _testSizes = <Size>[
  Size(320, 1800),
  Size(360, 1800),
  Size(420, 1800),
  Size(1280, 1800),
];

/// Loads the app's bundled fonts including Outfit so layout tests use real metrics.
Future<void> _loadAppFonts() async {
  const families = <String, List<String>>{
    'Outfit': <String>[
      'Outfit-Light',
      'Outfit-Regular',
      'Outfit-Medium',
      'Outfit-SemiBold',
      'Outfit-Bold',
      'Outfit-ExtraBold',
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

DriverTripModel _sampleTrip({int capacity = 15}) {
  return DriverTripModel(
    id: 'trip-001',
    origin: 'Addis Ababa',
    originStationName: 'Autobus Tera',
    destination: 'Hawassa',
    destinationStationName: 'Hawassa Main',
    route: 'Addis Ababa → Hawassa',
    departureTime: '08:00',
    plannedDeparture: DateTime.utc(2026, 5, 10, 5, 0),
    plateNo: 'ET-3-12345',
    bookedSeats: 1,
    lockedSeats: 1,
    capacity: capacity,
    officialFareEtb: 450,
    status: 'Boarding',
  );
}

Widget _wrapApp({
  required LanguageController languageController,
  required Widget home,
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
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: child!,
    ),
    home: home,
  );
}

void main() {
  setUpAll(_loadAppFonts);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
      '15 seats with one Confirmed and one Locked shows 1/1/13, tap details, semantics, and >=44px targets at 320px',
      (tester) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(320, 1800);
    tester.view.devicePixelRatio = 1.0;

    final langCtrl = LanguageController('EN');
    final manifest = <ManifestPassengerItem>[
      const ManifestPassengerItem(
        reservationId: 'res-1',
        seatNo: 2,
        passengerName: 'Abebe Bikila',
        bookingCode: 'BK-101',
        channel: 'Mobile',
        status: 'Confirmed',
      ),
      const ManifestPassengerItem(
        reservationId: 'res-2',
        seatNo: 5,
        passengerName: 'Tigist Alemu',
        bookingCode: 'BK-102',
        channel: 'USSD',
        status: 'Locked',
      ),
    ];

    await tester.pumpWidget(
      _wrapApp(
        languageController: langCtrl,
        home: TripSeatsScreen(
          trip: _sampleTrip(capacity: 15),
          manifest: manifest,
          languageController: langCtrl,
          clock: () => DateTime.utc(2026, 5, 10, 4, 0),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('seats_counter_booked')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('seats_counter_held')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('seats_counter_free')),
        matching: find.text('13'),
      ),
      findsOneWidget,
    );

    expect(find.text(langCtrl.tr('seat_tap_hint')), findsOneWidget);

    for (var n = 1; n <= 15; n++) {
      final size = tester.getSize(find.byKey(Key('seat_$n')));
      expect(size.width, greaterThanOrEqualTo(44), reason: 'seat_$n width');
      expect(size.height, greaterThanOrEqualTo(44), reason: 'seat_$n height');
    }

    final semBooked = tester.widget<Semantics>(find.byKey(const Key('seat_2')));
    expect(semBooked.properties.button, isTrue);
    expect(semBooked.properties.label, 'Seat 2, Booked, Abebe Bikila');

    final semHeld = tester.widget<Semantics>(find.byKey(const Key('seat_5')));
    expect(semHeld.properties.button, isTrue);
    expect(semHeld.properties.label, 'Seat 5, Paying now, Tigist Alemu');

    final semFree = tester.widget<Semantics>(find.byKey(const Key('seat_1')));
    expect(semFree.properties.button, isTrue);
    expect(semFree.properties.label, 'Seat 1, Free');

    await tester.tap(find.byKey(const Key('seat_2')));
    await tester.pumpAndSettle();
    final detail = find.byKey(const Key('seats_detail_card'));
    expect(
      find.descendant(of: detail, matching: find.text('Seat 2')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: detail, matching: find.text('Booked')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: detail, matching: find.text('Abebe Bikila')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: detail, matching: find.text('BK-101 • Mobile Money')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('seat_5')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: detail, matching: find.text('Seat 5')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: detail, matching: find.text('Paying now')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: detail, matching: find.text('Tigist Alemu')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: detail, matching: find.text('BK-102 • *842# USSD')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('seat_1')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: detail, matching: find.text('Seat 1')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: detail, matching: find.text('Free')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: detail, matching: find.text('Abebe Bikila')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'duplicate seat counts once, Confirmed wins color, and detail shows both passengers',
      (tester) async {
    useTallWindow(tester);
    final langCtrl = LanguageController('EN');
    final manifest = <ManifestPassengerItem>[
      const ManifestPassengerItem(
        reservationId: 'res-a',
        seatNo: 3,
        passengerName: 'Hana Tadesse',
        bookingCode: 'BK-201',
        channel: 'USSD',
        status: 'Locked',
      ),
      const ManifestPassengerItem(
        reservationId: 'res-b',
        seatNo: 3,
        passengerName: 'Dawit Bekele',
        bookingCode: 'BK-202',
        channel: 'WalkIn',
        status: 'Confirmed',
      ),
    ];

    await tester.pumpWidget(
      _wrapApp(
        languageController: langCtrl,
        home: TripSeatsScreen(
          trip: _sampleTrip(capacity: 15),
          manifest: manifest,
          languageController: langCtrl,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('seats_counter_booked')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('seats_counter_held')),
        matching: find.text('0'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('seats_counter_free')),
        matching: find.text('14'),
      ),
      findsOneWidget,
    );

    final seat3 = find.byKey(const Key('seat_3'));
    final seatBox = tester.widget<AnimatedContainer>(
      find.descendant(of: seat3, matching: find.byType(AnimatedContainer)),
    );
    final decoration = seatBox.decoration! as BoxDecoration;
    expect(decoration.color, AppTheme.brandTeal);
    expect(
      find.descendant(of: seat3, matching: find.byIcon(Icons.person_rounded)),
      findsOneWidget,
    );

    await tester.tap(seat3);
    await tester.pumpAndSettle();

    final detail = find.byKey(const Key('seats_detail_card'));
    expect(
      find.descendant(of: detail, matching: find.text('Hana Tadesse')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: detail, matching: find.text('BK-201 • *842# USSD')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: detail, matching: find.text('Dawit Bekele')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: detail, matching: find.text('BK-202 • Walk-in Cash')),
      findsOneWidget,
    );
  });

  testWidgets('seat 44 on a 15-seat trip appears in the unplaced note',
      (tester) async {
    useTallWindow(tester);
    final langCtrl = LanguageController('EN');
    final manifest = <ManifestPassengerItem>[
      const ManifestPassengerItem(
        reservationId: 'res-1',
        seatNo: 1,
        passengerName: 'Sara Ali',
        bookingCode: 'BK-301',
        channel: 'Mobile',
        status: 'Confirmed',
      ),
      const ManifestPassengerItem(
        reservationId: 'res-44',
        seatNo: 44,
        passengerName: 'Mulugeta Tesfaye',
        bookingCode: 'BK-344',
        channel: 'Web',
        status: 'Confirmed',
      ),
      const ManifestPassengerItem(
        reservationId: 'res-0',
        seatNo: 0,
        passengerName: 'Kebede Worku',
        bookingCode: 'BK-300',
        channel: 'USSD',
        status: 'Locked',
      ),
    ];

    await tester.pumpWidget(
      _wrapApp(
        languageController: langCtrl,
        home: TripSeatsScreen(
          trip: _sampleTrip(capacity: 15),
          manifest: manifest,
          languageController: langCtrl,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('seats_counter_booked')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('seats_counter_held')),
        matching: find.text('0'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('seats_counter_free')),
        matching: find.text('14'),
      ),
      findsOneWidget,
    );

    final noteFinder = find.byKey(const Key('seats_unplaced_note'));
    expect(noteFinder, findsOneWidget);
    final expectedText = langCtrl.tr('seat_not_on_vehicle').replaceAll(
          '{list}',
          'S44 Mulugeta Tesfaye, S0 Kebede Worku',
        );
    expect(
      find.descendant(of: noteFinder, matching: find.text(expectedText)),
      findsOneWidget,
    );
  });

  testWidgets('capacities 4, 12, 15, 44 draw every seat number once without overflow',
      (tester) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(320, 2200);
    tester.view.devicePixelRatio = 1.0;

    final langCtrl = LanguageController('EN');
    for (final cap in const <int>[4, 12, 15, 44]) {
      final plans = seatRowPlans(cap);
      final plannedNumbers = plans.expand((p) => p.seatNumbers).toList();
      expect(
        plannedNumbers,
        List<int>.generate(cap, (i) => i + 1),
        reason: 'seatRowPlans($cap)',
      );

      await tester.pumpWidget(
        _wrapApp(
          languageController: langCtrl,
          home: TripSeatsScreen(
            key: ValueKey<int>(cap),
            trip: _sampleTrip(capacity: cap),
            manifest: const <ManifestPassengerItem>[],
            languageController: langCtrl,
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (var n = 1; n <= cap; n++) {
        final seatFinder = find.byKey(Key('seat_$n'));
        expect(seatFinder, findsOneWidget, reason: 'cap=$cap seat_$n');
        final size = tester.getSize(seatFinder);
        expect(
          size.width,
          greaterThanOrEqualTo(44),
          reason: 'cap=$cap seat_$n width at 320px',
        );
        expect(
          size.height,
          greaterThanOrEqualTo(44),
          reason: 'cap=$cap seat_$n height at 320px',
        );
      }
      expect(find.byKey(const Key('seat_0')), findsNothing);
      expect(find.byKey(Key('seat_${cap + 1}')), findsNothing);
      expect(tester.takeException(), isNull, reason: 'cap=$cap');
    }
  });

  testWidgets(
      'no overflow across 320, 360, 420, 1280 widths and EN/AM/AO including text scale 1.3',
      (tester) async {
    addTearDown(tester.view.reset);
    final manifest = <ManifestPassengerItem>[
      const ManifestPassengerItem(
        reservationId: 'res-1',
        seatNo: 1,
        passengerName: 'Abebe Bikila',
        bookingCode: 'BK-101',
        channel: 'Mobile',
        status: 'Confirmed',
      ),
      const ManifestPassengerItem(
        reservationId: 'res-2',
        seatNo: 2,
        passengerName: 'Tigist Alemu',
        bookingCode: 'BK-102',
        channel: 'USSD',
        status: 'Locked',
      ),
      const ManifestPassengerItem(
        reservationId: 'res-99',
        seatNo: 44,
        passengerName: 'Selamawit Girma',
        bookingCode: 'BK-999',
        channel: 'WalkIn',
        status: 'Confirmed',
      ),
    ];

    for (final size in _testSizes) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      for (final lang in AppConfig.supportedLanguages) {
        for (final scale in const <double>[1.0, 1.3]) {
          final langCtrl = LanguageController(lang);
          await tester.pumpWidget(
            _wrapApp(
              languageController: langCtrl,
              textScale: scale,
              home: TripSeatsScreen(
                key: ValueKey<String>('$size-$lang-$scale'),
                trip: _sampleTrip(capacity: 15),
                manifest: manifest,
                isFromCache: true,
                cachedAt: DateTime.utc(2026, 5, 10, 4, 30),
                languageController: langCtrl,
                onRefresh: () async => null,
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.byKey(const Key('seat_1')));
          await tester.pumpAndSettle();

          expect(
            tester.takeException(),
            isNull,
            reason: '$lang at ${size.width}x${size.height} scale=$scale',
          );
        }
      }
    }
  });

  testWidgets(
      'opened from manifest page including offline, hidden when capacity <= 0, and refresh updates without popping',
      (tester) async {
    useTallWindow(tester);
    final langCtrl = LanguageController('EN');
    final initialManifest = TripManifestResponse(
      trip: _sampleTrip(capacity: 15),
      manifest: const <ManifestPassengerItem>[
        ManifestPassengerItem(
          reservationId: 'res-1',
          seatNo: 1,
          passengerName: 'Abebe Bikila',
          bookingCode: 'BK-101',
          channel: 'Mobile',
          status: 'Confirmed',
        ),
      ],
      isFromCache: true,
      cachedAt: DateTime.utc(2026, 5, 10, 4, 30),
    );

    final tripService = TripService(
      apiClient: ApiClient(
        client: MockClient((_) async {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'data': <String, dynamic>{
                'trip': <String, dynamic>{
                  'id': 'trip-001',
                  'origin': 'Addis Ababa',
                  'originStationName': 'Autobus Tera',
                  'destination': 'Hawassa',
                  'destinationStationName': 'Hawassa Main',
                  'plannedDeparture': '2026-05-10T05:00:00Z',
                  'plateNo': 'ET-3-12345',
                  'confirmedSeats': 2,
                  'lockedSeats': 0,
                  'capacity': 15,
                  'officialFareEtb': 450,
                  'status': 'Boarding',
                },
                'manifest': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'reservationId': 'res-1',
                    'seatNo': 1,
                    'passengerName': 'Abebe Bikila',
                    'bookingCode': 'BK-101',
                    'channel': 'Mobile',
                    'status': 'Confirmed',
                  },
                  <String, dynamic>{
                    'reservationId': 'res-2',
                    'seatNo': 2,
                    'passengerName': 'Hanna Tesfaye',
                    'bookingCode': 'BK-102',
                    'channel': 'WalkIn',
                    'status': 'Confirmed',
                  },
                ],
              },
            }),
            200,
          );
        }),
      ),
      localCache: LocalCache(),
    );

    await tester.pumpWidget(
      _wrapApp(
        languageController: langCtrl,
        home: TripManifestScreen(
          tripId: 'trip-001',
          tripService: tripService,
          languageController: langCtrl,
          initialManifest: initialManifest,
          isOffline: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final btnFinder = find.byKey(const Key('manifest_view_seats_btn'));
    expect(btnFinder, findsOneWidget);
    expect(
      find.descendant(of: btnFinder, matching: find.byIcon(Icons.event_seat)),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: btnFinder,
        matching: find.text(langCtrl.tr('view_seats')),
      ),
      findsOneWidget,
    );

    await tester.tap(btnFinder);
    await tester.pumpAndSettle();
    expect(find.byType(TripSeatsScreen), findsOneWidget);
    expect(find.byKey(const Key('seats_saved_data_notice')), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(TripSeatsScreen),
        matching: find.byKey(const Key('saved_data_refresh_btn')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TripSeatsScreen), findsOneWidget);
    expect(find.byKey(const Key('seats_saved_data_notice')), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('seats_counter_booked')),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );

    await tester.pumpWidget(
      _wrapApp(
        languageController: langCtrl,
        home: TripManifestScreen(
          tripId: 'trip-002',
          languageController: langCtrl,
          initialManifest: TripManifestResponse(
            trip: _sampleTrip(capacity: 0),
            manifest: const <ManifestPassengerItem>[],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('manifest_view_seats_btn')), findsNothing);
  });

  testWidgets('tapping a seat on a small phone brings the passenger into view',
      (tester) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    final langCtrl = LanguageController('EN');
    await tester.pumpWidget(
      _wrapApp(
        languageController: langCtrl,
        home: TripSeatsScreen(
          trip: _sampleTrip(capacity: 15),
          manifest: const <ManifestPassengerItem>[
            ManifestPassengerItem(
              reservationId: 'res-1',
              seatNo: 1,
              passengerName: 'Abebe Bikila',
              bookingCode: 'BK-101',
              channel: 'Mobile',
              status: 'Confirmed',
            ),
          ],
          languageController: langCtrl,
          clock: () => DateTime.utc(2026, 5, 10, 4, 0),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('seat_1')));
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(find.text('Abebe Bikila')).dy, lessThan(640));
  });
}
