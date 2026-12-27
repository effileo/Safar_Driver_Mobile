import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

/// One minibus facing left in a 64-unit wide space. Windows and wheel arches
/// are real holes, so it works on any background.
Path _minibusPath() {
  RRect window(double left) => RRect.fromRectAndRadius(
        Rect.fromLTWH(left, 12.2, 7.6, 6.8),
        const Radius.circular(1.4),
      );
  Rect circle(double x, double radius) =>
      Rect.fromCircle(center: Offset(x, 27.5), radius: radius);

  final body = Path()
    ..moveTo(60.5, 8)
    ..lineTo(26, 8)
    ..quadraticBezierTo(15, 8, 13, 19)
    ..lineTo(13, 24.5)
    ..quadraticBezierTo(13, 27.5, 16, 27.5)
    ..lineTo(60.5, 27.5)
    ..quadraticBezierTo(62, 27.5, 62, 26)
    ..lineTo(62, 9.5)
    ..quadraticBezierTo(62, 8, 60.5, 8)
    ..close();
  final holes = Path()
    ..moveTo(17.5, 19)
    ..quadraticBezierTo(19, 12.2, 25.5, 12.2)
    ..lineTo(27, 12.2)
    ..lineTo(27, 19)
    ..close()
    ..addRRect(window(30))
    ..addRRect(window(40.4))
    ..addRRect(window(50.8))
    ..addOval(circle(24, 5.6))
    ..addOval(circle(51, 5.6));
  final wheels = Path()
    ..fillType = PathFillType.evenOdd
    ..addOval(circle(24, 4))
    ..addOval(circle(24, 1.4))
    ..addOval(circle(51, 4))
    ..addOval(circle(51, 1.4));
  return Path.combine(PathOperation.difference, body, holes)
    ..fillType = PathFillType.evenOdd
    ..addPath(wheels, Offset.zero);
}

/// The Safar mark: one minibus going and one coming back along a road, which
/// together make an S. The going minibus is white on dark backgrounds and teal
/// on light ones; the returning one is always amber.
class SafarMark extends StatelessWidget {
  final double size;
  final Color color;

  const SafarMark({
    super.key,
    this.size = 32,
    this.color = AppTheme.brandTeal,
  });

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _SafarMarkPainter(color),
      );
}

class _SafarMarkPainter extends CustomPainter {
  static final Path _minibus = _minibusPath();

  final Color color;

  const _SafarMarkPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    Paint fill(Color c) => Paint()..color = c;
    RRect bag(double l, double t, double w, double h) => RRect.fromRectAndRadius(
          Rect.fromLTWH(l, t, w, h),
          const Radius.circular(1.4),
        );
    const headlight = Offset(15.9, 22.8);
    final onDark = color.computeLuminance() > 0.5;

    canvas
      ..save()
      ..scale(math.min(size.width, size.height) / 64)
      ..drawRRect(bag(33, 3.6, 9, 5), fill(AppTheme.coral))
      ..drawRRect(bag(43.5, 1.8, 10, 6.8), fill(AppTheme.accentAmber))
      ..drawPath(_minibus, fill(color))
      ..drawCircle(headlight, 1.6, fill(AppTheme.accentAmber));

    final lane = Paint()
      ..color = onDark ? const Color(0xFFBFE0D8) : color
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round;
    for (var x = 4.0; x < 58; x += 11.4) {
      canvas.drawLine(Offset(x, 35), Offset(x + 6, 35), lane);
    }

    canvas
      ..translate(64, 31)
      ..scale(-1, 1)
      ..drawPath(_minibus, fill(AppTheme.accentAmber))
      ..drawCircle(headlight, 1.6, fill(Colors.white))
      ..restore();
  }

  @override
  bool shouldRepaint(covariant _SafarMarkPainter oldDelegate) =>
      color != oldDelegate.color;
}

/// Safar brand logo: the two-minibus mark and the name in the chosen language.
class SafarLogo extends StatelessWidget {
  final String lang;
  final String semanticLabel;

  /// Height of the mark; the name follows it.
  final double height;
  final Color color;

  const SafarLogo({
    super.key,
    required this.lang,
    required this.semanticLabel,
    this.height = 34,
    this.color = AppTheme.brandTeal,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SafarMark(size: height, color: color),
          SizedBox(width: height * 0.26),
          Flexible(
            child: Text(
              lang == 'AM' ? 'ሳፋር' : 'Safar',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              // Part of the logo, so it keeps its size next to the mark.
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                color: color,
                fontSize: height * (lang == 'AM' ? 0.62 : 0.70),
                fontWeight: FontWeight.w500,
                height: 1.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
