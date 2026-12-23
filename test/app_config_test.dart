import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_driver_mobile/core/config/app_config.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/main.dart';

void main() {
  group('AppConfig.resolveApiBaseUrl - debug/profile', () {
    test('falls back to 10.0.2.2 on Android when unset', () {
      expect(
        AppConfig.resolveApiBaseUrl(
          configuredUrl: '',
          isRelease: false,
          isWeb: false,
          platform: TargetPlatform.android,
        ),
        'http://10.0.2.2:3000',
      );
    });

    test('falls back to localhost on web when unset', () {
      expect(
        AppConfig.resolveApiBaseUrl(
          configuredUrl: '',
          isRelease: false,
          isWeb: true,
          platform: TargetPlatform.android,
        ),
        'http://localhost:3000',
      );
      expect(
        AppConfig.resolveApiBaseUrl(
          configuredUrl: '',
          isRelease: false,
          isWeb: true,
          platform: TargetPlatform.iOS,
        ),
        'http://localhost:3000',
      );
    });

    test('falls back to localhost on non-Android platforms when unset', () {
      for (final platform in <TargetPlatform>[
        TargetPlatform.iOS,
        TargetPlatform.linux,
        TargetPlatform.macOS,
        TargetPlatform.windows,
      ]) {
        expect(
          AppConfig.resolveApiBaseUrl(
            configuredUrl: '',
            isRelease: false,
            isWeb: false,
            platform: platform,
          ),
          'http://localhost:3000',
        );
      }
    });

    test('falls back when value is whitespace or slashes only', () {
      expect(
        AppConfig.resolveApiBaseUrl(
          configuredUrl: '   ',
          isRelease: false,
          isWeb: false,
          platform: TargetPlatform.android,
        ),
        'http://10.0.2.2:3000',
      );
      expect(
        AppConfig.resolveApiBaseUrl(
          configuredUrl: '///',
          isRelease: false,
          isWeb: true,
          platform: TargetPlatform.linux,
        ),
        'http://localhost:3000',
      );
    });

    test('allows plain http local network URLs and trims spaces and trailing slashes', () {
      expect(
        AppConfig.resolveApiBaseUrl(
          configuredUrl: '  http://192.168.1.42:3000///  ',
          isRelease: false,
          isWeb: false,
          platform: TargetPlatform.android,
        ),
        'http://192.168.1.42:3000',
      );
      expect(
        AppConfig.resolveApiBaseUrl(
          configuredUrl: 'http://192.168.1.42:3000/api/',
          isRelease: false,
          isWeb: true,
          platform: TargetPlatform.android,
        ),
        'http://192.168.1.42:3000/api',
      );
      expect(
        AppConfig.resolveApiBaseUrl(
          configuredUrl: ' https://dev.safar.example/ ',
          isRelease: false,
          isWeb: false,
          platform: TargetPlatform.iOS,
        ),
        'https://dev.safar.example',
      );
    });
  });

  group('AppConfig.resolveApiBaseUrl - release', () {
    test('accepts valid https URLs and trims spaces and trailing slashes', () {
      expect(
        AppConfig.resolveApiBaseUrl(
          configuredUrl: '  https://api.safar.example///  ',
          isRelease: true,
          isWeb: false,
          platform: TargetPlatform.android,
        ),
        'https://api.safar.example',
      );
      expect(
        AppConfig.resolveApiBaseUrl(
          configuredUrl: 'https://api.safar.example:8443/v1/',
          isRelease: true,
          isWeb: true,
          platform: TargetPlatform.linux,
        ),
        'https://api.safar.example:8443/v1',
      );
      expect(
        AppConfig.resolveApiBaseUrl(
          configuredUrl: 'HTTPS://api.safar.example/',
          isRelease: true,
          isWeb: false,
          platform: TargetPlatform.iOS,
        ),
        'HTTPS://api.safar.example',
      );
    });

    test('throws AppConfigException when missing, whitespace, or slashes only', () {
      for (final configuredUrl in <String>['', '   ', '///']) {
        for (final isWeb in <bool>[false, true]) {
          expect(
            () => AppConfig.resolveApiBaseUrl(
              configuredUrl: configuredUrl,
              isRelease: true,
              isWeb: isWeb,
              platform: TargetPlatform.android,
            ),
            throwsA(isA<AppConfigException>()),
          );
        }
      }
    });

    test('throws AppConfigException for http URLs', () {
      for (final configuredUrl in <String>[
        'http://api.safar.example',
        'HTTP://api.safar.example',
        'http://192.168.1.42:3000',
        'http://10.0.2.2:3000',
        'http://localhost:3000',
      ]) {
        expect(
          () => AppConfig.resolveApiBaseUrl(
            configuredUrl: configuredUrl,
            isRelease: true,
            isWeb: false,
            platform: TargetPlatform.android,
          ),
          throwsA(
            isA<AppConfigException>().having(
              (e) => e.message,
              'message',
              isNot(contains(configuredUrl)),
            ),
          ),
        );
      }
    });

    test('throws AppConfigException for malformed and host-less URLs', () {
      for (final configuredUrl in <String>[
        'not-a-url',
        '://missing-scheme',
        'ftp://api.safar.example',
        'https://',
        'https:///',
        'https:///path',
        'https://:8443',
        'https://api.safar.example:abc',
        'https://[invalid',
        'https://api.safar.example/bad path',
      ]) {
        expect(
          () => AppConfig.resolveApiBaseUrl(
            configuredUrl: configuredUrl,
            isRelease: true,
            isWeb: false,
            platform: TargetPlatform.android,
          ),
          throwsA(isA<AppConfigException>()),
          reason: 'Expected "$configuredUrl" to fail in release mode',
        );
      }
    });
  });

  group('ConfigErrorScreen widget tests', () {
    for (final lang in AppConfig.supportedLanguages) {
      testWidgets('renders $lang error message cleanly at 320px width', (
        WidgetTester tester,
      ) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          SafarDriverApp(
            forceConfigError: true,
            initialLanguage: lang,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(ConfigErrorScreen), findsOneWidget);
        expect(
          find.text(AppLocalizations.translate(lang, 'config_error_title')),
          findsOneWidget,
        );
        expect(
          find.text(AppLocalizations.translate(lang, 'config_error_body')),
          findsOneWidget,
        );
        expect(find.textContaining('http://'), findsNothing);
        expect(find.textContaining('https://'), findsNothing);
        expect(find.textContaining('10.0.2.2'), findsNothing);
        expect(find.textContaining('localhost'), findsNothing);
        expect(
          find.text(AppLocalizations.translate(lang, 'get_started_btn')),
          findsNothing,
        );
        expect(
          find.text(AppLocalizations.translate(lang, 'sign_in_btn')),
          findsNothing,
        );
      });
    }

    testWidgets('allows switching language on the error screen at 320px width', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const SafarDriverApp(
          forceConfigError: true,
          initialLanguage: 'EN',
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('AM'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.text(AppLocalizations.translate('AM', 'config_error_body')),
        findsOneWidget,
      );

      await tester.tap(find.text('AO'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.text(AppLocalizations.translate('AO', 'config_error_body')),
        findsOneWidget,
      );
    });
  });
}
