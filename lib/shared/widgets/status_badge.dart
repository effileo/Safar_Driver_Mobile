import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

enum StatusTone { success, info, warning, danger, neutral }

/// Semantic status pill aligned with Safar Driver Figma badges.
class StatusBadge extends StatelessWidget {
  final String label;
  final StatusTone tone;
  final bool showDot;

  const StatusBadge({
    super.key,
    required this.label,
    this.tone = StatusTone.neutral,
    this.showDot = true,
  });

  factory StatusBadge.fromStatus(String status, {Key? key, bool showDot = true}) {
    final normalized = status.trim().toLowerCase();
    final StatusTone tone;
    if (normalized.contains('approv') ||
        normalized.contains('verif') ||
        normalized.contains('ready') ||
        normalized.contains('paid') ||
        normalized.contains('settl') ||
        normalized.contains('boarded') ||
        normalized.contains('active') ||
        normalized.contains('passed')) {
      tone = StatusTone.success;
    } else if (normalized.contains('delay') ||
        normalized.contains('lock') ||
        normalized.contains('pending')) {
      tone = StatusTone.warning;
    } else if (normalized.contains('flag') ||
        normalized.contains('reject') ||
        normalized.contains('cancel') ||
        normalized.contains('expir') ||
        normalized.contains('block') ||
        normalized.contains('fail')) {
      tone = StatusTone.danger;
    } else if (normalized.contains('announc') ||
        normalized.contains('board') ||
        normalized.contains('depart') ||
        normalized.contains('arriv')) {
      tone = StatusTone.info;
    } else {
      tone = StatusTone.neutral;
    }
    return StatusBadge(key: key, label: status, tone: tone, showDot: showDot);
  }

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (tone) {
      StatusTone.success => (AppTheme.successBg, AppTheme.successFg),
      StatusTone.info => (AppTheme.infoBg, AppTheme.infoFg),
      StatusTone.warning => (AppTheme.warningBg, AppTheme.warningFg),
      StatusTone.danger => (AppTheme.dangerBg, AppTheme.dangerFg),
      StatusTone.neutral => (AppTheme.elevatedSurface, AppTheme.textSecondary),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
