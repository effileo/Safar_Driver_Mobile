import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/storage/local_cache.dart';
import 'package:safar_driver_mobile/core/theme/app_theme.dart';
import 'package:safar_driver_mobile/features/earnings/screens/checkout_summary_screen.dart';
import 'package:safar_driver_mobile/features/earnings/services/earnings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/sample_data.dart';

void main() {
  testWidgets('shows the total, the 15% tax and what the driver receives',
      (tester) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: CheckoutSummaryScreen(
            initialData: sampleSettlementsResponse(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    void expectIn(Finder parent, String text) => expect(
          find.descendant(of: parent, matching: find.text(text)),
          findsOneWidget,
          reason: text,
        );

    final total = find.byKey(const Key('payout_total_row'));
    final tax = find.byKey(const Key('payout_tax_row'));
    final receive = find.byKey(const Key('payout_receive_amount'));
    expectIn(total, '24,700.00 ETB');
    expectIn(tax, 'Tax (15%)');
    expectIn(tax, '−3,705.00 ETB');
    expectIn(receive, '20,995.00 ETB');
    expect(tester.getTopLeft(total).dy, lessThan(tester.getTopLeft(tax).dy));
    expect(tester.getTopLeft(tax).dy, lessThan(tester.getTopLeft(receive).dy));
    expect(find.text('After 15% tax'), findsOneWidget);
    // The first transfer step is about what passengers paid, before tax.
    expect(find.text('Passengers paid 24,700 ETB'), findsOneWidget);

    await tester.tap(find.byKey(const Key('download_receipt_btn')));
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    for (final text in [
      '24,700.00 ETB',
      'Tax (15%)',
      '−3,705.00 ETB',
      'You receive',
      '20,995.00 ETB',
    ]) {
      expectIn(dialog, text);
    }
  });

  testWidgets('data saved before the tax was sent shows no tax row',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CheckoutSummaryScreen(
            initialData: SettlementsResponse.fromJson({
              'settlements': [
                {'tripId': 't', 'grossFaresEtb': 650, 'netDriverPayoutEtb': 650},
              ],
            }),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('payout_tax_row')), findsNothing);
  });

  test('station_mol_fee_label is removed from all supported languages', () {
    for (final lang in const ['EN', 'AM', 'AO']) {
      expect(
        AppLocalizations.translate(lang, 'station_mol_fee_label'),
        equals('station_mol_fee_label'),
      );
    }
  });

  test('LocalCache ignores and deletes legacy settlements cache key', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'safar_cache_settlements':
          '{"cachedAt":"2026-01-01T00:00:00.000Z","data":{"summary":{"totalNetPayoutEtb":1170},"settlements":[]}}',
    });
    final cache = LocalCache();

    expect(await cache.readSettlementsSnapshot(), isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('safar_cache_settlements'), isFalse);

    await prefs.setString(
      'safar_cache_settlements',
      '{"cachedAt":"2026-01-01T00:00:00.000Z","data":{"summary":{"totalNetPayoutEtb":1170},"settlements":[]}}',
    );
    await cache.saveSettlementsSnapshot(<String, dynamic>{
      'summary': <String, dynamic>{'totalNetPayoutEtb': 1300},
      'settlements': <dynamic>[],
    });
    expect(prefs.containsKey('safar_cache_settlements'), isFalse);
    expect(prefs.containsKey('safar_cache_settlements_v2'), isTrue);

    final saved = await cache.readSettlementsSnapshot();
    expect(saved, isNotNull);
    expect(
      saved!.data['summary'],
      equals(<String, dynamic>{'totalNetPayoutEtb': 1300}),
    );
  });
}
