import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/network/api_client.dart';
import 'package:safar_driver_mobile/core/storage/local_cache.dart';
import 'package:safar_driver_mobile/features/auth/screens/login_screen.dart';
import 'package:safar_driver_mobile/features/auth/screens/welcome_landing_screen.dart';
import 'package:safar_driver_mobile/features/auth/services/auth_service.dart';
import 'package:safar_driver_mobile/main.dart';
import 'package:safar_driver_mobile/shared/models/driver_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'tall_window.dart';

Map<String, dynamic> _sampleDriverJson() => <String, dynamic>{
      'id': 'drv-1',
      'name': 'Fita Alemayehu',
      'phone': '+251911482910',
      'preferredLang': 'EN',
      'isActive': true,
      'nationalId': 'NID-8842-1903',
      'licenseNo': 'PSV-ETH-A-49201',
      'licenseExpiry': DateTime.now().add(const Duration(days: 180)).toUtc().toIso8601String(),
      'registeredByOperatorId': 'op-14',
    };

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('DriverModel parses JSON and computes initials and license validity', () {
    final driver = DriverModel.fromJson(_sampleDriverJson());
    expect(driver.initials, 'FA');
    expect(driver.isLicenseValid, isTrue);
    expect(driver.nationalId, 'NID-8842-1903');
  });

  test('AuthService restores cached driver when backend is offline', () async {
    final cache = LocalCache();
    await cache.saveToken('jwt-cached');
    await cache.saveDriverProfile(_sampleDriverJson());

    final offlineClient = ApiClient(
      client: MockClient((_) async => throw const SocketException('offline')),
    );
    final authService = AuthService(apiClient: offlineClient, localCache: cache);

    final restored = await authService.restoreSession();
    expect(restored, isNotNull);
    expect(restored!.isOfflineFallback, isTrue);
    expect(restored.driver.name, 'Fita Alemayehu');
  });

  testWidgets('LoginScreen switches languages and triggers onAuthenticated', (tester) async {
    useTallWindow(tester);
    final apiClient = ApiClient(
      client: MockClient((req) async {
        if (req.url.path.endsWith('/api/auth/driver/login')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'data': <String, dynamic>{
                'token': 'jwt-live',
                'role': 'DRIVER',
                'user': _sampleDriverJson(),
              },
            }),
            200,
          );
        }
        return http.Response('{"success":true,"data":{}}', 200);
      }),
    );

    final authService = AuthService(apiClient: apiClient, localCache: LocalCache());
    final langCtrl = LanguageController();
    AuthSessionResult? session;

    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          authService: authService,
          languageController: langCtrl,
          onAuthenticated: (res) => session = res,
        ),
      ),
    );

    expect(find.text('Welcome Back, Driver'), findsOneWidget);

    await tester.tap(find.text('AM'));
    await tester.pumpAndSettle();
    expect(find.text('እንኳን ደህና መጡ አሽከርካሪ'), findsOneWidget);

    await tester.tap(find.text('EN'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('login_phone_field')), '+251911482910');
    await tester.enterText(find.byKey(const Key('login_pin_field')), '123456');
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await tester.pumpAndSettle();

    expect(session, isNotNull);
    expect(session!.driver.name, 'Fita Alemayehu');
  });

  testWidgets('LoginScreen renders 15-minute lockout view on ACCOUNT_LOCKED', (tester) async {
    useTallWindow(tester);
    final apiClient = ApiClient(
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
          403,
        );
      }),
    );

    final authService = AuthService(apiClient: apiClient, localCache: LocalCache());
    final langCtrl = LanguageController();

    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          authService: authService,
          languageController: langCtrl,
          onAuthenticated: (_) {},
        ),
      ),
    );

    await tester.enterText(find.byKey(const Key('login_phone_field')), '+251911482910');
    await tester.enterText(find.byKey(const Key('login_pin_field')), '000000');
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await tester.pump();

    expect(find.byKey(const Key('login_lockout_card')), findsOneWidget);
    expect(find.text('Account Locked (15:00)'), findsOneWidget);
    expect(find.textContaining('14:42 left'), findsOneWidget);
  });

  testWidgets('WelcomeLandingScreen switches slides/languages and Get Started navigates to LoginScreen',
      (tester) async {
    await tester.pumpWidget(
      const SafarDriverApp(skipAutoRestore: true),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Know who is waiting before you drive'), findsOneWidget);
    expect(find.byKey(const Key('landing_hero_map')), findsOneWidget);
    expect(find.byKey(const Key('landing_get_started_btn')), findsOneWidget);

    await tester.tap(find.byKey(const Key('landing_dot_1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('APR-Verified Trips & Clean Manifests'), findsOneWidget);
    expect(
      find.text(
        'Keep vehicle compliance ready, verify passenger lists clearly, and see when your money is sent.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('landing_hero_map')), findsOneWidget);

    await tester.tap(find.byKey(const Key('landing_dot_2')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Stay Connected Offline Via *842# USSD'), findsOneWidget);
    expect(
      find.text(
        'Access cached manifests anytime and dial the built-in *842# USSD simulator without mobile data.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('landing_hero_map')), findsOneWidget);

    await tester.tap(find.text('AM'));
    await tester.pump();
    expect(find.text('ጀምር'), findsOneWidget);

    await tester.tap(find.text('EN'));
    await tester.pump();

    await tester.tap(find.byKey(const Key('landing_get_started_btn')));
    await tester.pumpAndSettle();

    expect(find.text('Welcome Back, Driver'), findsOneWidget);
    expect(find.byKey(const Key('login_back_to_landing_btn')), findsOneWidget);

    await tester.tap(find.byKey(const Key('login_back_to_landing_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('landing_get_started_btn')), findsOneWidget);
  });

  testWidgets('WelcomeLandingScreen and LoginScreen do not offer USSD simulator entry',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: WelcomeLandingScreen(
          languageController: LanguageController(),
          onGetStarted: () {},
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('landing_ussd_btn')), findsNothing);
    expect(find.textContaining('Dial Simulator'), findsNothing);
    expect(find.textContaining('Offline? Open *842#'), findsNothing);

    final authService = AuthService(
      apiClient: ApiClient(
        client: MockClient((_) async => http.Response('{"success":true,"data":{}}', 200)),
      ),
      localCache: LocalCache(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          authService: authService,
          languageController: LanguageController(),
          onAuthenticated: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('login_ussd_button')), findsNothing);
    expect(find.textContaining('Dial Simulator'), findsNothing);
    expect(find.textContaining('Offline? Open *842#'), findsNothing);
    expect(find.textContaining('*842#'), findsNothing);
  });

  testWidgets('WelcomeLandingScreen auto-advances hero images and loops seamlessly',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: WelcomeLandingScreen(
          languageController: LanguageController(),
          onGetStarted: () {},
          enableAutoPlay: true,
          autoPlayInterval: const Duration(seconds: 4),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('landing_hero_map')), findsOneWidget);
    expect(find.text('Know who is waiting before you drive'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key('landing_hero_map')), findsOneWidget);
    expect(find.text('APR-Verified Trips & Clean Manifests'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key('landing_hero_map')), findsOneWidget);
    expect(find.text('Stay Connected Offline Via *842# USSD'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key('landing_hero_map')), findsOneWidget);
    expect(find.text('Know who is waiting before you drive'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('WelcomeLandingScreen syncs image and text when switching slides rapidly',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: WelcomeLandingScreen(
          languageController: LanguageController(),
          onGetStarted: () {},
          enableAutoPlay: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('landing_dot_1')));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.byKey(const Key('landing_dot_2')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('landing_hero_map')), findsOneWidget);
    expect(find.text('Stay Connected Offline Via *842# USSD'), findsOneWidget);
  });

  testWidgets('LoginScreen preserves selected language across login and submits on keyboard done',
      (tester) async {
    var syncedLanguage = '';
    final apiClient = ApiClient(
      client: MockClient((req) async {
        if (req.url.path.endsWith('/api/auth/driver/login')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'data': <String, dynamic>{
                'token': 'jwt-lang-test',
                'role': 'DRIVER',
                'user': _sampleDriverJson(), // preferredLang: 'EN'
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/api/auth/language') && req.method == 'PATCH') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          syncedLanguage = (body['preferredLang'] as String?) ?? '';
          return http.Response('{"success":true,"data":{}}', 200);
        }
        return http.Response('{"success":true,"data":{}}', 200);
      }),
    );

    final authService = AuthService(apiClient: apiClient, localCache: LocalCache());
    final langCtrl = LanguageController();
    AuthSessionResult? session;

    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          authService: authService,
          languageController: langCtrl,
          onAuthenticated: (res) => session = res,
        ),
      ),
    );

    await tester.tap(find.text('AM'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('login_phone_field')), '+251911482910');
    await tester.enterText(find.byKey(const Key('login_pin_field')), '123456');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(session, isNotNull);
    expect(langCtrl.lang, 'AM');
    expect(syncedLanguage, 'AM');
  });

  testWidgets('LoginScreen phone field starts empty with format-only hint', (tester) async {
    final authService = AuthService(
      apiClient: ApiClient(
        client: MockClient((_) async => http.Response('{"success":true,"data":{}}', 200)),
      ),
      localCache: LocalCache(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          authService: authService,
          languageController: LanguageController(),
          onAuthenticated: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    final phoneField = tester.widget<TextField>(find.byKey(const Key('login_phone_field')));
    expect(phoneField.controller?.text, isEmpty);
    expect(phoneField.decoration?.hintText, equals('+251 9XX XXX XXX'));
    expect(find.textContaining('+251911482910'), findsNothing);
    expect(find.textContaining('+251 911 482 910'), findsNothing);
  });
}
