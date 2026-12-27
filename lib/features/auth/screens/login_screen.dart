import 'dart:async';

import 'package:flutter/material.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/highland.dart';
import '../../../shared/widgets/language_switcher.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/safar_brand.dart';
import '../../help/screens/help_screen.dart';
import '../services/auth_service.dart';
import '../widgets/dawn_drive.dart';

/// Driver Sign-In & 15-Minute Security Lockout screen.
class LoginScreen extends StatefulWidget {
  final AuthService authService;
  final LanguageController languageController;
  final ValueChanged<AuthSessionResult> onAuthenticated;
  final VoidCallback? onBackToLanding;
  final String? noticeMessage;

  /// Moving sun and road; by default on in the app and off in tests.
  final bool? animateScene;

  const LoginScreen({
    super.key,
    required this.authService,
    required this.languageController,
    required this.onAuthenticated,
    this.onBackToLanding,
    this.noticeMessage,
    this.animateScene,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const double _maxColumnWidth = 460.0;
  static const double _sceneHeight = 250.0;

  static DawnDriveLayout _sceneLayout(Size size) =>
      DawnDriveLayout.header(size, _maxColumnWidth);

  final _phoneController = TextEditingController();
  final _pinController = TextEditingController();

  bool _keepShiftActive = true;
  bool _obscurePin = true;
  bool _isSubmitting = false;
  /// Builds the message in the language shown now, so it follows a change.
  String Function(String Function(String) tr)? _errorMessage;
  bool _phoneHasError = false;
  bool _pinHasError = false;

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
        _errorMessage = (tr) => tr('login_empty_fields');
        _phoneHasError = phone.isEmpty;
        _pinHasError = pin.isEmpty;
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _phoneHasError = false;
      _pinHasError = false;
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
        unawaited(
          persistLanguageWithFeedback(
            context: context,
            authService: widget.authService,
            languageController: widget.languageController,
            lang: chosenLang,
          ),
        );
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
          _errorMessage = (tr) => AppLocalizations.formatApiError(e, tr);
          _phoneHasError = _pinHasError = e.statusCode == 401;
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

  /// Typing again takes the red marks away.
  void _clearFieldErrors(String _) {
    if (!_phoneHasError && !_pinHasError) return;
    setState(() => _phoneHasError = _pinHasError = false);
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
    return ListenableBuilder(
      listenable: widget.languageController,
      builder: (context, _) {
        final tr = widget.languageController.tr;

        return Scaffold(
          backgroundColor: AppTheme.canvasBg,
          body: HighlandPage(
            maxContentWidth: _maxColumnWidth,
            sceneHeight: _sceneHeight,
            scene: DawnDrive(
              key: const Key('login_drive_scene'),
              loopSky: widget.animateScene ??
                  WidgetsBinding.instance is WidgetsFlutterBinding,
              layout: _sceneLayout,
            ),
            overlay: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: _buildSceneTopBar(tr),
                ),
              ),
            ),
            children: [
              if (_isLocked) ...[
                _buildLockoutCard(tr),
                const SizedBox(height: 14),
              ] else if (_errorMessage != null) ...[
                _buildErrorBanner(_errorMessage!(tr)),
                const SizedBox(height: 14),
              ] else if (widget.noticeMessage != null) ...[
                _buildErrorBanner(
                  widget.noticeMessage!,
                  key: const Key('login_notice_banner'),
                ),
                const SizedBox(height: 14),
              ],
              _buildSheetHeading(tr),
              const SizedBox(height: 16),
              _buildAuthCard(tr),
              const SizedBox(height: 18),
              if (_isLocked) ...[
                PrimaryButton(
                  label: tr('contact_operator'),
                  variant: PrimaryButtonVariant.outlined,
                  foregroundColor: AppTheme.brandTeal,
                  onPressed: _showOperatorHelpDialog,
                ),
                const SizedBox(height: 14),
                Text(
                  tr('lockout_audit_note'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: AppTheme.textMuted,
                  ),
                ),
              ] else ...[
                _buildNidNotice(tr),
              ],
              const SafeArea(top: false, child: SizedBox.shrink()),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSceneTopBar(String Function(String) tr) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.onBackToLanding != null) ...[
                  Material(
                    color: Colors.white.withValues(alpha: 0.2),
                    shape: const CircleBorder(),
                    child: InkWell(
                      key: const Key('login_back_to_landing_btn'),
                      customBorder: const CircleBorder(),
                      onTap: widget.onBackToLanding,
                      child: const SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: SafarLogo(
                      lang: widget.languageController.lang,
                      semanticLabel: tr('app_title'),
                      height: 34,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        LanguageSwitcher(
          currentLang: widget.languageController.lang,
          onSelected: (lang) {
            widget.languageController.setLanguage(lang);
            unawaited(
              persistLanguageWithFeedback(
                context: context,
                authService: widget.authService,
                languageController: widget.languageController,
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
      ],
    );
  }

  Widget _buildSheetHeading(String Function(String) tr) {
    final titleText = Text(
      _isLocked ? tr('driver_sign_in') : tr('welcome_driver'),
      style: const TextStyle(
        color: AppTheme.textPrimary,
        fontSize: 28,
        fontWeight: FontWeight.w800,
        height: 1.12,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_isLocked)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Icon(
                  Icons.lock_outline,
                  color: AppTheme.dangerFg,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: titleText),
            ],
          )
        else
          titleText,
        const SizedBox(height: 6),
        Text(
          _isLocked ? tr('temp_lock_title') : tr('mol_subtitle'),
          style: const TextStyle(
            color: AppTheme.coralText,
            fontSize: 15,
            fontWeight: FontWeight.w500,
            height: 1.35,
          ),
        ),
      ],
    );
  }

  Widget _buildAuthCard(String Function(String) tr) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 22, 16, 22),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _phoneController,
            builder: (context, value, _) {
              return _RoadStop(
                nodeTop: 54,
                first: true,
                filled: value.text.trim().isNotEmpty,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        tr('phone_label'),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _LoginField(
                        fieldKey: const Key('login_phone_field'),
                        controller: _phoneController,
                        enabled: !_isLocked && !_isSubmitting,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.next,
                        icon: Icons.phone_outlined,
                        hintText: '+251 9XX XXX XXX',
                        hasError: _phoneHasError,
                        onChanged: _clearFieldErrors,
                        autofillHints: const [AutofillHints.telephoneNumber],
                        trailing: value.text.isEmpty || _isLocked || _phoneHasError
                            ? null
                            : Icon(
                                _looksLikePhone(value.text)
                                    ? Icons.check_circle
                                    : Icons.more_horiz,
                                key: const Key('login_phone_state_icon'),
                                size: 22,
                                color: _looksLikePhone(value.text)
                                    ? AppTheme.successFg
                                    : AppTheme.textSubtle,
                              ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _pinController,
            builder: (context, value, _) {
              return _RoadStop(
                nodeTop: 54,
                filled: value.text.isNotEmpty,
                child: Padding(
                  padding: EdgeInsets.only(bottom: _isLocked ? 24 : 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        tr('pin_label'),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _LoginField(
                        fieldKey: const Key('login_pin_field'),
                        controller: _pinController,
                        enabled: !_isLocked && !_isSubmitting,
                        obscureText: _obscurePin,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _submitLogin(),
                        icon: Icons.lock_outline,
                        hintText: _isLocked
                            ? tr('disabled_cooldown')
                            : tr('pin_hint'),
                        hasError: _pinHasError,
                        onChanged: _clearFieldErrors,
                        letterSpacing: _obscurePin ? 3 : 1,
                        autofillHints: const [AutofillHints.password],
                        trailing: _isLocked
                            ? null
                            : IconButton(
                                onPressed: () =>
                                    setState(() => _obscurePin = !_obscurePin),
                                icon: Icon(
                                  _obscurePin
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 22,
                                  color: AppTheme.brandTeal,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          if (!_isLocked)
            _RoadStop(
              nodeTop: null,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () =>
                          setState(() => _keepShiftActive = !_keepShiftActive),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 40),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 8,
                            horizontal: 2,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 20,
                                height: 20,
                                child: Checkbox(
                                  value: _keepShiftActive,
                                  activeColor: AppTheme.brandTeal,
                                  checkColor: Colors.white,
                                  side: const BorderSide(
                                    color: AppTheme.textMuted,
                                    width: 1.5,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  onChanged: (v) => setState(
                                    () => _keepShiftActive = v ?? true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  tr('keep_shift'),
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w400,
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      key: const Key('login_forgot_pin_btn'),
                      onPressed: () => AppRouter.push<void>(
                        context,
                        HelpScreen(
                          languageController: widget.languageController,
                          openTopic: HelpTopic.pin,
                        ),
                        routeName: AppRoutes.help,
                      ),
                      child: Text(
                        tr('help_pin_q'),
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.brandTeal,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          _RoadStop(
            nodeTop: 26,
            last: true,
            child: PrimaryButton(
              key: const Key('login_submit_button'),
              height: 52,
              variant: PrimaryButtonVariant.amber,
              foregroundColor: AppTheme.heroDarkTeal,
              label: _isLocked
                  ? '${tr('sign_in_locked_prefix')} (${_formatCountdown(_lockRemainingSeconds)})'
                  : tr('sign_in_btn'),
              isLoading: _isSubmitting,
              icon: _isLocked ? Icons.lock_clock_outlined : Icons.arrow_forward,
              onPressed: _isLocked ? null : _submitLogin,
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
        color: AppTheme.dangerBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.dangerBorder),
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
                    color: AppTheme.dangerFg,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceWhite,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppTheme.dangerBorder),
                ),
                child: Text(
                  '${_formatCountdown(_lockRemainingSeconds)} ${tr('left_suffix')}',
                  style: const TextStyle(
                    color: AppTheme.dangerFg,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${tr('lockout_body_prefix')} ${_phoneController.text.trim()}. ${tr('lockout_body_suffix')}',
            style: const TextStyle(
              color: AppTheme.dangerFg,
              fontSize: 12.5,
              fontWeight: FontWeight.w400,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner(String message, {Key? key}) {
    return Container(
      key: key,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.dangerBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.dangerBorder),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline,
            color: AppTheme.dangerFg,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppTheme.dangerFg,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNidNotice(String Function(String) tr) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(
              Icons.verified_user_outlined,
              color: AppTheme.brandTeal,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('nid_notice_title'),
                  style: const TextStyle(
                    color: AppTheme.brandTeal,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  tr('nid_notice_body'),
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontWeight: FontWeight.w400,
                    fontSize: 14,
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

/// Ethiopian mobile number: 9 or 7 and eight digits, with 0, 251 or +251.
bool _looksLikePhone(String text) => RegExp(r'^(\+?251|0)?[79]\d{8}$')
    .hasMatch(text.replaceAll(RegExp(r'[\s-]'), ''));

/// Boxed sign-in input: icon tile, clear border, and a lit-up focused state.
class _LoginField extends StatefulWidget {
  final Key fieldKey;
  final TextEditingController controller;
  final bool enabled;
  final TextInputType? keyboardType;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String> onChanged;
  final bool obscureText;
  final double letterSpacing;
  final IconData icon;
  final String hintText;
  final bool hasError;
  final Iterable<String> autofillHints;
  final Widget? trailing;

  const _LoginField({
    required this.fieldKey,
    required this.controller,
    required this.enabled,
    this.keyboardType,
    required this.textInputAction,
    this.onSubmitted,
    required this.onChanged,
    this.obscureText = false,
    this.letterSpacing = 0.2,
    required this.icon,
    required this.hintText,
    required this.hasError,
    required this.autofillHints,
    this.trailing,
  });

  @override
  State<_LoginField> createState() => _LoginFieldState();
}

class _LoginFieldState extends State<_LoginField> {
  static const Color _idleBorder = Color(0xFF7D9790);
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChange);
  }

  void _onFocusChange() => setState(() {});

  @override
  void dispose() {
    _focus
      ..removeListener(_onFocusChange)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final focused = _focus.hasFocus && widget.enabled;
    final accent = widget.hasError
        ? AppTheme.dangerFg
        : focused
            ? AppTheme.brandTeal
            : _idleBorder;
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: color, width: width),
        );
    final shown = border(accent, focused || widget.hasError ? 2 : 1.4);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          if (focused)
            BoxShadow(
              color: accent.withValues(alpha: 0.18),
              spreadRadius: 4,
            ),
        ],
      ),
      child: TextField(
        key: widget.fieldKey,
        controller: widget.controller,
        focusNode: _focus,
        enabled: widget.enabled,
        keyboardType: widget.keyboardType,
        textInputAction: widget.textInputAction,
        onSubmitted: widget.onSubmitted,
        onChanged: widget.onChanged,
        obscureText: widget.obscureText,
        autofillHints: widget.autofillHints,
        cursorColor: AppTheme.brandTeal,
        cursorWidth: 2.5,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          letterSpacing: widget.letterSpacing,
          color: AppTheme.textPrimary,
        ),
        decoration: InputDecoration(
          filled: true,
          fillColor: !widget.enabled
              ? AppTheme.sand
              : focused
                  ? Colors.white
                  : AppTheme.mist,
          hoverColor: Colors.white,
          constraints: const BoxConstraints(minHeight: 56),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 4, vertical: 17),
          hintText: widget.hintText,
          hintMaxLines: 1,
          hintStyle: const TextStyle(
            color: AppTheme.textSubtle,
            fontSize: 15,
            fontWeight: FontWeight.w400,
            letterSpacing: 0,
          ),
          prefixIconConstraints:
              const BoxConstraints(minWidth: 46, minHeight: 46),
          prefixIcon: Icon(
            widget.icon,
            size: 22,
            color: widget.hasError ? AppTheme.dangerFg : AppTheme.brandTeal,
          ),
          suffixIconConstraints:
              const BoxConstraints(minWidth: 44, minHeight: 44),
          suffixIcon: widget.trailing,
          border: shown,
          enabledBorder: shown,
          focusedBorder: shown,
          disabledBorder: border(AppTheme.sandLine, 1.4),
        ),
      ),
    );
  }
}

class _RoadStop extends StatelessWidget {
  final Widget child;
  final double? nodeTop;
  final bool first;
  final bool last;
  final bool filled;

  const _RoadStop({
    required this.child,
    required this.nodeTop,
    this.first = false,
    this.last = false,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 36),
          child: child,
        ),
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: 24,
          child: ExcludeSemantics(
            child: CustomPaint(
              painter: _RoadStopPainter(
                nodeTop: nodeTop,
                first: first,
                last: last,
                filled: filled,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RoadStopPainter extends CustomPainter {
  final double? nodeTop;
  final bool first;
  final bool last;
  final bool filled;

  const _RoadStopPainter({
    required this.nodeTop,
    required this.first,
    required this.last,
    required this.filled,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final rawStart = (first && nodeTop != null) ? nodeTop! : 0.0;
    final rawEnd = (last && nodeTop != null) ? nodeTop! : size.height;
    final startY = rawStart.clamp(0.0, size.height);
    final endY = rawEnd.clamp(startY, size.height);

    if (endY > startY) {
      // Overlap non-terminal ends slightly so consecutive stops join seamlessly.
      final paintStart = first ? startY : startY - 0.5;
      final paintEnd = last ? endY : endY + 0.5;

      final roadPaint = Paint()
        ..color = AppTheme.brandTeal
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.butt;
      canvas.drawLine(
        Offset(cx, paintStart),
        Offset(cx, paintEnd),
        roadPaint,
      );

      final dashPaint = Paint()
        ..color = Colors.white
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.butt;
      const dash = 6.0;
      const gap = 6.0;
      var y = startY;
      while (y < endY) {
        final dashEnd = (y + dash) < endY ? (y + dash) : endY;
        canvas.drawLine(Offset(cx, y), Offset(cx, dashEnd), dashPaint);
        y += dash + gap;
      }
    }

    if (nodeTop != null) {
      final cy = nodeTop!.clamp(0.0, size.height);
      final center = Offset(cx, cy);
      if (last) {
        canvas.drawCircle(
          center,
          10,
          Paint()..color = AppTheme.surfaceWhite,
        );
        canvas.drawCircle(
          center,
          8,
          Paint()
            ..color = AppTheme.brandTeal
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4,
        );
      } else if (filled) {
        canvas.drawCircle(
          center,
          10,
          Paint()..color = AppTheme.accentAmber,
        );
      } else {
        canvas.drawCircle(
          center,
          10,
          Paint()..color = AppTheme.surfaceWhite,
        );
        canvas.drawCircle(
          center,
          8.5,
          Paint()
            ..color = AppTheme.brandTeal
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RoadStopPainter oldDelegate) =>
      oldDelegate.nodeTop != nodeTop ||
      oldDelegate.first != first ||
      oldDelegate.last != last ||
      oldDelegate.filled != filled;
}
