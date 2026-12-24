import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_driver_mobile/core/config/app_config.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/l10n/oromo_material_localizations.dart';
import 'package:safar_driver_mobile/core/theme/app_theme.dart';
import 'package:safar_driver_mobile/features/trips/models/trip_model.dart';
import 'package:safar_driver_mobile/features/trips/screens/assigned_trips_screen.dart';
import 'package:safar_driver_mobile/features/trips/widgets/boarding_pass_card.dart';
import 'package:safar_driver_mobile/features/vehicle/models/vehicle_model.dart';
import 'package:safar_driver_mobile/features/vehicle/screens/vehicle_status_screen.dart';
import 'package:safar_driver_mobile/features/vehicle/widgets/seat_plan.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/sample_data.dart';

import 'tall_window.dart';

const List<Size> _testSizes = <Size>[
  Size(360, 740),
  Size(420, 900),
  Size(1280, 800),
];

/// Loads the app's bundled fonts including Outfit so layout tests use real metrics.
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
    home: Scaffold(body: child),
  );
}

List<DriverTripModel> _sampleTrips({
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
      departureTime: '08:00',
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
      id: 'TRP-2026-0840',
      routeId: 'rt-2',
      origin: 'Hawassa',
      originStationName: 'Hawassa Central',
      destination: 'Addis Ababa',
      destinationStationName: 'Mercato Bus Terminal',
      route: 'Hawassa → Addis Ababa',
      departureTime: '14:00',
      plannedDeparture: now.add(const Duration(hours: 6)),
      totalDelayMinutes: 30,
      plateNo: 'ET-3-B4821',
      bookedSeats: 12,
      capacity: 44,
      officialFareEtb: 650,
      status: 'Delayed',
      isFlagged: true,
      delayOrCancelNote: 'Delayed +30m: Traffic / Highway',
      approvalReason: 'Check tire pressure before departure',
    ),
  ];
}

void main() {
  setUpAll(_loadAppFonts);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('seatRows satisfies capacity, non-empty, and max 5 invariants for 1..65', () {
    expect(seatRows(0), isEmpty);
    expect(seatRows(-4), isEmpty);
    expect(seatRows(15), equals(<int>[2, 3, 3, 3, 4]));
    expect(seatRows(18), equals(<int>[2, 3, 3, 3, 3, 4]));
    expect(seatRows(44), equals(List<int>.filled(11, 4)));

    for (var cap = 1; cap <= 65; cap++) {
      final rows = seatRows(cap);
      expect(rows, isNotEmpty, reason: 'capacity $cap must not be empty');
      expect(
        rows.fold<int>(0, (sum, r) => sum + r),
        cap,
        reason: 'sum for capacity $cap',
      );
      expect(
        rows.every((r) => r > 0),
        isTrue,
        reason: 'no empty row for capacity $cap: $rows',
      );
      expect(
        rows.every((r) => r <= 5),
        isTrue,
        reason: 'max 5 seats per row for capacity $cap: $rows',
      );
      if (cap <= 18) {
        expect(rows.first, lessThanOrEqualTo(2), reason: 'minibus front row $cap');
      } else {
        expect(rows.first, 4, reason: 'bus first row $cap');
      }
    }
  });

  testWidgets('AssignedTripsScreen renders without exception across sizes, languages, and capacities',
      (tester) async {
    addTearDown(tester.view.reset);
    final now = DateTime.utc(2026, 12, 24, 10, 0);

    for (final seats in const <int>[15, 44]) {
      final trips = _sampleTrips(now: now, nextCapacity: seats);
      for (final size in _testSizes) {
        // Lazy list: keep the width, build the whole page.
        tester.view.physicalSize = Size(size.width, 2600);
        tester.view.devicePixelRatio = 1.0;

        for (final lang in AppConfig.supportedLanguages) {
          final langCtrl = LanguageController(lang);
          DriverTripModel? opened;

          await tester.pumpWidget(
            _buildHarness(
              languageController: langCtrl,
              textScale: size.width == 360 ? 1.3 : 1.0,
              child: AssignedTripsScreen(
                key: ValueKey<String>('trips-$seats-$size-$lang'),
                trips: trips,
                languageController: langCtrl,
                clock: () => now,
                onOpenManifest: (trip) => opened = trip,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('next_trip_pass')),
            findsOneWidget,
            reason: 'next_trip_pass $seats $lang $size',
          );
          expect(
            find.text(langCtrl.tr('next_trip_label')),
            findsOneWidget,
            reason: 'next_trip_label $seats $lang $size',
          );
          expect(
            find.text(langCtrl.tr('other_trips_label')),
            findsOneWidget,
            reason: 'other_trips_label $seats $lang $size',
          );
          expect(
            tester.takeException(),
            isNull,
            reason: 'AssignedTripsScreen $seats $lang at ${size.width}x${size.height}',
          );

          final pass = find.byKey(const Key('next_trip_pass'));
          await tester.ensureVisible(pass);
          await tester.tap(pass);
          await tester.pumpAndSettle();
          expect(opened?.id, 'TRP-2026-0842');
        }
      }
    }
  });

  testWidgets('VehicleStatusScreen renders without exception across sizes, languages, and capacities',
      (tester) async {
    addTearDown(tester.view.reset);

    for (final seats in const <int>[15, 44]) {
      final profile = sampleComplianceProfile(
        vehicles: <DriverVehicleSummary>[
          sampleVehicle(
            seatCapacity: seats,
            latestApprovalCode: 'APR-1904',
            latestApprovalDecision: 'Approved',
          ),
        ],
      );
      final state = VehicleComplianceState.fromProfile(profile);

      for (final size in _testSizes) {
        // Lazy list: keep the width, build the whole page.
        tester.view.physicalSize = Size(size.width, 2600);
        tester.view.devicePixelRatio = 1.0;

        for (final lang in AppConfig.supportedLanguages) {
          final langCtrl = LanguageController(lang);

          await tester.pumpWidget(
            _buildHarness(
              languageController: langCtrl,
              textScale: size.width == 360 ? 1.3 : 1.0,
              child: VehicleStatusScreen(
                key: ValueKey<String>('vehicle-$seats-$size-$lang'),
                languageController: langCtrl,
                initialState: state,
                onOpenProfile: () {},
              ),
            ),
          );
          await tester.pumpAndSettle();

          final expectedLabel =
              langCtrl.tr('seat_plan_label').replaceAll('{count}', '$seats');
          expect(
            find.bySemanticsLabel(expectedLabel),
            findsOneWidget,
            reason: 'seat_plan_label $seats $lang $size',
          );

          final planSize = tester.getSize(find.byType(SeatPlan));
          expect(planSize.width, greaterThan(planSize.height));
          expect(planSize.width, lessThanOrEqualTo(SeatPlan.maxPlanWidth));
          expect(planSize.height, SeatPlan.planHeight);

          final planRect = tester.getRect(find.byType(SeatPlan));
          final seatsFinder = find.text('$seats ${langCtrl.tr('seats_word')}');
          final driverFinder = find.text('Fita Alemayehu • Olit Oljira');
          expect(
            tester.getRect(seatsFinder).bottom,
            lessThanOrEqualTo(planRect.top + 1.0),
            reason: 'seats text above horizontal plan ($seats $lang)',
          );
          expect(
            planRect.bottom,
            lessThanOrEqualTo(tester.getRect(driverFinder).top + 1.0),
            reason: 'horizontal plan above facts ($seats $lang)',
          );

          expect(
            tester.takeException(),
            isNull,
            reason: 'VehicleStatusScreen $seats $lang at ${size.width}x${size.height}',
          );
        }
      }
    }

    // Also verify 0-seat capacity, blocked, and rejected states at 360x740 textScale 1.3.
    tester.view.physicalSize = const Size(360, 2600);
    tester.view.devicePixelRatio = 1.0;
    final zeroState = VehicleComplianceState.fromProfile(
      sampleComplianceProfile(
        vehicles: <DriverVehicleSummary>[sampleVehicle(seatCapacity: 0)],
      ),
    );
    await tester.pumpWidget(
      _buildHarness(
        languageController: LanguageController('EN'),
        textScale: 1.3,
        child: VehicleStatusScreen(
          key: const ValueKey<String>('vehicle-zero'),
          languageController: LanguageController('EN'),
          initialState: zeroState,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SeatPlan), findsNothing);
    expect(tester.takeException(), isNull);

    final blockedState = VehicleComplianceState.fromProfile(
      sampleComplianceProfile(
        expiredLicense: true,
        vehicles: <DriverVehicleSummary>[
          sampleVehicle(
            seatCapacity: 15,
            isPermitValid: false,
            complianceStatus: 'FLAGGED',
            latestApprovalDecision: 'Rejected',
          ),
        ],
        canAnnounceTrip: false,
        aprStatus: 'BLOCKED',
        complianceMessages: const <String>['Permit expired'],
      ),
    );
    await tester.pumpWidget(
      _buildHarness(
        languageController: LanguageController('EN'),
        textScale: 1.3,
        child: VehicleStatusScreen(
          key: const ValueKey<String>('vehicle-blocked'),
          languageController: LanguageController('EN'),
          initialState: blockedState,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('apr_blocked_card')), findsOneWidget);
    expect(tester.takeException(), isNull);

    final rejectedState = VehicleComplianceState.fromProfile(
      sampleComplianceProfile(
        vehicles: <DriverVehicleSummary>[
          sampleVehicle(
            seatCapacity: 15,
            latestApprovalDecision: 'Rejected',
          ),
        ],
      ),
    );
    await tester.pumpWidget(
      _buildHarness(
        languageController: LanguageController('EN'),
        textScale: 1.3,
        child: VehicleStatusScreen(
          key: const ValueKey<String>('vehicle-rejected'),
          languageController: LanguageController('EN'),
          initialState: rejectedState,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('rejected_inspection_note')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Next trip excludes past, cancelled, rejected, departed and arrived trips, appears once, and hides under other filters',
      (tester) async {
    final now = DateTime.utc(2026, 12, 24, 10, 0);
    final langCtrl = LanguageController('EN');

    // Case 1: Only ineligible trips (past, cancelled, rejected, departed, arrived).
    final ineligibleTrips = <DriverTripModel>[
      DriverTripModel(
        id: 'TRP-PAST',
        origin: 'Addis Ababa',
        destination: 'Hawassa',
        route: 'Addis Ababa → Hawassa',
        departureTime: '08:00',
        plannedDeparture: now.subtract(const Duration(hours: 2)),
        bookedSeats: 5,
        capacity: 15,
        status: 'Approved',
      ),
      DriverTripModel(
        id: 'TRP-CANCELLED',
        origin: 'Addis Ababa',
        destination: 'Adama',
        route: 'Addis Ababa → Adama',
        departureTime: '10:30',
        plannedDeparture: now.add(const Duration(minutes: 30)),
        bookedSeats: 3,
        capacity: 15,
        status: 'Cancelled',
      ),
      DriverTripModel(
        id: 'TRP-REJECTED',
        origin: 'Adama',
        destination: 'Hawassa',
        route: 'Adama → Hawassa',
        departureTime: '11:00',
        plannedDeparture: now.add(const Duration(hours: 1)),
        bookedSeats: 0,
        capacity: 15,
        status: 'Rejected',
      ),
      DriverTripModel(
        id: 'TRP-DEPARTED',
        origin: 'Hawassa',
        destination: 'Adama',
        route: 'Hawassa → Adama',
        departureTime: '11:15',
        plannedDeparture: now.add(const Duration(minutes: 75)),
        bookedSeats: 15,
        capacity: 15,
        status: 'Departed',
      ),
      DriverTripModel(
        id: 'TRP-ARRIVED',
        origin: 'Adama',
        destination: 'Modjo',
        route: 'Adama → Modjo',
        departureTime: '11:30',
        plannedDeparture: now.add(const Duration(minutes: 90)),
        bookedSeats: 15,
        capacity: 15,
        status: 'Arrived',
      ),
    ];

    await tester.pumpWidget(
      _buildHarness(
        languageController: langCtrl,
        child: AssignedTripsScreen(
          trips: ineligibleTrips,
          languageController: langCtrl,
          clock: () => now,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('next_trip_pass')), findsNothing);
    expect(find.byType(BoardingPassCard), findsNothing);
    expect(find.text('Next trip'), findsNothing);
    expect(find.text('Other trips'), findsNothing);
    expect(find.text('Addis Ababa → Hawassa'), findsOneWidget);

    // Case 2: Mixed trips; Delayed trip with effectiveEstimatedDeparture after now beats later Approved trip,
    // while earlier Cancelled/Rejected/Past trips are ignored.
    final mixedTrips = <DriverTripModel>[
      ...ineligibleTrips,
      DriverTripModel(
        id: 'TRP-LATE-APPROVED',
        origin: 'Jimma',
        destination: 'Addis Ababa',
        route: 'Jimma → Addis Ababa',
        departureTime: '14:00',
        plannedDeparture: now.add(const Duration(hours: 4)),
        bookedSeats: 10,
        capacity: 44,
        status: 'Approved',
      ),
      DriverTripModel(
        id: 'TRP-DELAYED-NEXT',
        origin: 'Bishoftu',
        destination: 'Hawassa',
        route: 'Bishoftu → Hawassa',
        departureTime: '09:50',
        plannedDeparture: now.subtract(const Duration(minutes: 10)),
        totalDelayMinutes: 40,
        bookedSeats: 8,
        capacity: 15,
        status: 'Delayed',
      ),
    ];

    useTallWindow(tester);
    await tester.pumpWidget(
      _buildHarness(
        languageController: langCtrl,
        child: AssignedTripsScreen(
          key: const ValueKey<String>('mixed-trips'),
          trips: mixedTrips,
          languageController: langCtrl,
          clock: () => now,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final passFinder = find.byKey(const Key('next_trip_pass'));
    expect(passFinder, findsOneWidget);
    expect(find.text('Next trip'), findsOneWidget);
    expect(find.text('Other trips'), findsOneWidget);

    // Chosen trip is inside the boarding pass and appears once only.
    expect(
      find.descendant(of: passFinder, matching: find.text('Bishoftu')),
      findsOneWidget,
    );
    expect(find.textContaining('TRP-DELAYED-N'), findsOneWidget);
    expect(find.text('Bishoftu → Hawassa'), findsNothing);

    // Switching to another filter hides the pass and headings and shows normal card.
    final delayedChip = find.widgetWithText(ChoiceChip, 'Delayed');
    await tester.ensureVisible(delayedChip);
    await tester.pumpAndSettle();
    await tester.tap(delayedChip);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('next_trip_pass')), findsNothing);
    expect(find.text('Next trip'), findsNothing);
    expect(find.text('Other trips'), findsNothing);
    expect(find.text('Bishoftu → Hawassa'), findsOneWidget);
  });
}
