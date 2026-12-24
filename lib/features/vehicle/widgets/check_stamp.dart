import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/highland.dart';
import '../models/vehicle_model.dart';

/// Circular compliance stamp showing only a tick, cross, or dash mark.
class CheckStamp extends StatelessWidget {
  final AprCheckStatus status;
  final double size;

  /// Tilt in radians applied only when [status] is [AprCheckStatus.passed].
  final double angle;

  const CheckStamp({
    super.key,
    required this.status,
    this.size = 92,
    this.angle = -0.1,
  });

  /// Status colour for both the stamp ring/mark and its accompanying status text.
  static Color colorFor(AprCheckStatus status) => switch (status) {
        AprCheckStatus.passed => AppTheme.successFg,
        AprCheckStatus.failed => AppTheme.dangerFg,
        AprCheckStatus.neutral => AppTheme.textMuted,
      };

  @override
  Widget build(BuildContext context) {
    final tilt = status == AprCheckStatus.passed ? angle : 0.0;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _CheckStampPainter(
            status: status,
            color: colorFor(status),
            angle: tilt,
          ),
        ),
      ),
    );
  }
}

class _CheckStampPainter extends CustomPainter {
  final AprCheckStatus status;
  final Color color;
  final double angle;

  const _CheckStampPainter({
    required this.status,
    required this.color,
    required this.angle,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    if (s <= 0) return;
    final k = s / 92.0;

    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..rotate(angle);

    if (status == AprCheckStatus.neutral) {
      final ring = Path()
        ..addOval(Rect.fromCircle(center: Offset.zero, radius: 42 * k));
      canvas.drawPath(
        highlandDashes(ring, 5 * k, 4 * k),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 * k
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        Offset(-14 * k, 0),
        Offset(14 * k, 0),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.6 * k
          ..strokeCap = StrokeCap.round,
      );
    } else {
      canvas.drawCircle(
        Offset.zero,
        44 * k,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 * k,
      );
      final inner = Path()
        ..addOval(Rect.fromCircle(center: Offset.zero, radius: 37 * k));
      canvas.drawPath(
        highlandDashes(inner, 3 * k, 3 * k),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2 * k,
      );

      final markPaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.2 * k
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      if (status == AprCheckStatus.passed) {
        final tick = Path()
          ..moveTo(-14 * k, 1 * k)
          ..lineTo(-4 * k, 11 * k)
          ..lineTo(15 * k, -10 * k);
        canvas.drawPath(tick, markPaint);
      } else {
        canvas
          ..drawLine(Offset(-11 * k, -11 * k), Offset(11 * k, 11 * k), markPaint)
          ..drawLine(Offset(11 * k, -11 * k), Offset(-11 * k, 11 * k), markPaint);
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CheckStampPainter oldDelegate) =>
      status != oldDelegate.status ||
      color != oldDelegate.color ||
      angle != oldDelegate.angle;
}
