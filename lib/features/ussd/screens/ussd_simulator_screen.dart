import 'package:flutter/material.dart';
import '../../../core/config/app_config.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/highland.dart';
import '../../../shared/widgets/language_switcher.dart';
import '../services/ussd_service.dart';

String _formatUssdError(ApiException error, String Function(String) tr) {
  return error.isNetworkError
      ? tr('ussd_connection_failed')
      : AppLocalizations.formatApiError(error, tr);
}

/// In-app *842# dialer and interactive USSD menu simulator.
class UssdSimulatorScreen extends StatefulWidget {
  final UssdService ussdService;
  final LanguageController languageController;

  const UssdSimulatorScreen({
    super.key,
    required this.ussdService,
    required this.languageController,
  });

  @override
  State<UssdSimulatorScreen> createState() => _UssdSimulatorScreenState();
}

class _UssdSimulatorScreenState extends State<UssdSimulatorScreen> {
  static const List<(String digit, String letters)> _keypad = [
    ('1', ''),
    ('2', 'ABC'),
    ('3', 'DEF'),
    ('4', 'GHI'),
    ('5', 'JKL'),
    ('6', 'MNO'),
    ('7', 'PQRS'),
    ('8', 'TUV'),
    ('9', 'WXYZ'),
    ('*', ''),
    ('0', '+'),
    ('#', ''),
  ];

  String _dialedCode = AppConfig.ussdMainCode;
  bool _isDialing = false;

  void _appendKey(String key) {
    if (_dialedCode.length >= 16) return;
    setState(() => _dialedCode += key);
  }

  void _backspace() {
    if (_dialedCode.isEmpty) return;
    setState(() => _dialedCode = _dialedCode.substring(0, _dialedCode.length - 1));
  }

  Future<void> _startSession() async {
    final code = _dialedCode.trim();
    if (code != AppConfig.ussdMainCode && code != AppConfig.ussdDriverCode) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(widget.languageController.tr('ussd_invalid_code_hint')),
        ),
      );
      return;
    }

    setState(() => _isDialing = true);
    final sessionId = 'mob-${DateTime.now().millisecondsSinceEpoch}';

    try {
      final firstReply = await widget.ussdService.sendSessionStep(
        sessionId: sessionId,
        text: '',
        serviceCode: code,
      );
      if (!mounted) return;
      setState(() => _isDialing = false);

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _UssdPromptDialog(
          ussdService: widget.ussdService,
          sessionId: sessionId,
          serviceCode: code,
          initialResponse: firstReply,
          tr: widget.languageController.tr,
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _isDialing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_formatUssdError(e, widget.languageController.tr)),
        ),
      );
    } finally {
      if (mounted && _isDialing) {
        setState(() => _isDialing = false);
      }
    }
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
            time: DayTime.night,
            title: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(tr('ussd_simulator_title')),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: LanguageSwitcher(
                    currentLang: widget.languageController.lang,
                    onSelected: widget.languageController.setLanguage,
                    trackColor: Colors.white.withValues(alpha: 0.14),
                    borderColor: Colors.white.withValues(alpha: 0.24),
                    selectedBgColor: Colors.white,
                    selectedTextColor: AppTheme.heroDarkTeal,
                    unselectedTextColor: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildNightHeaderStrip(tr),
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          children: [
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 14,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.surfaceWhite,
                                borderRadius: BorderRadius.circular(22),
                              ),
                              child: Text(
                                _dialedCode.isEmpty ? ' ' : _dialedCode,
                                key: const Key('ussd_dial_display'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                  color: AppTheme.heroDarkTeal,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              alignment: WrapAlignment.center,
                              children: [
                                ChoiceChip(
                                  label: Text(tr('ussd_main_chip')),
                                  selected: _dialedCode == AppConfig.ussdMainCode,
                                  showCheckmark: false,
                                  selectedColor: AppTheme.brandTeal,
                                  backgroundColor: AppTheme.surfaceWhite,
                                  side: BorderSide.none,
                                  labelStyle: TextStyle(
                                    color: _dialedCode == AppConfig.ussdMainCode
                                        ? Colors.white
                                        : AppTheme.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                  ),
                                  onSelected: (_) => setState(
                                    () => _dialedCode = AppConfig.ussdMainCode,
                                  ),
                                ),
                                ChoiceChip(
                                  label: Text(tr('ussd_driver_chip')),
                                  selected: _dialedCode == AppConfig.ussdDriverCode,
                                  showCheckmark: false,
                                  selectedColor: AppTheme.brandTeal,
                                  backgroundColor: AppTheme.surfaceWhite,
                                  side: BorderSide.none,
                                  labelStyle: TextStyle(
                                    color: _dialedCode == AppConfig.ussdDriverCode
                                        ? Colors.white
                                        : AppTheme.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                  ),
                                  onSelected: (_) => setState(
                                    () => _dialedCode = AppConfig.ussdDriverCode,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            _buildKeypad(),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const SizedBox(width: 48),
                                Semantics(
                                  label: tr('ussd_call_btn_label'),
                                  child: FloatingActionButton(
                                    key: const Key('ussd_dial_btn'),
                                    tooltip: tr('ussd_call_btn_label'),
                                    elevation: 0,
                                    backgroundColor: AppTheme.brandTeal,
                                    foregroundColor: Colors.white,
                                    onPressed: _isDialing ? null : _startSession,
                                    child: _isDialing
                                        ? const SizedBox(
                                            width: 22,
                                            height: 22,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Icon(Icons.call),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Semantics(
                                  label: tr('ussd_delete_btn_label'),
                                  child: IconButton(
                                    key: const Key('ussd_delete_btn'),
                                    tooltip: tr('ussd_delete_btn_label'),
                                    onPressed: _backspace,
                                    icon: const Icon(
                                      Icons.backspace_outlined,
                                      color: AppTheme.brandTeal,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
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

  Widget _buildNightHeaderStrip(String Function(String) tr) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 120),
      child: Stack(
        children: [
          Positioned.fill(
            child: HighlandScene(
              time: DayTime.night,
              horizon: 68,
              sun: (size) => Offset(size.width * 0.93, 34),
              sunRadius: 12,
              seed: 8,
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: -1,
            height: 22,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppTheme.canvasBg,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
            ),
          ),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            tr('ussd_badge_title'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        Text(
                          tr('ussd_live_gateway'),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                            color: AppTheme.pale,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      tr('ussd_subtitle'),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.sunText,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKeypad() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          for (var row = 0; row < 4; row++) ...[
            if (row > 0) const SizedBox(height: 8),
            Row(
              children: [
                for (var col = 0; col < 3; col++) ...[
                  if (col > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _buildKeypadButton(_keypad[row * 3 + col]),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildKeypadButton((String digit, String letters) item) {
    final (digit, letters) = item;
    return Material(
      color: AppTheme.surfaceWhite,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _appendKey(digit),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  digit,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                if (letters.isNotEmpty)
                  Text(
                    letters,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.textMuted,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UssdPromptDialog extends StatefulWidget {
  final UssdService ussdService;
  final String sessionId;
  final String serviceCode;
  final UssdSessionResponse initialResponse;
  final String Function(String) tr;

  const _UssdPromptDialog({
    required this.ussdService,
    required this.sessionId,
    required this.serviceCode,
    required this.initialResponse,
    required this.tr,
  });

  @override
  State<_UssdPromptDialog> createState() => _UssdPromptDialogState();
}

class _UssdPromptDialogState extends State<_UssdPromptDialog> {
  final TextEditingController _replyController = TextEditingController();
  late UssdSessionResponse _current;
  final List<String> _inputs = [];
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _current = widget.initialResponse;
  }

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  /// Name of a navigation key, such as "Back", if the last line of the reply offers it.
  String? _navLabel(String key) {
    for (final part in _current.response.split('\n').last.split('  ')) {
      if (part.startsWith('$key. ')) return part.substring(key.length + 2);
    }
    return null;
  }

  Widget _buildNavButton(String key, IconData icon, String label) {
    return OutlinedButton.icon(
      key: Key('ussd_nav_$key'),
      onPressed: _isSending ? null : () => _sendReply(key),
      icon: Icon(icon, size: 16),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppTheme.brandTeal,
        side: const BorderSide(color: AppTheme.brandTeal),
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
    );
  }

  Future<void> _sendReply([String? navKey]) async {
    final reply = navKey ?? _replyController.text.trim();
    if (reply.isEmpty || _isSending || !_current.isContinue) return;

    setState(() => _isSending = true);
    _inputs.add(reply);

    try {
      final next = await widget.ussdService.sendSessionStep(
        sessionId: widget.sessionId,
        text: _inputs.join('*'),
        serviceCode: widget.serviceCode,
      );

      if (!mounted) return;
      _replyController.clear();
      setState(() {
        _current = next;
        _isSending = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _current = UssdSessionResponse(
          sessionId: widget.sessionId,
          type: 'END',
          lang: _current.lang,
          response: _formatUssdError(e, widget.tr),
        );
        _isSending = false;
      });
    } finally {
      if (mounted && _isSending) {
        setState(() => _isSending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final backLabel = _current.isContinue ? _navLabel('0') : null;
    final menuLabel = _current.isContinue ? _navLabel('00') : null;
    return AlertDialog(
      scrollable: true,
      backgroundColor: AppTheme.canvasBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
      ),
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              widget.serviceCode,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppTheme.heroDarkTeal,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _current.lang,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppTheme.brandTeal,
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _current.response,
            key: const Key('ussd_prompt_text'),
            style: const TextStyle(
              fontSize: 14,
              height: 1.45,
              color: AppTheme.textPrimary,
            ),
          ),
          if (_current.isContinue) ...[
            const SizedBox(height: 14),
            TextField(
              key: const Key('ussd_reply_field'),
              controller: _replyController,
              keyboardType: TextInputType.number,
              autofocus: true,
              onSubmitted: (_) => _sendReply(),
              onEditingComplete: () {},
              decoration: InputDecoration(
                filled: true,
                fillColor: AppTheme.surfaceWhite,
                hintText: widget.tr('ussd_reply_hint'),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: AppTheme.brandTeal,
                    width: 1.6,
                  ),
                ),
              ),
            ),
            if (backLabel != null || menuLabel != null) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  if (backLabel != null)
                    Expanded(
                      child: _buildNavButton('0', Icons.arrow_back, backLabel),
                    ),
                  if (backLabel != null && menuLabel != null)
                    const SizedBox(width: 8),
                  if (menuLabel != null)
                    Expanded(
                      child: _buildNavButton('00', Icons.home_outlined, menuLabel),
                    ),
                ],
              ),
            ],
          ],
        ],
      ),
      actions: _current.isContinue
          ? [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                style: TextButton.styleFrom(foregroundColor: AppTheme.brandTeal),
                child: Text(widget.tr('cancel_btn')),
              ),
              TextButton(
                key: const Key('ussd_send_btn'),
                onPressed: _isSending ? null : _sendReply,
                style: TextButton.styleFrom(foregroundColor: AppTheme.brandTeal),
                child: Text(
                  _isSending ? widget.tr('sending_btn') : widget.tr('send_btn'),
                ),
              ),
            ]
          : [
              TextButton(
                key: const Key('ussd_ok_btn'),
                onPressed: () => Navigator.of(context).pop(),
                style: TextButton.styleFrom(foregroundColor: AppTheme.brandTeal),
                child: Text(widget.tr('ok_btn')),
              ),
            ],
    );
  }
}
