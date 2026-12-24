import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/highland.dart';

/// Scale applied to [paintMinibusSide] on the settlement mountain climb.
const double climbBusScale = 0.52;

const List<Offset> _climbStops = <Offset>[
  Offset(0.00, 0.00),
  Offset(0.28, 0.24),
  Offset(0.52, 0.42),
  Offset(0.76, 0.70),
  Offset(1.00, 1.00),
];

({double xOffset, double startX, double endX, double startY, double endY})
    _climbFrame(Size size) {
  final contentW = math.min(size.width, 640.0);
  final xOffset = (size.width - contentW) / 2.0;
  final inset = math.min(76.0, contentW * 0.25);
  return (
    xOffset: xOffset,
    startX: xOffset + inset,
    endX: xOffset + contentW - inset,
    startY: size.height * 0.80,
    endY: size.height * 0.45,
  );
}

/// Pure road position for the minibus at progress [fraction] in `0..1` inside
/// [size]. Monotonic in x across `[0, 1]`.
Offset climbPoint(Size size, double fraction) {
  if (size.width <= 0 || size.height <= 0) return Offset.zero;
  final f = fraction.isNaN ? 0.0 : fraction.clamp(0.0, 1.0).toDouble();
  final frame = _climbFrame(size);

  var v = _climbStops.last.dy;
  for (var i = 0; i < _climbStops.length - 1; i++) {
    final a = _climbStops[i];
    final b = _climbStops[i + 1];
    if (f <= b.dx) {
      final span = b.dx - a.dx;
      final t = span <= 0 ? 0.0 : (f - a.dx) / span;
      v = a.dy + (b.dy - a.dy) * t;
      break;
    }
  }

  return Offset(
    frame.startX + (frame.endX - frame.startX) * f,
    frame.startY + (frame.endY - frame.startY) * v,
  );
}

/// Dusk highland landscape with a mountain climb road showing settlement
/// progress [fraction]. When [showProgress] is false (no selected trip or total
/// 0), the scene renders the empty dusk road without bus, flag, or semantics.
class ClimbScene extends StatelessWidget {
  final double fraction;
  final bool showProgress;
  final String? semanticLabel;

  const ClimbScene(
    this.fraction, {
    super.key,
    this.showProgress = true,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final clamped =
        fraction.isNaN ? 0.0 : fraction.clamp(0.0, 1.0).toDouble();
    return HighlandScene(
      time: DayTime.dusk,
      horizon: 186,
      sunRadius: 28,
      seed: 3,
      sun: (size) {
        final contentW = math.min(size.width, 640.0);
        final xOffset = (size.width - contentW) / 2.0;
        return Offset(xOffset + contentW * 0.25, 148);
      },
      repaintKey: Object.hash(clamped, showProgress),
      semanticLabel: showProgress ? semanticLabel : null,
      foreground: (canvas, size) => _paintClimb(canvas, size, clamped),
    );
  }

  void _paintClimb(Canvas canvas, Size size, double f) {
    final frame = _climbFrame(size);
    final roadPoints = <Offset>[
      for (final stop in _climbStops) climbPoint(size, stop.dx),
    ];

    // Mountain slope rising to the right.
    final slope = Path()
      ..moveTo(-12, size.height + 12)
      ..lineTo(-12, frame.startY + 16)
      ..lineTo(frame.xOffset, frame.startY + 8);
    for (final pt in roadPoints) {
      slope.lineTo(pt.dx, pt.dy - 6);
    }
    slope
      ..lineTo(frame.endX + 26, frame.endY - 12)
      ..lineTo(size.width + 12, frame.endY - 6)
      ..lineTo(size.width + 12, size.height + 12)
      ..close();
    canvas.drawPath(slope, Paint()..color = AppTheme.heroDarkTeal);

    // Full climb road.
    final roadPath = Path()
      ..moveTo(-12, frame.startY + 22)
      ..lineTo(frame.xOffset, frame.startY + 14);
    for (final pt in roadPoints) {
      roadPath.lineTo(pt.dx, pt.dy);
    }
    canvas.drawPath(
      roadPath,
      Paint()
        ..color = const Color(0xFF082A26)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 22
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    final busPoint = climbPoint(size, f);

    // Amber travelled portion up to the minibus.
    if (showProgress && f > 0) {
      final travelled = Path()
        ..moveTo(-12, frame.startY + 22)
        ..lineTo(frame.xOffset, frame.startY + 14)
        ..lineTo(frame.startX, frame.startY);
      for (var i = 1; i < _climbStops.length; i++) {
        if (_climbStops[i].dx < f) {
          travelled.lineTo(roadPoints[i].dx, roadPoints[i].dy);
        }
      }
      travelled.lineTo(busPoint.dx, busPoint.dy);
      canvas.drawPath(
        travelled,
        Paint()
          ..color = AppTheme.accentAmber
          ..style = PaintingStyle.stroke
          ..strokeWidth = 22
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // White centreline dashes.
    canvas.drawPath(
      highlandDashes(roadPath, 12, 10),
      Paint()
        ..color = const Color(0xD9FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.butt,
    );

    if (!showProgress) return;

    // Summit flag.
    final flagBase = Offset(frame.endX + 26, frame.endY - 12);
    final flagTop = Offset(flagBase.dx, flagBase.dy - 48);
    canvas.drawLine(
      flagBase,
      flagTop,
      Paint()
        ..color = Colors.white
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    final pennant = Path()
      ..moveTo(flagTop.dx, flagTop.dy)
      ..lineTo(flagTop.dx + 28, flagTop.dy + 9)
      ..lineTo(flagTop.dx, flagTop.dy + 20)
      ..close();
    canvas.drawPath(pennant, Paint()..color = AppTheme.accentAmber);

    // Minibus standing on the road rotated along the slope.
    const eps = 0.004;
    final pA = climbPoint(size, math.max(0.0, f - eps));
    final pB = climbPoint(size, math.min(1.0, f + eps));
    final angle = math.atan2(pB.dy - pA.dy, pB.dx - pA.dx);

    canvas
      ..save()
      ..translate(busPoint.dx, busPoint.dy - 2)
      ..rotate(angle)
      ..translate(
        -minibusSideSize.width * climbBusScale / 2,
        -minibusSideSize.height * climbBusScale,
      );
    paintMinibusSide(canvas, climbBusScale);
    canvas.restore();
  }
}
