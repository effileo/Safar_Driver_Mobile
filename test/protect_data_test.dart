import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/network/api_client.dart';
import 'package:safar_driver_mobile/core/storage/local_cache.dart';
import 'package:safar_driver_mobile/core/storage/token_store.dart';
import 'package:safar_driver_mobile/features/auth/services/auth_service.dart';
import 'package:safar_driver_mobile/features/profile/screens/profile_screen.dart';
import 'package:safar_driver_mobile/shared/models/driver_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tall_window.dart';

class _FakeStore implements TokenStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String token) async => value = token;
  @override
  Future<void> delete() async => value = null;
}

class _BrokenStore implements TokenStore {
  @override
  Future<String?> read() async => throw PlatformException(code: 'broken');
  @override
  Future<void> write(String token) async => throw MissingPluginException();
  @override
  Future<void> delete() async => throw PlatformException(code: 'broken');
}

const _token = 'jwt-secret-token';
const _nid = 'NID-8842-1903';

Map<String, dynamic> _user([String name = 'Fita Driver']) => <String, dynamic>{
      'id': 'drv-1',
      'name': name,
      'phone': '+251911000000',
      'preferredLang': 'EN',
      'isActive': true,
      'nationalId': _nid,
      'licenseNo': 'PSV-1',
      'licenseExpiry': '2030-01-01T00:00:00.000Z',
      'registeredByOperatorId': 'op-1',
    };

const _manifest = <String, dynamic>{
  'manifest': [
    {'passengerName': 'Hana Passenger', 'seatNo': 3},
  ],
};

ApiClient _api({String name = 'Fita Driver'}) => ApiClient(
      baseUrl: 'https://api.example.com',
      client: MockClient((req) async => http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'data': <String, dynamic>{'token': _token, 'user': _user(name)},
            }),
            200,
          )),
    );

/// Every value saved on the device, whatever its key.
Future<String> _saved() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getKeys().map((key) => '$key=${prefs.get(key)}').join('\n');
}

Future<void> _saveAll(LocalCache cache) async {
  await cache.saveTripsSnapshot(<String, dynamic>{'trips': []});
  await cache.saveManifestSnapshot('t1', _manifest);
  await cache.saveSettlementsSnapshot(<String, dynamic>{'settlements': []});
  await cache.saveVehicleSnapshot(<String, dynamic>{'driver': _user()});
  await cache.saveDemandSnapshot(<String, dynamic>{'d': 1}, date: '2026-12-26');
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('staying signed in saves neither the token nor the National ID as text',
      () async {
    final store = _FakeStore();
    final cache = LocalCache(null, store);
    final api = _api();
    final result = await AuthService(apiClient: api, localCache: cache)
        .login(phone: '0911000000', password: 'x');
    await _saveAll(cache);

    expect(result.driver.nationalId, _nid);
    expect(store.value, _token);
    final saved = await _saved();
    expect(saved, contains('Hana Passenger'));
    expect(saved, isNot(contains(_token)));
    expect(saved, isNot(contains(_nid)));

    final restored = await AuthService(
      apiClient: _api(),
      localCache: LocalCache(null, store),
    ).restoreSession();
    expect(restored!.token, _token);
    expect(restored.driver.nationalId, _nid);
    expect(await _saved(), isNot(contains(_nid)));
  });

  test('an old plain token is moved, and removed even if the store is broken',
      () async {
    SharedPreferences.setMockInitialValues(
        <String, Object>{'safar_driver_token': _token});
    final store = _FakeStore();
    expect(await LocalCache(null, store).readToken(), _token);
    expect(store.value, _token);
    expect(await _saved(), isNot(contains(_token)));

    SharedPreferences.setMockInitialValues(
        <String, Object>{'safar_driver_token': _token});
    final broken = LocalCache(null, _BrokenStore());
    expect(await broken.readToken(), isNull);
    expect(await _saved(), isNot(contains(_token)));
  });

  test('a broken store never falls back to plain text or stops sign-out',
      () async {
    final cache = LocalCache(null, _BrokenStore());
    final auth = AuthService(apiClient: _api(), localCache: cache);
    final result = await auth.login(phone: '0911000000', password: 'x');
    await _saveAll(cache);
    expect(result.token, _token);
    expect(await _saved(), isNot(contains(_token)));
    await auth.signOut();
    expect(await _saved(), isNot(contains('Hana Passenger')));
  });

  test('a National ID saved by an older version is cleaned on read', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'safar_driver_profile': jsonEncode(_user()),
      'safar_cache_vehicle': jsonEncode(<String, dynamic>{
        'cachedAt': '2026-12-20T08:00:00.000Z',
        'data': <String, dynamic>{'driver': _user()},
      }),
    });
    final cache = LocalCache(null, _FakeStore());
    expect((await cache.readDriverProfile())!['name'], 'Fita Driver');
    final vehicle = await cache.readVehicleSnapshot();
    expect((vehicle!.data['driver'] as Map)['licenseNo'], 'PSV-1');
    expect(vehicle.cachedAt, DateTime.utc(2026, 12, 20, 8));
    expect(await _saved(), isNot(contains(_nid)));
  });

  test('without "keep shift active" nothing is left on the device', () async {
    final store = _FakeStore();
    final cache = LocalCache(null, store);
    await AuthService(apiClient: _api(), localCache: cache)
        .login(phone: '0911000000', password: 'x', keepShiftActive: false);
    await _saveAll(cache);
    for (var day = 1; day <= 20; day++) {
      await cache.saveDemandSnapshot(<String, dynamic>{'d': day}, date: 'd$day');
    }

    expect(store.value, isNull);
    expect(await _saved(), isEmpty);
    // Still readable while the app is open, with the same limit as on disk.
    expect((await cache.readManifestSnapshot('t1'))!.data, _manifest);
    expect((await cache.readTripsSnapshot()), isNotNull);
    expect((await cache.readDriverProfile())!['name'], 'Fita Driver');
    expect((await cache.readDemandSnapshot(date: 'd20'))!.data['d'], 20);
    expect(await cache.readDemandSnapshot(date: 'd6'), isNull);
    expect(await cache.readDemandSnapshot(date: 'd7'), isNotNull);

    final reopened = LocalCache(null, store);
    expect(await reopened.readManifestSnapshot('t1'), isNull);
    expect(await reopened.readToken(), isNull);
  });

  test('signing in as another driver leaves nothing from the first', () async {
    final store = _FakeStore();
    final cache = LocalCache(null, store);
    await AuthService(apiClient: _api(name: 'First Driver'), localCache: cache)
        .login(phone: '1', password: 'x');
    await _saveAll(cache);
    await AuthService(apiClient: _api(name: 'Second Driver'), localCache: cache)
        .login(phone: '2', password: 'x');
    final saved = await _saved();
    expect(saved, contains('Second Driver'));
    expect(saved, isNot(contains('First Driver')));
    expect(saved, isNot(contains('Hana Passenger')));
  });

  test('leftover data is deleted when the app opens without a sign-in',
      () async {
    final cache = LocalCache(null, _FakeStore());
    await cache.saveLanguage('AM');
    await _saveAll(cache);
    final restored = await AuthService(apiClient: _api(), localCache: cache)
        .restoreSession();
    expect(restored, isNull);
    expect(await _saved(), 'safar_driver_lang=AM');
  });

  test('an answer that arrives after sign-out is refused', () async {
    final answer = Completer<http.Response>();
    final api = ApiClient(
      baseUrl: 'https://api.example.com',
      initialToken: _token,
      client: MockClient((_) => answer.future),
    );
    final late = api.get('/api/trips/t1/manifest');
    final check = expectLater(
      late,
      throwsA(isA<ApiException>()
          .having((e) => e.code, 'code', 'SESSION_CHANGED')),
    );
    await AuthService(
      apiClient: api,
      localCache: LocalCache(null, _FakeStore()),
    ).signOut();
    answer.complete(http.Response(
        jsonEncode(<String, dynamic>{'success': true, 'data': _manifest}), 200));
    await check;
  });

  test('passenger lists older than seven days are deleted', () async {
    String at(String time) =>
        jsonEncode(<String, dynamic>{'cachedAt': time, 'data': _manifest});
    SharedPreferences.setMockInitialValues(<String, Object>{
      'safar_cache_manifest_old': at('2026-12-18T00:00:00.000Z'),
      'safar_cache_manifest_new': at('2026-12-25T00:00:00.000Z'),
      'safar_cache_manifest_bad': at('unknown'),
    });
    final cache = LocalCache(null, _FakeStore());
    await cache.purgeOldManifests(now: DateTime.utc(2026, 12, 26));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), <String>{'safar_cache_manifest_new'});
  });

  testWidgets('Profile explains a National ID that is not saved',
      (tester) async {
    useTallWindow(tester);
    for (final lang in <String>['EN', 'AM', 'AO']) {
      await tester.pumpWidget(MaterialApp(
        key: ValueKey(lang),
        home: ProfileScreen(
          driver: DriverModel.fromJson(_user()..remove('nationalId')),
          authService: AuthService(
            apiClient: _api(),
            localCache: LocalCache(null, _FakeStore()),
          ),
          languageController: LanguageController(lang),
          onSignedOut: () {},
        ),
      ));
      await tester.pumpAndSettle();
      expect(
        find.text(AppLocalizations.translate(lang, 'nid_hidden_offline')),
        findsOneWidget,
      );
    }
  });
}
