import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../shared/widgets/highland.dart';

/// Geometry of the full-page Highlands dawn drive scene for a given viewport.
class DawnDriveLayout {
  final double horizon;
  final double sunRadius;

  /// How high the sun climbs, when something above it must stay clear.
  final double? sunTop;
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
    this.sunTop,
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

  /// Header strip of the sign-in page, its content column [columnWidth] wide.
  factory DawnDriveLayout.header(Size size, double columnWidth) {
    final col = math.min(size.width, columnWidth);
    final left = (size.width - col) / 2;
    const scale = 0.72;
    const roadTop = 184.0;
    const roadHeight = 34.0;
    return DawnDriveLayout(
      horizon: 134,
      sunRadius: 22,
      sunTop: 84,
      groundTop: roadTop,
      roadTop: roadTop,
      roadHeight: roadHeight,
      busScale: scale,
      busRestX: left + (col - 200 * scale) / 2,
      busY: roadTop + roadHeight * 0.48 - 98 * scale,
      acaciaLeftFoot: Offset(left + 34, roadTop),
      acaciaLeftScale: 0.62,
      acaciaRightFoot: Offset(left + col - 30, roadTop - 2),
      acaciaRightScale: 0.5,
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
  /// Null when the scene is only decoration.
  final String? semanticLabel;

  /// Places the scene for a page size; the full landing page by default.
  final DawnDriveLayout Function(Size size) layout;

  const DawnDrive({
    super.key,
    this.animate = true,
    this.loopSky = false,
    this.semanticLabel,
    this.layout = DawnDriveLayout.compute,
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

  /// Where the last page left the sky, so it goes on from page to page.
  static double? _lastPhase;

  /// Normalized eased progress of the minibus (`0.0` at left edge, `1.0` at rest).
  @visibleForTesting
  double get busProgress => Curves.easeOutCubic.transform(_controller.value);

  @visibleForTesting
  double get skyPhase => _sky.value;

  /// Bounding rectangle of the minibus (including roof luggage) for [size] at rest.
  @visibleForTesting
  Rect busRectAtRest(Size size) => widget.layout(size).busRectAt(1.0);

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
      if (!_sky.isAnimating) {
        _sky.value = _lastPhase ?? startPhase;
        _sky.repeat();
      }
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
    if (_sky.isAnimating) _lastPhase = _sky.value;
    _controller.dispose();
    _sky.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scene = RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _DawnDrivePainter(_controller, _sky, widget.layout),
      ),
    );
    if (widget.semanticLabel == null) return ExcludeSemantics(child: scene);
    return Semantics(
      container: true,
      image: true,
      label: widget.semanticLabel,
      excludeSemantics: true,
      child: scene,
    );
  }
}

/// Distance the minibus drives in one day of the scene, in logical pixels.
const double _dayDistance = 3600;

class _DawnDrivePainter extends CustomPainter {
  final Animation<double> progress;
  final Animation<double> sky;
  final DawnDriveLayout Function(Size size) layoutFor;

  _DawnDrivePainter(this.progress, this.sky, this.layoutFor)
      : super(repaint: Listenable.merge([progress, sky]));

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final layout = layoutFor(size);

    // The minibus stays in view while road and trees pass by. One day holds a
    // whole number of rounds, so nothing jumps when the day starts again.
    const margin = 90.0;
    final round = ((size.width + 2 * margin) / roadDashPeriod).ceil() *
        roadDashPeriod;
    final rounds = math.max(1, (_dayDistance / round).round());
    final driven = (sky.value - DawnDriveState.startPhase) * rounds * round;
    double passing(double x) => (x - driven + margin) % round - margin;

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
      highest: layout.sunTop,
      seed: 23,
    );

    for (final (foot, scale) in [
      (layout.acaciaRightFoot, layout.acaciaRightScale),
      (layout.acaciaLeftFoot, layout.acaciaLeftScale),
    ]) {
      paintAcacia(canvas, Offset(passing(foot.dx), foot.dy), scale);
    }
    paintHighlandRoad(
      canvas,
      size.width,
      layout.roadTop,
      height: layout.roadHeight,
      travelled: driven,
    );

    final eased = Curves.easeOutCubic.transform(progress.value);
    final startX = -210.0 * layout.busScale;
    final busX = startX + (layout.busRestX - startX) * eased;

    canvas
      ..save()
      ..translate(
        busX,
        layout.busY + 0.7 * math.sin((sky.value - DawnDriveState.startPhase) * 2 * math.pi * 70),
      );
    paintMinibusSide(
      canvas,
      layout.busScale,
      wheelTurn: driven / (13 * layout.busScale),
    );
    canvas.restore();

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DawnDrivePainter oldDelegate) =>
      progress != oldDelegate.progress ||
      sky != oldDelegate.sky ||
      layoutFor != oldDelegate.layoutFor;
}
