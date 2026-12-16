import 'dart:async';

import 'package:flutter/material.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/language_switcher.dart';
import '../../../shared/widgets/primary_button.dart';
import '../services/auth_service.dart';

/// Driver Sign-In & 15-Minute Security Lockout screen (Figma Driver / 01 & 02).
class LoginScreen extends StatefulWidget {
  final AuthService authService;
  final LanguageController languageController;
  final ValueChanged<AuthSessionResult> onAuthenticated;
  final VoidCallback onOpenUssdSimulator;

  const LoginScreen({
    super.key,
    required this.authService,
    required this.languageController,
    required this.onAuthenticated,
    required this.onOpenUssdSimulator,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneController = TextEditingController(text: '+251911482910');
  final _pinController = TextEditingController();

  bool _keepShiftActive = true;
  bool _obscurePin = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  Timer? _lockTimer;
  int _lockRemainingSeconds = 0;

  bool get _isLocked => _lockRemainingSeconds > 0;

  @override
  void dispose() {
    _lockTimer?.cancel();
    _phoneController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  void _startLockCountdown(int seconds) {
    _lockTimer?.cancel();
    setState(() {
      _lockRemainingSeconds = seconds > 0 ? seconds : 900;
      _errorMessage = null;
    });
    _lockTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_lockRemainingSeconds <= 1) {
        timer.cancel();
        setState(() {
          _lockRemainingSeconds = 0;
        });
      } else {
        setState(() {
          _lockRemainingSeconds -= 1;
        });
      }
    });
  }

  String _formatCountdown(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  Future<void> _submitLogin() async {
    if (_isLocked || _isSubmitting) return;

    final phone = _phoneController.text.trim();
    final pin = _pinController.text;
    if (phone.isEmpty || pin.isEmpty) {
      setState(() {
        _errorMessage = 'Enter your registered phone number and driver PIN.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final result = await widget.authService.login(
        phone: phone,
        password: pin,
        keepShiftActive: _keepShiftActive,
      );
      if (!mounted) return;
      widget.languageController.setLanguage(result.driver.preferredLang);
      widget.onAuthenticated(result);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isAccountLocked) {
        final seconds = e.remainingLockSeconds ??
            (e.lockedUntil != null
                ? e.lockedUntil!.difference(DateTime.now()).inSeconds
                : 900);
        _startLockCountdown(seconds);
      } else {
        setState(() {
          _errorMessage = e.message;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  void _showOperatorHelpDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mercato Station Operator Desk'),
        content: const Text(
          'Drivers cannot self-register or reset locks directly. Present your National ID (FAN/NID) and driving license to your Station Operator to unlock or reset your PIN.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.languageController,
      builder: (context, _) {
        final tr = widget.languageController.tr;

        return Scaffold(
          backgroundColor: AppTheme.canvasBg,
          body: SafeArea(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeroHeader(tr),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_isLocked) ...[
                          _buildLockoutCard(tr),
                          const SizedBox(height: 16),
                        ] else if (_errorMessage != null) ...[
                          _buildErrorBanner(_errorMessage!),
                          const SizedBox(height: 14),
                        ],
                        Text(
                          tr('phone_label'),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          key: const Key('login_phone_field'),
                          controller: _phoneController,
                          enabled: !_isLocked && !_isSubmitting,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.phone_outlined, size: 20),
                            hintText: '+251 911 482 910',
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          tr('pin_label'),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          key: const Key('login_pin_field'),
                          controller: _pinController,
                          enabled: !_isLocked && !_isSubmitting,
                          obscureText: _obscurePin,
                          decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.lock_outline, size: 20),
                            hintText: _isLocked ? tr('disabled_cooldown') : tr('pin_hint'),
                            fillColor: _isLocked ? AppTheme.dangerBg.withValues(alpha: 0.35) : null,
                            suffixIcon: _isLocked
                                ? null
                                : IconButton(
                                    onPressed: () => setState(() => _obscurePin = !_obscurePin),
                                    icon: Icon(
                                      _obscurePin
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                      size: 20,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (!_isLocked)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: Checkbox(
                                      value: _keepShiftActive,
                                      activeColor: AppTheme.primaryTeal,
                                      onChanged: (v) =>
                                          setState(() => _keepShiftActive = v ?? true),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    tr('keep_shift'),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              TextButton(
                                onPressed: _showOperatorHelpDialog,
                                child: Text(
                                  tr('reset_operator'),
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.primaryTeal,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        const SizedBox(height: 14),
                        PrimaryButton(
                          key: const Key('login_submit_button'),
                          label: _isLocked
                              ? 'Sign In Locked (${_formatCountdown(_lockRemainingSeconds)})'
                              : tr('sign_in_btn'),
                          isLoading: _isSubmitting,
                          icon: _isLocked ? Icons.lock_clock_outlined : Icons.arrow_forward,
                          onPressed: _isLocked ? null : _submitLogin,
                        ),
                        const SizedBox(height: 12),
                        if (_isLocked) ...[
                          PrimaryButton(
                            label: tr('contact_operator'),
                            variant: PrimaryButtonVariant.outlined,
                            onPressed: _showOperatorHelpDialog,
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Lockout event recorded in audit trail (FR-13).',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                          ),
                        ] else ...[
                          _buildNidNoticeCard(tr),
                          const SizedBox(height: 14),
                          Center(
                            child: TextButton(
                              key: const Key('login_ussd_button'),
                              onPressed: widget.onOpenUssdSimulator,
                              child: Text(
                                '${tr('offline_dial_link')} →',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.primaryTeal,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeroHeader(String Function(String) tr) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.heroDarkTeal, AppTheme.primaryTeal, AppTheme.heroTealAccent],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.directions_bus_filled, color: Colors.white, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    tr('app_title'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
              LanguageSwitcher(
                currentLang: widget.languageController.lang,
                onSelected: (lang) {
                  widget.languageController.setLanguage(lang);
                  unawaited(widget.authService.updateLanguage(lang));
                },
              ),
            ],
          ),
          const SizedBox(height: 22),
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
            ),
            child: Icon(
              _isLocked ? Icons.lock_outline : Icons.directions_bus_outlined,
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _isLocked ? tr('driver_sign_in') : tr('welcome_driver'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _isLocked ? tr('temp_lock_title') : tr('mol_subtitle'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLockoutCard(String Function(String) tr) {
    return Container(
      key: const Key('login_lockout_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.dangerBg.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                tr('account_locked_title'),
                style: const TextStyle(
                  color: AppTheme.dangerFg,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0xFFFCA5A5)),
                ),
                child: Text(
                  '${_formatCountdown(_lockRemainingSeconds)} left',
                  style: const TextStyle(
                    color: AppTheme.dangerFg,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '5 consecutive failed PIN attempts for ${_phoneController.text.trim()}. Wait for cooldown or verify NID at Mercato desk.',
            style: const TextStyle(
              color: AppTheme.dangerFg,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.dangerBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppTheme.dangerFg, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppTheme.dangerFg,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNidNoticeCard(String Function(String) tr) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.mintSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.mintBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.verified_user_outlined, color: AppTheme.primaryTeal, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('nid_notice_title'),
                  style: const TextStyle(
                    color: AppTheme.primaryTeal,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  tr('nid_notice_body'),
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
