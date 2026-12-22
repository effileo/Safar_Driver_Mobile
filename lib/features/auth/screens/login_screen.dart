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
  final VoidCallback? onBackToLanding;

  const LoginScreen({
    super.key,
    required this.authService,
    required this.languageController,
    required this.onAuthenticated,
    required this.onOpenUssdSimulator,
    this.onBackToLanding,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const Color _lime = Color(0xFFA8F002);
  static const Color _surfaceDark = Color(0xFF141416);
  static const Color _elevatedDark = Color(0xFF1E1E22);
  static const Color _borderDark = Color(0xFF2C2C32);
  static const Color _mutedLight = Color(0xFFA1A1AA);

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
        _errorMessage = widget.languageController.tr('login_empty_fields');
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final chosenLang = widget.languageController.lang;
    final preserveChosenLang = widget.languageController.hasUserSelected;

    try {
      final result = await widget.authService.login(
        phone: phone,
        password: pin,
        keepShiftActive: _keepShiftActive,
      );
      if (!mounted) return;
      if (preserveChosenLang && chosenLang != result.driver.preferredLang) {
        unawaited(widget.authService.updateLanguage(chosenLang));
      } else {
        widget.languageController.setLanguage(
          result.driver.preferredLang,
          userSelected: false,
        );
      }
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
    final tr = widget.languageController.tr;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('operator_desk_title')),
        content: Text(tr('operator_desk_body')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(tr('close_btn')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;

    return ListenableBuilder(
      listenable: widget.languageController,
      builder: (context, _) {
        final tr = widget.languageController.tr;

        return Scaffold(
          backgroundColor: Colors.black,
          body: SingleChildScrollView(
            child: Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 276 + topInset,
                  child: ClipRRect(
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(32),
                      bottomRight: Radius.circular(32),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.asset(
                          'assets/images/safar_minibus_lime_hero.jpg',
                          fit: BoxFit.cover,
                          alignment: const Alignment(0, -0.05),
                          errorBuilder: (_, _, _) => const ColoredBox(color: Colors.black),
                        ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: const [0.0, 0.48, 1.0],
                              colors: [
                                Colors.black.withValues(alpha: 0.65),
                                Colors.black.withValues(alpha: 0.48),
                                Colors.black.withValues(alpha: 0.94),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SafeArea(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildHeroHeader(tr),
                            const SizedBox(height: 22),
                            _buildAuthCard(tr),
                            const SizedBox(height: 16),
                            if (_isLocked) ...[
                              PrimaryButton(
                                label: tr('contact_operator'),
                                variant: PrimaryButtonVariant.outlined,
                                backgroundColor: _borderDark,
                                foregroundColor: _lime,
                                onPressed: _showOperatorHelpDialog,
                              ),
                              const SizedBox(height: 14),
                              Text(
                                tr('lockout_audit_note'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 12, color: _mutedLight),
                              ),
                            ] else ...[
                              _buildNidNoticeCard(tr),
                              const SizedBox(height: 12),
                              _buildUssdLauncherCard(tr),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAuthCard(String Function(String) tr) {
    final fieldFill = _isLocked
        ? AppTheme.dangerFg.withValues(alpha: 0.16)
        : _elevatedDark;

    InputDecoration darkLimeInputDecoration({
      required IconData icon,
      required String hintText,
      Widget? suffixIcon,
    }) {
      return InputDecoration(
        filled: true,
        fillColor: fieldFill,
        prefixIcon: Icon(icon, size: 20, color: _mutedLight),
        hintText: hintText,
        hintStyle: const TextStyle(color: _mutedLight, fontSize: 14),
        suffixIcon: suffixIcon,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _borderDark),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _borderDark),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _borderDark),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _lime, width: 1.6),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
      decoration: BoxDecoration(
        color: _surfaceDark,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderDark),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_isLocked) ...[
            _buildLockoutCard(tr),
            const SizedBox(height: 16),
          ] else if (_errorMessage != null) ...[
            _buildErrorBanner(_errorMessage!),
            const SizedBox(height: 16),
          ],
          Text(
            tr('phone_label'),
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.15,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('login_phone_field'),
            controller: _phoneController,
            enabled: !_isLocked && !_isSubmitting,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
            decoration: darkLimeInputDecoration(
              icon: Icons.phone_outlined,
              hintText: '+251 911 482 910',
            ),
          ),
          const SizedBox(height: 16),
          Text(
            tr('pin_label'),
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.15,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('login_pin_field'),
            controller: _pinController,
            enabled: !_isLocked && !_isSubmitting,
            obscureText: _obscurePin,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submitLogin(),
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.5,
              color: Colors.white,
            ),
            decoration: darkLimeInputDecoration(
              icon: Icons.lock_outline,
              hintText: _isLocked ? tr('disabled_cooldown') : tr('pin_hint'),
              suffixIcon: _isLocked
                  ? null
                  : IconButton(
                      onPressed: () => setState(() => _obscurePin = !_obscurePin),
                      icon: Icon(
                        _obscurePin
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                        color: _mutedLight,
                      ),
                    ),
            ),
          ),
          if (!_isLocked) ...[
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 2,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => setState(() => _keepShiftActive = !_keepShiftActive),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 22,
                          height: 22,
                          child: Checkbox(
                            value: _keepShiftActive,
                            activeColor: _lime,
                            checkColor: Colors.black,
                            side: const BorderSide(color: _mutedLight, width: 1.5),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(5),
                            ),
                            onChanged: (v) =>
                                setState(() => _keepShiftActive = v ?? true),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          tr('keep_shift'),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: _mutedLight,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  onPressed: _showOperatorHelpDialog,
                  child: Text(
                    tr('reset_operator'),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _lime,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          PrimaryButton(
            key: const Key('login_submit_button'),
            height: 52,
            backgroundColor: _lime,
            foregroundColor: Colors.black,
            label: _isLocked
                ? '${tr('sign_in_locked_prefix')} (${_formatCountdown(_lockRemainingSeconds)})'
                : tr('sign_in_btn'),
            isLoading: _isSubmitting,
            icon: _isLocked ? Icons.lock_clock_outlined : Icons.arrow_forward,
            onPressed: _isLocked ? null : _submitLogin,
          ),
        ],
      ),
    );
  }

  Widget _buildHeroHeader(String Function(String) tr) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.onBackToLanding != null) ...[
                  Material(
                    color: _surfaceDark.withValues(alpha: 0.85),
                    shape: const CircleBorder(),
                    child: InkWell(
                      key: const Key('login_back_to_landing_btn'),
                      customBorder: const CircleBorder(),
                      onTap: widget.onBackToLanding,
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: _borderDark),
                        ),
                        child: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: Colors.white,
                          size: 15,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: _surfaceDark.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: _borderDark),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        decoration: const BoxDecoration(
                          color: _lime,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.airport_shuttle_rounded,
                          color: Colors.black,
                          size: 13,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        tr('app_title'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                          letterSpacing: 0.7,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            LanguageSwitcher(
              currentLang: widget.languageController.lang,
              trackColor: _surfaceDark.withValues(alpha: 0.85),
              borderColor: _borderDark,
              selectedBgColor: _lime,
              selectedTextColor: Colors.black,
              unselectedTextColor: Colors.white,
              onSelected: (lang) {
                widget.languageController.setLanguage(lang);
                unawaited(widget.authService.updateLanguage(lang));
              },
            ),
          ],
        ),
        const SizedBox(height: 22),
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: _isLocked ? const Color(0xFF281216) : _surfaceDark.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: _isLocked
                  ? AppTheme.dangerFg.withValues(alpha: 0.75)
                  : _lime.withValues(alpha: 0.65),
            ),
          ),
          child: Icon(
            _isLocked ? Icons.lock_outline : Icons.airport_shuttle_rounded,
            color: _isLocked ? const Color(0xFFFCA5A5) : _lime,
            size: 28,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          _isLocked ? tr('driver_sign_in') : tr('welcome_driver'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 23,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _isLocked ? tr('temp_lock_title') : tr('mol_subtitle'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _mutedLight,
            fontSize: 13,
            height: 1.35,
          ),
        ),
      ],
    );
  }

  Widget _buildUssdLauncherCard(String Function(String) tr) {
    return Material(
      color: _surfaceDark,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: const Key('login_ussd_button'),
        borderRadius: BorderRadius.circular(16),
        onTap: widget.onOpenUssdSimulator,
        child: Container(
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _borderDark),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _elevatedDark,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _borderDark),
                ),
                child: const Icon(
                  Icons.dialpad_rounded,
                  size: 18,
                  color: _lime,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '${tr('offline_dial_link')} →',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLockoutCard(String Function(String) tr) {
    return Container(
      key: const Key('login_lockout_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF281216),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.dangerFg.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  tr('account_locked_title'),
                  style: const TextStyle(
                    color: Color(0xFFFCA5A5),
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0xFFFCA5A5)),
                ),
                child: Text(
                  '${_formatCountdown(_lockRemainingSeconds)} ${tr('left_suffix')}',
                  style: const TextStyle(
                    color: Color(0xFFFCA5A5),
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${tr('lockout_body_prefix')} ${_phoneController.text.trim()}. ${tr('lockout_body_suffix')}',
            style: const TextStyle(
              color: Color(0xFFFECACA),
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
        color: const Color(0xFF281216),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.dangerFg.withValues(alpha: 0.7)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Color(0xFFFCA5A5), size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: Color(0xFFFECACA),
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
        color: _surfaceDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderDark),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: _elevatedDark,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _lime.withValues(alpha: 0.4)),
            ),
            child: const Icon(
              Icons.verified_user_outlined,
              color: _lime,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('nid_notice_title'),
                  style: const TextStyle(
                    color: _lime,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  tr('nid_notice_body'),
                  style: const TextStyle(
                    color: _mutedLight,
                    fontSize: 12,
                    height: 1.45,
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
