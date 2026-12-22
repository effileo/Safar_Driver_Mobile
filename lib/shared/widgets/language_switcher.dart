import 'package:flutter/material.dart';
import '../../core/config/app_config.dart';

/// Compact EN | AM | AO segmented pill matching the Safar Driver Figma topbar.
class LanguageSwitcher extends StatelessWidget {
  final String currentLang;
  final ValueChanged<String> onSelected;
  final Color? trackColor;
  final Color? borderColor;
  final Color? selectedBgColor;
  final Color? selectedTextColor;
  final Color? unselectedTextColor;

  const LanguageSwitcher({
    super.key,
    required this.currentLang,
    required this.onSelected,
    this.trackColor,
    this.borderColor,
    this.selectedBgColor,
    this.selectedTextColor,
    this.unselectedTextColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: trackColor ?? const Color(0xFF141416),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: borderColor ?? const Color(0xFF2C2C32),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: AppConfig.supportedLanguages.map((lang) {
          final isSelected = lang == currentLang;
          return GestureDetector(
            onTap: () => onSelected(lang),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: isSelected
                    ? (selectedBgColor ?? const Color(0xFFA8F002))
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                lang,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: isSelected
                      ? (selectedTextColor ?? Colors.black)
                      : (unselectedTextColor ?? Colors.white),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
