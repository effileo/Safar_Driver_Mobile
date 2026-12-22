import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

enum PrimaryButtonVariant { primary, amber, outlined, danger }

/// Full-width tactile button matching the Safar Driver Figma UI.
class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;
  final PrimaryButtonVariant variant;
  final double height;
  final Color? backgroundColor;
  final Color? foregroundColor;

  const PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.icon,
    this.variant = PrimaryButtonVariant.primary,
    this.height = 50,
    this.backgroundColor,
    this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveOnPressed = isLoading ? null : onPressed;

    if (variant == PrimaryButtonVariant.outlined) {
      final fg = foregroundColor ?? AppTheme.textPrimary;
      return OutlinedButton(
        onPressed: effectiveOnPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: Size(double.infinity, height),
          foregroundColor: fg,
          backgroundColor: AppTheme.surfaceWhite,
          side: BorderSide(color: backgroundColor ?? AppTheme.borderSlate),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: _buildChild(fg),
      );
    }

    final Color bg;
    final Color defaultFg;
    if (backgroundColor != null) {
      bg = backgroundColor!;
      defaultFg = AppTheme.onAccent;
    } else {
      switch (variant) {
        case PrimaryButtonVariant.amber:
          bg = AppTheme.accentAmber;
          defaultFg = Colors.black;
        case PrimaryButtonVariant.danger:
          bg = AppTheme.dangerSolid;
          defaultFg = Colors.white;
        case PrimaryButtonVariant.primary:
        case PrimaryButtonVariant.outlined:
          bg = AppTheme.accentLime;
          defaultFg = AppTheme.onAccent;
      }
    }
    final fg = foregroundColor ?? defaultFg;

    return ElevatedButton(
      onPressed: effectiveOnPressed,
      style: ElevatedButton.styleFrom(
        minimumSize: Size(double.infinity, height),
        backgroundColor: bg,
        disabledBackgroundColor: AppTheme.elevatedSurface,
        disabledForegroundColor: AppTheme.textSubtle,
        foregroundColor: fg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: _buildChild(effectiveOnPressed == null ? AppTheme.textSubtle : fg),
    );
  }

  Widget _buildChild(Color contentColor) {
    if (isLoading) {
      return SizedBox(
        height: 20,
        width: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2.2,
          valueColor: AlwaysStoppedAnimation<Color>(contentColor),
        ),
      );
    }

    if (icon == null) {
      return Text(label, maxLines: 1, overflow: TextOverflow.ellipsis);
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 18, color: contentColor),
        const SizedBox(width: 8),
        Flexible(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}
