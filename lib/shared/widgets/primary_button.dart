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

  const PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.icon,
    this.variant = PrimaryButtonVariant.primary,
    this.height = 50,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveOnPressed = isLoading ? null : onPressed;

    if (variant == PrimaryButtonVariant.outlined) {
      return OutlinedButton(
        onPressed: effectiveOnPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: Size(double.infinity, height),
          foregroundColor: AppTheme.primaryTeal,
          side: const BorderSide(color: AppTheme.borderSlate),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: _buildChild(AppTheme.primaryTeal),
      );
    }

    final Color bg;
    switch (variant) {
      case PrimaryButtonVariant.amber:
        bg = AppTheme.accentAmber;
      case PrimaryButtonVariant.danger:
        bg = AppTheme.dangerFg;
      case PrimaryButtonVariant.primary:
      case PrimaryButtonVariant.outlined:
        bg = AppTheme.primaryTeal;
    }

    return ElevatedButton(
      onPressed: effectiveOnPressed,
      style: ElevatedButton.styleFrom(
        minimumSize: Size(double.infinity, height),
        backgroundColor: bg,
        disabledBackgroundColor: AppTheme.borderSlate,
        disabledForegroundColor: AppTheme.textMuted,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: _buildChild(effectiveOnPressed == null ? AppTheme.textMuted : Colors.white),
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
