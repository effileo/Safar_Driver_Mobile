import 'package:flutter/material.dart';
import '../../core/config/app_config.dart';

/// Compact EN | AM | AO segmented pill matching the Safar Driver Figma topbar.
class LanguageSwitcher extends StatelessWidget {
  final String currentLang;
  final ValueChanged<String> onSelected;

  const LanguageSwitcher({
    super.key,
    required this.currentLang,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(999),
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
                color: isSelected ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                lang,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: isSelected ? const Color(0xFF0F5C53) : Colors.white,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
