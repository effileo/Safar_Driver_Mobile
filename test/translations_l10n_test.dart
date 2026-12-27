import 'dart:convert';
import 'dart:io';

import 'package:flutter/cupertino.dart' show CupertinoLocalizations;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safar_driver_mobile/core/config/app_config.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/l10n/oromo_material_localizations.dart';
import 'package:safar_driver_mobile/core/network/api_client.dart';
import 'package:safar_driver_mobile/core/storage/local_cache.dart';
import 'package:safar_driver_mobile/core/utils/ethiopian_time.dart';
import 'package:safar_driver_mobile/features/auth/services/auth_service.dart';
import 'package:safar_driver_mobile/features/dashboard/screens/driver_home_screen.dart';
import 'package:safar_driver_mobile/features/dashboard/services/dashboard_service.dart';
import 'package:safar_driver_mobile/features/earnings/screens/checkout_summary_screen.dart';
import 'package:safar_driver_mobile/features/earnings/services/earnings_service.dart';
import 'package:safar_driver_mobile/features/trips/models/trip_model.dart';
import 'package:safar_driver_mobile/features/trips/screens/assigned_trips_screen.dart';
import 'package:safar_driver_mobile/features/trips/screens/trip_manifest_screen.dart';
import 'package:safar_driver_mobile/features/trips/services/trip_service.dart';
import 'package:safar_driver_mobile/features/ussd/screens/ussd_simulator_screen.dart';
import 'package:safar_driver_mobile/features/ussd/services/ussd_service.dart';
import 'package:safar_driver_mobile/features/vehicle/models/vehicle_model.dart';
import 'package:safar_driver_mobile/features/vehicle/screens/vehicle_status_screen.dart';
import 'package:safar_driver_mobile/main.dart';
import 'package:safar_driver_mobile/shared/models/driver_model.dart';
import 'package:safar_driver_mobile/shared/widgets/status_badge.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tall_window.dart';

DriverModel _sampleDriver({String lang = 'EN'}) => DriverModel(
      id: 'drv-1',
      name: 'Abebe Bikila',
      phone: '+251911000001',
      preferredLang: lang,
      isActive: true,
      nationalId: 'NID-1234',
      licenseNo: 'LIC-5678',
      licenseExpiry: DateTime.utc(2030, 1, 1),
      registeredByOperatorId: 'op-1',
    );

DriverTripModel _sampleTrip({
  String status = 'Approved',
  int totalDelayMinutes = 0,
  String? delayOrCancelNote,
}) =>
    DriverTripModel(
      id: 'trip-0011223344',
      routeId: 'route-1',
      origin: 'Addis Ababa',
      originStationName: 'Autobus Tera',
      destination: 'Adama',
      destinationStationName: 'Adama Main',
      route: 'Addis Ababa → Adama',
      departureTime: '08:30',
      plannedDeparture: DateTime.utc(2026, 6, 15, 5, 30),
      totalDelayMinutes: totalDelayMinutes,
      plateNo: 'ET-12345',
      bookedSeats: 12,
      capacity: 45,
      officialFareEtb: 250,
      status: status,
      delayOrCancelNote: delayOrCancelNote,
    );

/// Loads the app's own letters. The default test font is far wider.
Future<void> loadAppFonts() async {
  const families = {
    'Outfit': ['Outfit-Light', 'Outfit-Regular', 'Outfit-Medium', 'Outfit-SemiBold'],
    'Roboto': ['Roboto-Regular', 'Roboto-Medium', 'Roboto-Bold'],
    'NotoSansEthiopic': ['NotoSansEthiopic-Regular', 'NotoSansEthiopic-Bold'],
    'SafarSymbols': ['SafarSymbols'],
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

void main() {
  setUpAll(loadAppFonts);

  testWidgets('welcome page title fits at 360 pixels in every language', (tester) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final lang in AppConfig.supportedLanguages) {
      await tester.pumpWidget(
        SafarDriverApp(
          key: ValueKey(lang),
          localCache: LocalCache(),
          initialLanguage: lang,
          skipAutoRestore: true,
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull, reason: lang);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Translation catalog completeness', () {
    test('every supported language has every key and no empty values', () {
      final catalog = AppLocalizations.catalog;
      final enKeys = catalog['EN']!.keys.toSet();

      for (final lang in AppConfig.supportedLanguages) {
        final langMap = catalog[lang];
        expect(langMap, isNotNull, reason: 'Missing catalog for $lang');

        final missingInLang = enKeys.difference(langMap!.keys.toSet());
        expect(
          missingInLang,
          isEmpty,
          reason: '$lang is missing keys: $missingInLang',
        );

        final extraInLang = langMap.keys.toSet().difference(enKeys);
        expect(
          extraInLang,
          isEmpty,
          reason: '$lang has extra keys not in EN: $extraInLang',
        );

        for (final entry in langMap.entries) {
          expect(
            entry.value.trim(),
            isNotEmpty,
            reason: '$lang key "${entry.key}" must not be empty',
          );
        }
      }
    });

    test('done_btn closes dialogs with localized close word in AM and AO', () {
      expect(AppLocalizations.translate('EN', 'done_btn'), 'Done');
      expect(AppLocalizations.translate('AM', 'done_btn'), 'ዝጋ');
      expect(AppLocalizations.translate('AO', 'done_btn'), 'Cufi');
    });
  });

  group('1. Status words across EN, AM, AO', () {
    const tripStatuses = <String>[
      'Announced',
      'Boarding',
      'Approved',
      'Departed',
      'Arrived',
      'Delayed',
      'Cancelled',
      'Rejected',
      'Flagged',
    ];
    const reservationStatuses = <String>[
      'Confirmed',
      'Locked',
      'Boarded',
      'Cancelled',
      'Expired',
      'Released',
    ];

    test('StatusBadge.fromStatus translates trip, reservation and unknown statuses', () {
      for (final lang in AppConfig.supportedLanguages) {
        String tr(String k) => AppLocalizations.translate(lang, k);

        for (final status in [...tripStatuses, ...reservationStatuses]) {
          final badge = StatusBadge.fromStatus(status, tr: tr);
          expect(badge.label, isNotEmpty);
          if (lang != 'EN') {
            expect(badge.label, isNot(status));
          }
        }

        // Singular Amharic check (must not use plural filter_* words)
        if (lang == 'AM') {
          expect(StatusBadge.fromStatus('Announced', tr: tr).label, 'የታወቀ');
          expect(StatusBadge.fromStatus('Approved', tr: tr).label, 'የጸደቀ');
          expect(StatusBadge.fromStatus('Delayed', tr: tr).label, 'የዘገየ');
          expect(StatusBadge.fromStatus('Cancelled', tr: tr).label, 'የተሰረዘ');
        }

        // Unknown status uses general word, never raw text
        final unknown = StatusBadge.fromStatus('MysteryState', tr: tr);
        expect(unknown.label, isNot('MysteryState'));
        expect(unknown.label, tr('status_unknown'));
      }

      // Color/tone still derives from raw status value
      expect(
        StatusBadge.fromStatus('Approved', tr: (k) => AppLocalizations.translate('AM', k)).tone,
        StatusTone.success,
      );
      expect(
        StatusBadge.fromStatus('Delayed', tr: (k) => AppLocalizations.translate('AO', k)).tone,
        StatusTone.warning,
      );
      expect(
        StatusBadge.fromStatus('Cancelled', tr: (k) => AppLocalizations.translate('AM', k)).tone,
        StatusTone.danger,
      );
      expect(
        StatusBadge.fromStatus('Announced', tr: (k) => AppLocalizations.translate('AO', k)).tone,
        StatusTone.info,
      );
    });

    testWidgets('AssignedTripsScreen and TripManifestScreen show singular Delayed badge', (tester) async {
      useTallWindow(tester);
      for (final lang in AppConfig.supportedLanguages) {
        final ctrl = LanguageController(lang);
        final trip = _sampleTrip(status: 'Approved', totalDelayMinutes: 30);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AssignedTripsScreen(
                trips: [trip],
                languageController: ctrl,
                clock: () => DateTime.utc(2026, 6, 14, 9, 0),
              ),
            ),
          ),
        );

        // The filter row above the list may hold the same words.
        expect(find.widgetWithText(StatusBadge, ctrl.tr('status_approved')), findsOneWidget);
        expect(find.widgetWithText(StatusBadge, ctrl.tr('status_delayed')), findsOneWidget);
        if (lang == 'AM') {
          expect(find.widgetWithText(StatusBadge, 'የዘገየ'), findsOneWidget);
          expect(find.widgetWithText(StatusBadge, 'የዘገዩ'), findsNothing);
        }

        await tester.pumpWidget(
          MaterialApp(
            home: TripManifestScreen(
              tripId: trip.id,
              languageController: ctrl,
              initialManifest: TripManifestResponse(
                trip: trip,
                manifest: const [
                  ManifestPassengerItem(
                    reservationId: 'res-1',
                    seatNo: 1,
                    passengerName: 'Sara',
                    bookingCode: 'BK-01',
                    channel: 'WalkIn',
                    status: 'Boarded',
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.text(ctrl.tr('status_approved')), findsOneWidget);
        expect(find.text(ctrl.tr('status_delayed')), findsOneWidget);
        expect(find.text(ctrl.tr('status_boarded')), findsOneWidget);
      }
    });
  });

  group('2. Payment method labels across EN, AM, AO', () {
    testWidgets('TripManifestScreen translates all payment channels', (tester) async {
    useTallWindow(tester);
      for (final lang in AppConfig.supportedLanguages) {
        final ctrl = LanguageController(lang);
        final trip = _sampleTrip();

        await tester.pumpWidget(
          MaterialApp(
            home: TripManifestScreen(
              tripId: trip.id,
              languageController: ctrl,
              initialManifest: TripManifestResponse(
                trip: trip,
                manifest: const [
                  ManifestPassengerItem(
                    reservationId: 'r1',
                    seatNo: 1,
                    passengerName: 'P1',
                    bookingCode: 'B1',
                    channel: 'USSD',
                    status: 'Confirmed',
                  ),
                  ManifestPassengerItem(
                    reservationId: 'r2',
                    seatNo: 2,
                    passengerName: 'P2',
                    bookingCode: 'B2',
                    channel: 'WalkIn',
                    status: 'Confirmed',
                  ),
                  ManifestPassengerItem(
                    reservationId: 'r3',
                    seatNo: 3,
                    passengerName: 'P3',
                    bookingCode: 'B3',
                    channel: 'Web',
                    status: 'Confirmed',
                  ),
                  ManifestPassengerItem(
                    reservationId: 'r4',
                    seatNo: 4,
                    passengerName: 'P4',
                    bookingCode: 'B4',
                    channel: 'Mobile',
                    status: 'Confirmed',
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.text('B1 • ${ctrl.tr('channel_ussd')}'), findsOneWidget);
        expect(find.text('B2 • ${ctrl.tr('channel_walk_in')}'), findsOneWidget);
        expect(find.text('B3 • ${ctrl.tr('channel_web_mobile_money')}'), findsOneWidget);
        expect(find.text('B4 • ${ctrl.tr('channel_mobile_money')}'), findsOneWidget);
      }
    });
  });

  group('3. Delay reasons and notes across EN, AM, AO', () {
    test('formatDelayOrCancelNote translates prefix and known reasons while keeping custom reasons', () {
      for (final lang in AppConfig.supportedLanguages) {
        String tr(String k) => AppLocalizations.translate(lang, k);

        expect(
          AppLocalizations.formatDelayOrCancelNote(
            'Delayed +30m: Traffic / Highway',
            tr,
          ),
          '${tr('status_delayed')} +30 ${tr('min_short')}: ${tr('delay_reason_traffic')}',
        );
        expect(
          AppLocalizations.formatDelayOrCancelNote(
            'Delayed +15m: Mechanical Check',
            tr,
          ),
          '${tr('status_delayed')} +15 ${tr('min_short')}: ${tr('delay_reason_mechanical')}',
        );
        expect(
          AppLocalizations.formatDelayOrCancelNote(
            'Delayed +60m: Road / Weather',
            tr,
          ),
          '${tr('status_delayed')} +60 ${tr('min_short')}: ${tr('delay_reason_weather')}',
        );
        expect(
          AppLocalizations.formatDelayOrCancelNote(
            'Delayed +30m: Traffic / Highway delay reported via *842#',
            tr,
          ),
          '${tr('status_delayed')} +30 ${tr('min_short')}: ${tr('ussd_delay_reason_traffic')}',
        );
        expect(
          AppLocalizations.formatDelayOrCancelNote(
            'Cancelled: Cancelled by driver via *842#',
            tr,
          ),
          '${tr('status_cancelled')}: ${tr('ussd_cancel_reason_driver')}',
        );
        expect(
          AppLocalizations.formatDelayOrCancelNote(
            'Delayed +20m: Driver typed flat tire near Modjo',
            tr,
          ),
          '${tr('status_delayed')} +20 ${tr('min_short')}: Driver typed flat tire near Modjo',
        );
        expect(
          AppLocalizations.formatDelayOrCancelNote(
            'Cancelled: Family emergency',
            tr,
          ),
          '${tr('status_cancelled')}: Family emergency',
        );
        expect(
          AppLocalizations.formatDelayOrCancelNote(
            'Held at gate by inspector',
            tr,
          ),
          'Held at gate by inspector',
        );
      }

      expect(
        AppLocalizations.formatDelayOrCancelNote(
          'Cancelled: Cancelled by driver via *842#',
          (k) => AppLocalizations.translate('AM', k),
        ),
        'የተሰረዘ: በአሽከርካሪው ተሰርዟል (*842#)',
      );
      expect(
        AppLocalizations.formatDelayOrCancelNote(
          'Cancelled: Cancelled by driver via *842#',
          (k) => AppLocalizations.translate('AO', k),
        ),
        'Haqame: Konkolaachisaan haqame (*842#)',
      );
    });

    testWidgets('Delay sheet displays translated chips and min_short but sends English reason to API', (tester) async {
      String? sentReason;
      final mockHttp = MockClient((req) async {
        if (req.method == 'PATCH' && req.url.path.endsWith('/status')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          sentReason = body['reason'] as String?;
          return http.Response(
            jsonEncode({
              'data': {
                'tripId': 'trip-1',
                'status': 'Delayed',
                'delayOrCancelNote': 'Delayed +30m: Mechanical Check',
                'notificationsSent': 5,
                'refundsInitiated': 0,
                'totalDelayMinutes': 30,
              },
            }),
            200,
          );
        }
        if (req.method == 'GET' && req.url.path.endsWith('/manifest')) {
          return http.Response(
            jsonEncode({
              'data': {
                'trip': {
                  'id': 'trip-1',
                  'origin': 'Addis Ababa',
                  'destination': 'Adama',
                  'status': 'Delayed',
                  'totalDelayMinutes': 30,
                  'delayOrCancelNote': 'Delayed +30m: Mechanical Check',
                },
                'manifest': <dynamic>[],
              },
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final apiClient = ApiClient(client: mockHttp, baseUrl: 'http://localhost');
      final tripService = TripService(
        apiClient: apiClient,
        localCache: LocalCache(),
      );
      final ctrl = LanguageController('AM');
      final trip = _sampleTrip(status: 'Approved');

      await tester.pumpWidget(
        MaterialApp(
          home: TripManifestScreen(
            tripId: 'trip-1',
            tripService: tripService,
            languageController: ctrl,
            initialManifest: TripManifestResponse(trip: trip, manifest: const []),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('manifest_report_delay_btn')));
      await tester.pumpAndSettle();

      expect(find.text('የትራፊክ መጨናነቅ / አውራ ጎዳና'), findsOneWidget);
      expect(find.text('የሜካኒክ ምርመራ'), findsOneWidget);
      expect(find.text('የመንገድ / የአየር ሁኔታ'), findsOneWidget);
      expect(find.text('${ctrl.tr('send_delay_alert')} (+30 ደቂቃ)'), findsOneWidget);

      await tester.tap(find.text('የሜካኒክ ምርመራ'));
      await tester.pump();
      await tester.tap(find.byKey(const Key('confirm_send_delay_btn')));
      await tester.pumpAndSettle();

      expect(sentReason, 'Mechanical Check');
      expect(find.text('የዘገየ +30 ደቂቃ: የሜካኒክ ምርመራ'), findsOneWidget);
    });
  });

  group('4. Calendar, clock, dates, and Oromo delegates', () {
    test('EthiopianTime formats months in EN, AM, AO in UTC+3', () {
      // 2026-03-01 22:00 UTC == 2026-03-02 01:00 in Ethiopian time (UTC+3)
      final instant = DateTime.utc(2026, 3, 1, 22, 0);
      final ref = DateTime.utc(2026, 6, 1, 10, 0);

      expect(EthiopianTime.formatShortDate(instant, now: ref, lang: 'EN'), 'Mar 2');
      expect(EthiopianTime.formatShortDate(instant, now: ref, lang: 'AM'), 'ማርች 2');
      expect(EthiopianTime.formatShortDate(instant, now: ref, lang: 'AO'), 'Bit 2');

      expect(EthiopianTime.formatDeparture(instant, now: ref, lang: 'EN'), 'Mar 2, 01:00');
      expect(EthiopianTime.formatDeparture(instant, now: ref, lang: 'AM'), 'ማርች 2, 01:00');
      expect(EthiopianTime.formatDeparture(instant, now: ref, lang: 'AO'), 'Bit 2, 01:00');
    });

    testWidgets('CheckoutSummaryScreen chip uses Ethiopian time and localized month', (tester) async {
      final instant = DateTime.utc(2026, 3, 1, 22, 0); // Mar 2 in UTC+3
      for (final lang in AppConfig.supportedLanguages) {
        final ctrl = LanguageController(lang);
        final data = SettlementsResponse(
          totalNetPayoutEtb: 1000,
          settledTripsCount: 1,
          pendingTripsCount: 1,
          settlements: [
            TripSettlementModel(
              tripId: 't1',
              origin: 'Addis',
              destination: 'Adama',
              routeLabel: 'Addis → Adama',
              stationName: 'Main',
              plateNo: 'ET-1',
              plannedDeparture: instant,
              tripStatus: 'Arrived',
              officialFareEtb: 200,
              paidPassengers: 5,
              grossFaresEtb: 1000,
              mobileMoneyPax: 5,
              mobileMoneyEtb: 1000,
              walkInCashPax: 0,
              walkInCashEtb: 0,
              netDriverPayoutEtb: 1000,
              cashHandoverEtb: 0,
              settlementStatus: 'SETTLED',
            ),
            TripSettlementModel(
              tripId: 't2',
              origin: 'Adama',
              destination: 'Addis',
              routeLabel: 'Adama → Addis',
              stationName: 'Main',
              plateNo: 'ET-1',
              plannedDeparture: DateTime.utc(2026, 4, 10, 8, 0),
              tripStatus: 'Arrived',
              officialFareEtb: 200,
              paidPassengers: 0,
              grossFaresEtb: 0,
              mobileMoneyPax: 0,
              mobileMoneyEtb: 0,
              walkInCashPax: 0,
              walkInCashEtb: 0,
              netDriverPayoutEtb: 0,
              cashHandoverEtb: 0,
              settlementStatus: 'PENDING',
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CheckoutSummaryScreen(
                languageController: ctrl,
                initialData: data,
              ),
            ),
          ),
        );

        final expectedMonth = EthiopianTime.shortMonthName(3, lang: lang);
        expect(find.textContaining('$expectedMonth 2'), findsOneWidget);
      }
    });

    testWidgets('OromoMaterialLocalizations, Widgets and Cupertino delegates load for om locale', (tester) async {
      late MaterialLocalizations mat;
      late WidgetsLocalizations wid;
      late CupertinoLocalizations cup;

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('om'),
          supportedLocales: const [Locale('en'), Locale('am'), Locale('om')],
          localizationsDelegates: const [
            OromoMaterialLocalizationsDelegate(),
            OromoWidgetsLocalizationsDelegate(),
            OromoCupertinoLocalizationsDelegate(),
          ],
          home: Builder(
            builder: (context) {
              mat = MaterialLocalizations.of(context);
              wid = WidgetsLocalizations.of(context);
              cup = Localizations.of<CupertinoLocalizations>(
                context,
                CupertinoLocalizations,
              )!;
              return const SizedBox();
            },
          ),
        ),
      );

      expect(mat, isA<OromoMaterialLocalizations>());
      expect(wid, isA<OromoWidgetsLocalizations>());
      expect(cup, isA<OromoCupertinoLocalizations>());
      expect(mat.okButtonLabel, 'Tole');
      expect(mat.cancelButtonLabel, 'Haqi');
      expect(mat.backButtonTooltip, 'Deebi\'i');
      expect(mat.copyButtonLabel, 'Garagalchi');
      expect(mat.formatMonthYear(DateTime(2026, 1, 1)), 'Amajjii 2026');
      expect(mat.formatMonthYear(DateTime(2026, 12, 1)), 'Muddee 2026');
      expect(mat.formatFullDate(DateTime(2026, 12, 27)), startsWith('Dilbata'));
      expect(mat.timeOfDayFormat(), TimeOfDayFormat.HH_colon_mm);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Date and time pickers open in AM and AO without exception and switching language keeps page/session', (tester) async {
      tester.view.physicalSize = const Size(420, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final mockHttp = MockClient((req) async {
        if (req.url.path.endsWith('/api/drivers/me')) {
          return http.Response(
            jsonEncode({
              'data': {
                'driver': _sampleDriver().toJson(),
                'registeredByOperator': {
                  'name': 'Op One',
                  'assignedStation': {'name': 'Autobus Tera'},
                },
                'vehicles': [
                  {
                    'id': 'veh-1',
                    'plateNo': 'ET-12345',
                    'seatCapacity': 45,
                    'permitExpiry': DateTime.utc(2030, 1, 1).toIso8601String(),
                    'isPermitValid': true,
                    'complianceStatus': 'VERIFIED',
                  },
                ],
                'compliance': {
                  'canAnnounceTrip': true,
                  'aprStatus': 'READY',
                  'complianceErrors': <dynamic>[],
                },
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/api/drivers/demand')) {
          return http.Response(
            jsonEncode({
              'data': {
                'date': '2026-06-15',
                'isEmpty': false,
                'corridors': [
                  {
                    'corridorKey': 'addis-adama',
                    'label': 'Addis - Adama',
                    'officialFareEtb': 250,
                    'distanceKm': 100,
                    'totalWaiting': 15,
                    'outbound': {
                      'routeId': 'r1',
                      'origin': 'Addis Ababa',
                      'originStationName': 'Autobus Tera',
                      'destination': 'Adama',
                      'destinationStationName': 'Adama Main',
                      'officialFareEtb': 250,
                      'reservedSeats': 10,
                      'requestedSeats': 5,
                      'totalWaiting': 15,
                      'timeWindows': <dynamic>[],
                    },
                    'returnDirection': {
                      'routeId': 'r2',
                      'origin': 'Adama',
                      'originStationName': 'Adama Main',
                      'destination': 'Addis Ababa',
                      'destinationStationName': 'Autobus Tera',
                      'officialFareEtb': 250,
                      'reservedSeats': 0,
                      'requestedSeats': 0,
                      'totalWaiting': 0,
                      'timeWindows': <dynamic>[],
                    },
                  },
                ],
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/api/drivers/trips')) {
          return http.Response(jsonEncode({'data': {'trips': <dynamic>[]}}), 200);
        }
        if (req.url.path.endsWith('/api/drivers/settlements')) {
          return http.Response(
            jsonEncode({
              'data': {
                'summary': {
                  'totalNetPayoutEtb': 0,
                  'settledTripsCount': 0,
                  'pendingTripsCount': 0,
                },
                'settlements': <dynamic>[],
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/api/auth/language')) {
          return http.Response(jsonEncode({'data': {}}), 200);
        }
        return http.Response('{}', 404);
      });

      final apiClient = ApiClient(client: mockHttp, baseUrl: 'http://localhost');
      final session = AuthSessionResult(token: 'tok-1', driver: _sampleDriver(lang: 'AM'));

      await tester.pumpWidget(
        SafarDriverApp(
          apiClient: apiClient,
          localCache: LocalCache(),
          initialSession: session,
          skipAutoRestore: true,
          forceOffline: false,
          initialLanguage: 'AM',
        ),
      );
      await tester.pumpAndSettle();

      // Open demand date picker in AM
      await tester.tap(find.byKey(const Key('demand_date_picker')));
      await tester.pumpAndSettle();
      expect(find.text('Cancel'), findsNothing);
      expect(tester.takeException(), isNull);
      Navigator.of(tester.element(find.byType(DatePickerDialog))).pop();
      await tester.pumpAndSettle();

      // Open announce sheet -> time picker in AM
      await tester.ensureVisible(find.byKey(const Key('open_announce_trip_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('announce_time_picker_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('announce_time_picker_btn')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      Navigator.of(tester.element(find.byType(TimePickerDialog))).pop();
      await tester.pumpAndSettle();

      // Close announce sheet
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // Switch to Trips tab, then switch language to AO -> keeps Trips tab and session!
      await tester.tap(find.byIcon(Icons.directions_bus_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.text('AO'));
      await tester.pumpAndSettle();
      expect(find.text(AppLocalizations.translate('AO', 'my_trips_manifest')), findsOneWidget);

      // Switch back to Demand tab and open date & time pickers in AO
      await tester.tap(find.byIcon(Icons.analytics_outlined));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('demand_date_picker')));
      await tester.pumpAndSettle();
      expect(find.text('Haqi'), findsOneWidget);
      expect(find.text('Tole'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Haqi'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('open_announce_trip_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('announce_time_picker_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('announce_time_picker_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Sa\'aatii filadhu'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('5. Error messages across EN, AM, AO', () {
    const errorCodes = <String>[
      'INVALID_CREDENTIALS',
      'ACCOUNT_LOCKED',
      'ACCOUNT_DISABLED',
      'DRIVER_INACTIVE',
      'RATE_LIMITED',
      'AUTH_REQUIRED',
      'AUTH_TOKEN_INVALID',
      'AUTH_TOKEN_MISSING',
      'ROLE_FORBIDDEN',
      'TRIP_FORBIDDEN',
      'LICENSE_EXPIRED',
      'PERMIT_EXPIRED',
      'TRIP_NOT_FOUND',
      'VEHICLE_NOT_FOUND',
      'NO_REGISTERED_VEHICLE',
      'ROUTE_NOT_FOUND',
      'INVALID_TRIP_STATE',
      'INVALID_DEPARTURE_TIME',
      'CAPACITY_EXCEEDED',
      'STATION_ROUTE_MISMATCH',
      'VALIDATION_ERROR',
      'LICENSE_EXPIRES_BEFORE_DEPARTURE',
      'PERMIT_EXPIRES_BEFORE_DEPARTURE',
      'TRIP_OVERLAP',
      'RETURN_TOO_EARLY',
      'RETURN_ROUTE_NOT_FOUND',
    ];

    test('formatApiError never shows error.message for known or unknown codes', () {
      const serverMsg = 'INTERNAL_ENGLISH_SERVER_MESSAGE_DO_NOT_SHOW';
      for (final lang in AppConfig.supportedLanguages) {
        String tr(String k) => AppLocalizations.translate(lang, k);

        for (final code in errorCodes) {
          final result = AppLocalizations.formatApiError(
            ApiException(statusCode: 400, code: code, message: serverMsg),
            tr,
          );
          expect(result, isNotEmpty);
          expect(result, isNot(contains(serverMsg)));
        }

        final unknown = AppLocalizations.formatApiError(
          const ApiException(
            statusCode: 422,
            code: 'BRAND_NEW_UNKNOWN_CODE',
            message: serverMsg,
          ),
          tr,
        );
        expect(unknown, tr('error_generic'));
        expect(unknown, isNot(contains(serverMsg)));
      }
    });

    testWidgets('UssdSimulatorScreen uses formatApiError for server errors', (tester) async {
      final mockHttp = MockClient((req) async {
        return http.Response(
          jsonEncode({
            'error': {
              'code': 'UNKNOWN_USSD_ERR',
              'message': 'Raw English server message',
            },
          }),
          400,
        );
      });
      final ussdService = UssdService(
        apiClient: ApiClient(client: mockHttp, baseUrl: 'http://localhost'),
      );
      final ctrl = LanguageController('AO');

      await tester.pumpWidget(
        MaterialApp(
          home: UssdSimulatorScreen(
            ussdService: ussdService,
            languageController: ctrl,
          ),
        ),
      );

      await tester.ensureVisible(find.byKey(const Key('ussd_dial_btn')));
      await tester.tap(find.byKey(const Key('ussd_dial_btn')));
      await tester.pumpAndSettle();

      expect(find.text(ctrl.tr('error_generic')), findsOneWidget);
      expect(find.textContaining('Raw English server message'), findsNothing);
    });
  });

  group('6. Other fixed English strings & fallbacks', () {
    testWidgets('UssdSimulatorScreen has localized text and semantic labels on call/delete buttons', (tester) async {
      final ussdService = UssdService(
        apiClient: ApiClient(
          client: MockClient((_) async => http.Response('{}', 200)),
          baseUrl: 'http://localhost',
        ),
      );

      for (final lang in AppConfig.supportedLanguages) {
        final ctrl = LanguageController(lang);
        await tester.pumpWidget(
          MaterialApp(
            home: UssdSimulatorScreen(
              ussdService: ussdService,
              languageController: ctrl,
            ),
          ),
        );

        expect(find.text(ctrl.tr('ussd_subtitle')), findsOneWidget);
        expect(find.bySemanticsLabel(ctrl.tr('ussd_call_btn_label')), findsOneWidget);
        expect(find.bySemanticsLabel(ctrl.tr('ussd_delete_btn_label')), findsOneWidget);
      }
    });

    testWidgets('Trip published dialog and operator/passenger fallbacks are translated', (tester) async {
      useTallWindow(tester);
      final mockHttp = MockClient((req) async {
        if (req.method == 'POST' && req.url.path.endsWith('/api/trips/round-trip')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'data': {
                'trip': {
                  'id': 'trip-9876543210',
                  'origin': 'Addis Ababa',
                  'destination': 'Adama',
                  'plannedDeparture': body['plannedDeparture'],
                  'bookedSeats': 0,
                  'capacity': 45,
                  'officialFareEtb': 250,
                  'status': 'Announced',
                },
                'returnTrip': {
                  'id': 'trip-9876543211',
                  'origin': 'Adama',
                  'destination': 'Addis Ababa',
                  'plannedDeparture': body['returnDeparture'],
                  'bookedSeats': 0,
                  'capacity': 45,
                  'officialFareEtb': 250,
                  'status': 'Announced',
                },
              },
            }),
            201,
          );
        }
        return http.Response('{}', 200);
      });

      final dashboardService = DashboardService(
        apiClient: ApiClient(client: mockHttp, baseUrl: 'http://localhost'),
        localCache: LocalCache(),
      );

      final ctrl = LanguageController('AM');
      final profile = DriverComplianceProfile.fromJson({
        'driver': _sampleDriver(lang: 'AM').toJson(),
        'vehicles': [
          {
            'id': 'v1',
            'plateNo': 'ET-1',
            'seatCapacity': 45,
            'permitExpiry': DateTime.utc(2030, 1, 1).toIso8601String(),
            'isPermitValid': true,
            'complianceStatus': 'VERIFIED',
          },
        ],
        'compliance': {'canAnnounceTrip': true, 'aprStatus': 'READY'},
      });

      final demand = DemandResponse(
        date: '2026-06-15',
        isEmpty: false,
        corridors: [
          CorridorDemand(
            corridorKey: 'a-b',
            label: 'Addis → Adama',
            officialFareEtb: 250,
            distanceKm: 100,
            totalWaiting: 10,
            outbound: const DirectionDemand(
              routeId: 'r1',
              origin: 'Addis Ababa',
              originStationName: 'Autobus Tera',
              destination: 'Adama',
              destinationStationName: 'Adama',
              officialFareEtb: 250,
              reservedSeats: 6,
              requestedSeats: 4,
              totalWaiting: 10,
              timeWindows: [],
            ),
            returnDirection: const DirectionDemand(
              routeId: 'r2',
              origin: 'Adama',
              originStationName: 'Adama',
              destination: 'Addis Ababa',
              destinationStationName: 'Autobus Tera',
              officialFareEtb: 250,
              reservedSeats: 0,
              requestedSeats: 0,
              totalWaiting: 0,
              timeWindows: [],
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DriverHomeScreen(
              dashboardService: dashboardService,
              languageController: ctrl,
              initialProfile: profile,
              initialDemand: demand,
              clock: () => DateTime.utc(2026, 6, 15, 6, 0),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('open_announce_trip_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('announce_add_return')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('publish_trip_confirm_btn')));
      await tester.pumpAndSettle();

      expect(find.text(ctrl.tr('both_trips_announced')), findsOneWidget);
      expect(find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Addis Ababa → Adama'),
        ), findsOneWidget);
      expect(find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Adama → Addis Ababa'),
        ), findsOneWidget);
      expect(find.text(ctrl.tr('channel_web_badge')), findsOneWidget);
      expect(find.text(ctrl.tr('channel_mobile_badge')), findsOneWidget);

      // Operator fallback in VehicleStatusScreen
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VehicleStatusScreen(
              languageController: ctrl,
              initialState: VehicleComplianceState.fromProfile(profile),
            ),
          ),
        ),
      );
      expect(find.textContaining(ctrl.tr('station_operator_suffix')), findsOneWidget);

      // Passenger fallback in TripManifestScreen
      final passenger = ManifestPassengerItem.fromJson({
        'reservationId': 'r1',
        'seatNo': 1,
        'bookingCode': 'BK-99',
        'channel': 'Mobile',
        'status': 'Confirmed',
      });
      await tester.pumpWidget(
        MaterialApp(
          home: TripManifestScreen(
            tripId: 't1',
            languageController: ctrl,
            initialManifest: TripManifestResponse(
              trip: _sampleTrip(),
              manifest: [passenger],
            ),
          ),
        ),
      );
      expect(find.text(ctrl.tr('passenger_word')), findsOneWidget);
    });
  });

  test('the USSD cancel reason "Driver unavailable" is translated', () {
    for (final entry in <String, String>{
      'EN': 'Driver unavailable',
      'AM': 'አሽከርካሪው መገኘት አልቻለም',
      'AO': 'Konkolaachisaan argamuu hin dandeenye',
    }.entries) {
      expect(
        AppLocalizations.translateDelayReason(
          'Driver unavailable',
          (key) => AppLocalizations.translate(entry.key, key),
        ),
        entry.value,
      );
    }
  });
}
