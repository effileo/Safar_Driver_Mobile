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
import 'package:safar_driver_mobile/features/auth/services/auth_service.dart';
import 'package:safar_driver_mobile/features/dashboard/screens/driver_home_screen.dart';
import 'package:safar_driver_mobile/features/dashboard/services/dashboard_service.dart';
import 'package:safar_driver_mobile/features/dashboard/widgets/busy_hills.dart';
import 'package:safar_driver_mobile/features/dashboard/widgets/demand_scene.dart';
import 'package:safar_driver_mobile/features/trips/models/trip_model.dart';
import 'package:safar_driver_mobile/main.dart';
import 'package:safar_driver_mobile/shared/models/driver_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tall_window.dart';

const List<Size> _testSizes = <Size>[
  Size(320, 740),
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
          'seatCapacity': 14,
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
  List<Map<String, dynamic>>? timeWindows,
}) {
  final total = outboundWaiting + returnWaiting;
  final outReserved = outboundWaiting ~/ 2;
  final outRequested = outboundWaiting - outReserved;
  final retReserved = returnWaiting ~/ 2;
  final retRequested = returnWaiting - retReserved;

  final windows = timeWindows ??
      <Map<String, dynamic>>[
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
        <String, dynamic>{
          'windowKey': '12-14',
          'label': '12–14h',
          'reservedSeats': 3,
          'requestedSeats': 3,
          'totalWaiting': 6,
        },
      ];

  return <String, dynamic>{
    'date': '2026-12-24',
    'readOnly': true,
    'isEmpty': total == 0,
    'corridors': <Map<String, dynamic>>[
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
          'reservedSeats': outReserved,
          'requestedSeats': outRequested,
          'totalWaiting': outboundWaiting,
          'timeWindows': windows,
        },
        'returnDirection': <String, dynamic>{
          'routeId': 'rt-ret-1',
          'origin': 'Hawassa',
          'originStationName': 'Hawassa Central',
          'destination': 'Addis Ababa',
          'destinationStationName': 'Mercato Bus Terminal',
          'officialFareEtb': 650,
          'reservedSeats': retReserved,
          'requestedSeats': retRequested,
          'totalWaiting': returnWaiting,
          'timeWindows': const <dynamic>[],
        },
      },
      <String, dynamic>{
        'corridorKey': 'aa-adama',
        'label': 'Addis Ababa ↔ Adama',
        'officialFareEtb': 220,
        'distanceKm': 99,
        'totalWaiting': total,
        'outbound': <String, dynamic>{
          'routeId': 'rt-out-2',
          'origin': 'Addis Ababa',
          'originStationName': 'Mercato Bus Terminal',
          'destination': 'Adama',
          'destinationStationName': 'Adama Terminal',
          'officialFareEtb': 220,
          'reservedSeats': outReserved,
          'requestedSeats': outRequested,
          'totalWaiting': outboundWaiting,
          'timeWindows': windows,
        },
        'returnDirection': <String, dynamic>{
          'routeId': 'rt-ret-2',
          'origin': 'Adama',
          'originStationName': 'Adama Terminal',
          'destination': 'Addis Ababa',
          'destinationStationName': 'Mercato Bus Terminal',
          'officialFareEtb': 220,
          'reservedSeats': retReserved,
          'requestedSeats': retRequested,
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
  List<Map<String, dynamic>>? timeWindows,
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
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': _sampleDemandJson(
              outboundWaiting: outboundWaiting,
              returnWaiting: returnWaiting,
              timeWindows: timeWindows,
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

Widget _buildScreenHarness({
  required LanguageController languageController,
  required DriverComplianceProfile profile,
  required DemandResponse demand,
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
    home: Scaffold(
      body: DriverHomeScreen(
        dashboardService: DashboardService(
          apiClient: _createMockApiClient(),
          localCache: LocalCache(),
        ),
        languageController: languageController,
        initialProfile: profile,
        initialDemand: demand,
      ),
    ),
  );
}

void main() {
  setUpAll(_loadAppFonts);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
      'DriverHomeScreen fits across 360x740, 420x900, 1280x800 in EN, AM, AO without exception',
      (tester) async {
    addTearDown(tester.view.reset);
    final profile = DriverComplianceProfile.fromJson(_sampleMeJson());
    final demand = DemandResponse.fromJson(_sampleDemandJson());

    for (final size in _testSizes) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      for (final lang in AppConfig.supportedLanguages) {
        final langCtrl = LanguageController(lang);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          _buildScreenHarness(
            languageController: langCtrl,
            profile: profile,
            demand: demand,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('demand_road_card')),
          findsOneWidget,
          reason: 'demand card $lang at ${size.width}x${size.height}',
        );
        expect(
          find.byType(DemandScene),
          findsOneWidget,
          reason: 'DemandScene $lang at ${size.width}x${size.height}',
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('demand_road_card')),
            matching: find.text('Addis Ababa → Hawassa'),
          ),
          findsOneWidget,
          reason: 'outbound route $lang at ${size.width}x${size.height}',
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('demand_road_card')),
            matching: find.text('Hawassa → Addis Ababa'),
          ),
          findsOneWidget,
          reason: 'return route $lang at ${size.width}x${size.height}',
        );
        expect(
          tester.takeException(),
          isNull,
          reason: 'layout $lang at ${size.width}x${size.height}',
        );
      }
    }
  });

  testWidgets(
      'DriverHomeScreen fits at 360x740 with text scale 1.3 across EN, AM, AO without exception',
      (tester) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;

    final profile = DriverComplianceProfile.fromJson(_sampleMeJson());
    final demand = DemandResponse.fromJson(_sampleDemandJson());

    for (final lang in AppConfig.supportedLanguages) {
      final langCtrl = LanguageController(lang);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _buildScreenHarness(
          languageController: langCtrl,
          profile: profile,
          demand: demand,
          textScale: 1.3,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester.takeException(),
        isNull,
        reason: 'text scale 1.3 in $lang at 360x740',
      );
    }
  });

  testWidgets('DemandScene and demand summary handle 0, 9, 16, and 60 waiting without exception',
      (tester) async {
    addTearDown(tester.view.reset);

    for (final width in <double>[320, 360, 1280]) {
      tester.view.physicalSize = Size(width, 740);
      tester.view.devicePixelRatio = 1.0;

      for (final count in <int>[0, 9, 16, 60]) {
        final label =
            '$count passengers wait in Addis Ababa, $count wait in Hawassa';
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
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
        expect(tester.getSize(find.byType(DemandScene)).height, 300);
        expect(
          tester.takeException(),
          isNull,
          reason: 'DemandScene count=$count width=$width',
        );
      }
    }

    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    final profile = DriverComplianceProfile.fromJson(_sampleMeJson());

    // 0 outbound & 0 return -> empty state card and no numbers in scene.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      _buildScreenHarness(
        languageController: LanguageController('EN'),
        profile: profile,
        demand: DemandResponse.fromJson(
          _sampleDemandJson(outboundWaiting: 0, returnWaiting: 0),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('empty_demand_card')), findsOneWidget);
    expect(find.text('0'), findsNothing);
    expect(tester.takeException(), isNull);

    // 0 outbound & 9 return, 16 & 9, 60 & 16, 60 & 60 -> scene & tiles render cleanly.
    for (final pair in <(int, int)>[
      (0, 9),
      (16, 9),
      (60, 16),
      (60, 60),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _buildScreenHarness(
          languageController: LanguageController('EN'),
          profile: profile,
          demand: DemandResponse.fromJson(
            _sampleDemandJson(
              outboundWaiting: pair.$1,
              returnWaiting: pair.$2,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('demand_road_card')), findsOneWidget);
      expect(find.text('${pair.$1}'), findsWidgets);
      expect(find.text('${pair.$2}'), findsWidgets);
      expect(
        find.bySemanticsLabel(
          '${pair.$1} passengers wait in Addis Ababa, ${pair.$2} wait in Hawassa',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull, reason: 'counts $pair');
    }
  });

  testWidgets('Peak card renders BusyHills only when 2 or more time windows exist',
      (tester) async {
    useTallWindow(tester);
    final profile = DriverComplianceProfile.fromJson(_sampleMeJson());

    // Fewer than 2 windows -> no hills.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      _buildScreenHarness(
        languageController: LanguageController('EN'),
        profile: profile,
        demand: DemandResponse.fromJson(
          _sampleDemandJson(
            timeWindows: <Map<String, dynamic>>[
              <String, dynamic>{
                'windowKey': '08-10',
                'label': '08–10h',
                'reservedSeats': 8,
                'requestedSeats': 8,
                'totalWaiting': 16,
              },
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BusyHills), findsNothing);

    // 2 or more windows -> BusyHills and labels rendered.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      _buildScreenHarness(
        languageController: LanguageController('EN'),
        profile: profile,
        demand: DemandResponse.fromJson(_sampleDemandJson()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BusyHills), findsOneWidget);
    expect(find.text('06–08h'), findsOneWidget);
    expect(find.text('08–10h'), findsWidgets);
    expect(find.text('10–12h'), findsOneWidget);
    expect(find.text('12–14h'), findsOneWidget);
  });

  testWidgets('SafarDriverApp floating bottom menu switches pages by label and icon across sizes and languages',
      (tester) async {
    addTearDown(tester.view.reset);

    final session = AuthSessionResult(
      token: 'test-token',
      driver: DriverModel.fromJson(_sampleMeJson()['driver'] as Map<String, dynamic>),
    );

    for (final size in _testSizes) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      for (final lang in AppConfig.supportedLanguages) {
        String tr(String key) => AppLocalizations.translate(lang, key);
        await tester.pumpWidget(
          SafarDriverApp(
            key: ValueKey<String>('shell-$size-$lang'),
            apiClient: _createMockApiClient(),
            localCache: LocalCache(),
            initialSession: session,
            skipAutoRestore: true,
            forceOffline: false,
            initialLanguage: lang,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(NavigationBar), findsNothing);
        expect(find.byKey(const Key('demand_road_card')), findsOneWidget);

        // Tap Trips by label.
        await tester.tap(find.text(tr('tab_trips')));
        await tester.pumpAndSettle();
        expect(
          tester.widget<IndexedStack>(find.byType(IndexedStack)).index,
          1,
          reason: 'tap Trips label in $lang at $size',
        );

        // Tap Settle by icon.
        await tester.tap(find.byIcon(Icons.payments_outlined));
        await tester.pumpAndSettle();
        expect(
          tester.widget<IndexedStack>(find.byType(IndexedStack)).index,
          2,
          reason: 'tap Settle icon in $lang at $size',
        );

        // Tap Vehicle by label.
        await tester.tap(find.text(tr('tab_vehicle')));
        await tester.pumpAndSettle();
        expect(
          tester.widget<IndexedStack>(find.byType(IndexedStack)).index,
          3,
          reason: 'tap Vehicle label in $lang at $size',
        );

        // Tap Demand by icon.
        await tester.tap(find.byIcon(Icons.analytics_outlined));
        await tester.pumpAndSettle();
        expect(
          tester.widget<IndexedStack>(find.byType(IndexedStack)).index,
          0,
          reason: 'tap Demand icon in $lang at $size',
        );

        expect(
          tester.takeException(),
          isNull,
          reason: 'shell navigation in $lang at $size',
        );
      }
    }

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
