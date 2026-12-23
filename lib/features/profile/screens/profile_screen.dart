import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/driver_model.dart';
import '../../../shared/widgets/language_switcher.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../auth/services/auth_service.dart';

/// Driver account details, persistent language switcher, and sign-out screen.
class ProfileScreen extends StatelessWidget {
  final DriverModel driver;
  final AuthService authService;
  final LanguageController languageController;
  final VoidCallback onSignedOut;
  final VoidCallback? onOpenUssdSimulator;

  const ProfileScreen({
    super.key,
    required this.driver,
    required this.authService,
    required this.languageController,
    required this.onSignedOut,
    this.onOpenUssdSimulator,
  });

  @override
  Widget build(BuildContext context) {
    final expiryText = DateFormat('yyyy-MM-dd').format(driver.licenseExpiry.toLocal());

    return ListenableBuilder(
      listenable: languageController,
      builder: (context, _) {
        final tr = languageController.tr;
        return Scaffold(
          appBar: AppBar(
            title: Text(tr('profile_title')),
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
                  ),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: AppTheme.mintSurface,
                        child: Text(
                          driver.initials,
                          style: const TextStyle(
                            color: AppTheme.primaryTeal,
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              driver.name,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              driver.phone,
                              style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      StatusBadge(
                        label: driver.isLicenseValid
                            ? tr('active_status')
                            : tr('expired_status'),
                        tone: driver.isLicenseValid ? StatusTone.success : StatusTone.danger,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _InfoRow(
                        icon: Icons.badge_outlined,
                        label: tr('nid_field_label'),
                        value: driver.nationalId,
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
              ),
              if (onOpenUssdSimulator != null) ...[
                const SizedBox(height: 14),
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
            ],
          ),
        );
      },
    );
  }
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
        Row(
          children: [
            Icon(icon, size: 16, color: AppTheme.accentLime),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
          ],
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }
}
