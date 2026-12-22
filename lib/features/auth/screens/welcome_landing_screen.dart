import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../shared/widgets/language_switcher.dart';
import '../services/auth_service.dart';

/// Pictorial editorial Landing Screen with synced moving hero images
/// and electric-lime (#A8F002) pill indicator on pure black (#000000).
class WelcomeLandingScreen extends StatefulWidget {
  final AuthService? authService;
  final LanguageController languageController;
  final VoidCallback onGetStarted;
  final VoidCallback onOpenUssdSimulator;
  final Duration autoPlayInterval;
  final bool? enableAutoPlay;

  const WelcomeLandingScreen({
    super.key,
    this.authService,
    required this.languageController,
    required this.onGetStarted,
    required this.onOpenUssdSimulator,
    this.autoPlayInterval = const Duration(seconds: 4),
    this.enableAutoPlay,
  });

  @override
  State<WelcomeLandingScreen> createState() => _WelcomeLandingScreenState();
}

class _WelcomeLandingScreenState extends State<WelcomeLandingScreen> {
  static const Color _lime = Color(0xFFA8F002);
  static const Color _dotInactive = Color(0xFF444448);
  static const Color _surfaceDark = Color(0xFF141416);
  static const Color _elevatedDark = Color(0xFF1E1E22);
  static const Color _borderDark = Color(0xFF2C2C32);
  static const Color _mutedLight = Color(0xFFA1A1AA);

  static const List<({String asset, String titleKey, String bodyKey})> _slides = [
    (
      asset: 'assets/images/safar_minibus_lime_hero.jpg',
      titleKey: 'landing_slide_1_title',
      bodyKey: 'landing_slide_1_body',
    ),
    (
      asset: 'assets/images/safar_minibus_lime_night.jpg',
      titleKey: 'landing_slide_2_title',
      bodyKey: 'landing_slide_2_body',
    ),
    (
      asset: 'assets/images/safar_minibus_lime_storm.jpg',
      titleKey: 'landing_slide_3_title',
      bodyKey: 'landing_slide_3_body',
    ),
  ];

  final PageController _heroController = PageController();
  final PageController _pageController = PageController();
  Timer? _autoPlayTimer;
  int _activeSlide = 0;
  double _dragOffset = 0;
  int _heroAnimToken = 0;
  int _textAnimToken = 0;
  bool _isUserDragging = false;

  bool get _heroAnimating => _heroAnimToken > 0;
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
    _heroController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _restartAutoPlayTimer() {
    _autoPlayTimer?.cancel();
    _autoPlayTimer = null;
    if (!_shouldAutoPlay) return;
    _autoPlayTimer = Timer.periodic(widget.autoPlayInterval, (_) {
      if (!mounted || _heroAnimating || _textAnimating || _isUserDragging) return;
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
    bool animateHero = true,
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

    final futures = <Future<void>>[];
    if (animateHero && _heroController.hasClients) {
      final token = ++_heroAnimToken;
      futures.add(
        _heroController
            .animateToPage(index, duration: duration, curve: curve)
            .whenComplete(() {
          if (token == _heroAnimToken) {
            _heroAnimToken = 0;
          }
        }),
      );
    }
    if (animateText && _pageController.hasClients) {
      final token = ++_textAnimToken;
      futures.add(
        _pageController
            .animateToPage(index, duration: duration, curve: curve)
            .whenComplete(() {
          if (token == _textAnimToken) {
            _textAnimToken = 0;
          }
        }),
      );
    }
    if (futures.isNotEmpty) {
      await Future.wait(futures);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.languageController,
      builder: (context, _) {
        final tr = widget.languageController.tr;

        return Scaffold(
          backgroundColor: Colors.black,
          body: LayoutBuilder(
            builder: (context, constraints) {
              final heroHeight = math.max(255.0, constraints.maxHeight * 0.58);

              return Stack(
                children: [
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: heroHeight,
                    child: _buildHeroCarousel(),
                  ),
                  SafeArea(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildTopBar(tr),
                              const Spacer(),
                              _buildEditorialContent(tr),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildHeroCarousel() {
    return Stack(
      fit: StackFit.expand,
      children: [
        NotificationListener<ScrollNotification>(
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
            key: const Key('landing_hero_page_view'),
            controller: _heroController,
            itemCount: _slides.length,
            onPageChanged: (idx) {
              if (_heroAnimating) return;
              unawaited(
                _selectSlide(
                  idx,
                  animateHero: false,
                  animateText: true,
                ),
              );
            },
            itemBuilder: (context, idx) {
              return Image.asset(
                _slides[idx].asset,
                key: Key('landing_hero_slide_$idx'),
                fit: BoxFit.cover,
                alignment: const Alignment(0, -0.05),
                errorBuilder: (_, _, _) => Container(
                  color: Colors.black,
                  child: Center(
                    child: Icon(
                      Icons.airport_shuttle_rounded,
                      size: 88,
                      color: _lime.withValues(alpha: 0.25),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        IgnorePointer(
          child: Align(
            alignment: Alignment.topCenter,
            child: Container(
              height: 110,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.65),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ),
        IgnorePointer(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              height: 170,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.54, 1.0],
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.88),
                    Colors.black,
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTopBar(String Function(String) tr) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: _surfaceDark.withValues(alpha: 0.84),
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
        LanguageSwitcher(
          currentLang: widget.languageController.lang,
          trackColor: _surfaceDark.withValues(alpha: 0.85),
          borderColor: _borderDark,
          selectedBgColor: _lime,
          selectedTextColor: Colors.black,
          unselectedTextColor: Colors.white,
          onSelected: (lang) {
            widget.languageController.setLanguage(lang);
            if (widget.authService != null) {
              unawaited(widget.authService!.updateLanguage(lang));
            }
          },
        ),
      ],
    );
  }

  Widget _buildEditorialContent(String Function(String) tr) {
    return Column(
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
                    color: selected ? _lime : _dotInactive,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            );
          }),
        ),
        SizedBox(
          height: 124,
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
                    animateHero: true,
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
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      height: 1.18,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tr(slide.bodyKey),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _mutedLight,
                      fontSize: 13.5,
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
        _buildGetStartedPill(tr),
        const SizedBox(height: 10),
        Center(
          child: TextButton.icon(
            key: const Key('landing_ussd_btn'),
            onPressed: widget.onOpenUssdSimulator,
            icon: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: _elevatedDark,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: _borderDark),
              ),
              child: const Icon(
                Icons.dialpad_rounded,
                size: 14,
                color: _lime,
              ),
            ),
            label: Text(
              tr('offline_dial_link'),
              style: const TextStyle(
                color: _mutedLight,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGetStartedPill(String Function(String) tr) {
    return GestureDetector(
      onHorizontalDragUpdate: (details) {
        setState(() {
          _dragOffset = (_dragOffset + details.delta.dx).clamp(0.0, 120.0);
        });
      },
      onHorizontalDragEnd: (_) {
        if (_dragOffset >= 48) {
          widget.onGetStarted();
        }
        setState(() => _dragOffset = 0);
      },
      child: Material(
        color: _surfaceDark,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          key: const Key('landing_get_started_btn'),
          borderRadius: BorderRadius.circular(999),
          onTap: widget.onGetStarted,
          child: Container(
            height: 58,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: _borderDark),
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  transform: Matrix4.translationValues(_dragOffset, 0, 0),
                  width: 46,
                  height: 46,
                  decoration: const BoxDecoration(
                    color: _lime,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.airport_shuttle_rounded,
                    color: Colors.black,
                    size: 22,
                  ),
                ),
                Expanded(
                  child: Text(
                    tr('get_started_btn'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: _mutedLight.withValues(alpha: 0.55),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: Colors.white,
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: _lime,
                      ),
                    ],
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
