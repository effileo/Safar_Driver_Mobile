import 'dart:async';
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
import 'package:safar_driver_mobile/features/trips/screens/assigned_trips_screen.dart';
import 'package:safar_driver_mobile/features/trips/screens/trip_manifest_screen.dart';
import 'package:safar_driver_mobile/features/trips/services/trip_service.dart';
import 'package:safar_driver_mobile/features/trips/widgets/boarding_pass_card.dart';
import 'package:safar_driver_mobile/features/trips/widgets/trip_scene.dart';
import 'package:safar_driver_mobile/shared/widgets/highland.dart';
import 'package:shared_preferences/shared_preferences.dart';

const List<Size> _responsiveSizes = <Size>[
  Size(320, 740),
  Size(360, 740),
  Size(420, 900),
  Size(1280, 900),
];

/// Loads the app's bundled fonts so layout tests use real metrics.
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

Widget _buildHarness({
  required LanguageController languageController,
  required Widget child,
  double textScale = 1.0,
  bool wrapInScaffold = true,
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
    builder: (context, widget) {
      final data = MediaQuery.of(context);
      return MediaQuery(
        data: data.copyWith(textScaler: TextScaler.linear(textScale)),
        child: widget!,
      );
    },
    home: wrapInScaffold ? Scaffold(body: child) : child,
  );
}

List<DriverTripModel> _tripsFixture({
  required DateTime now,
  required int nextCapacity,
}) {
  return <DriverTripModel>[
    DriverTripModel(
      id: 'TRP-2026-0842',
      routeId: 'rt-1',
      origin: 'Addis Ababa',
      originStationName: 'Mercato Bus Terminal',
      destination: 'Hawassa',
      destinationStationName: 'Hawassa Central',
      route: 'Addis Ababa → Hawassa',
      departureTime: '18:30',
      plannedDeparture: now.add(const Duration(hours: 2)),
      plateNo: 'ET-3-B4821',
      bookedSeats: nextCapacity > 15 ? 30 : 9,
      capacity: nextCapacity,
      officialFareEtb: 650,
      status: 'Approved',
      approvalCode: 'APR-1904',
      approvalDecision: 'Approved',
    ),
    DriverTripModel(
      id: 'TRP-2026-0843',
      routeId: 'rt-2',
      origin: 'Hawassa',
      originStationName: 'Hawassa Central',
      destination: 'Addis Ababa',
      destinationStationName: 'Mercato Bus Terminal',
      route: 'Hawassa → Addis Ababa',
      departureTime: '06:30',
      plannedDeparture: now.add(const Duration(days: 1, hours: 6)),
      plateNo: 'ET-3-B4821',
      bookedSeats: 12,
      capacity: 44,
      officialFareEtb: 650,
      status: 'Announced',
    ),
    DriverTripModel(
      id: 'TRP-2026-0844',
      routeId: 'rt-3',
      origin: 'Adama',
      originStationName: 'Adama Station',
      destination: 'Hawassa',
      destinationStationName: 'Hawassa Central',
      route: 'Adama → Hawassa',
      departureTime: '12:00',
      plannedDeparture: now.subtract(const Duration(hours: 3)),
      plateNo: 'ET-3-B4821',
      bookedSeats: 4,
      capacity: 15,
      officialFareEtb: 450,
      status: 'Cancelled',
      delayOrCancelNote: 'Cancelled: Mechanical check',
    ),
  ];
}

class _DelayedManifestTripService extends TripService {
  final Completer<TripManifestResponse> completer;

  _DelayedManifestTripService(this.completer)
      : super(
          apiClient: ApiClient(
            client: MockClient((_) async => http.Response('{}', 200)),
          ),
          localCache: LocalCache(),
        );

  @override
  Future<TripManifestResponse> fetchTripManifest(String tripId) =>
      completer.future;
}

void main() {
  setUpAll(_loadAppFonts);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('TripScene resolves sky by Ethiopian hour from UTC dates and null', () {
    expect(TripScene.skyForDeparture(null), DayTime.noon);

    // 04:59 ET = 01:59 UTC -> night
    expect(
      TripScene.skyForDeparture(DateTime.utc(2026, 12, 24, 1, 59)),
      DayTime.night,
    );
    // 05:00 ET = 02:00 UTC -> dawn
    expect(
      TripScene.skyForDeparture(DateTime.utc(2026, 12, 24, 2, 0)),
      DayTime.dawn,
    );
    // 09:59 ET = 06:59 UTC -> dawn
    expect(
      TripScene.skyForDeparture(DateTime.utc(2026, 12, 24, 6, 59)),
      DayTime.dawn,
    );
    // 10:00 ET = 07:00 UTC -> noon
    expect(
      TripScene.skyForDeparture(DateTime.utc(2026, 12, 24, 7, 0)),
      DayTime.noon,
    );
    // 15:59 ET = 12:59 UTC -> noon
    expect(
      TripScene.skyForDeparture(DateTime.utc(2026, 12, 24, 12, 59)),
      DayTime.noon,
    );
    // 16:00 ET = 13:00 UTC -> dusk
    expect(
      TripScene.skyForDeparture(DateTime.utc(2026, 12, 24, 13, 0)),
      DayTime.dusk,
    );
    // 19:59 ET = 16:59 UTC -> dusk
    expect(
      TripScene.skyForDeparture(DateTime.utc(2026, 12, 24, 16, 59)),
      DayTime.dusk,
    );
    // 20:00 ET = 17:00 UTC -> night
    expect(
      TripScene.skyForDeparture(DateTime.utc(2026, 12, 24, 17, 0)),
      DayTime.night,
    );
  });

  testWidgets('BoardingPassCard renders 15 and 44 seats across sizes and languages',
      (tester) async {
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    final now = DateTime.utc(2026, 12, 24, 13, 0); // 16:00 ET

    for (final seats in const <int>[15, 44]) {
      final trip = _tripsFixture(now: now, nextCapacity: seats).first;
      for (final size in _responsiveSizes) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        for (final lang in AppConfig.supportedLanguages) {
          final langCtrl = LanguageController(lang);
          await tester.pumpWidget(
            _buildHarness(
              languageController: langCtrl,
              textScale: size.width <= 360 ? 1.3 : 1.0,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: BoardingPassCard(
                  key: ValueKey<String>('pass-$seats-$size-$lang'),
                  trip: trip,
                  now: now,
                  lang: lang,
                  tr: langCtrl.tr,
                  onTap: () {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(TripScene), findsOneWidget);
          expect(find.byType(TibebBand), findsOneWidget);
          if (seats == 15) {
            expect(find.byType(LinearProgressIndicator), findsNothing);
          } else {
            expect(find.byType(LinearProgressIndicator), findsOneWidget);
          }
          expect(
            tester.takeException(),
            isNull,
            reason: 'BoardingPassCard $seats $lang at ${size.width}x${size.height}',
          );

          await tester.pumpWidget(const SizedBox());
          await tester.pump();
        }
      }
    }
    semantics.dispose();
  });

  testWidgets(
      'AssignedTripsScreen renders pass, list, 15/44 seats, cancelled trip and responsive scenes',
      (tester) async {
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    final now = DateTime.utc(2026, 12, 24, 13, 0);

    for (final seats in const <int>[15, 44]) {
      final trips = _tripsFixture(now: now, nextCapacity: seats);
      for (final size in _responsiveSizes) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        for (final lang in AppConfig.supportedLanguages) {
          final langCtrl = LanguageController(lang);
          await tester.pumpWidget(
            _buildHarness(
              languageController: langCtrl,
              textScale: size.width <= 360 ? 1.3 : 1.0,
              child: AssignedTripsScreen(
                key: ValueKey<String>('trips-$seats-$size-$lang'),
                trips: trips,
                languageController: langCtrl,
                clock: () => now,
                onOpenManifest: (_) {},
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('next_trip_pass')), findsOneWidget);
          // Card width is viewport width - 40 horizontal page padding.
          final cardWidth = (size.width > 640 ? 640 : size.width) - 40;
          if (cardWidth < 300) {
            // Only the BoardingPassCard has a TripScene; other-trip cards drop theirs.
            expect(find.byType(TripScene), findsOneWidget);
          } else {
            // Cancelled trips are listed under History.
            await tester.tap(find.byKey(const Key('trips_view_history')));
            await tester.pumpAndSettle();
            final cancelledFinder = find.text('Adama → Hawassa');
            await tester.scrollUntilVisible(
              cancelledFinder,
              120,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            expect(cancelledFinder, findsOneWidget);
            expect(find.byType(ColorFiltered), findsAtLeastNWidgets(1));
          }
          expect(
            tester.takeException(),
            isNull,
            reason: 'AssignedTripsScreen $seats $lang at ${size.width}x${size.height}',
          );

          await tester.pumpWidget(const SizedBox());
          await tester.pump();
        }
      }
    }
    semantics.dispose();
  });

  testWidgets('TripManifestScreen uses night sky before loading and trip sky when loaded',
      (tester) async {
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    final completer = Completer<TripManifestResponse>();
    final service = _DelayedManifestTripService(completer);
    final langCtrl = LanguageController('EN');

    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;

    await tester.pumpWidget(
      _buildHarness(
        languageController: langCtrl,
        wrapInScaffold: false,
        child: TripManifestScreen(
          tripId: 'TRP-2026-0842',
          tripService: service,
          languageController: langCtrl,
        ),
      ),
    );
    await tester.pump();

    final loadingAppBar = tester.widget<HighlandAppBar>(
      find.byType(HighlandAppBar),
    );
    expect(loadingAppBar.time, DayTime.night);

    // Planned 06:30 UTC (09:30 ET = dawn), delayed +45 min -> 10:15 ET = noon.
    final delayedTrip = DriverTripModel(
      id: 'TRP-2026-0842',
      origin: 'Addis Ababa',
      destination: 'Hawassa',
      route: 'Addis Ababa → Hawassa',
      departureTime: '09:30',
      plannedDeparture: DateTime.utc(2026, 12, 24, 6, 30),
      totalDelayMinutes: 45,
      plateNo: 'ET-3-B4821',
      bookedSeats: 2,
      capacity: 15,
      officialFareEtb: 650,
      status: 'Delayed',
    );
    completer.complete(
      TripManifestResponse(
        trip: delayedTrip,
        manifest: const <ManifestPassengerItem>[
          ManifestPassengerItem(
            reservationId: 'res-1',
            seatNo: 1,
            passengerName: 'Abebe Bikila',
            bookingCode: 'SFR-1001',
            channel: 'Mobile',
            status: 'Confirmed',
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    final loadedAppBar = tester.widget<HighlandAppBar>(
      find.byType(HighlandAppBar),
    );
    expect(loadedAppBar.time, DayTime.noon);
    expect(find.byType(TibebBand), findsOneWidget);
    expect(find.byType(ClipOval), findsOneWidget);

    await tester.tap(find.byKey(const Key('manifest_report_delay_btn')));
    await tester.pumpAndSettle();
    final sheet = tester.widget<BottomSheet>(find.byType(BottomSheet));
    expect(sheet.backgroundColor, AppTheme.canvasBg);
    expect(find.byKey(const Key('confirm_send_delay_btn')), findsOneWidget);
    expect(find.byKey(const Key('cancel_reason_field')), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    semantics.dispose();
  });

  testWidgets('TripManifestScreen renders across sizes, languages, and cancelled trip',
      (tester) async {
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    final now = DateTime.utc(2026, 12, 24, 13, 0);

    final manifests = <TripManifestResponse>[
      TripManifestResponse(
        trip: _tripsFixture(now: now, nextCapacity: 15).first,
        manifest: const <ManifestPassengerItem>[
          ManifestPassengerItem(
            reservationId: 'res-1',
            seatNo: 1,
            passengerName: 'Abebe Bikila',
            bookingCode: 'SFR-9012',
            channel: 'Mobile',
            status: 'Confirmed',
          ),
          ManifestPassengerItem(
            reservationId: 'res-2',
            seatNo: 2,
            passengerName: 'Tigist Hailu',
            bookingCode: 'SFR-9018',
            channel: 'USSD',
            status: 'Confirmed',
          ),
        ],
      ),
      TripManifestResponse(
        trip: _tripsFixture(now: now, nextCapacity: 15).last,
        manifest: const <ManifestPassengerItem>[],
      ),
    ];

    for (final manifest in manifests) {
      for (final size in _responsiveSizes) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        for (final lang in AppConfig.supportedLanguages) {
          final langCtrl = LanguageController(lang);
          await tester.pumpWidget(
            _buildHarness(
              languageController: langCtrl,
              textScale: size.width <= 360 ? 1.3 : 1.0,
              wrapInScaffold: false,
              child: TripManifestScreen(
                key: ValueKey<String>(
                  'manifest-${manifest.trip.status}-$size-$lang',
                ),
                tripId: manifest.trip.id,
                initialManifest: manifest,
                languageController: langCtrl,
                clock: () => now,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(HighlandAppBar), findsOneWidget);
          expect(find.byType(HighlandPage), findsOneWidget);
          expect(find.byType(TripScene), findsOneWidget);
          expect(find.byType(TibebBand), findsOneWidget);
          expect(
            tester.takeException(),
            isNull,
            reason:
                'TripManifestScreen ${manifest.trip.status} $lang at ${size.width}x${size.height}',
          );

          await tester.pumpWidget(const SizedBox());
          await tester.pump();
        }
      }
    }
    semantics.dispose();
  });
}
