import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/language_switcher.dart';
import '../../../shared/widgets/safar_brand.dart';
import '../services/auth_service.dart';
import '../widgets/dawn_drive.dart';

/// Highlands dawn Landing Screen featuring the animated minibus drive and
/// synced value-proposition messages.
class WelcomeLandingScreen extends StatefulWidget {
  final AuthService? authService;
  final LanguageController languageController;
  final VoidCallback onGetStarted;
  final Duration autoPlayInterval;
  final bool? enableAutoPlay;

  const WelcomeLandingScreen({
    super.key,
    this.authService,
    required this.languageController,
    required this.onGetStarted,
    this.autoPlayInterval = const Duration(seconds: 4),
    this.enableAutoPlay,
  });

  @override
  State<WelcomeLandingScreen> createState() => _WelcomeLandingScreenState();
}

class _WelcomeLandingScreenState extends State<WelcomeLandingScreen> {
  static const double _wideBreakpoint = 900.0;
  static const Color _groundColor = Color(0xFF0F4A42);

  static const TextStyle _slideTitleStyle = TextStyle(
    fontFamily: AppTheme.fontFamily,
    fontFamilyFallback: AppTheme.fontFamilyFallback,
    color: Colors.white,
    fontSize: 30,
    fontWeight: FontWeight.w500,
    height: 1.12,
  );

  static const TextStyle _slideBodyStyle = TextStyle(
    fontFamily: AppTheme.fontFamily,
    fontFamilyFallback: AppTheme.fontFamilyFallback,
    color: AppTheme.pale,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.38,
  );

  static const List<({String titleKey, String bodyKey})> _slides = [
    (
      titleKey: 'landing_slide_1_title',
      bodyKey: 'landing_slide_1_body',
    ),
    (
      titleKey: 'landing_slide_2_title',
      bodyKey: 'landing_slide_2_body',
    ),
    (
      titleKey: 'landing_slide_3_title',
      bodyKey: 'landing_slide_3_body',
    ),
  ];

  final PageController _pageController = PageController();
  Timer? _autoPlayTimer;
  int _activeSlide = 0;
  int _textAnimToken = 0;
  bool _isUserDragging = false;

  bool get _textAnimating => _textAnimToken > 0;

  bool get _shouldAutoPlay =>
      widget.enableAutoPlay ?? (WidgetsBinding.instance is WidgetsFlutterBinding);

  @override
  void initState() {
    super.initState();
    _restartAutoPlayTimer();
  }

  @override
  void didUpdateWidget(covariant WelcomeLandingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.autoPlayInterval != widget.autoPlayInterval ||
        oldWidget.enableAutoPlay != widget.enableAutoPlay) {
      _restartAutoPlayTimer();
    }
  }

  @override
  void dispose() {
    _autoPlayTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _restartAutoPlayTimer() {
    _autoPlayTimer?.cancel();
    _autoPlayTimer = null;
    if (!_shouldAutoPlay) return;
    _autoPlayTimer = Timer.periodic(widget.autoPlayInterval, (_) {
      if (!mounted || _textAnimating || _isUserDragging) return;
      final nextIndex = (_activeSlide + 1) % _slides.length;
      unawaited(
        _selectSlide(
          nextIndex,
          duration: const Duration(milliseconds: 520),
          fromAutoPlay: true,
        ),
      );
    });
  }

  Future<void> _selectSlide(
    int index, {
    bool animateText = true,
    Duration duration = const Duration(milliseconds: 340),
    bool fromAutoPlay = false,
  }) async {
    if (!mounted || index == _activeSlide) return;
    if (!fromAutoPlay) {
      _restartAutoPlayTimer();
    }
    setState(() => _activeSlide = index);
    final curve = fromAutoPlay ? Curves.easeInOutCubic : Curves.easeOutCubic;

    if (animateText && _pageController.hasClients) {
      final token = ++_textAnimToken;
      await _pageController
          .animateToPage(index, duration: duration, curve: curve)
          .whenComplete(() {
        if (token == _textAnimToken) {
          _textAnimToken = 0;
        }
      });
    }
  }

  void _handleLanguageSelected(String lang) {
    widget.languageController.setLanguage(lang);
    if (widget.authService != null) {
      unawaited(
        persistLanguageWithFeedback(
          context: context,
          authService: widget.authService!,
          languageController: widget.languageController,
          lang: lang,
        ),
      );
    }
  }

  double _measureSlidesHeight(
    BuildContext context,
    double maxWidth,
    String Function(String) tr,
  ) {
    final textScaler = MediaQuery.textScalerOf(context);
    final textDirection = Directionality.of(context);
    var maxHeight = 0.0;

    for (final slide in _slides) {
      final titlePainter = TextPainter(
        text: TextSpan(text: tr(slide.titleKey), style: _slideTitleStyle),
        textDirection: textDirection,
        textScaler: textScaler,
      )..layout(maxWidth: maxWidth);

      final bodyPainter = TextPainter(
        text: TextSpan(text: tr(slide.bodyKey), style: _slideBodyStyle),
        textDirection: textDirection,
        textScaler: textScaler,
      )..layout(maxWidth: maxWidth);

      final slideHeight = titlePainter.height + 10.0 + bodyPainter.height + 6.0;
      if (slideHeight > maxHeight) {
        maxHeight = slideHeight;
      }
    }
    return math.max(96.0, maxHeight.ceilToDouble());
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.languageController,
      builder: (context, _) {
        final tr = widget.languageController.tr;

        return Scaffold(
          backgroundColor: _groundColor,
          body: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth > _wideBreakpoint;
              return Stack(
                fit: StackFit.expand,
                children: [
                  DawnDrive(
                    key: const Key('landing_hero_map'),
                    animate: widget.enableAutoPlay ?? true,
                    semanticLabel: tr('landing_map_label'),
                  ),
                  if (isWide)
                    _buildWideOverlay(context, constraints, tr)
                  else
                    _buildNarrowOverlay(context, constraints, tr),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildNarrowOverlay(
    BuildContext context,
    BoxConstraints constraints,
    String Function(String) tr,
  ) {
    final colWidth = math.max(120.0, math.min(constraints.maxWidth, 640.0) - 40.0);
    final slidesHeight = _measureSlidesHeight(context, colWidth, tr);

    return SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: IntrinsicHeight(
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: _buildLanguageSwitcher(),
                          ),
                          const SizedBox(height: 12),
                          _buildWordmark(colWidth, tr),
                        ],
                      ),
                    ),
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.0, 0.22, 1.0],
                      colors: [
                        _groundColor.withValues(alpha: 0.0),
                        _groundColor.withValues(alpha: 0.88),
                        _groundColor,
                      ],
                    ),
                  ),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                        child: _buildMessageBlock(tr, slidesHeight),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWideOverlay(
    BuildContext context,
    BoxConstraints constraints,
    String Function(String) tr,
  ) {
    const double columnWidth = 460.0;
    final leftInset = constraints.maxWidth * 0.08;
    final slidesHeight = _measureSlidesHeight(context, columnWidth, tr);

    return Stack(
      fit: StackFit.expand,
      children: [
        SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: SafeArea(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(leftInset, 28, 24, 28),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: SizedBox(
                      width: columnWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 16),
                            child: _buildWordmark(columnWidth, tr),
                          ),
                          const SizedBox(height: 24),
                          _buildMessageBlock(tr, slidesHeight),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: SafeArea(
            bottom: false,
            left: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 24, 0),
              child: _buildLanguageSwitcher(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWordmark(double columnWidth, String Function(String) tr) {
    final wordmarkWidth = math.min(columnWidth * 0.70, 360.0);
    final wordmarkHeight = wordmarkWidth * 104.0 / 304.0;

    return SizedBox(
      width: wordmarkWidth,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: SafarLogo(
            lang: widget.languageController.lang,
            semanticLabel: tr('app_title'),
            height: wordmarkHeight,
            color: Colors.white,
            dash: AppTheme.brandTeal,
          ),
        ),
      ),
    );
  }

  Widget _buildLanguageSwitcher() {
    return LanguageSwitcher(
      currentLang: widget.languageController.lang,
      onSelected: _handleLanguageSelected,
      trackColor: Colors.white.withValues(alpha: 0.18),
      borderColor: Colors.white.withValues(alpha: 0.28),
      selectedBgColor: Colors.white,
      selectedTextColor: AppTheme.brandTeal,
      unselectedTextColor: Colors.white,
    );
  }

  Widget _buildMessageBlock(String Function(String) tr, double slidesHeight) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: List.generate(_slides.length, (idx) {
            final selected = idx == _activeSlide;
            return GestureDetector(
              key: Key('landing_dot_$idx'),
              onTap: () => _selectSlide(idx),
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.only(right: 8, top: 6, bottom: 10),
                child: Container(
                  width: selected ? 26 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: selected
                        ? AppTheme.accentAmber
                        : AppTheme.pale.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            );
          }),
        ),
        SizedBox(
          height: slidesHeight,
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification is ScrollStartNotification &&
                  notification.dragDetails != null) {
                _isUserDragging = true;
              } else if (notification is ScrollEndNotification &&
                  _isUserDragging) {
                _isUserDragging = false;
                _restartAutoPlayTimer();
              }
              return false;
            },
            child: PageView.builder(
              key: const Key('landing_page_view'),
              controller: _pageController,
              itemCount: _slides.length,
              onPageChanged: (idx) {
                if (_textAnimating) return;
                unawaited(_selectSlide(idx, animateText: false));
              },
              itemBuilder: (context, idx) {
                final slide = _slides[idx];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      tr(slide.titleKey),
                      style: _slideTitleStyle,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      tr(slide.bodyKey),
                      style: _slideBodyStyle,
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 16),
        _buildGetStartedButton(tr),
      ],
    );
  }

  Widget _buildGetStartedButton(String Function(String) tr) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        key: const Key('landing_get_started_btn'),
        onPressed: widget.onGetStarted,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.accentAmber,
          foregroundColor: AppTheme.heroDarkTeal,
          elevation: 0,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          textStyle: const TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontFamilyFallback: AppTheme.fontFamilyFallback,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        child: Text(
          tr('get_started_btn'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
