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
import 'package:safar_driver_mobile/features/auth/services/auth_service.dart';
import 'package:safar_driver_mobile/shared/models/driver_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
          onOpenUssdSimulator: () {},
        ),
      ),
    );

    expect(find.text('Welcome Back, Driver'), findsOneWidget);

    await tester.tap(find.text('AM'));
    await tester.pumpAndSettle();
    expect(find.text('እንኳን ደህና መጡ አሽከርካሪ'), findsOneWidget);

    await tester.tap(find.text('EN'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('login_pin_field')), '123456');
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await tester.pumpAndSettle();

    expect(session, isNotNull);
    expect(session!.driver.name, 'Fita Alemayehu');
  });

  testWidgets('LoginScreen renders 15-minute lockout view on ACCOUNT_LOCKED', (tester) async {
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
          onOpenUssdSimulator: () {},
        ),
      ),
    );

    await tester.enterText(find.byKey(const Key('login_pin_field')), '000000');
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await tester.pump();

    expect(find.byKey(const Key('login_lockout_card')), findsOneWidget);
    expect(find.text('Account Locked (15:00)'), findsOneWidget);
    expect(find.textContaining('14:42 left'), findsOneWidget);
  });
}
