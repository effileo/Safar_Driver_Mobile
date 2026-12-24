import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safar_driver_mobile/features/auth/widgets/dawn_drive.dart';
import 'package:safar_driver_mobile/core/config/app_config.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/l10n/oromo_material_localizations.dart';
import 'package:safar_driver_mobile/core/network/api_client.dart';
import 'package:safar_driver_mobile/core/storage/local_cache.dart';
import 'package:safar_driver_mobile/core/theme/app_theme.dart';
import 'package:safar_driver_mobile/features/auth/screens/login_screen.dart';
import 'package:safar_driver_mobile/features/auth/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const List<Size> _testSizes = <Size>[
  Size(360, 640),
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

Widget _buildTestHarness({
  required AuthService authService,
  required LanguageController languageController,
  String? noticeMessage,
  Key? screenKey,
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
    home: LoginScreen(
      key: screenKey,
      authService: authService,
      languageController: languageController,
      noticeMessage: noticeMessage,
      onAuthenticated: (_) {},
      onBackToLanding: () {},
    ),
  );
}

void main() {
  setUpAll(_loadAppFonts);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('LoginScreen normal layout fits without exception across sizes and languages',
      (tester) async {
    addTearDown(tester.view.reset);
    final authService = AuthService(
      apiClient: ApiClient(
        client: MockClient((_) async => http.Response('{"success":true,"data":{}}', 200)),
      ),
      localCache: LocalCache(),
    );

    for (final size in _testSizes) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      for (final lang in AppConfig.supportedLanguages) {
        final langCtrl = LanguageController(lang);
        await tester.pumpWidget(
          _buildTestHarness(
            screenKey: ValueKey<String>('normal-$size-$lang'),
            authService: authService,
            languageController: langCtrl,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'normal $lang at ${size.width}x${size.height}',
        );
      }
    }
  });

  testWidgets('LoginScreen with notice fits without exception across sizes and languages',
      (tester) async {
    addTearDown(tester.view.reset);
    final authService = AuthService(
      apiClient: ApiClient(
        client: MockClient((_) async => http.Response('{"success":true,"data":{}}', 200)),
      ),
      localCache: LocalCache(),
    );

    for (final size in _testSizes) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      for (final lang in AppConfig.supportedLanguages) {
        final langCtrl = LanguageController(lang);
        await tester.pumpWidget(
          _buildTestHarness(
            screenKey: ValueKey<String>('notice-$size-$lang'),
            authService: authService,
            languageController: langCtrl,
            noticeMessage: langCtrl.tr('session_expired_message'),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('login_notice_banner')),
          findsOneWidget,
          reason: 'notice banner $lang at ${size.width}x${size.height}',
        );
        expect(
          tester.takeException(),
          isNull,
          reason: 'notice $lang at ${size.width}x${size.height}',
        );
      }
    }
  });

  testWidgets('LoginScreen locked (HTTP 423) fits without exception across sizes and languages',
      (tester) async {
    addTearDown(tester.view.reset);
    final authService = AuthService(
      apiClient: ApiClient(
        client: MockClient((_) async {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': false,
              'error': <String, dynamic>{
                'code': 'ACCOUNT_LOCKED',
                'message': 'Account temporarily locked due to too many failed attempts',
                'details': <String, dynamic>{
                  'remainingSeconds': 882,
                },
              },
            }),
            423,
          );
        }),
      ),
      localCache: LocalCache(),
    );

    for (final size in _testSizes) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      for (final lang in AppConfig.supportedLanguages) {
        final langCtrl = LanguageController(lang);
        await tester.pumpWidget(
          _buildTestHarness(
            screenKey: ValueKey<String>('locked-$size-$lang'),
            authService: authService,
            languageController: langCtrl,
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('login_phone_field')),
          '+251911482910',
        );
        await tester.enterText(
          find.byKey(const Key('login_pin_field')),
          '000000',
        );
        await tester.ensureVisible(find.byKey(const Key('login_submit_button')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pump();

        expect(
          find.byKey(const Key('login_lockout_card')),
          findsOneWidget,
          reason: 'lockout card $lang at ${size.width}x${size.height}',
        );
        expect(
          tester.takeException(),
          isNull,
          reason: 'locked $lang at ${size.width}x${size.height}',
        );
      }
    }

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  AuthService idleAuth() => AuthService(
        apiClient: ApiClient(
          client: MockClient((_) async => http.Response('{"success":true,"data":{}}', 200)),
        ),
        localCache: LocalCache(),
      );

  OutlineInputBorder borderOf(WidgetTester tester, String key) {
    final field = tester.widget<TextField>(find.byKey(Key(key)));
    return field.decoration!.enabledBorder! as OutlineInputBorder;
  }

  testWidgets('empty sign-in marks both boxes red until the driver types',
      (tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(420, 900);
    final language = LanguageController('EN');
    await tester.pumpWidget(_buildTestHarness(
      authService: idleAuth(),
      languageController: language,
    ));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(const Key('login_phone_field'))).height,
        greaterThanOrEqualTo(56));

    await tester.tap(find.byKey(const Key('login_submit_button')));
    await tester.pumpAndSettle();
    expect(borderOf(tester, 'login_phone_field').borderSide.color, AppTheme.dangerFg);
    expect(borderOf(tester, 'login_pin_field').borderSide.color, AppTheme.dangerFg);

    // The message follows a language change.
    language.setLanguage('AM');
    await tester.pumpAndSettle();
    expect(find.text(language.tr('login_empty_fields')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('login_phone_field')), '0911');
    await tester.pumpAndSettle();
    expect(borderOf(tester, 'login_pin_field').borderSide.color,
        isNot(AppTheme.dangerFg));
    expect(find.byIcon(Icons.check_circle), findsNothing);

    for (final ok in ['0911482910', '+251 911 482 910', '0711-482-910']) {
      await tester.enterText(find.byKey(const Key('login_phone_field')), ok);
      await tester.pump();
      expect(find.byIcon(Icons.check_circle), findsOneWidget, reason: ok);
    }
  });

  testWidgets('sign-in scene keeps moving, and stands still without animations',
      (tester) async {
    Widget page({required bool still}) => MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: still),
            child: LoginScreen(
              authService: idleAuth(),
              languageController: LanguageController('EN'),
              onAuthenticated: (_) {},
              animateScene: true,
            ),
          ),
        );
    double phase() => tester
        .state<DawnDriveState>(find.byKey(const Key('login_drive_scene')))
        .skyPhase;
    await tester.pumpWidget(page(still: false));
    await tester.pump();
    final first = phase();
    await tester.pump(const Duration(seconds: 5));
    expect(phase(), greaterThan(first + 0.08));
    await tester.pumpWidget(const SizedBox());

    await tester.pumpWidget(page(still: true));
    final fixed = phase();
    await tester.pump(const Duration(seconds: 5));
    expect(phase(), fixed);
    await tester.pumpWidget(const SizedBox());
  });
}
