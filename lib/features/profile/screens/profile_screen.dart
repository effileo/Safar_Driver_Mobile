import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/driver_model.dart';
import '../../../shared/widgets/highland.dart';
import '../../../shared/widgets/language_switcher.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../auth/services/auth_service.dart';
import '../../help/screens/help_screen.dart';
import 'change_pin_screen.dart';

/// Driver account details, persistent language switcher, and sign-out screen.
class ProfileScreen extends StatelessWidget {
  final DriverModel driver;
  final AuthService authService;
  final LanguageController languageController;
  final VoidCallback onSignedOut;
  final VoidCallback? onOpenUssdSimulator;
  final VoidCallback? onOpenEarnings;

  const ProfileScreen({
    super.key,
    required this.driver,
    required this.authService,
    required this.languageController,
    required this.onSignedOut,
    this.onOpenUssdSimulator,
    this.onOpenEarnings,
  });

  void _paintNoonSceneForeground(Canvas canvas, Size size) {
    const roadTop = 122.0;
    const roadHeight = 34.0;
    paintHighlandRoad(canvas, size.width, roadTop, height: roadHeight);

    final colWidth = math.min(size.width, 640.0);
    final colLeft = (size.width - colWidth) / 2.0;

    paintAcacia(canvas, Offset(colLeft + 30.0, roadTop), 0.62);

    const busScale = 0.70;
    final busX = colLeft + (colWidth - 200.0 * busScale) * 0.65;
    const wheelsY = roadTop + roadHeight * 0.48;
    const busY = wheelsY - 98.0 * busScale;

    canvas
      ..save()
      ..translate(busX, busY);
    paintMinibusSide(canvas, busScale, luggage: true);
    canvas.restore();
  }

  @override
  Widget build(BuildContext context) {
    final expiryText = DateFormat('yyyy-MM-dd').format(driver.licenseExpiry.toLocal());

    return ListenableBuilder(
      listenable: languageController,
      builder: (context, _) {
        final tr = languageController.tr;
        return Scaffold(
          backgroundColor: AppTheme.canvasBg,
          appBar: HighlandAppBar(
            time: DayTime.noon,
            title: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(tr('profile_title')),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: LanguageSwitcher(
                    currentLang: languageController.lang,
                    onSelected: (lang) {
                      languageController.setLanguage(lang);
                      unawaited(
                        persistLanguageWithFeedback(
                          context: context,
                          authService: authService,
                          languageController: languageController,
                          lang: lang,
                        ),
                      );
                    },
                    trackColor: Colors.white.withValues(alpha: 0.18),
                    borderColor: Colors.white.withValues(alpha: 0.28),
                    selectedBgColor: Colors.white,
                    selectedTextColor: AppTheme.brandTeal,
                    unselectedTextColor: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          body: HighlandPage(
            sceneHeight: 180,
            scene: HighlandScene(
              time: DayTime.noon,
              horizon: 96,
              sun: (size) => Offset(size.width * 0.22, 54),
              sunRadius: 20,
              seed: 40,
              foreground: _paintNoonSceneForeground,
            ),
            children: [
              Center(
                child: Container(
                  width: 84,
                  height: 84,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: AppTheme.surfaceWhite,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    driver.initials,
                    style: const TextStyle(
                      color: AppTheme.brandTeal,
                      fontWeight: FontWeight.w800,
                      fontSize: 26,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                driver.name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                driver.phone,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.brandTeal,
                ),
              ),
              const SizedBox(height: 10),
              Center(
                child: StatusBadge(
                  label: driver.isLicenseValid
                      ? tr('active_status')
                      : tr('expired_status'),
                  tone: driver.isLicenseValid ? StatusTone.success : StatusTone.danger,
                ),
              ),
              const SizedBox(height: 18),
              ClipRRect(
                borderRadius: BorderRadius.circular(7),
                child: const TibebBand(height: 14),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceWhite,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  children: [
                    _InfoRow(
                      icon: Icons.badge_outlined,
                      label: tr('nid_field_label'),
                      value: driver.nationalId.isEmpty
                          ? tr('nid_hidden_offline')
                          : driver.nationalId,
                    ),
                    const Divider(height: 22),
                    _InfoRow(
                      icon: Icons.credit_card_outlined,
                      label: tr('license_field_label'),
                      value: driver.licenseNo,
                    ),
                    const Divider(height: 22),
                    _InfoRow(
                      icon: Icons.event_available_outlined,
                      label: tr('license_expiry_label'),
                      value: expiryText,
                    ),
                    const Divider(height: 22),
                    _InfoRow(
                      icon: Icons.translate_rounded,
                      label: tr('preferred_lang_label'),
                      value: languageController.lang,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Material(
                color: AppTheme.surfaceWhite,
                borderRadius: BorderRadius.circular(22),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    if (onOpenEarnings != null)
                      _LinkRow(
                        key: const Key('profile_earnings_btn'),
                        icon: Icons.payments_outlined,
                        label: tr('earnings_title'),
                        onTap: onOpenEarnings!,
                      ),
                    _LinkRow(
                      key: const Key('profile_change_pin_btn'),
                      icon: Icons.lock_outline,
                      label: tr('change_pin_title'),
                      onTap: () => AppRouter.push<void>(
                        context,
                        ChangePinScreen(
                          authService: authService,
                          languageController: languageController,
                        ),
                        routeName: AppRoutes.changePin,
                      ),
                    ),
                    _LinkRow(
                      key: const Key('profile_help_btn'),
                      icon: Icons.help_outline,
                      label: tr('help_title'),
                      onTap: () => AppRouter.push<void>(
                        context,
                        HelpScreen(languageController: languageController),
                        routeName: AppRoutes.help,
                      ),
                    ),
                  ],
                ),
              ),
              if (onOpenUssdSimulator != null) ...[
                const SizedBox(height: 16),
                PrimaryButton(
                  label: tr('launch_ussd_btn'),
                  variant: PrimaryButtonVariant.outlined,
                  icon: Icons.dialpad_outlined,
                  onPressed: onOpenUssdSimulator,
                ),
              ],
              const SizedBox(height: 14),
              PrimaryButton(
                key: const Key('profile_sign_out_btn'),
                label: tr('sign_out'),
                variant: PrimaryButtonVariant.danger,
                icon: Icons.logout,
                onPressed: () async {
                  await authService.signOut();
                  if (context.mounted) {
                    Navigator.of(context).pop();
                    onSignedOut();
                  }
                },
              ),
              const SafeArea(top: false, child: SizedBox.shrink()),
            ],
          ),
        );
      },
    );
  }
}

class _LinkRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _LinkRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => ListTile(
        leading: Icon(icon, color: AppTheme.brandTeal),
        title: Text(
          label,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        trailing: const Icon(Icons.chevron_right, color: AppTheme.textMuted),
        onTap: onTap,
      );
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Row(
            children: [
              Icon(icon, size: 16, color: AppTheme.brandTeal),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
