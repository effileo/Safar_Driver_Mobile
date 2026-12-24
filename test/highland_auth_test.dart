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
import 'package:safar_driver_mobile/features/auth/screens/login_screen.dart';
import 'package:safar_driver_mobile/features/auth/screens/welcome_landing_screen.dart';
import 'package:safar_driver_mobile/features/auth/services/auth_service.dart';
import 'package:safar_driver_mobile/features/auth/widgets/dawn_drive.dart';
import 'package:safar_driver_mobile/features/profile/screens/profile_screen.dart';
import 'package:safar_driver_mobile/features/ussd/screens/ussd_simulator_screen.dart';
import 'package:safar_driver_mobile/features/ussd/services/ussd_service.dart';
import 'package:safar_driver_mobile/shared/models/driver_model.dart';
import 'package:safar_driver_mobile/shared/widgets/highland.dart';
import 'package:safar_driver_mobile/shared/widgets/safar_brand.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tall_window.dart';

const List<Size> _authSizes = <Size>[
  Size(320, 568),
  Size(360, 740),
  Size(420, 900),
  Size(1280, 800),
];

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

Widget _wrapApp({
  required LanguageController languageController,
  required Widget home,
  bool disableAnimations = false,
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
    builder: (context, child) {
      final data = MediaQuery.of(context).copyWith(
        disableAnimations: disableAnimations,
        textScaler: TextScaler.linear(textScale),
      );
      return MediaQuery(data: data, child: child!);
    },
    home: home,
  );
}

AuthService _mockAuthService({http.Client? client}) {
  return AuthService(
    apiClient: ApiClient(
      client: client ??
          MockClient((_) async => http.Response('{"success":true,"data":{}}', 200)),
    ),
    localCache: LocalCache(),
  );
}

DriverModel _sampleDriver() {
  return DriverModel(
    id: 'drv-1',
    name: 'Abebe Bikila',
    phone: '+251911482910',
    preferredLang: 'EN',
    isActive: true,
    nationalId: 'ET-NID-99201',
    licenseNo: 'DL-48210',
    licenseExpiry: DateTime(2030, 6, 15),
    registeredByOperatorId: 'op-1',
  );
}

void main() {
  setUpAll(_loadAppFonts);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
    'landing renders across 320x568, 360x740, 420x900, 1280x800 in EN, AM, AO with wordmark, start button, and bus inside page',
    (tester) async {
      addTearDown(tester.view.reset);
      final semantics = tester.ensureSemantics();
      try {
        for (final size in _authSizes) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          for (final lang in AppConfig.supportedLanguages) {
            final ctrl = LanguageController(lang);
            var started = false;

            await tester.pumpWidget(
              _wrapApp(
                languageController: ctrl,
                home: WelcomeLandingScreen(
                  key: ValueKey('landing_${size.width}x${size.height}_$lang'),
                  languageController: ctrl,
                  onGetStarted: () => started = true,
                  enableAutoPlay: false,
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(
              tester.takeException(),
              isNull,
              reason: 'Landing exception for $lang at $size',
            );

            final logoFinder = find.byType(SafarLogo);
            expect(logoFinder, findsOneWidget);
            final logoSize = tester.getSize(logoFinder);
            expect(logoSize.width, greaterThan(0));
            expect(logoSize.height, greaterThan(0));
            expect(find.bySemanticsLabel(ctrl.tr('app_title')), findsOneWidget);

            final driveState = tester.state<DawnDriveState>(
              find.byKey(const Key('landing_hero_map')),
            );
            expect(driveState.busProgress, closeTo(1.0, 0.0001));
            final busRect = driveState.busRectAtRest(size);
            expect(busRect.left, greaterThanOrEqualTo(0));
            expect(busRect.right, lessThanOrEqualTo(size.width));
            expect(busRect.top, greaterThanOrEqualTo(0));
            expect(busRect.bottom, lessThanOrEqualTo(size.height));

            final startBtn = find.byKey(const Key('landing_get_started_btn'));
            expect(startBtn, findsOneWidget);
            await tester.ensureVisible(startBtn);
      await tester.pump();
            await tester.tap(startBtn);
            await tester.pump();
            expect(started, isTrue, reason: 'Start button failed for $lang at $size');

            await tester.pumpWidget(const SizedBox());
          }
        }
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets(
    'landing bus rests immediately when disableAnimations is true and scales cleanly at textScale 1.3',
    (tester) async {
      addTearDown(tester.view.reset);
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;

      for (final lang in AppConfig.supportedLanguages) {
        final ctrl = LanguageController(lang);
        await tester.pumpWidget(
          _wrapApp(
            languageController: ctrl,
            disableAnimations: true,
            textScale: 1.3,
            home: WelcomeLandingScreen(
              key: ValueKey('landing_noanim_$lang'),
              languageController: ctrl,
              onGetStarted: () {},
              enableAutoPlay: true,
            ),
          ),
        );
        await tester.pump();

        expect(
          tester.takeException(),
          isNull,
          reason: 'Landing textScale 1.3 exception for $lang at 320x568',
        );
        final driveState = tester.state<DawnDriveState>(
          find.byKey(const Key('landing_hero_map')),
        );
        expect(driveState.busProgress, closeTo(1.0, 0.0001));

        await tester.pumpWidget(const SizedBox());
      }
    },
  );

  testWidgets(
    'sign in renders across 320x568, 360x740, 420x900, 1280x800 in EN, AM, AO with visible wordmark',
    (tester) async {
      addTearDown(tester.view.reset);
      final authService = _mockAuthService();
      final semantics = tester.ensureSemantics();
      try {
        for (final size in _authSizes) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          for (final lang in AppConfig.supportedLanguages) {
            final ctrl = LanguageController(lang);
            await tester.pumpWidget(
              _wrapApp(
                languageController: ctrl,
                home: LoginScreen(
                  key: ValueKey('login_${size.width}x${size.height}_$lang'),
                  authService: authService,
                  languageController: ctrl,
                  onAuthenticated: (_) {},
                  onBackToLanding: () {},
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(
              tester.takeException(),
              isNull,
              reason: 'Login exception for $lang at $size',
            );
            final logoFinder = find.byType(SafarLogo);
            expect(logoFinder, findsOneWidget);
            expect(tester.getSize(logoFinder).width, greaterThan(0));
            expect(find.bySemanticsLabel(ctrl.tr('app_title')), findsOneWidget);
            expect(find.byType(HighlandScene), findsOneWidget);
            expect(find.byKey(const Key('login_phone_field')), findsOneWidget);

            await tester.pumpWidget(const SizedBox());
          }
        }
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets(
    'login works with keyboard insets (viewInsets bottom 300) at 360x740',
    (tester) async {
      addTearDown(tester.view.reset);
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);

      final authService = _mockAuthService(
        client: MockClient((_) async {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'data': <String, dynamic>{
                'token': 'tok-123',
                'user': _sampleDriver().toJson(),
              },
            }),
            200,
          );
        }),
      );

      AuthSessionResult? authenticated;
      final ctrl = LanguageController('EN');
      await tester.pumpWidget(
        _wrapApp(
          languageController: ctrl,
          home: LoginScreen(
            authService: authService,
            languageController: ctrl,
            onAuthenticated: (res) => authenticated = res,
            onBackToLanding: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final phoneField = find.byKey(const Key('login_phone_field'));
      await tester.ensureVisible(phoneField);
      await tester.pumpAndSettle();
      await tester.enterText(phoneField, '+251911482910');

      final pinField = find.byKey(const Key('login_pin_field'));
      await tester.ensureVisible(pinField);
      await tester.pumpAndSettle();
      await tester.enterText(pinField, '123456');

      final submitBtn = find.byKey(const Key('login_submit_button'));
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(authenticated, isNotNull);
      expect(authenticated!.token, 'tok-123');
    },
  );

  testWidgets('profile renders cleanly at 360 and 1280 and supports controls',
      (tester) async {
    addTearDown(tester.view.reset);
    final authService = _mockAuthService();
    final driver = _sampleDriver();

    for (final size in const <Size>[Size(360, 740), Size(1280, 800)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      for (final lang in AppConfig.supportedLanguages) {
        final ctrl = LanguageController(lang);
        await tester.pumpWidget(
          _wrapApp(
            languageController: ctrl,
            home: ProfileScreen(
              key: ValueKey('profile_${size.width}_$lang'),
              driver: driver,
              authService: authService,
              languageController: ctrl,
              onSignedOut: () {},
              onOpenUssdSimulator: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          tester.takeException(),
          isNull,
          reason: 'Profile exception for $lang at $size',
        );
        expect(find.byType(HighlandAppBar), findsOneWidget);
        expect(find.byType(HighlandScene), findsOneWidget);
        expect(find.byType(TibebBand), findsOneWidget);
        expect(find.text(driver.name), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
      }
    }

    useTallWindow(tester);
    final ctrl = LanguageController('EN');
    var openedUssd = false;
    var signedOut = false;

    await tester.pumpWidget(
      _wrapApp(
        languageController: ctrl,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                key: const Key('open_profile_btn'),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ProfileScreen(
                        driver: driver,
                        authService: authService,
                        languageController: ctrl,
                        onSignedOut: () => signedOut = true,
                        onOpenUssdSimulator: () => openedUssd = true,
                      ),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open_profile_btn')));
    await tester.pumpAndSettle();

    expect(find.text(driver.nationalId), findsOneWidget);
    expect(find.text(driver.licenseNo), findsOneWidget);

    await tester.tap(find.text(ctrl.tr('launch_ussd_btn')));
    await tester.pump();
    expect(openedUssd, isTrue);

    await tester.tap(find.byKey(const Key('profile_sign_out_btn')));
    await tester.pumpAndSettle();
    expect(signedOut, isTrue);
  });

  testWidgets('USSD renders cleanly at 360 and 1280 and runs a session dialog',
      (tester) async {
    addTearDown(tester.view.reset);
    final ussdService = UssdService(
      apiClient: ApiClient(
        client: MockClient((req) async {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final text = (body['text'] as String?) ?? '';
          if (text.isEmpty) {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'success': true,
                'data': <String, dynamic>{
                  'sessionId': body['sessionId'],
                  'type': 'CON',
                  'lang': 'EN',
                  'response': '1. Check Demand\n2. My Trips',
                },
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'data': <String, dynamic>{
                'sessionId': body['sessionId'],
                'type': 'END',
                'lang': 'EN',
                'response': 'Today demand: 16 waiting',
              },
            }),
            200,
          );
        }),
      ),
    );

    for (final size in const <Size>[Size(360, 740), Size(1280, 800)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      for (final lang in AppConfig.supportedLanguages) {
        final ctrl = LanguageController(lang);
        await tester.pumpWidget(
          _wrapApp(
            languageController: ctrl,
            home: UssdSimulatorScreen(
              key: ValueKey('ussd_${size.width}_$lang'),
              ussdService: ussdService,
              languageController: ctrl,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          tester.takeException(),
          isNull,
          reason: 'USSD exception for $lang at $size',
        );
        expect(find.byType(HighlandAppBar), findsOneWidget);
        expect(find.byType(HighlandScene), findsOneWidget);
        expect(find.byType(SingleChildScrollView), findsOneWidget);
        expect(find.byKey(const Key('ussd_dial_display')), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
      }
    }

    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    final ctrl = LanguageController('EN');
    await tester.pumpWidget(
      _wrapApp(
        languageController: ctrl,
        home: UssdSimulatorScreen(
          ussdService: ussdService,
          languageController: ctrl,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final dialBtn = find.byKey(const Key('ussd_dial_btn'));
    await tester.ensureVisible(dialBtn);
      await tester.pump();
    await tester.tap(dialBtn);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ussd_prompt_text')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('ussd_reply_field')), '1');
    await tester.tap(find.byKey(const Key('ussd_send_btn')));
    await tester.pumpAndSettle();

    expect(find.text('Today demand: 16 waiting'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ussd_ok_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ussd_prompt_text')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sign in, profile and USSD fit at 320x568 with textScale 1.3 in EN, AM, AO',
      (tester) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;

    final authService = _mockAuthService();
    final ussdService = UssdService(
      apiClient: ApiClient(
        client: MockClient((_) async => http.Response('{"success":true,"data":{}}', 200)),
      ),
    );
    final driver = _sampleDriver();

    for (final lang in AppConfig.supportedLanguages) {
      final ctrl = LanguageController(lang);

      await tester.pumpWidget(
        _wrapApp(
          languageController: ctrl,
          textScale: 1.3,
          home: LoginScreen(
            key: ValueKey('login_small_$lang'),
            authService: authService,
            languageController: ctrl,
            onAuthenticated: (_) {},
            onBackToLanding: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Login 320@1.3x $lang');
      await tester.pumpWidget(const SizedBox());

      await tester.pumpWidget(
        _wrapApp(
          languageController: ctrl,
          textScale: 1.3,
          home: ProfileScreen(
            key: ValueKey('profile_small_$lang'),
            driver: driver,
            authService: authService,
            languageController: ctrl,
            onSignedOut: () {},
            onOpenUssdSimulator: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Profile 320@1.3x $lang');
      await tester.pumpWidget(const SizedBox());

      await tester.pumpWidget(
        _wrapApp(
          languageController: ctrl,
          textScale: 1.3,
          home: UssdSimulatorScreen(
            key: ValueKey('ussd_small_$lang'),
            ussdService: ussdService,
            languageController: ctrl,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'USSD 320@1.3x $lang');
      await tester.pumpWidget(const SizedBox());
    }
  });
}
