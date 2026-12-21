import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/network/api_client.dart';
import 'package:safar_driver_mobile/core/storage/local_cache.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Map<String, String> _utf8Headers = {'content-type': 'application/json; charset=utf-8'};

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('AppLocalizations & LanguageController', () {
    test('translates core driver strings across EN, AM, AO and falls back safely', () {
      expect(AppLocalizations.translate('EN', 'tab_demand'), 'Demand');
      expect(AppLocalizations.translate('AM', 'tab_demand'), 'ፍላጎት');
      expect(AppLocalizations.translate('AO', 'tab_demand'), 'Fedhii');

      expect(AppLocalizations.translate('EN', 'offline_banner_title'), 'Offline Mode — Cached Data');
      expect(AppLocalizations.translate('AM', 'offline_banner_title'), 'ከመስመር ውጭ — የተቀመጠ መረጃ');
      expect(AppLocalizations.translate('AO', 'offline_banner_title'), 'Offline — Kuusaa Yeroo');

      expect(AppLocalizations.translate('XX', 'tab_trips'), 'Trips');
      expect(AppLocalizations.translate('EN', 'nonexistent_key'), 'nonexistent_key');
    });

    test('LanguageController notifies only on valid language changes', () {
      final controller = LanguageController('INVALID');
      expect(controller.lang, 'EN');

      var notifyCount = 0;
      controller.addListener(() => notifyCount++);

      controller.setLanguage('EN');
      controller.setLanguage('UNKNOWN');
      expect(notifyCount, 0);

      controller.setLanguage('AM');
      expect(controller.lang, 'AM');
      expect(controller.tr('sign_out'), 'ውጣ');
      expect(notifyCount, 1);

      controller.setLanguage('AO');
      expect(controller.lang, 'AO');
      expect(controller.tr('sign_out'), 'Ba\'i');
      expect(notifyCount, 2);
    });
  });

  group('LocalCache', () {
    test('persists token, language, and timestamped snapshots and clears session cleanly', () async {
      final cache = LocalCache();

      await cache.saveToken('jwt-driver-123');
      await cache.saveLanguage('AM');
      await cache.saveDriverProfile(<String, dynamic>{'id': 'drv-1', 'name': 'Fita Alemayehu'});
      await cache.saveDemandSnapshot(<String, dynamic>{'date': '2026-12-21', 'corridors': []});
      await cache.saveTripsSnapshot(<String, dynamic>{'trips': []});
      await cache.saveManifestSnapshot('TRP-1', <String, dynamic>{'manifest': []});
      await cache.saveSettlementsSnapshot(<String, dynamic>{'settlements': []});
      await cache.saveVehicleSnapshot(<String, dynamic>{'vehicles': []});

      expect(await cache.readToken(), 'jwt-driver-123');
      expect(await cache.readLanguage(), 'AM');
      expect((await cache.readDriverProfile())?['name'], 'Fita Alemayehu');
      expect((await cache.readDemandSnapshot())?.data['date'], '2026-12-21');
      expect((await cache.readTripsSnapshot())?.cachedAt, isNotNull);
      expect((await cache.readManifestSnapshot('TRP-1'))?.data['manifest'], isEmpty);
      expect((await cache.readSettlementsSnapshot())?.data['settlements'], isEmpty);
      expect((await cache.readVehicleSnapshot())?.data['vehicles'], isEmpty);

      await cache.clearSession();

      expect(await cache.readToken(), isNull);
      expect(await cache.readDriverProfile(), isNull);
      expect(await cache.readDemandSnapshot(), isNull);
      expect(await cache.readTripsSnapshot(), isNull);
      expect(await cache.readManifestSnapshot('TRP-1'), isNull);
      expect(await cache.readSettlementsSnapshot(), isNull);
      expect(await cache.readVehicleSnapshot(), isNull);
      // Language preference persists across sign-out.
      expect(await cache.readLanguage(), 'AM');
    });

    test('handles corrupt JSON snapshots safely without throwing', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'safar_driver_profile': '{corrupt-json',
        'safar_cache_demand': '{"cachedAt":"not-a-date","data":{}}',
      });
      final cache = LocalCache();

      expect(await cache.readDriverProfile(), isNull);
      expect(await cache.readDemandSnapshot(), isNull);
    });
  });

  group('ApiClient', () {
    test('injects Authorization header, query params, and unwraps data payload', () async {
      late http.Request captured;
      final client = ApiClient(
        initialToken: 'jwt-abc',
        client: MockClient((req) async {
          captured = req;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'data': <String, dynamic>{'ok': true},
            }),
            200,
            headers: _utf8Headers,
          );
        }),
      );

      final data = await client.get(
        '/api/drivers/demand',
        queryParameters: <String, String>{'routeId': 'rt-1', 'date': '2026-12-21'},
      );

      expect(data['ok'], isTrue);
      expect(captured.headers['Authorization'], 'Bearer jwt-abc');
      expect(captured.url.queryParameters['routeId'], 'rt-1');
    });

    test('parses ACCOUNT_LOCKED error details and classifies network errors', () async {
      final lockedClient = ApiClient(
        client: MockClient((_) async {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': false,
              'error': <String, dynamic>{
                'code': 'ACCOUNT_LOCKED',
                'message': 'Too many failed attempts',
                'details': <String, dynamic>{
                  'remainingSeconds': 900,
                  'lockedUntil': '2026-12-21T09:45:00.000Z',
                },
              },
            }),
            403,
            headers: _utf8Headers,
          );
        }),
      );

      await expectLater(
        () => lockedClient.post('/api/auth/driver/login', body: <String, dynamic>{}),
        throwsA(
          isA<ApiException>()
              .having((e) => e.isAccountLocked, 'isAccountLocked', isTrue)
              .having((e) => e.remainingLockSeconds, 'remainingLockSeconds', 900)
              .having((e) => e.lockedUntil, 'lockedUntil', isNotNull),
        ),
      );

      final offlineClient = ApiClient(
        client: MockClient((_) async => throw const SocketException('No route to host')),
      );

      await expectLater(
        () => offlineClient.get('/api/drivers/me'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.isNetworkError, 'isNetworkError', isTrue)
              .having((e) => e.code, 'code', 'NETWORK_OFFLINE'),
        ),
      );
    });
  });
}
