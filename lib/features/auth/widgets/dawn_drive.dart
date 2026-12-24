import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../shared/widgets/highland.dart';

/// Geometry of the full-page Highlands dawn drive scene for a given viewport.
class DawnDriveLayout {
  final double horizon;
  final double sunRadius;
  final double groundTop;
  final double roadTop;
  final double roadHeight;
  final double busScale;
  final double busRestX;
  final double busY;
  final Offset acaciaLeftFoot;
  final double acaciaLeftScale;
  final Offset acaciaRightFoot;
  final double acaciaRightScale;

  const DawnDriveLayout({
    required this.horizon,
    required this.sunRadius,
    required this.groundTop,
    required this.roadTop,
    required this.roadHeight,
    required this.busScale,
    required this.busRestX,
    required this.busY,
    required this.acaciaLeftFoot,
    required this.acaciaLeftScale,
    required this.acaciaRightFoot,
    required this.acaciaRightScale,
  });

  factory DawnDriveLayout.compute(Size size) {
    final w = size.width;
    final h = size.height;
    final isWide = w > 900.0;

    final horizon = isWide ? h * 0.48 : h * 0.46;
    final groundTop = horizon + h * 0.12;
    final roadHeight = isWide ? 62.0 : (h * 0.072).clamp(44.0, 62.0);
    final roadTop = groundTop + (isWide ? 6.0 : 4.0);

    final sunRadius = isWide
        ? (h * 0.08).clamp(32.0, 72.0)
        : (h * 0.068).clamp(28.0, 56.0);

    final double busRestX;
    final double busScale;
    if (isWide) {
      final rawRestX = w * 0.62;
      final maxScale = math.max(0.5, (w - rawRestX - 12.0) / 200.0);
      busScale = math.min(1.9, maxScale);
      busRestX = math.min(rawRestX, w - 200.0 * busScale - 8.0);
    } else {
      busScale = (w / 390.0 * 1.18).clamp(0.85, 1.24);
      busRestX = ((w - 200.0 * busScale) * 0.48).clamp(8.0, math.max(8.0, w - 200.0 * busScale - 8.0));
    }

    final wheelsY = roadTop + roadHeight * 0.48;
    final busY = wheelsY - 98.0 * busScale;

    final acaciaLeftFoot = isWide
        ? Offset(w * 0.54, groundTop + 4.0)
        : Offset(w * 0.13, groundTop + 3.0);
    final acaciaLeftScale =
        isWide ? 1.15 : (w / 390.0 * 1.05).clamp(0.75, 1.15);

    final acaciaRightFoot = isWide
        ? Offset(w * 0.93, groundTop - 2.0)
        : Offset(w * 0.87, groundTop - 5.0);
    final acaciaRightScale =
        isWide ? 0.90 : (w / 390.0 * 0.80).clamp(0.60, 0.90);

    return DawnDriveLayout(
      horizon: horizon,
      sunRadius: sunRadius,
      groundTop: groundTop,
      roadTop: roadTop,
      roadHeight: roadHeight,
      busScale: busScale,
      busRestX: busRestX,
      busY: busY,
      acaciaLeftFoot: acaciaLeftFoot,
      acaciaLeftScale: acaciaLeftScale,
      acaciaRightFoot: acaciaRightFoot,
      acaciaRightScale: acaciaRightScale,
    );
  }

  /// Bounding box of the minibus (including roof luggage) at [progress] (`0..1`).
  Rect busRectAt(double progress) {
    final startX = -210.0 * busScale;
    final x = startX + (busRestX - startX) * progress;
    return Rect.fromLTWH(
      x,
      busY - 9.0 * busScale,
      200.0 * busScale,
      107.0 * busScale,
    );
  }
}

/// Full-page Ethiopian highlands dawn drive with a minibus entering from the left.
class DawnDrive extends StatefulWidget {
  final bool animate;

  /// Keeps the sun, moon and sky moving for as long as the page is open.
  final bool loopSky;
  final String semanticLabel;

  const DawnDrive({
    super.key,
    this.animate = true,
    this.loopSky = false,
    required this.semanticLabel,
  });

  @override
  State<DawnDrive> createState() => DawnDriveState();
}

class DawnDriveState extends State<DawnDrive>
    with TickerProviderStateMixin {
  /// One full day of sun, dusk, moon and dawn.
  static const Duration dayLength = Duration(seconds: 48);

  /// Shortly after sunrise: the first picture, and the still one.
  static const double startPhase = 0.06;

  late final AnimationController _controller;
  late final AnimationController _sky;
  bool _started = false;

  /// Normalized eased progress of the minibus (`0.0` at left edge, `1.0` at rest).
  @visibleForTesting
  double get busProgress => Curves.easeOutCubic.transform(_controller.value);

  @visibleForTesting
  double get skyPhase => _sky.value;

  /// Bounding rectangle of the minibus (including roof luggage) for [size] at rest.
  @visibleForTesting
  Rect busRectAtRest(Size size) => DawnDriveLayout.compute(size).busRectAt(1.0);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _sky = AnimationController(
      vsync: this,
      duration: dayLength,
      value: startPhase,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant DawnDrive oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate ||
        oldWidget.loopSky != widget.loopSky) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (widget.loopSky && widget.animate && !disableAnimations) {
      if (!_sky.isAnimating) _sky.repeat();
    } else {
      _sky
        ..stop()
        ..value = startPhase;
    }
    if (!widget.animate || disableAnimations) {
      _controller.value = 1.0;
      _started = true;
      return;
    }
    if (!_started) {
      _started = true;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _sky.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      image: true,
      label: widget.semanticLabel,
      excludeSemantics: true,
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _DawnDrivePainter(_controller, _sky),
        ),
      ),
    );
  }
}

class _DawnDrivePainter extends CustomPainter {
  final Animation<double> progress;
  final Animation<double> sky;

  _DawnDrivePainter(this.progress, this.sky)
      : super(repaint: Listenable.merge([progress, sky]));

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final layout = DawnDriveLayout.compute(size);

    canvas
      ..save()
      ..clipRect(Offset.zero & size);

    paintHighlandsDay(
      canvas,
      size,
      phase: sky.value,
      horizon: layout.horizon,
      topShade: math.min(size.height * 0.30, layout.horizon * 0.7),
      sunRadius: layout.sunRadius,
      seed: 23,
    );

    paintAcacia(canvas, layout.acaciaLeftFoot, layout.acaciaLeftScale);
    paintAcacia(canvas, layout.acaciaRightFoot, layout.acaciaRightScale);
    paintHighlandRoad(
      canvas,
      size.width,
      layout.roadTop,
      height: layout.roadHeight,
    );

    final eased = Curves.easeOutCubic.transform(progress.value);
    final startX = -210.0 * layout.busScale;
    final busX = startX + (layout.busRestX - startX) * eased;

    canvas
      ..save()
      ..translate(busX, layout.busY);
    paintMinibusSide(canvas, layout.busScale, luggage: true);
    canvas.restore();

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DawnDrivePainter oldDelegate) =>
      progress != oldDelegate.progress || sky != oldDelegate.sky;
}
