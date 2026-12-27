import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/network/api_client.dart';
import 'package:safar_driver_mobile/core/storage/local_cache.dart';
import 'package:safar_driver_mobile/features/auth/screens/login_screen.dart';
import 'package:safar_driver_mobile/features/auth/services/auth_service.dart';
import 'package:safar_driver_mobile/features/earnings/screens/earnings_screen.dart';
import 'package:safar_driver_mobile/features/earnings/services/earnings_service.dart';
import 'package:safar_driver_mobile/features/help/screens/help_screen.dart';
import 'package:safar_driver_mobile/features/profile/screens/change_pin_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tall_window.dart';

http.Response _json(Object body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );

Map<String, dynamic> _trip(String id, List<(String, double)> payments) => {
      'tripId': id,
      'origin': 'Addis Ababa',
      'destination': 'Hawassa',
      'stationName': 'Kality',
      'netDriverPayoutEtb': 1300,
      'settledTotalEtb': 0,
      'settlementStatus': 'PARTIAL',
      'payments': [
        for (final (at, amount) in payments)
          {'id': '$id-$at', 'amountEtb': amount, 'paidAt': at},
      ],
    };

void main() {
  // Wednesday 30 December 2026, 10:00 in Ethiopia.
  final now = DateTime.utc(2026, 12, 30, 7);

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('periods start at midnight in Ethiopia, and weeks on Monday', () {
    expect(earningsPeriodStart(EarningsPeriod.today, now), DateTime.utc(2026, 12, 29, 21));
    expect(earningsPeriodStart(EarningsPeriod.week, now), DateTime.utc(2026, 12, 27, 21));
    expect(earningsPeriodStart(EarningsPeriod.month, now), DateTime.utc(2026, 11, 30, 21));
    // A week that began in the previous year.
    expect(
      earningsPeriodStart(EarningsPeriod.week, DateTime.utc(2027, 1, 1, 7)),
      DateTime.utc(2026, 12, 27, 21),
    );
  });

  test('older saved data without a payment list still shows its latest payment', () {
    final trip = TripSettlementModel.fromJson(const {
      'tripId': 't',
      'settlement': {'id': 's', 'settledAmountEtb': 500, 'settledAt': '2026-12-30T06:00:00Z'},
    });
    expect(trip.payments.single.amountEtb, 500);
  });

  Future<void> pumpEarnings(
    WidgetTester tester,
    Future<http.Response> Function(http.Request) handler, {
    LanguageController? lang,
  }) async {
    useTallWindow(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: EarningsScreen(
          key: UniqueKey(),
          earningsService: EarningsService(
            apiClient: ApiClient(client: MockClient(handler)),
            localCache: LocalCache(),
          ),
          languageController: lang ?? LanguageController(),
          clock: () => now,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  String total(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('earnings_total'))).data!;

  testWidgets('adds up every part payment of the chosen period', (tester) async {
    await pumpEarnings(
      tester,
      (_) async => _json({
        'success': true,
        'data': {
          'summary': {'totalOutstandingEtb': 800},
          'settlements': [
            _trip('a', [
              ('2026-12-30T06:00:00Z', 500), // today
              ('2026-12-29T20:59:00Z', 100.5), // 23:59 yesterday in Ethiopia
            ]),
            _trip('b', [
              ('2026-12-02T09:00:00Z', 1000), // this month
              ('2026-11-29T09:00:00Z', 7000), // last month
            ]),
          ],
        },
      }),
    );
    expect(total(tester), '600.50 ETB');
    expect(find.text('800 ETB'), findsOneWidget);

    await tester.tap(find.byKey(const Key('earnings_today')));
    await tester.pumpAndSettle();
    expect(total(tester), '500 ETB');

    await tester.tap(find.byKey(const Key('earnings_month')));
    await tester.pumpAndSettle();
    expect(total(tester), '1,600.50 ETB');
    expect(find.text('+ 1,000 ETB'), findsOneWidget);
  });

  testWidgets('shows an error instead of 0 ETB when nothing could be loaded', (tester) async {
    await pumpEarnings(tester, (_) async => throw http.ClientException('offline'));
    expect(find.byKey(const Key('earnings_error')), findsOneWidget);
    expect(total(tester), '—');
    expect(find.byKey(const Key('earnings_empty')), findsNothing);
  });

  testWidgets('forgot PIN on the login page opens that answer in Help', (tester) async {
    useTallWindow(tester);
    final lang = LanguageController();
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          authService: AuthService(
            apiClient: ApiClient(client: MockClient((_) async => _json({}, 500))),
            localCache: LocalCache(),
          ),
          languageController: lang,
          onAuthenticated: (_) {},
        ),
      ),
    );
    await tester.ensureVisible(find.byKey(const Key('login_forgot_pin_btn')));
    await tester.tap(find.byKey(const Key('login_forgot_pin_btn')));
    await tester.pumpAndSettle();
    expect(find.byType(HelpScreen), findsOneWidget);
    expect(find.text(lang.tr('help_pin_a')), findsOneWidget);
    expect(find.text(lang.tr('help_announce_a')), findsNothing);
    await tester.tap(find.byKey(const Key('help_announce')));
    await tester.pumpAndSettle();
    expect(find.text(lang.tr('help_announce_a')), findsOneWidget);
  });

  testWidgets('change PIN checks the fields, shows server refusals, then closes', (tester) async {
    useTallWindow(tester);
    final sent = <Map<String, dynamic>>[];
    var signedOut = false;
    final lang = LanguageController();
    final api = ApiClient(
      initialToken: 't',
      onUnauthorized: () => signedOut = true,
      client: MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        sent.add(body);
        if (body['currentPin'] != '123456') {
          return _json({
            'success': false,
            'error': {'code': 'WRONG_CURRENT_PIN', 'message': 'x'},
          }, 400);
        }
        return _json({'success': true, 'data': {'changed': true}});
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ChangePinScreen(
                    authService: AuthService(apiClient: api, localCache: LocalCache()),
                    languageController: lang,
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    Future<void> submit(String current, String next, String repeat) async {
      await tester.enterText(find.byKey(const Key('current_pin_field')), current);
      await tester.enterText(find.byKey(const Key('new_pin_field')), next);
      await tester.enterText(find.byKey(const Key('repeat_pin_field')), repeat);
      await tester.tap(find.byKey(const Key('change_pin_save_btn')));
      await tester.pumpAndSettle();
    }

    await submit('123456', '7309', '7309');
    expect(find.text(lang.tr('pin_must_be_six')), findsOneWidget);
    await submit('123456', '730915', '730916');
    expect(find.text(lang.tr('pin_no_match')), findsOneWidget);
    await submit('123456', '123456', '123456');
    expect(find.text(lang.tr('error_pin_unchanged')), findsOneWidget);
    expect(sent, isEmpty);

    await submit('999999', '730915', '730915');
    expect(find.text(lang.tr('error_wrong_current_pin')), findsOneWidget);
    expect(signedOut, isFalse);

    await submit('123456', '730915', '730915');
    expect(sent.last, {'currentPin': '123456', 'newPin': '730915', 'channel': 'Mobile'});
    expect(find.byType(ChangePinScreen), findsNothing);
    expect(find.text(lang.tr('pin_changed')), findsOneWidget);
  });

  testWidgets('the new screens fit a small phone with large text in every language', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = ApiClient(
      client: MockClient((_) async => _json({
            'success': true,
            'data': {
              'summary': {'totalOutstandingEtb': 123456.75},
              'settlements': [
                _trip('a', [('2026-12-30T06:00:00Z', 123456.75)]),
              ],
            },
          })),
    );
    for (final code in ['EN', 'AM', 'AO']) {
      final lang = LanguageController()..setLanguage(code);
      for (final page in <Widget>[
        EarningsScreen(
          earningsService: EarningsService(apiClient: api, localCache: LocalCache()),
          languageController: lang,
          clock: () => now,
        ),
        HelpScreen(languageController: lang, openTopic: HelpTopic.ussd),
        ChangePinScreen(
          authService: AuthService(apiClient: api, localCache: LocalCache()),
          languageController: lang,
        ),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(1.3),
              ),
              child: page,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '${page.runtimeType} $code');
      }
    }
  });
}
