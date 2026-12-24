import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_driver_mobile/core/config/app_config.dart';
import 'package:safar_driver_mobile/core/l10n/app_localizations.dart';
import 'package:safar_driver_mobile/core/theme/app_theme.dart';
import 'package:safar_driver_mobile/features/auth/screens/welcome_landing_screen.dart';
import 'package:safar_driver_mobile/features/auth/widgets/dawn_drive.dart';
import 'package:safar_driver_mobile/shared/widgets/language_switcher.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _loadBrandFonts() async {
  const families = {
    'Outfit': [
      'Outfit-Light',
      'Outfit-Regular',
      'Outfit-Medium',
      'Outfit-SemiBold',
    ],
    'Roboto': ['Roboto-Regular', 'Roboto-Medium', 'Roboto-Bold'],
    'NotoSansEthiopic': ['NotoSansEthiopic-Regular', 'NotoSansEthiopic-Bold'],
    'SafarSymbols': ['SafarSymbols'],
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

void main() {
  setUpAll(_loadBrandFonts);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
    'landing page renders without exceptions across phone, tablet, and desktop sizes in EN, AM, AO',
    (tester) async {
      const sizes = <Size>[
        Size(360, 640),
        Size(360, 800),
        Size(420, 900),
        Size(800, 600),
        Size(1280, 800),
      ];

      addTearDown(tester.view.reset);

      for (final size in sizes) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        for (final lang in AppConfig.supportedLanguages) {
          final ctrl = LanguageController(lang);
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light,
              home: WelcomeLandingScreen(
                key: ValueKey('${size.width}x${size.height}_$lang'),
                languageController: ctrl,
                onGetStarted: () {},
                enableAutoPlay: false,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            tester.takeException(),
            isNull,
            reason: 'Unexpected exception for $lang at $size',
          );
          expect(find.byKey(const Key('landing_hero_map')), findsOneWidget);
          expect(
            find.byKey(const Key('landing_get_started_btn')),
            findsOneWidget,
          );
          expect(
            find.text(ctrl.tr('landing_slide_1_title')),
            findsOneWidget,
          );
          expect(
            find.text(ctrl.tr('landing_slide_1_body')),
            findsOneWidget,
          );

          await tester.pumpWidget(const SizedBox());
        }
      }
    },
  );

  testWidgets(
    'bus animates when enableAutoPlay is true and pumpAndSettle finishes when false',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: WelcomeLandingScreen(
            languageController: LanguageController(),
            onGetStarted: () {},
            enableAutoPlay: true,
          ),
        ),
      );
      await tester.pump();

      final animatingDrive = tester.state<DawnDriveState>(
        find.byKey(const Key('landing_hero_map')),
      );
      final initialProgress = animatingDrive.busProgress;
      expect(initialProgress, closeTo(0.0, 0.01));

      await tester.pump(const Duration(milliseconds: 800));
      final movedProgress = animatingDrive.busProgress;
      expect(movedProgress, greaterThan(initialProgress + 0.5));

      await tester.pump(const Duration(milliseconds: 900));
      expect(animatingDrive.busProgress, closeTo(1.0, 0.0001));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: WelcomeLandingScreen(
            key: const ValueKey('static'),
            languageController: LanguageController(),
            onGetStarted: () {},
            enableAutoPlay: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final staticDrive = tester.state<DawnDriveState>(
        find.byKey(const Key('landing_hero_map')),
      );
      expect(staticDrive.busProgress, closeTo(1.0, 0.0001));
    },
  );

  testWidgets('SafarLogo and map provide localized semantics in EN, AM, AO',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      for (final lang in AppConfig.supportedLanguages) {
        final ctrl = LanguageController(lang);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: WelcomeLandingScreen(
              key: ValueKey('semantics_$lang'),
              languageController: ctrl,
              onGetStarted: () {},
              enableAutoPlay: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.bySemanticsLabel(ctrl.tr('app_title')),
          findsOneWidget,
          reason: 'Missing logo semantics for $lang',
        );
        expect(
          find.bySemanticsLabel(ctrl.tr('landing_map_label')),
          findsOneWidget,
          reason: 'Missing map semantics for $lang',
        );

        await tester.pumpWidget(const SizedBox());
      }
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('language switcher keeps its height inside an app bar', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          appBar: AppBar(
            actions: [
              Center(child: LanguageSwitcher(currentLang: 'EN', onSelected: (_) {})),
            ],
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(LanguageSwitcher)).height, lessThan(42));
  });
}
