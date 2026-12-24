import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/network/api_client.dart';
import 'package:safar_driver_mobile/core/storage/local_cache.dart';
import 'package:safar_driver_mobile/core/utils/ethiopian_time.dart';
import 'package:safar_driver_mobile/features/dashboard/screens/driver_home_screen.dart';
import 'package:safar_driver_mobile/features/dashboard/services/dashboard_service.dart';
import 'package:safar_driver_mobile/features/trips/models/trip_model.dart';
import 'package:safar_driver_mobile/features/trips/screens/assigned_trips_screen.dart';
import 'package:safar_driver_mobile/features/trips/screens/trip_manifest_screen.dart';
import 'package:safar_driver_mobile/features/trips/services/trip_service.dart';
import 'package:safar_driver_mobile/features/vehicle/models/vehicle_model.dart';
import 'package:safar_driver_mobile/features/vehicle/screens/vehicle_status_screen.dart';
import 'package:safar_driver_mobile/shared/models/driver_model.dart';
import 'package:safar_driver_mobile/shared/widgets/status_badge.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tall_window.dart';

const Map<String, String> _utf8Headers = {
  'content-type': 'application/json; charset=utf-8',
};

DriverModel _driver({DateTime? licenseExpiry}) => DriverModel(
      id: 'drv-1',
      name: 'Abebe Kebede',
      phone: '+251911482910',
      preferredLang: 'EN',
      isActive: true,
      nationalId: 'NID-123456',
      licenseNo: 'LIC-9988',
      licenseExpiry: licenseExpiry ?? DateTime.utc(2027, 6, 1),
      registeredByOperatorId: 'op-1',
    );

DriverVehicleSummary _vehicle({
  String id = 'veh-1',
  String plateNo = 'ET-3-B4821',
  int seatCapacity = 44,
  bool isPermitValid = true,
  DateTime? permitExpiry,
  String? decision = 'Approved',
  String? approvalCode,
}) =>
    DriverVehicleSummary(
      id: id,
      plateNo: plateNo,
      seatCapacity: seatCapacity,
      permitExpiry: permitExpiry ??
          (isPermitValid ? DateTime.utc(2027, 6, 1) : DateTime.utc(2026, 1, 1)),
      isPermitValid: isPermitValid,
      complianceStatus: isPermitValid ? 'ACTIVE' : 'FLAGGED',
      latestApprovalCode: approvalCode,
      latestApprovalDecision: decision,
    );

DemandResponse _demand() => const DemandResponse(
      date: '2026-12-23',
      isEmpty: false,
      corridors: [
        CorridorDemand(
          corridorKey: 'aa-hawassa',
          label: 'Mercato ↔ Hawassa',
          officialFareEtb: 650,
          distanceKm: 275,
          totalWaiting: 30,
          outbound: DirectionDemand(
            routeId: 'rt-out-1',
            origin: 'Mercato',
            originStationName: 'Mercato Terminal',
            destination: 'Hawassa',
            destinationStationName: 'Hawassa Central',
            officialFareEtb: 650,
            reservedSeats: 18,
            requestedSeats: 2,
            totalWaiting: 20,
            timeWindows: [],
          ),
          returnDirection: DirectionDemand(
            routeId: 'rt-ret-1',
            origin: 'Hawassa',
            originStationName: 'Hawassa Central',
            destination: 'Mercato',
            destinationStationName: 'Mercato Terminal',
            officialFareEtb: 650,
            reservedSeats: 8,
            requestedSeats: 2,
            totalWaiting: 10,
            timeWindows: [],
          ),
        ),
      ],
    );

StatusBadge _badgeWithText(WidgetTester tester, String label) {
  final finder = find.ancestor(
    of: find.text(label),
    matching: find.byType(StatusBadge),
  );
  expect(finder, findsOneWidget);
  return tester.widget<StatusBadge>(finder);
}

Future<void> _setTimeViaPicker(
  WidgetTester tester, {
  required String hour,
  required String minute,
}) async {
  await tester.tap(
    find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(IconButton),
    ),
  );
  await tester.pumpAndSettle();
  final fields = find.descendant(
    of: find.byType(Dialog),
    matching: find.byType(TextField),
  );
  expect(fields, findsNWidgets(2));
  await tester.enterText(fields.at(0), hour);
  await tester.enterText(fields.at(1), minute);
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('EthiopianTime helper', () {
    test('converts Ethiopian wall-clock to UTC across midnight and year boundaries', () {
      // 2026-12-24 00:30 EAT (UTC+3) == 2026-12-23 21:30 UTC
      final utcAfterMidnight = EthiopianTime.fromEthiopianWall(2026, 12, 24, 0, 30);
      expect(utcAfterMidnight, DateTime.utc(2026, 12, 23, 21, 30));

      final wallBack = EthiopianTime.toEthiopianWall(utcAfterMidnight);
      expect(wallBack.year, 2026);
      expect(wallBack.month, 12);
      expect(wallBack.day, 24);
      expect(wallBack.hour, 0);
      expect(wallBack.minute, 30);

      // 2026-12-24 02:59 EAT == 2026-12-23 23:59 UTC
      expect(
        EthiopianTime.fromEthiopianWall(2026, 12, 24, 2, 59),
        DateTime.utc(2026, 12, 23, 23, 59),
      );
      // 2026-12-24 03:00 EAT == 2026-12-24 00:00 UTC
      expect(
        EthiopianTime.fromEthiopianWall(2026, 12, 24, 3, 0),
        DateTime.utc(2026, 12, 24, 0, 0),
      );
      // New Year midnight crossing: 2027-01-01 01:15 EAT == 2026-12-31 22:15 UTC
      expect(
        EthiopianTime.fromEthiopianWall(2027, 1, 1, 1, 15),
        DateTime.utc(2026, 12, 31, 22, 15),
      );
    });

    test('produces identical Ethiopian wall time regardless of non-UTC DateTime input', () {
      final utcInstant = DateTime.utc(2026, 12, 23, 22, 51);
      // Convert through local DateTime (whatever the host device timezone is)
      final localInstant = utcInstant.toLocal();

      expect(
        EthiopianTime.formatTime(localInstant),
        EthiopianTime.formatTime(utcInstant),
      );
      expect(EthiopianTime.formatTime(localInstant), '01:51');
      expect(
        EthiopianTime.formatDate(localInstant),
        '2026-12-24',
      );
    });

    test('defaultAnnounceDeparture picks next half hour at least 2 hours away', () {
      // Exact half hour + 2h: 10:00 EAT -> 12:00 EAT (09:00Z)
      expect(
        EthiopianTime.defaultAnnounceDeparture(
          now: EthiopianTime.fromEthiopianWall(2026, 12, 23, 10, 0),
        ),
        EthiopianTime.fromEthiopianWall(2026, 12, 23, 12, 0),
      );

      // 1 second past half hour: 10:00:01 EAT -> 12:30 EAT
      expect(
        EthiopianTime.defaultAnnounceDeparture(
          now: DateTime.utc(2026, 12, 23, 7, 0, 1),
        ),
        EthiopianTime.fromEthiopianWall(2026, 12, 23, 12, 30),
      );

      // 10:15 EAT -> 12:30 EAT
      expect(
        EthiopianTime.defaultAnnounceDeparture(
          now: EthiopianTime.fromEthiopianWall(2026, 12, 23, 10, 15),
        ),
        EthiopianTime.fromEthiopianWall(2026, 12, 23, 12, 30),
      );

      // 10:30 EAT -> 12:30 EAT
      expect(
        EthiopianTime.defaultAnnounceDeparture(
          now: EthiopianTime.fromEthiopianWall(2026, 12, 23, 10, 30),
        ),
        EthiopianTime.fromEthiopianWall(2026, 12, 23, 12, 30),
      );

      // Midnight wrap: 23:59:12 EAT on Dec 23 -> 02:00 EAT on Dec 24
      expect(
        EthiopianTime.defaultAnnounceDeparture(
          now: DateTime.utc(2026, 12, 23, 20, 59, 12),
        ),
        EthiopianTime.fromEthiopianWall(2026, 12, 24, 2, 0),
      );
    });

    test('formatDeparture omits date on today Ethiopian date and shows date otherwise', () {
      final ref = EthiopianTime.fromEthiopianWall(2026, 12, 23, 22, 0);
      final sameEthDay = EthiopianTime.fromEthiopianWall(2026, 12, 23, 23, 45);
      final nextEthDay = EthiopianTime.fromEthiopianWall(2026, 12, 24, 1, 51);
      final nextYear = EthiopianTime.fromEthiopianWall(2027, 1, 2, 8, 5);

      expect(EthiopianTime.formatDeparture(sameEthDay, now: ref), '23:45');
      expect(EthiopianTime.formatDeparture(nextEthDay, now: ref), 'Dec 24, 01:51');
      expect(EthiopianTime.formatDeparture(nextYear, now: ref), 'Jan 2, 2027, 08:05');
    });
  });

  group('Announce sheet rules', () {
    testWidgets('shows default Ethiopian time, rejects past time, and sends exact UTC value',
        (tester) async {
      useTallWindow(tester);
      // 2026-12-23 12:00 EAT (09:00 UTC) -> default departure is 2026-12-23 14:00 EAT
      final fixedNow = DateTime.utc(2026, 12, 23, 9, 0);
      final sentBodies = <Map<String, dynamic>>[];

      final service = DashboardService(
        apiClient: ApiClient(
          client: MockClient((req) async {
            if (req.url.path.endsWith('/api/trips/round-trip') && req.method == 'POST') {
              sentBodies.add(jsonDecode(req.body) as Map<String, dynamic>);
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': <String, dynamic>{
                    'trip': <String, dynamic>{
                      'id': 'TRP-NEW-1',
                      'origin': 'Mercato',
                      'destination': 'Hawassa',
                      'plannedDeparture': sentBodies.last['plannedDeparture'],
                      'plateNo': 'ET-3-B4821',
                      'bookedSeats': 0,
                      'capacity': 44,
                      'officialFareEtb': 650,
                      'status': 'Announced',
                    },
                    'returnTrip': <String, dynamic>{
                      'id': 'TRP-NEW-1R',
                      'origin': 'Hawassa',
                      'destination': 'Mercato',
                      'plannedDeparture': sentBodies.last['returnDeparture'],
                      'plateNo': 'ET-3-B4821',
                      'bookedSeats': 0,
                      'capacity': 44,
                      'officialFareEtb': 650,
                      'status': 'Announced',
                    },
                  },
                }),
                201,
                headers: _utf8Headers,
              );
            }
            return http.Response('{"success":true,"data":{}}', 200, headers: _utf8Headers);
          }),
        ),
        localCache: LocalCache(),
      );

      final profile = DriverComplianceProfile(
        driver: _driver(),
        stationName: 'Mercato',
        operatorName: 'Olit Oljira',
        vehicles: [_vehicle()],
        canAnnounceTrip: true,
        aprStatus: 'APR_READY',
        complianceMessages: const [],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DriverHomeScreen(
              dashboardService: service,
              languageController: LanguageController('EN'),
              initialProfile: profile,
              initialDemand: _demand(),
              clock: () => fixedNow,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Ethiopian time'), findsOneWidget);
      expect(find.text('2026-12-23'), findsOneWidget);
      expect(find.text('14:00'), findsOneWidget);

      // Pick a time in the past (10:00 EAT < 12:00 EAT) -> error in sheet, sends nothing.
      await tester.tap(find.byKey(const Key('announce_time_picker_btn')));
      await tester.pumpAndSettle();
      await _setTimeViaPicker(tester, hour: '10', minute: '00');

      expect(find.byKey(const Key('announce_sheet_error')), findsOneWidget);
      expect(
        find.text(AppLocalizations.translate('EN', 'announce_past_time_error')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('publish_trip_confirm_btn')));
      await tester.pumpAndSettle();
      expect(sentBodies, isEmpty);

      // Pick Dec 24 at 01:30 EAT -> exact UTC sent is 2026-12-23T22:30:00.000Z
      await tester.tap(find.byKey(const Key('announce_date_picker_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('24'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('announce_time_picker_btn')));
      await tester.pumpAndSettle();
      await _setTimeViaPicker(tester, hour: '01', minute: '30');

      expect(find.byKey(const Key('announce_sheet_error')), findsNothing);
      await tester.tap(find.byKey(const Key('publish_trip_confirm_btn')));
      await tester.pumpAndSettle();

      expect(sentBodies, hasLength(1));
      expect(sentBodies.first['plannedDeparture'], '2026-12-23T22:30:00.000Z');
      expect(sentBodies.first['returnDeparture'], '2026-12-25T04:00:00.000Z');
    });

    testWidgets('offers only valid-permit vehicles and updates seat choices on selection',
        (tester) async {
      useTallWindow(tester);
      final fixedNow = DateTime.utc(2026, 12, 23, 9, 0);
      final sentBodies = <Map<String, dynamic>>[];

      final service = DashboardService(
        apiClient: ApiClient(
          client: MockClient((req) async {
            if (req.url.path.endsWith('/api/trips/round-trip') && req.method == 'POST') {
              sentBodies.add(jsonDecode(req.body) as Map<String, dynamic>);
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': <String, dynamic>{
                    'trip': <String, dynamic>{
                      'id': 'TRP-NEW-2',
                      'origin': 'Mercato',
                      'destination': 'Hawassa',
                      'plannedDeparture': sentBodies.last['plannedDeparture'],
                      'plateNo': 'ET-22222',
                      'bookedSeats': 0,
                      'capacity': 22,
                      'officialFareEtb': 650,
                      'status': 'Announced',
                    },
                    'returnTrip': <String, dynamic>{
                      'id': 'TRP-NEW-2R',
                      'origin': 'Hawassa',
                      'destination': 'Mercato',
                      'plannedDeparture': sentBodies.last['returnDeparture'],
                      'plateNo': 'ET-22222',
                      'bookedSeats': 0,
                      'capacity': 22,
                      'officialFareEtb': 650,
                      'status': 'Announced',
                    },
                  },
                }),
                201,
                headers: _utf8Headers,
              );
            }
            return http.Response('{"success":true,"data":{}}', 200, headers: _utf8Headers);
          }),
        ),
        localCache: LocalCache(),
      );

      final profile = DriverComplianceProfile(
        driver: _driver(),
        stationName: 'Mercato',
        operatorName: 'Olit Oljira',
        vehicles: [
          _vehicle(id: 'v-exp', plateNo: 'ET-EXPIRED', seatCapacity: 30, isPermitValid: false),
          _vehicle(id: 'v-1', plateNo: 'ET-11111', seatCapacity: 44, isPermitValid: true),
          _vehicle(id: 'v-2', plateNo: 'ET-22222', seatCapacity: 22, isPermitValid: true),
        ],
        canAnnounceTrip: true,
        aprStatus: 'APR_READY',
        complianceMessages: const [],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DriverHomeScreen(
              dashboardService: service,
              languageController: LanguageController('EN'),
              initialProfile: profile,
              initialDemand: _demand(),
              clock: () => fixedNow,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
      await tester.pumpAndSettle();

      // Open vehicle dropdown and verify expired vehicle is excluded from its items and menu.
      final dropdownFinder = find.byKey(const Key('announce_vehicle_dropdown'));
      final dropdownButton = tester.widget<DropdownButton<String>>(
        find.descendant(
          of: dropdownFinder,
          matching: find.byType(DropdownButton<String>),
        ),
      );
      expect(
        dropdownButton.items!.map((item) => item.value).toList(),
        equals(<String>['v-1', 'v-2']),
      );
      expect(
        find.descendant(
          of: dropdownFinder,
          matching: find.textContaining('ET-EXPIRED', skipOffstage: false),
        ),
        findsNothing,
      );

      await tester.tap(dropdownFinder);
      await tester.pumpAndSettle();

      final openedMenu = find
          .ancestor(
            of: find.textContaining('ET-22222 · 22 Seats').last,
            matching: find.byType(Scrollable),
          )
          .first;
      expect(
        find.descendant(
          of: openedMenu,
          matching: find.textContaining('ET-EXPIRED'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: openedMenu,
          matching: find.textContaining('ET-11111 · 44 Seats'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: openedMenu,
          matching: find.textContaining('ET-22222 · 22 Seats'),
        ),
        findsOneWidget,
      );

      await tester.tap(
        find.descendant(
          of: openedMenu,
          matching: find.textContaining('ET-22222 · 22 Seats'),
        ),
      );
      await tester.pumpAndSettle();

      // Seat choices follow the chosen 22-seat vehicle.
      expect(find.text('22 / 22'), findsOneWidget);
      await tester.tap(find.byKey(const Key('announce_seats_dropdown')));
      await tester.pumpAndSettle();
      expect(find.text('18 / 22'), findsWidgets);
      await tester.tap(find.text('18 / 22').last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('publish_trip_confirm_btn')),
      );
      await tester.tap(find.byKey(const Key('publish_trip_confirm_btn')));
      await tester.pumpAndSettle();

      expect(sentBodies, hasLength(1));
      expect(sentBodies.first['vehicleId'], 'v-2');
      expect(sentBodies.first['offeredSeats'], 18);
      expect(sentBodies.first['returnDeparture'], isNotNull);
    });

    testWidgets('blocks send in sheet when license or permit expires before chosen departure',
        (tester) async {
      useTallWindow(tester);
      final fixedNow = DateTime.utc(2026, 12, 23, 9, 0);
      var postCount = 0;

      final service = DashboardService(
        apiClient: ApiClient(
          client: MockClient((req) async {
            if (req.url.path.endsWith('/api/trips/round-trip') && req.method == 'POST') {
              postCount++;
            }
            return http.Response('{"success":true,"data":{}}', 200, headers: _utf8Headers);
          }),
        ),
        localCache: LocalCache(),
      );

      // Permit expires Dec 25, 00:00Z; driver picks Dec 26 -> blocked in sheet
      final expiringPermitProfile = DriverComplianceProfile(
        driver: _driver(licenseExpiry: DateTime.utc(2027, 6, 1)),
        stationName: 'Mercato',
        operatorName: 'Olit Oljira',
        vehicles: [
          _vehicle(
            isPermitValid: true,
            permitExpiry: DateTime.utc(2026, 12, 25, 0, 0),
          ),
        ],
        canAnnounceTrip: true,
        aprStatus: 'APR_READY',
        complianceMessages: const [],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DriverHomeScreen(
              key: const ValueKey('expiring-permit'),
              dashboardService: service,
              languageController: LanguageController('EN'),
              initialProfile: expiringPermitProfile,
              initialDemand: _demand(),
              clock: () => fixedNow,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('announce_date_picker_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('26'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(
        find.text(AppLocalizations.translate('EN', 'error_permit_expires_before_departure')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('publish_trip_confirm_btn')));
      await tester.pumpAndSettle();
      expect(postCount, 0);

      // Close sheet and test license expiring before departure
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      final expiringLicenseProfile = DriverComplianceProfile(
        driver: _driver(licenseExpiry: DateTime.utc(2026, 12, 25, 0, 0)),
        stationName: 'Mercato',
        operatorName: 'Olit Oljira',
        vehicles: [_vehicle(permitExpiry: DateTime.utc(2027, 6, 1))],
        canAnnounceTrip: true,
        aprStatus: 'APR_READY',
        complianceMessages: const [],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DriverHomeScreen(
              key: const ValueKey('expiring-license'),
              dashboardService: service,
              languageController: LanguageController('EN'),
              initialProfile: expiringLicenseProfile,
              initialDemand: _demand(),
              clock: () => fixedNow,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('announce_date_picker_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('26'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(
        find.text(AppLocalizations.translate('EN', 'error_license_expires_before_departure')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('publish_trip_confirm_btn')));
      await tester.pumpAndSettle();
      expect(postCount, 0);
    });

    testWidgets('displays translated error messages for the three backend error codes in EN, AM, and AO',
        (tester) async {
      useTallWindow(tester);
      final fixedNow = DateTime.utc(2026, 12, 23, 9, 0);
      final cases = <({String code, int status, String key})>[
        (
          code: 'LICENSE_EXPIRES_BEFORE_DEPARTURE',
          status: 403,
          key: 'error_license_expires_before_departure',
        ),
        (
          code: 'PERMIT_EXPIRES_BEFORE_DEPARTURE',
          status: 403,
          key: 'error_permit_expires_before_departure',
        ),
        (
          code: 'TRIP_OVERLAP',
          status: 409,
          key: 'error_trip_overlap',
        ),
      ];

      for (final langCode in const ['EN', 'AM', 'AO']) {
        for (final c in cases) {
          final service = DashboardService(
            apiClient: ApiClient(
              client: MockClient((req) async {
                if (req.url.path.endsWith('/api/trips/round-trip') && req.method == 'POST') {
                  return http.Response(
                    jsonEncode(<String, dynamic>{
                      'success': false,
                      'error': <String, dynamic>{
                        'code': c.code,
                        'message': 'RAW_SERVER_ENGLISH_MESSAGE',
                      },
                    }),
                    c.status,
                    headers: _utf8Headers,
                  );
                }
                return http.Response('{"success":true,"data":{}}', 200, headers: _utf8Headers);
              }),
            ),
            localCache: LocalCache(),
          );

          final profile = DriverComplianceProfile(
            driver: _driver(),
            stationName: 'Mercato',
            operatorName: 'Olit Oljira',
            vehicles: [_vehicle()],
            canAnnounceTrip: true,
            aprStatus: 'APR_READY',
            complianceMessages: const [],
          );

          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey('err-$langCode-${c.code}'),
              home: Scaffold(
                body: DriverHomeScreen(
                  dashboardService: service,
                  languageController: LanguageController(langCode),
                  initialProfile: profile,
                  initialDemand: _demand(),
                  clock: () => fixedNow,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
          await tester.pumpAndSettle();

          await tester.tap(find.byKey(const Key('publish_trip_confirm_btn')));
          await tester.pumpAndSettle();

          expect(
            find.text(AppLocalizations.translate(langCode, c.key)),
            findsOneWidget,
            reason: '$langCode ${c.code}',
          );
          expect(find.text('RAW_SERVER_ENGLISH_MESSAGE'), findsNothing);

          await tester.tap(find.byIcon(Icons.close));
          await tester.pumpAndSettle();
        }
      }
    });

    testWidgets('announce sheet scrolls and fits cleanly at 320 wide and text scale 1.3',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fixedNow = DateTime.utc(2026, 12, 23, 9, 0);
      final service = DashboardService(
        apiClient: ApiClient(
          client: MockClient((_) async => http.Response('{"success":true,"data":{}}', 200)),
        ),
        localCache: LocalCache(),
      );

      final profile = DriverComplianceProfile(
        driver: _driver(),
        stationName: 'Mercato',
        operatorName: 'Olit Oljira',
        vehicles: [
          _vehicle(id: 'v-1', plateNo: 'ET-11111', seatCapacity: 44),
          _vehicle(id: 'v-2', plateNo: 'ET-22222', seatCapacity: 22),
        ],
        canAnnounceTrip: true,
        aprStatus: 'APR_READY',
        complianceMessages: const [],
      );

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.3),
            ),
            child: child!,
          ),
          home: Scaffold(
            body: DriverHomeScreen(
              dashboardService: service,
              languageController: LanguageController('EN'),
              initialProfile: profile,
              initialDemand: _demand(),
              clock: () => fixedNow,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.scrollUntilVisible(
        find.byKey(const Key('open_announce_trip_btn')),
        100,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(find.byKey(const Key('announce_sheet_scroll')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('publish_trip_confirm_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('publish_trip_confirm_btn')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Vehicle page and home badge', () {
    testWidgets('rejected vehicle uses normal view with Failed badge, checklist failure, and note',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final profile = DriverComplianceProfile(
        driver: _driver(),
        stationName: 'Mercato',
        operatorName: 'Olit Oljira',
        vehicles: [
          _vehicle(isPermitValid: true, decision: 'Rejected', approvalCode: 'APR-9999'),
        ],
        canAnnounceTrip: true,
        aprStatus: 'READY',
        complianceMessages: const [],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VehicleStatusScreen(
              languageController: LanguageController('EN'),
              initialState: VehicleComplianceState.fromProfile(profile),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('apr_blocked_card')), findsNothing);
      expect(find.byKey(const Key('blocked_publish_trip_btn')), findsNothing);
      expect(find.text('Verified'), findsNothing);
      expect(find.text('APR-9999'), findsNothing);

      final badge = _badgeWithText(tester, 'Failed');
      expect(badge.tone, StatusTone.danger);

      expect(find.byKey(const Key('rejected_inspection_note')), findsOneWidget);
      expect(
        find.text(AppLocalizations.translate('EN', 'rejected_inspection_note')),
        findsOneWidget,
      );
      expect(find.text('Last station check'), findsOneWidget);
    });

    testWidgets('home page badge says Can announce trips instead of APR Ready',
        (tester) async {
      final profile = DriverComplianceProfile(
        driver: _driver(),
        stationName: 'Mercato',
        operatorName: 'Olit Oljira',
        vehicles: [_vehicle(decision: 'Rejected')],
        canAnnounceTrip: true,
        aprStatus: 'APR_READY',
        complianceMessages: const [],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DriverHomeScreen(
              languageController: LanguageController('EN'),
              initialProfile: profile,
              initialDemand: _demand(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('APR Ready'), findsNothing);
      final badge = _badgeWithText(tester, 'Can announce trips');
      expect(badge.tone, StatusTone.success);
    });

    testWidgets('home page has no overflow at 320 wide and text scale 1.3 in EN, AM, and AO',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final profile = DriverComplianceProfile(
        driver: _driver(),
        stationName: 'Kaliti Station',
        operatorName: 'Olit Oljira',
        vehicles: [_vehicle(plateNo: 'ET-3-B4821', decision: 'Approved')],
        canAnnounceTrip: true,
        aprStatus: 'APR_READY',
        complianceMessages: const [],
      );

      for (final langCode in const ['EN', 'AM', 'AO']) {
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey('home-overflow-$langCode'),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.3),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: DriverHomeScreen(
                languageController: LanguageController(langCode),
                initialProfile: profile,
                initialDemand: _demand(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'No overflow in $langCode');

        final badgeLabel = AppLocalizations.translate(langCode, 'can_announce_trips');
        final badgeFinder = find.text(badgeLabel);
        expect(badgeFinder, findsOneWidget, reason: 'Full badge text in $langCode');
        expect(find.text('Abebe Kebede'), findsOneWidget);
        expect(find.textContaining('ET-3-B4821'), findsOneWidget);

        final badgeRect = tester.getRect(badgeFinder);
        expect(badgeRect.left, greaterThanOrEqualTo(0));
        expect(badgeRect.right, lessThanOrEqualTo(320));
      }
    });
  });

  group('Delay rules across trips and manifest', () {
    testWidgets('delay button appears only for Announced, Boarding, Approved, and Delayed',
        (tester) async {
      const allStates = <String>[
        'Announced',
        'Boarding',
        'Approved',
        'Delayed',
        'Rejected',
        'Departed',
        'Arrived',
        'Cancelled',
      ];
      const delayAllowed = {'Announced', 'Boarding', 'Approved', 'Delayed'};
      const cancelBlocked = {'Arrived', 'Cancelled', 'Departed'};

      for (final status in allStates) {
        final trip = DriverTripModel(
          id: 'TRP-$status',
          origin: 'Mercato',
          destination: 'Hawassa',
          route: 'Mercato → Hawassa',
          departureTime: '08:00',
          plannedDeparture: DateTime.utc(2026, 12, 23, 5, 0),
          bookedSeats: 10,
          capacity: 44,
          officialFareEtb: 650,
          status: status,
        );

        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey('status-$status'),
            home: TripManifestScreen(
              tripId: trip.id,
              languageController: LanguageController('EN'),
              initialManifest: TripManifestResponse(trip: trip, manifest: const []),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('manifest_report_delay_btn')),
          delayAllowed.contains(status) ? findsOneWidget : findsNothing,
          reason: 'delay button for $status',
        );
        expect(
          find.byKey(const Key('manifest_cancel_trip_btn')),
          cancelBlocked.contains(status) ? findsNothing : findsOneWidget,
          reason: 'cancel button for $status',
        );
      }
    });

    testWidgets(
        'shows total delay, new departure, original Ethiopian time with date, and additive delay sheet/message',
        (tester) async {
    useTallWindow(tester);
      // Current Ethiopian time: 2026-12-23 12:00 EAT (09:00 UTC)
      final fixedNow = DateTime.utc(2026, 12, 23, 9, 0);
      // Planned departure is next Ethiopian day: 2026-12-24 01:51 EAT (2026-12-23 22:51 UTC)
      const plannedIso = '2026-12-23T22:51:00.000Z';
      // Estimated after 45 min delay: 2026-12-24 02:36 EAT (2026-12-23 23:36 UTC)
      const est45Iso = '2026-12-23T23:36:00.000Z';
      // Estimated after another +30 min (total 75 min): 2026-12-24 03:06 EAT (2026-12-24 00:06 UTC)
      const est75Iso = '2026-12-24T00:06:00.000Z';

      var totalDelay = 45;
      var estIso = est45Iso;

      final trip = DriverTripModel.fromJson(<String, dynamic>{
        'id': 'TRP-APP-1',
        'origin': 'Mercato',
        'destination': 'Hawassa',
        'plannedDeparture': plannedIso,
        'estimatedDeparture': est45Iso,
        'totalDelayMinutes': 45,
        'plateNo': 'ET-3-B4821',
        'bookedSeats': 15,
        'capacity': 44,
        'officialFareEtb': 650,
        'status': 'Approved',
        'approvalCode': 'APR-1904',
      });

      // 1. AssignedTripsScreen shows Approved + Delayed, original Ethiopian date/time, total delay, new departure
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AssignedTripsScreen(
              trips: [trip],
              languageController: LanguageController('EN'),
              clock: () => fixedNow,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(_badgeWithText(tester, 'Approved').tone, StatusTone.success);
      expect(_badgeWithText(tester, 'Delayed').tone, StatusTone.warning);
      // The ticket shows the date and the time as two texts.
      expect(find.text('Dep: Dec 24'), findsOneWidget);
      expect(find.text('01:51'), findsOneWidget);
      expect(
        find.textContaining('Total delay: +45 min • New departure: Dec 24, 02:36'),
        findsOneWidget,
      );

      // 2. TripManifestScreen shows both facts, delay details, additive sheet, and rich snackbar
      final tripService = TripService(
        apiClient: ApiClient(
          client: MockClient((req) async {
            if (req.url.path.endsWith('/manifest')) {
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': <String, dynamic>{
                    'trip': <String, dynamic>{
                      'id': 'TRP-APP-1',
                      'origin': 'Mercato',
                      'destination': 'Hawassa',
                      'plannedDeparture': plannedIso,
                      'estimatedDeparture': estIso,
                      'totalDelayMinutes': totalDelay,
                      'plateNo': 'ET-3-B4821',
                      'confirmedSeats': 15,
                      'capacity': 44,
                      'officialFareEtb': 650,
                      'status': 'Approved',
                      'approvalCode': 'APR-1904',
                    },
                    'manifest': const <dynamic>[],
                  },
                }),
                200,
                headers: _utf8Headers,
              );
            }
            if (req.url.path.endsWith('/status') && req.method == 'PATCH') {
              totalDelay = 75;
              estIso = est75Iso;
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'success': true,
                  'data': <String, dynamic>{
                    'tripId': 'TRP-APP-1',
                    'status': 'Approved',
                    'totalDelayMinutes': 75,
                    'estimatedDeparture': est75Iso,
                    'delayOrCancelNote': 'Delayed +75m: Traffic / Highway',
                    'notificationsSent': 15,
                    'refundsInitiated': 0,
                  },
                }),
                200,
                headers: _utf8Headers,
              );
            }
            return http.Response('{"success":true,"data":{}}', 200, headers: _utf8Headers);
          }),
        ),
        localCache: LocalCache(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: TripManifestScreen(
            tripId: 'TRP-APP-1',
            tripService: tripService,
            languageController: LanguageController('EN'),
            clock: () => fixedNow,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(_badgeWithText(tester, 'Approved').tone, StatusTone.success);
      expect(_badgeWithText(tester, 'Delayed').tone, StatusTone.warning);
      expect(find.text('Dec 24, 01:51'), findsOneWidget);
      expect(find.byKey(const Key('manifest_delay_summary')), findsOneWidget);
      expect(
        find.text('Total delay: +45 min • New departure: Dec 24, 02:36'),
        findsOneWidget,
      );
      expect(find.text('Original: Dec 24, 01:51'), findsOneWidget);

      // Open delay sheet -> verify additive note & current total
      await tester.tap(find.byKey(const Key('manifest_report_delay_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Current total delay: +45 min'), findsOneWidget);
      expect(
        find.text('Delay minutes are added to any earlier delay.'),
        findsOneWidget,
      );

      // Send +30 min delay -> Approved stays Approved, totalDelay becomes 75, snackbar shows all details
      await tester.tap(find.byKey(const Key('confirm_send_delay_btn')));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Delay alert sent to 15 passenger(s). Total delay: +75 min. Original: Dec 24, 01:51, new departure: Dec 24, 03:06.',
        ),
        findsOneWidget,
      );
      // White text needs the dark message background from the theme.
      expect(tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor, isNull);
      expect(
        find.text('Total delay: +75 min • New departure: Dec 24, 03:06'),
        findsOneWidget,
      );
    });
  });
}
