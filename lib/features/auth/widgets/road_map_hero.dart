import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/safar_brand.dart';

/// Animated S-road map hero drawing from Addis Ababa to Hawassa.
class RoadMapHero extends StatefulWidget {
  final bool animate;
  final String semanticLabel;
  final EdgeInsets roadPadding;

  const RoadMapHero({
    super.key,
    this.animate = true,
    required this.semanticLabel,
    this.roadPadding = EdgeInsets.zero,
  });

  @override
  State<RoadMapHero> createState() => RoadMapHeroState();
}

class RoadMapHeroState extends State<RoadMapHero>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _isAnimating = false;

  /// Current normalized position of the minibus along the S-road (`0.04..0.96`
  /// when animating, `0.44` when static).
  @visibleForTesting
  double get busFraction =>
      _isAnimating ? (0.04 + 0.92 * _controller.value) : 0.44;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 16),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant RoadMapHero oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    final shouldAnimate =
        widget.animate && !MediaQuery.disableAnimationsOf(context);
    if (shouldAnimate == _isAnimating) return;
    _isAnimating = shouldAnimate;
    if (shouldAnimate) {
      _controller.repeat();
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shouldAnimate =
        widget.animate && !MediaQuery.disableAnimationsOf(context);

    return Semantics(
      label: widget.semanticLabel,
      image: true,
      excludeSemantics: true,
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                painter: _RoadMapBackgroundPainter(
                  roadPadding: widget.roadPadding,
                ),
              ),
            ),
            RepaintBoundary(
              child: CustomPaint(
                painter: _RoadMapBusPainter(
                  animation: shouldAnimate ? _controller : null,
                  roadPadding: widget.roadPadding,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoadTransform {
  final double scale;
  final double offsetX;
  final double offsetY;

  const _RoadTransform({
    required this.scale,
    required this.offsetX,
    required this.offsetY,
  });

  factory _RoadTransform.compute(Size size, EdgeInsets padding) {
    final availW = math.max(1.0, size.width - padding.horizontal);
    final availH = math.max(1.0, size.height - padding.vertical);
    final scale = math.min(availW / 344.0, availH / 480.0);
    final offsetX = padding.left + (availW - 344.0 * scale) / 2.0;
    final offsetY = padding.top + (availH - 480.0 * scale) / 2.0;
    return _RoadTransform(scale: scale, offsetX: offsetX, offsetY: offsetY);
  }
}

Path _buildHighwayPath() {
  return Path()
    ..moveTo(258, 122)
    ..lineTo(128, 122)
    ..arcToPoint(
      const Offset(128, 250),
      radius: const Radius.circular(64),
      clockwise: false,
    )
    ..lineTo(214, 250)
    ..arcToPoint(
      const Offset(214, 378),
      radius: const Radius.circular(64),
      clockwise: true,
    )
    ..lineTo(84, 378);
}

Path _buildDashedPath(Path source, double dashLength, double gapLength) {
  final dashed = Path();
  for (final metric in source.computeMetrics()) {
    var distance = 0.0;
    while (distance < metric.length) {
      final end = math.min(distance + dashLength, metric.length);
      dashed.addPath(metric.extractPath(distance, end), Offset.zero);
      distance += dashLength + gapLength;
    }
  }
  return dashed;
}

class _RoadMapBackgroundPainter extends CustomPainter {
  final EdgeInsets roadPadding;

  const _RoadMapBackgroundPainter({required this.roadPadding});

  static const Color _groundColor = Color(0xFFD6EBE5);
  static const Color _hillColor = Color(0xFFC3E0D8);
  static const Color _ringColor = Color(0xFFA5D0C5);
  static const Color _lakeColor = Color(0xFF8FCBD0);
  static const Color _rippleColor = Color(0xFFC5E6E8);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    // 1. Pale teal ground filling the full canvas.
    canvas.drawRect(Offset.zero & size, Paint()..color = _groundColor);

    final hillPaint = Paint()..color = _hillColor;
    final bgScaleX = size.width / 344.0;
    final bgScaleY = math.max(size.height / 480.0, 0.75);

    // 2. Top hill band anchored along the top edge.
    canvas.save();
    canvas.scale(bgScaleX, bgScaleY);
    final topHill = Path()
      ..moveTo(0, 0)
      ..lineTo(344, 0)
      ..lineTo(344, 70)
      ..quadraticBezierTo(250, 40, 170, 76)
      ..quadraticBezierTo(90, 112, 0, 90)
      ..close();
    canvas.drawPath(topHill, hillPaint);
    canvas.restore();

    // 3. Bottom hill band anchored along the bottom edge.
    canvas.save();
    canvas.translate(0, size.height - 480.0 * bgScaleY);
    canvas.scale(bgScaleX, bgScaleY);
    final bottomHill = Path()
      ..moveTo(0, 300)
      ..quadraticBezierTo(70, 270, 120, 310)
      ..quadraticBezierTo(170, 350, 344, 300)
      ..lineTo(344, 480)
      ..lineTo(0, 480)
      ..close();
    canvas.drawPath(bottomHill, hillPaint);
    canvas.restore();

    // 4. Contour rings distributed across the full area.
    final ringScale = math.max(size.width / 344.0, size.height / 480.0).clamp(0.75, 1.8);
    _paintRings(
      canvas,
      Offset(size.width * 60.0 / 344.0, size.height * 180.0 / 480.0),
      7,
      0.45,
      ringScale,
    );
    _paintRings(
      canvas,
      Offset(size.width * 300.0 / 344.0, size.height * 330.0 / 480.0),
      7,
      0.45,
      ringScale,
    );

    // 5. Lake anchored at the bottom-right corner.
    final lakeScale = math.max(size.width / 344.0, size.height / 480.0).clamp(0.75, 1.6);
    canvas.save();
    canvas.translate(size.width - 344.0 * lakeScale, size.height - 480.0 * lakeScale);
    canvas.scale(lakeScale);
    final lakePath = Path()
      ..moveTo(216, 420)
      ..cubicTo(240, 398, 300, 402, 330, 424)
      ..cubicTo(360, 446, 352, 470, 344, 480)
      ..lineTo(214, 480)
      ..cubicTo(196, 462, 200, 436, 216, 420)
      ..close();
    canvas.drawPath(lakePath, Paint()..color = _lakeColor);

    final ripplePath = Path()
      ..moveTo(236, 440)
      ..quadraticBezierTo(256, 432, 276, 440)
      ..quadraticBezierTo(296, 448, 316, 440)
      ..moveTo(226, 458)
      ..quadraticBezierTo(246, 450, 266, 458);
    canvas.drawPath(
      ripplePath,
      Paint()
        ..color = _rippleColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    // 6. Outer margin trees positioned proportionally so no area looks bare.
    final outerTreeScale =
        math.max(size.width / 344.0, size.height / 480.0).clamp(0.75, 1.6);
    const outerTrees = <(double x, double y, double r)>[
      (28, 268, 14),
      (50, 284, 9),
      (314, 196, 12),
      (300, 212, 8),
      (24, 350, 11),
      (312, 92, 9),
    ];
    for (final t in outerTrees) {
      _paintTree(
        canvas,
        size.width * t.$1 / 344.0,
        size.height * t.$2 / 480.0,
        t.$3 * outerTreeScale,
      );
    }

    // 7. Giant S-road, inner bay trees, stations, and city names.
    final transform = _RoadTransform.compute(size, roadPadding);
    canvas.save();
    canvas.translate(transform.offsetX, transform.offsetY);
    canvas.scale(transform.scale);

    final roadPath = _buildHighwayPath();

    canvas.save();
    canvas.translate(3, 7);
    canvas.drawPath(
      roadPath,
      Paint()
        ..color = const Color(0x260B3D37)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 42
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    canvas.drawPath(
      roadPath,
      Paint()
        ..color = AppTheme.brandTeal
        ..style = PaintingStyle.stroke
        ..strokeWidth = 42
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawPath(
      _buildDashedPath(roadPath, 13, 11),
      Paint()
        ..color = _groundColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.butt,
    );

    const innerTrees = <(double x, double y, double r)>[
      (196, 186, 13),
      (218, 196, 9),
      (166, 312, 12),
      (148, 322, 8),
    ];
    for (final t in innerTrees) {
      _paintTree(canvas, t.$1, t.$2, t.$3);
    }

    final amberPaint = Paint()..color = AppTheme.accentAmber;
    final whitePaint = Paint()..color = Colors.white;
    for (final center in const <Offset>[Offset(258, 122), Offset(84, 378)]) {
      canvas.drawCircle(center, 29, amberPaint);
      canvas.drawCircle(center, 11, whitePaint);
    }

    _paintCityLabel(canvas, 'Addis Ababa', const Offset(258, 82));
    _paintCityLabel(canvas, 'Hawassa', const Offset(84, 427));

    canvas.restore();
  }

  void _paintRings(
    Canvas canvas,
    Offset center,
    int count,
    double step,
    double baseScale,
  ) {
    final ringPath = Path()
      ..moveTo(-30, 0)
      ..cubicTo(-34, -22, -8, -32, 12, -26)
      ..cubicTo(32, -20, 42, -4, 32, 14)
      ..cubicTo(22, 32, -26, 26, -30, 0)
      ..close();

    for (var i = 0; i < count; i++) {
      final ringFactor = 1.0 + i * step;
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(baseScale);
      canvas.rotate(i * 7.0 * math.pi / 180.0);
      canvas.scale(ringFactor);
      canvas.drawPath(
        ringPath,
        Paint()
          ..color = _ringColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2 / ringFactor,
      );
      canvas.restore();
    }
  }

  void _paintTree(Canvas canvas, double x, double y, double r) {
    final offset = r / 12.0;
    canvas.drawCircle(
      Offset(x + 3 * offset, y + 4 * offset),
      r,
      Paint()..color = const Color(0x220B3D37),
    );
    canvas.drawCircle(Offset(x, y), r, Paint()..color = const Color(0xFF5FA898));
    canvas.drawCircle(
      Offset(x - r * 0.25, y - r * 0.25),
      r * 0.55,
      Paint()..color = const Color(0xFF7DBDAE),
    );
  }

  void _paintCityLabel(Canvas canvas, String text, Offset baselineCenter) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontFamilyFallback: AppTheme.fontFamilyFallback,
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: AppTheme.heroDarkTeal,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final baseline =
        tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    tp.paint(
      canvas,
      Offset(
        baselineCenter.dx - tp.width / 2,
        baselineCenter.dy - baseline,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant _RoadMapBackgroundPainter oldDelegate) =>
      roadPadding != oldDelegate.roadPadding;
}

class _RoadMapBusPainter extends CustomPainter {
  final Animation<double>? animation;
  final EdgeInsets roadPadding;

  _RoadMapBusPainter({
    required this.animation,
    required this.roadPadding,
  }) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final transform = _RoadTransform.compute(size, roadPadding);
    final fraction =
        animation == null ? 0.44 : (0.04 + 0.92 * animation!.value);
    final roadPath = _buildHighwayPath();
    final metrics = roadPath.computeMetrics().toList();
    if (metrics.isEmpty) return;

    final metric = metrics.first;
    final tangent = metric.getTangentForOffset(metric.length * fraction);
    if (tangent == null) return;

    canvas.save();
    canvas.translate(transform.offsetX, transform.offsetY);
    canvas.scale(transform.scale);
    canvas.translate(tangent.position.dx, tangent.position.dy);
    canvas.rotate(math.atan2(tangent.vector.dy, tangent.vector.dx));
    paintMinibus(canvas, 1.05);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RoadMapBusPainter oldDelegate) =>
      animation != oldDelegate.animation ||
      roadPadding != oldDelegate.roadPadding;
}
