import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/storage/local_cache.dart';
import 'package:safar_driver_mobile/core/theme/app_theme.dart';
import 'package:safar_driver_mobile/features/earnings/screens/checkout_summary_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/sample_data.dart';

void main() {
  testWidgets(
    'ledger and receipt show no fee row and payout equals gross',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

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

      final feePattern = RegExp(r'station\s*&\s*mol|fee|10%', caseSensitive: false);

      // Ledger card and hero card: no fee row, payout equals gross, handover equals walk-in cash.
      expect(find.textContaining(feePattern), findsNothing);
      expect(find.text('-2,470.00 ETB'), findsNothing);
      expect(find.text('22,230.00 ETB'), findsNothing);
      expect(find.text('2,730.00 ETB'), findsNothing);
      // Scene, hero card and ledger.
      expect(find.text('24,700.00 ETB'), findsNWidgets(3));
      expect(find.text('5,200.00 ETB'), findsNWidgets(2));

      // Open receipt summary dialog.
      await tester.tap(find.byKey(const Key('download_receipt_btn')));
      await tester.pumpAndSettle();

      final dialog = find.byType(AlertDialog);
      expect(dialog, findsOneWidget);
      expect(
        find.descendant(of: dialog, matching: find.textContaining(feePattern)),
        findsNothing,
      );
      expect(
        find.descendant(of: dialog, matching: find.text('-2,470.00 ETB')),
        findsNothing,
      );
      expect(
        find.descendant(of: dialog, matching: find.text('22,230.00 ETB')),
        findsNothing,
      );
      expect(
        find.descendant(of: dialog, matching: find.text('2,730.00 ETB')),
        findsNothing,
      );
      expect(
        find.descendant(of: dialog, matching: find.text('24,700.00 ETB')),
        findsNWidgets(2),
      );
      expect(
        find.descendant(of: dialog, matching: find.text('5,200.00 ETB')),
        findsOneWidget,
      );
    },
  );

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
