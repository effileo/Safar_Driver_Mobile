import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

/// Paints the front of the Safar minibus with roof luggage in a 64-unit square.
void _paintMinibusFront(
  Canvas canvas, {
  required Color body,
  required Color glass,
  required Color detail,
}) {
  Paint fill(Color c) => Paint()..color = c;
  RRect box(double l, double t, double w, double h, double r) =>
      RRect.fromRectAndRadius(Rect.fromLTWH(l, t, w, h), Radius.circular(r));

  canvas
    ..drawRRect(box(17, 2, 13, 13, 3), fill(AppTheme.coral))
    ..drawRRect(box(32, 0, 15, 15, 3), fill(AppTheme.accentAmber))
    ..drawRRect(box(8, 48, 10, 16, 2), fill(const Color(0xFF06231F)))
    ..drawRRect(box(46, 48, 10, 16, 2), fill(const Color(0xFF06231F)));

  canvas.drawPath(
    Path()
      ..moveTo(14, 12)
      ..lineTo(50, 12)
      ..quadraticBezierTo(55, 12, 56, 17)
      ..lineTo(60, 36)
      ..lineTo(60, 52)
      ..quadraticBezierTo(60, 57, 55, 57)
      ..lineTo(9, 57)
      ..quadraticBezierTo(4, 57, 4, 52)
      ..lineTo(4, 36)
      ..lineTo(8, 17)
      ..quadraticBezierTo(9, 12, 14, 12)
      ..close(),
    fill(body),
  );

  canvas
    ..drawPath(
      Path()
        ..moveTo(16, 18)
        ..lineTo(48, 18)
        ..quadraticBezierTo(50, 18, 50.5, 20)
        ..lineTo(53, 34)
        ..lineTo(11, 34)
        ..lineTo(13.5, 20)
        ..quadraticBezierTo(14, 18, 16, 18)
        ..close(),
      fill(glass),
    )
    ..drawPath(
      Path()
        ..moveTo(16, 18)
        ..lineTo(26, 18)
        ..lineTo(20, 34)
        ..lineTo(11, 34)
        ..lineTo(13.5, 20)
        ..quadraticBezierTo(14, 18, 16, 18)
        ..close(),
      fill(const Color(0x2EFFFFFF)),
    )
    ..drawCircle(const Offset(14, 45), 4.5, fill(AppTheme.accentAmber))
    ..drawCircle(const Offset(50, 45), 4.5, fill(AppTheme.accentAmber));

  final grille = Paint()
    ..color = detail
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round;
  canvas
    ..drawLine(const Offset(25, 43), const Offset(39, 43), grille)
    ..drawLine(const Offset(25, 48), const Offset(39, 48), grille);
}

/// The Safar minibus mark. White for dark backgrounds, teal for light ones.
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
  final Color color;

  const _SafarMarkPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final onDark = color.computeLuminance() > 0.5;
    canvas
      ..save()
      ..scale(math.min(size.width, size.height) / 64);
    _paintMinibusFront(
      canvas,
      body: color,
      glass: onDark ? AppTheme.brandTeal : AppTheme.pale,
      detail: onDark ? AppTheme.brandTeal : Colors.white,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SafarMarkPainter oldDelegate) =>
      color != oldDelegate.color;
}

/// Safar brand logo: the minibus mark and the name in the chosen language.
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
