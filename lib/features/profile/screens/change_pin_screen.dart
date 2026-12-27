import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/highland.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../auth/services/auth_service.dart';

/// Lets a signed-in driver replace their own PIN.
class ChangePinScreen extends StatefulWidget {
  final AuthService authService;
  final LanguageController languageController;

  const ChangePinScreen({
    super.key,
    required this.authService,
    required this.languageController,
  });

  @override
  State<ChangePinScreen> createState() => _ChangePinScreenState();
}

class _ChangePinScreenState extends State<ChangePinScreen> {
  static final RegExp _sixDigits = RegExp(r'^\d{6}$');

  final _current = TextEditingController();
  final _next = TextEditingController();
  final _repeat = TextEditingController();
  String Function(String Function(String) tr)? _error;
  bool _isSaving = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _repeat.dispose();
    super.dispose();
  }

  String? _problem() {
    if (_current.text.isEmpty) return 'error_wrong_current_pin';
    if (!_sixDigits.hasMatch(_next.text)) return 'pin_must_be_six';
    if (_next.text != _repeat.text) return 'pin_no_match';
    if (_next.text == _current.text) return 'error_pin_unchanged';
    return null;
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final problem = _problem();
    if (problem != null) {
      setState(() => _error = (tr) => tr(problem));
      return;
    }
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      await widget.authService.changePin(
        currentPin: _current.text,
        newPin: _next.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.languageController.tr('pin_changed'))),
      );
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = (tr) => AppLocalizations.formatApiError(e, tr));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _field(
    String key,
    String label,
    TextEditingController controller, {
    bool isLast = false,
  }) {
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: color, width: width),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Semantics(
            label: label,
            child: TextField(
              key: Key(key),
              controller: controller,
              enabled: !_isSaving,
              obscureText: true,
              keyboardType: TextInputType.number,
              inputFormatters: [LengthLimitingTextInputFormatter(72)],
              textInputAction:
                  isLast ? TextInputAction.done : TextInputAction.next,
              onSubmitted: isLast ? (_) => _save() : null,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                letterSpacing: 4,
                color: AppTheme.textPrimary,
              ),
              decoration: InputDecoration(
                filled: true,
                fillColor: AppTheme.surfaceWhite,
                prefixIcon:
                    const Icon(Icons.lock_outline, color: AppTheme.brandTeal),
                border: border(AppTheme.textSubtle, 1.4),
                enabledBorder: border(AppTheme.textSubtle, 1.4),
                focusedBorder: border(AppTheme.brandTeal, 2),
              ),
            ),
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
          appBar: HighlandAppBar(
            time: DayTime.noon,
            title: Text(tr('change_pin_title')),
          ),
          body: HighlandPage(
            sceneHeight: 130,
            maxContentWidth: 480,
            scene: HighlandScene(
              time: DayTime.noon,
              horizon: 80,
              sun: (size) => Offset(size.width * 0.24, 40),
              sunRadius: 18,
              seed: 52,
            ),
            children: [
              Text(
                tr('pin_rules'),
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: AppTheme.textMuted,
                ),
              ),
              const SizedBox(height: 18),
              _field('current_pin_field', tr('current_pin_label'), _current),
              _field('new_pin_field', tr('new_pin_label'), _next),
              _field(
                'repeat_pin_field',
                tr('repeat_pin_label'),
                _repeat,
                isLast: true,
              ),
              if (_error != null) ...[
                Container(
                  key: const Key('change_pin_error'),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.dangerBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    _error!(tr),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppTheme.dangerFg,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              PrimaryButton(
                key: const Key('change_pin_save_btn'),
                label: tr('change_pin_title'),
                isLoading: _isSaving,
                onPressed: _save,
              ),
              const SafeArea(top: false, child: SizedBox.shrink()),
            ],
          ),
        );
      },
    );
  }
}
