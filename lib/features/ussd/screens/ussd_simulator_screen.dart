import 'package:flutter/material.dart';
import '../../../core/config/app_config.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/language_switcher.dart';
import '../services/ussd_service.dart';

String _formatUssdError(ApiException error, String Function(String) tr) {
  return error.isNetworkError
      ? tr('ussd_connection_failed')
      : AppLocalizations.formatApiError(error, tr);
}

/// In-app *842# dialer and interactive USSD menu simulator matching Figma USSD / 01–05.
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
          appBar: AppBar(
            title: Text(tr('ussd_simulator_title')),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: LanguageSwitcher(
                    currentLang: widget.languageController.lang,
                    onSelected: widget.languageController.setLanguage,
                  ),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppTheme.mintSurface,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                tr('ussd_badge_title'),
                                style: const TextStyle(
                                  color: AppTheme.primaryTeal,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            Text(
                              tr('ussd_live_gateway'),
                              style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _dialedCode.isEmpty ? ' ' : _dialedCode,
                        key: const Key('ussd_dial_display'),
                        style: const TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.5,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        tr('ussd_subtitle'),
                        style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        alignment: WrapAlignment.center,
                        children: [
                          ChoiceChip(
                            label: Text(tr('ussd_main_chip')),
                            selected: _dialedCode == AppConfig.ussdMainCode,
                            showCheckmark: false,
                            selectedColor: AppTheme.accentLime,
                            backgroundColor: AppTheme.surfaceWhite,
                            side: BorderSide(
                              color: _dialedCode == AppConfig.ussdMainCode
                                  ? AppTheme.accentLime
                                  : AppTheme.borderSlate,
                            ),
                            labelStyle: TextStyle(
                              color: _dialedCode == AppConfig.ussdMainCode
                                  ? AppTheme.onAccent
                                  : AppTheme.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                            onSelected: (_) => setState(() => _dialedCode = AppConfig.ussdMainCode),
                          ),
                          ChoiceChip(
                            label: Text(tr('ussd_driver_chip')),
                            selected: _dialedCode == AppConfig.ussdDriverCode,
                            showCheckmark: false,
                            selectedColor: AppTheme.accentLime,
                            backgroundColor: AppTheme.surfaceWhite,
                            side: BorderSide(
                              color: _dialedCode == AppConfig.ussdDriverCode
                                  ? AppTheme.accentLime
                                  : AppTheme.borderSlate,
                            ),
                            labelStyle: TextStyle(
                              color: _dialedCode == AppConfig.ussdDriverCode
                                  ? AppTheme.onAccent
                                  : AppTheme.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                            onSelected: (_) =>
                                setState(() => _dialedCode = AppConfig.ussdDriverCode),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 40),
                        child: GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            childAspectRatio: 2.05,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                          ),
                          itemCount: _keypad.length,
                          itemBuilder: (context, index) {
                            final (digit, letters) = _keypad[index];
                            return InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => _appendKey(digit),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: AppTheme.surfaceWhite,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: AppTheme.borderSlate),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      digit,
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    if (letters.isNotEmpty)
                                      Text(
                                        letters,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.textMuted,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 14),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(width: 48),
                            Semantics(
                              label: tr('ussd_call_btn_label'),
                              child: FloatingActionButton(
                                key: const Key('ussd_dial_btn'),
                                tooltip: tr('ussd_call_btn_label'),
                                backgroundColor: AppTheme.accentLime,
                                foregroundColor: AppTheme.onAccent,
                                onPressed: _isDialing ? null : _startSession,
                                child: _isDialing
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppTheme.onAccent,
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
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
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

  Future<void> _sendReply() async {
    final reply = _replyController.text.trim();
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
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            widget.serviceCode,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          Text(
            _current.lang,
            style: const TextStyle(fontSize: 12, color: AppTheme.primaryTeal),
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
            style: const TextStyle(fontSize: 14, height: 1.45),
          ),
          if (_current.isContinue) ...[
            const SizedBox(height: 14),
            TextField(
              key: const Key('ussd_reply_field'),
              controller: _replyController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                hintText: widget.tr('ussd_reply_hint'),
              ),
            ),
          ],
        ],
      ),
      actions: _current.isContinue
          ? [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(widget.tr('cancel_btn')),
              ),
              TextButton(
                key: const Key('ussd_send_btn'),
                onPressed: _isSending ? null : _sendReply,
                child: Text(_isSending ? widget.tr('sending_btn') : widget.tr('send_btn')),
              ),
            ]
          : [
              TextButton(
                key: const Key('ussd_ok_btn'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(widget.tr('ok_btn')),
              ),
            ],
    );
  }
}
