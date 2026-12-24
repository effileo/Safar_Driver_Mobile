import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/language_switcher.dart';
import '../../../shared/widgets/safar_brand.dart';
import '../services/auth_service.dart';
import '../widgets/road_map_hero.dart';

/// Light-teal editorial Landing Screen featuring the animated Addis Ababa to
/// Hawassa S-road map and synced value-proposition slides.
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
  static const double _wideBreakpoint = 840.0;
  static const double _panelOverlap = 34.0;
  static const double _minVisibleMapHeight = 220.0;
  static const Color _mapTopHillColor = Color(0xFFC3E0D8);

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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.languageController,
      builder: (context, _) {
        final tr = widget.languageController.tr;

        return Scaffold(
          backgroundColor: Colors.white,
          body: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= _wideBreakpoint) {
                return _buildWideLayout(context, tr);
              }
              return _buildNarrowLayout(context, constraints, tr);
            },
          ),
        );
      },
    );
  }

  Widget _buildNarrowLayout(
    BuildContext context,
    BoxConstraints constraints,
    String Function(String) tr,
  ) {
    final topSafe = MediaQuery.paddingOf(context).top;
    // Top safe inset + 12 top margin + 38 switcher height + 12 bottom breathing room.
    final topOverlayInset = topSafe + 62.0;

    return SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: IntrinsicHeight(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: _minVisibleMapHeight,
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      const SizedBox(
                        width: double.infinity,
                        height: _minVisibleMapHeight,
                      ),
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        bottom: -_panelOverlap,
                        child: RoadMapHero(
                          key: const Key('landing_hero_map'),
                          animate: _shouldAutoPlay,
                          semanticLabel: tr('landing_map_label'),
                          roadPadding: EdgeInsets.only(
                            top: topOverlayInset,
                            bottom: _panelOverlap,
                          ),
                        ),
                      ),
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: SafeArea(
                          bottom: false,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                            child: _buildTopBar(tr),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(_panelOverlap),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 24, 24, 22),
                        child: _buildPanelBody(tr),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWideLayout(
    BuildContext context,
    String Function(String) tr,
  ) {
    final topSafe = MediaQuery.paddingOf(context).top;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 6,
          child: Stack(
            fit: StackFit.expand,
            children: [
              RoadMapHero(
                key: const Key('landing_hero_map'),
                animate: _shouldAutoPlay,
                semanticLabel: tr('landing_map_label'),
                roadPadding: EdgeInsets.only(top: topSafe + 58.0),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  bottom: false,
                  right: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _buildLogo(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          flex: 5,
          child: Container(
            color: Colors.white,
            child: SafeArea(
              left: false,
              child: LayoutBuilder(
                builder: (context, panelConstraints) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 20,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: math.max(0.0, panelConstraints.maxHeight - 40),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: Alignment.centerRight,
                            child: _buildLanguageSwitcher(),
                          ),
                          Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 440),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 24,
                                ),
                                child: _buildPanelBody(tr),
                              ),
                            ),
                          ),
                          const SizedBox.shrink(),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLogo() {
    return SafarLogo(
      lang: widget.languageController.lang,
      semanticLabel: widget.languageController.tr('app_title'),
      height: 34,
      dash: _mapTopHillColor,
    );
  }

  Widget _buildLanguageSwitcher() {
    return LanguageSwitcher(
      currentLang: widget.languageController.lang,
      onSelected: _handleLanguageSelected,
    );
  }

  Widget _buildTopBar(String Function(String) tr) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: SafarLogo(
              lang: widget.languageController.lang,
              semanticLabel: tr('app_title'),
              height: 34,
              dash: _mapTopHillColor,
            ),
          ),
        ),
        const SizedBox(width: 8),
        _buildLanguageSwitcher(),
      ],
    );
  }

  Widget _buildPanelBody(String Function(String) tr) {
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
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: selected ? 26 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: selected ? AppTheme.brandTeal : AppTheme.pale,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            );
          }),
        ),
        SizedBox(
          height: 200,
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
                unawaited(
                  _selectSlide(
                    idx,
                    animateText: false,
                  ),
                );
              },
              itemBuilder: (context, idx) {
                final slide = _slides[idx];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      tr(slide.titleKey),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 30,
                        fontWeight: FontWeight.w400,
                        height: 1.12,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      tr(slide.bodyKey),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 16,
                        height: 1.4,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 14),
        _buildGetStartedButton(tr),
      ],
    );
  }

  Widget _buildGetStartedButton(String Function(String) tr) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        key: const Key('landing_get_started_btn'),
        onPressed: widget.onGetStarted,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.brandTeal,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          textStyle: const TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontFamilyFallback: AppTheme.fontFamilyFallback,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: CustomPaint(
                size: const Size(30, 15),
                painter: const _ButtonMinibusPainter(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 36),
              child: Text(
                tr('get_started_btn'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ButtonMinibusPainter extends CustomPainter {
  const _ButtonMinibusPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    paintMinibus(canvas, size.width / 50.0);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ButtonMinibusPainter oldDelegate) => false;
}
