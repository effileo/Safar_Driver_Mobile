import 'package:flutter/material.dart';

/// Design tokens and Material theme aligned with the Safar Driver light teal UI (#F5FAF8 + #0F5C53).
class AppTheme {
  AppTheme._();

  // Brand & structural tokens
  static const Color brandTeal = Color(0xFF0F5C53);
  static const Color onAccent = Colors.white;
  static const Color primaryTeal = brandTeal;
  static const Color heroDarkTeal = Color(0xFF0B3D37);
  static const Color heroTealAccent = Color(0xFFCFE7E0);
  static const Color accentAmber = Color(0xFFF2A531);
  static const Color canvasBg = Color(0xFFFBF6EC);
  static const Color sand = Color(0xFFEFE6D3);
  static const Color sandLine = Color(0xFFD8CDB6);
  static const Color coral = Color(0xFFD9583B);
  /// Coral dark enough for small text on cream or white.
  static const Color coralText = Color(0xFFAF3E24);
  /// Small text on amber.
  static const Color onAmber = Color(0xFF4F3104);
  /// Warm highlight for text over a dark sky.
  static const Color sunText = Color(0xFFFFDFA3);
  static const Color surfaceWhite = Colors.white;
  static const Color elevatedSurface = Color(0xFFEAF4F1);
  static const Color mintSurface = Color(0xFFE6F3EF);
  static const Color mintBorder = Color(0xFFA9D3C8);
  static const Color borderSlate = Color(0xFFD5E6E1);
  static const Color mist = Color(0xFFE6F3EF);
  static const Color pale = Color(0xFFCFE7E0);

  // Typography tokens
  static const Color textPrimary = Color(0xFF0F2E2A);
  static const Color textSecondary = Color(0xFF2C4D47);
  static const Color textMuted = Color(0xFF4B6963);
  static const Color textSubtle = Color(0xFF5F7A74);

  // Semantic status tokens (calibrated for light #F5FAF8 / #FFFFFF surfaces)
  static const Color successBg = Color(0xFFDDF1E8);
  static const Color successFg = Color(0xFF0B6B40);
  static const Color infoBg = Color(0xFFE1EDF7);
  static const Color infoFg = Color(0xFF1D5B91);
  static const Color warningBg = Color(0xFFFDF0D5);
  static const Color warningFg = Color(0xFF7F4F00);
  static const Color dangerBg = Color(0xFFFCE8E6);
  static const Color dangerFg = Color(0xFFB3261E);
  static const Color dangerSolid = Color(0xFFB3261E);
  static const Color dangerBorder = Color(0xFFEFB8B3);
  static const Color warningBorder = Color(0xFFEBCB8B);

  /// Bundled fonts, so that Amharic and symbols show without internet access.
  static const String fontFamily = 'Outfit';
  static const List<String> fontFamilyFallback = <String>['Roboto', 'NotoSansEthiopic', 'SafarSymbols'];

  static ThemeData get light => ThemeData(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: const ColorScheme.light(
          primary: brandTeal,
          onPrimary: onAccent,
          secondary: accentAmber,
          onSecondary: Color(0xFF2A1A00),
          surface: surfaceWhite,
          onSurface: textPrimary,
          error: dangerFg,
          onError: Colors.white,
        ),
        scaffoldBackgroundColor: canvasBg,
        canvasColor: elevatedSurface,
        appBarTheme: const AppBarTheme(
          backgroundColor: canvasBg,
          foregroundColor: textPrimary,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
            color: textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
          ),
        ),
        cardTheme: CardThemeData(
          color: surfaceWhite,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: borderSlate),
          ),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: surfaceWhite,
          surfaceTintColor: Colors.transparent,
          titleTextStyle: const TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
            color: textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
          contentTextStyle: const TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
            color: textSecondary,
            fontSize: 14,
            height: 1.45,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: const BorderSide(color: borderSlate),
          ),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: surfaceWhite,
          modalBackgroundColor: surfaceWhite,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: heroDarkTeal,
          contentTextStyle: const TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        chipTheme: ChipThemeData(
          backgroundColor: surfaceWhite,
          selectedColor: brandTeal,
          secondarySelectedColor: brandTeal,
          disabledColor: elevatedSurface,
          side: const BorderSide(color: borderSlate),
          checkmarkColor: onAccent,
          labelStyle: const TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
            color: textPrimary,
            fontWeight: FontWeight.w500,
            fontSize: 12,
          ),
          secondaryLabelStyle: const TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
            color: onAccent,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: elevatedSurface,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          hintStyle: const TextStyle(fontFamily: fontFamily, fontFamilyFallback: fontFamilyFallback, color: textSubtle, fontSize: 14),
          labelStyle: const TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
            color: textMuted,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: borderSlate),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: borderSlate),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: brandTeal, width: 1.6),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: dangerFg),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(double.infinity, 50),
            backgroundColor: brandTeal,
            foregroundColor: onAccent,
            elevation: 0,
            textStyle: const TextStyle(fontFamily: fontFamily, fontFamilyFallback: fontFamilyFallback, fontSize: 16, fontWeight: FontWeight.w700),
            shape: const StadiumBorder(),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(double.infinity, 48),
            foregroundColor: textPrimary,
            backgroundColor: surfaceWhite,
            side: const BorderSide(color: borderSlate),
            textStyle: const TextStyle(fontFamily: fontFamily, fontFamilyFallback: fontFamilyFallback, fontSize: 14, fontWeight: FontWeight.w600),
            shape: const StadiumBorder(),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: brandTeal,
            textStyle: const TextStyle(fontFamily: fontFamily, fontFamilyFallback: fontFamilyFallback, fontWeight: FontWeight.w600),
          ),
        ),
        progressIndicatorTheme: const ProgressIndicatorThemeData(
          color: brandTeal,
          linearTrackColor: borderSlate,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: surfaceWhite,
          surfaceTintColor: Colors.transparent,
          indicatorColor: brandTeal,
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return TextStyle(
              fontFamily: fontFamily,
              fontFamilyFallback: fontFamilyFallback,
              fontSize: 12,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? brandTeal : textMuted,
            );
          }),
          iconTheme: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return IconThemeData(
              color: selected ? Colors.white : textMuted,
              size: 22,
            );
          }),
        ),
        dividerTheme: const DividerThemeData(
          color: borderSlate,
          thickness: 1,
          space: 1,
        ),
      );
}
