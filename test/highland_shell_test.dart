import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safar_driver_mobile/core/config/app_config.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/network/api_client.dart';
import 'package:safar_driver_mobile/core/storage/local_cache.dart';
import 'package:safar_driver_mobile/core/theme/app_theme.dart';
import 'package:safar_driver_mobile/features/auth/services/auth_service.dart';
import 'package:safar_driver_mobile/features/dashboard/screens/driver_home_screen.dart';
import 'package:safar_driver_mobile/features/dashboard/services/dashboard_service.dart';
import 'package:safar_driver_mobile/features/dashboard/widgets/demand_scene.dart';
import 'package:safar_driver_mobile/features/trips/models/trip_model.dart';
import 'package:safar_driver_mobile/main.dart';
import 'package:safar_driver_mobile/shared/models/driver_model.dart';
import 'package:safar_driver_mobile/shared/widgets/highland.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

Map<String, dynamic> _sampleMeJson() => <String, dynamic>{
      'driver': <String, dynamic>{
        'id': 'drv-1',
        'name': 'Fita Alemayehu',
        'phone': '+251911482910',
        'preferredLang': 'EN',
        'isActive': true,
        'nationalId': 'NID-8842-1903',
        'licenseNo': 'PSV-ETH-A-49201',
        'licenseExpiry':
            DateTime.now().add(const Duration(days: 180)).toUtc().toIso8601String(),
        'registeredByOperatorId': 'op-14',
      },
      'registeredByOperator': <String, dynamic>{
        'id': 'op-14',
        'name': 'Olit Oljira',
        'assignedStation': <String, dynamic>{
          'id': 'stn-1',
          'name': 'Mercato',
          'city': 'Addis Ababa',
        },
      },
      'vehicles': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'veh-1',
          'plateNo': 'ET-3-B4821',
          'seatCapacity': 15,
          'permitExpiry':
              DateTime.now().add(const Duration(days: 180)).toUtc().toIso8601String(),
          'isPermitValid': true,
          'complianceStatus': 'VERIFIED',
          'latestApproval': null,
        },
      ],
      'compliance': <String, dynamic>{
        'isLicenseValid': true,
        'hasValidVehicle': true,
        'canAnnounceTrip': true,
        'aprStatus': 'APR_READY',
        'complianceErrors': const <dynamic>[],
      },
    };

Map<String, dynamic> _sampleDemandJson({
  int outboundWaiting = 16,
  int returnWaiting = 9,
  bool emptyCorridors = false,
}) {
  final total = outboundWaiting + returnWaiting;
  return <String, dynamic>{
    'date': '2026-12-24',
    'readOnly': true,
    'isEmpty': emptyCorridors || total == 0,
    'corridors': emptyCorridors
        ? const <dynamic>[]
        : <Map<String, dynamic>>[
            <String, dynamic>{
              'corridorKey': 'aa-hawassa',
              'label': 'Addis Ababa ↔ Hawassa',
              'officialFareEtb': 650,
              'distanceKm': 275,
              'totalWaiting': total,
              'outbound': <String, dynamic>{
                'routeId': 'rt-out-1',
                'origin': 'Addis Ababa',
                'originStationName': 'Mercato Bus Terminal',
                'destination': 'Hawassa',
                'destinationStationName': 'Hawassa Central',
                'officialFareEtb': 650,
                'reservedSeats': outboundWaiting ~/ 2,
                'requestedSeats': outboundWaiting - (outboundWaiting ~/ 2),
                'totalWaiting': outboundWaiting,
                'timeWindows': const <Map<String, dynamic>>[
                  <String, dynamic>{
                    'windowKey': '06-08',
                    'label': '06–08h',
                    'reservedSeats': 2,
                    'requestedSeats': 2,
                    'totalWaiting': 4,
                  },
                  <String, dynamic>{
                    'windowKey': '08-10',
                    'label': '08–10h',
                    'reservedSeats': 8,
                    'requestedSeats': 8,
                    'totalWaiting': 16,
                  },
                  <String, dynamic>{
                    'windowKey': '10-12',
                    'label': '10–12h',
                    'reservedSeats': 5,
                    'requestedSeats': 5,
                    'totalWaiting': 10,
                  },
                ],
              },
              'returnDirection': <String, dynamic>{
                'routeId': 'rt-ret-1',
                'origin': 'Hawassa',
                'originStationName': 'Hawassa Central',
                'destination': 'Addis Ababa',
                'destinationStationName': 'Mercato Bus Terminal',
                'officialFareEtb': 650,
                'reservedSeats': returnWaiting ~/ 2,
                'requestedSeats': returnWaiting - (returnWaiting ~/ 2),
                'totalWaiting': returnWaiting,
                'timeWindows': const <dynamic>[],
              },
            },
          ],
  };
}

ApiClient _createMockApiClient({
  int outboundWaiting = 16,
  int returnWaiting = 9,
  bool emptyCorridors = false,
  bool failDemand = false,
}) {
  const headers = <String, String>{
    'content-type': 'application/json; charset=utf-8',
  };
  return ApiClient(
    client: MockClient((req) async {
      if (req.url.path.endsWith('/api/drivers/me')) {
        return http.Response(
          jsonEncode(<String, dynamic>{'success': true, 'data': _sampleMeJson()}),
          200,
          headers: headers,
        );
      }
      if (req.url.path.endsWith('/api/drivers/demand')) {
        if (failDemand) {
          return http.Response('{"success":false}', 500, headers: headers);
        }
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': _sampleDemandJson(
              outboundWaiting: outboundWaiting,
              returnWaiting: returnWaiting,
              emptyCorridors: emptyCorridors,
            ),
          }),
          200,
          headers: headers,
        );
      }
      if (req.url.path.endsWith('/api/drivers/trips')) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <String, dynamic>{'trips': const <dynamic>[]},
          }),
          200,
          headers: headers,
        );
      }
      if (req.url.path.endsWith('/api/drivers/settlements')) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <String, dynamic>{
              'summary': <String, dynamic>{
                'totalNetPayoutEtb': 0,
                'totalOutstandingEtb': 0,
                'settledTripsCount': 0,
                'partialTripsCount': 0,
                'pendingTripsCount': 0,
              },
              'settlements': const <dynamic>[],
            },
          }),
          200,
          headers: headers,
        );
      }
      return http.Response('{"success":true,"data":{}}', 200, headers: headers);
    }),
  );
}

AuthSessionResult _sampleSession() => AuthSessionResult(
      token: 'test-token',
      driver: DriverModel.fromJson(_sampleMeJson()['driver'] as Map<String, dynamic>),
    );

void main() {
  setUpAll(_loadAppFonts);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
      'Shell app bar time, bottom bar taps, and announce semantics work at 320, 360, and 1280',
      (tester) async {
    addTearDown(tester.view.reset);
    final handle = tester.ensureSemantics();

    for (final size in const <Size>[
      Size(320, 740),
      Size(360, 740),
      Size(1280, 800),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      for (final lang in AppConfig.supportedLanguages) {
        String tr(String key) => AppLocalizations.translate(lang, key);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          SafarDriverApp(
            key: ValueKey<String>('highland-shell-$size-$lang'),
            apiClient: _createMockApiClient(),
            localCache: LocalCache(),
            initialSession: _sampleSession(),
            skipAutoRestore: true,
            forceOffline: false,
            initialLanguage: lang,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          tester.widget<HighlandAppBar>(find.byType(HighlandAppBar)).time,
          DayTime.dawn,
        );
        final navAnnounce = find.byKey(const Key('nav_announce_btn'));
        expect(navAnnounce, findsOneWidget);
        expect(
          find.descendant(
            of: navAnnounce,
            matching: find.byWidgetPredicate(
              (w) =>
                  w is Semantics &&
                  w.properties.button == true &&
                  w.properties.label == tr('announce_trip_btn'),
            ),
          ),
          findsOneWidget,
        );
        expect(find.text(tr('announce_short')), findsOneWidget);

        await tester.tap(find.text(tr('tab_trips')));
        await tester.pumpAndSettle();
        expect(tester.widget<IndexedStack>(find.byType(IndexedStack).first).index, 1);
        expect(
          tester.widget<HighlandAppBar>(find.byType(HighlandAppBar)).time,
          DayTime.night,
        );

        await tester.tap(find.byIcon(Icons.payments_outlined));
        await tester.pumpAndSettle();
        expect(tester.widget<IndexedStack>(find.byType(IndexedStack).first).index, 2);
        expect(
          tester.widget<HighlandAppBar>(find.byType(HighlandAppBar)).time,
          DayTime.dusk,
        );

        await tester.tap(find.text(tr('tab_vehicle')));
        await tester.pumpAndSettle();
        expect(tester.widget<IndexedStack>(find.byType(IndexedStack).first).index, 3);
        expect(
          tester.widget<HighlandAppBar>(find.byType(HighlandAppBar)).time,
          DayTime.noon,
        );

        await tester.tap(find.byIcon(Icons.analytics_outlined));
        await tester.pumpAndSettle();
        expect(tester.widget<IndexedStack>(find.byType(IndexedStack).first).index, 0);
        expect(
          tester.widget<HighlandAppBar>(find.byType(HighlandAppBar)).time,
          DayTime.dawn,
        );

        expect(
          tester.takeException(),
          isNull,
          reason: 'shell bars in $lang at $size',
        );
      }
    }

    handle.dispose();
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('Shell nav announce button switches to Demand, opens sheet once, and respects disabled states',
      (tester) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;

    // 1. From Trips tab, tapping nav_announce_btn selects Demand and opens sheet.
    await tester.pumpWidget(
      SafarDriverApp(
        apiClient: _createMockApiClient(),
        localCache: LocalCache(),
        initialSession: _sampleSession(),
        skipAutoRestore: true,
        forceOffline: false,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Trips'));
    await tester.pumpAndSettle();
    expect(tester.widget<IndexedStack>(find.byType(IndexedStack).first).index, 1);

    await tester.tap(find.byKey(const Key('nav_announce_btn')));
    await tester.pumpAndSettle();

    expect(tester.widget<IndexedStack>(find.byType(IndexedStack).first).index, 0);
    expect(find.byKey(const Key('publish_trip_confirm_btn')), findsOneWidget);
    expect(find.byType(TibebBand), findsOneWidget);

    Navigator.of(tester.element(find.byKey(const Key('publish_trip_confirm_btn'))))
        .pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('publish_trip_confirm_btn')), findsNothing);

    // 2. While sheet is already open, firing announceSignal again is ignored.
    final signal = ValueNotifier<int>(0);
    addTearDown(signal.dispose);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: DriverHomeScreen(
            dashboardService: DashboardService(
              apiClient: _createMockApiClient(),
              localCache: LocalCache(),
            ),
            languageController: LanguageController('EN'),
            initialProfile: DriverComplianceProfile.fromJson(_sampleMeJson()),
            initialDemand: DemandResponse.fromJson(_sampleDemandJson()),
            announceSignal: signal,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    signal.value++;
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('publish_trip_confirm_btn')), findsOneWidget);

    signal.value++;
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('publish_trip_confirm_btn')), findsOneWidget);
    Navigator.of(tester.element(find.byKey(const Key('publish_trip_confirm_btn'))))
        .pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('publish_trip_confirm_btn')), findsNothing);

    // 3. Offline -> floating SnackBar shows action_disabled_offline, no sheet.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      SafarDriverApp(
        apiClient: _createMockApiClient(),
        localCache: LocalCache(),
        initialSession: _sampleSession(),
        skipAutoRestore: true,
        forceOffline: true,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('nav_announce_btn')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('publish_trip_confirm_btn')), findsNothing);
    expect(
      find.text(AppLocalizations.translate('EN', 'action_disabled_offline')),
      findsWidgets,
    );
    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).behavior,
      SnackBarBehavior.floating,
    );

    // 4. Saved data -> floating SnackBar shows action_disabled_saved_data, no sheet.
    final savedSignal = ValueNotifier<int>(0);
    addTearDown(savedSignal.dispose);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: DriverHomeScreen(
            dashboardService: DashboardService(
              apiClient: _createMockApiClient(),
              localCache: LocalCache(),
            ),
            languageController: LanguageController('EN'),
            initialProfile: DriverComplianceProfile.fromJson(_sampleMeJson()),
            initialDemand: DemandResponse.fromJson(
              _sampleDemandJson(),
              isFromCache: true,
              cachedAt: DateTime.now(),
            ),
            announceSignal: savedSignal,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    savedSignal.value++;
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('publish_trip_confirm_btn')), findsNothing);
    expect(
      find.text(AppLocalizations.translate('EN', 'action_disabled_saved_data')),
      findsWidgets,
    );
    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).behavior,
      SnackBarBehavior.floating,
    );

    // 5. No corridor -> floating SnackBar shows demand_unavailable_msg, no sheet.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      SafarDriverApp(
        apiClient: _createMockApiClient(emptyCorridors: true),
        localCache: LocalCache(),
        initialSession: _sampleSession(),
        skipAutoRestore: true,
        forceOffline: false,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('nav_announce_btn')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('publish_trip_confirm_btn')), findsNothing);
    expect(
      find.text(AppLocalizations.translate('EN', 'demand_unavailable_msg')),
      findsWidgets,
    );
    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).behavior,
      SnackBarBehavior.floating,
    );

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('Last content on Demand is reachable above the bottom bar at 360x740',
      (tester) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;

    await tester.pumpWidget(
      SafarDriverApp(
        apiClient: _createMockApiClient(),
        localCache: LocalCache(),
        initialSession: _sampleSession(),
        skipAutoRestore: true,
        forceOffline: false,
      ),
    );
    await tester.pumpAndSettle();

    final infoNoticeFinder =
        find.text(AppLocalizations.translate('EN', 'info_only_notice'));
    await tester.dragUntilVisible(
      infoNoticeFinder,
      find.byType(Scrollable).first,
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();

    final infoBottom = tester.getBottomLeft(infoNoticeFinder).dy;
    final raisedCircleTop =
        tester.getTopLeft(find.byKey(const Key('nav_announce_btn'))).dy;
    // Bar top is 740 - 76 = 664; raised circle top is 664 - 22 = 642.
    expect(infoBottom, lessThanOrEqualTo(raisedCircleTop));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('DemandScene renders 0, 9, 16, and 60 waiting at 320, 360, and 1280',
      (tester) async {
    addTearDown(tester.view.reset);
    final handle = tester.ensureSemantics();

    for (final width in const <double>[320, 360, 1280]) {
      tester.view.physicalSize = Size(width, 740);
      tester.view.devicePixelRatio = 1.0;

      for (final count in const <int>[0, 9, 16, 60]) {
        final label = '$count passengers wait in Addis Ababa, $count wait in Hawassa';
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                height: 300,
                width: double.infinity,
                child: DemandScene(
                  outboundWaiting: count,
                  returnWaiting: count,
                  semanticLabel: label,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.bySemanticsLabel(label), findsOneWidget);
        expect(
          tester.takeException(),
          isNull,
          reason: 'DemandScene width=$width count=$count',
        );
      }
    }

    handle.dispose();
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('Shell fits at 320x740 and 360x740 with text scale 1.3 across EN, AM, AO',
      (tester) async {
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    for (final size in const <Size>[Size(320, 740), Size(360, 740)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      for (final lang in AppConfig.supportedLanguages) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          SafarDriverApp(
            key: ValueKey<String>('shell-scale-$size-$lang'),
            apiClient: _createMockApiClient(),
            localCache: LocalCache(),
            initialSession: _sampleSession(),
            skipAutoRestore: true,
            forceOffline: false,
            initialLanguage: lang,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'shell textScale 1.3 in $lang at $size',
        );
      }
    }

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
