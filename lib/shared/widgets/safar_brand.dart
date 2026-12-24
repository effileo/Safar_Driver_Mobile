import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

/// Builds a dashed version of [source] using [PathMetrics].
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

/// Paints the Safar S-road mark with station endpoints in SVG 122-unit space.
void _paintRoad(Canvas canvas, Color roadColor, Color dashColor) {
  final roadPath = Path()
    ..moveTo(64, 22)
    ..lineTo(38, 22)
    ..arcToPoint(
      const Offset(38, 61),
      radius: const Radius.circular(19.5),
      clockwise: false,
    )
    ..lineTo(46, 61)
    ..arcToPoint(
      const Offset(46, 100),
      radius: const Radius.circular(19.5),
      clockwise: true,
    )
    ..lineTo(18, 100);

  canvas.drawPath(
    roadPath,
    Paint()
      ..color = roadColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round,
  );

  final dashSource = Path()
    ..moveTo(55, 22)
    ..lineTo(38, 22)
    ..arcToPoint(
      const Offset(38, 61),
      radius: const Radius.circular(19.5),
      clockwise: false,
    )
    ..lineTo(46, 61)
    ..arcToPoint(
      const Offset(46, 100),
      radius: const Radius.circular(19.5),
      clockwise: true,
    )
    ..lineTo(28, 100);

  canvas.drawPath(
    _buildDashedPath(dashSource, 6, 5),
    Paint()
      ..color = dashColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.butt,
  );

  final amberPaint = Paint()..color = AppTheme.accentAmber;
  final corePaint = Paint()..color = roadColor;
  const stations = <Offset>[Offset(64, 22), Offset(18, 100)];
  for (final center in stations) {
    canvas.drawCircle(center, 10.5, amberPaint);
    canvas.drawCircle(center, 4, corePaint);
  }
}

/// Paints a top-down minibus centred on `(0, 0)` facing right (`+x`).
void paintMinibus(Canvas canvas, double scale) {
  canvas.save();
  canvas.scale(scale);

  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(-23, -8, 50, 24),
      const Radius.circular(8),
    ),
    Paint()..color = const Color(0x330B3D37),
  );

  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(-25, -12, 50, 24),
      const Radius.circular(8),
    ),
    Paint()..color = Colors.white,
  );

  final windshield = Path()
    ..moveTo(12, -10)
    ..quadraticBezierTo(20, -10, 20, 0)
    ..quadraticBezierTo(20, 10, 12, 10)
    ..quadraticBezierTo(15, 0, 12, -10)
    ..close();
  canvas.drawPath(windshield, Paint()..color = AppTheme.heroDarkTeal);

  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(-20, -8, 26, 16),
      const Radius.circular(4),
    ),
    Paint()..color = AppTheme.accentAmber,
  );

  final stripePaint = Paint()
    ..color = Colors.white
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;
  canvas.drawLine(const Offset(-11, -8), const Offset(-11, 8), stripePaint);
  canvas.drawLine(const Offset(-3, -8), const Offset(-3, 8), stripePaint);

  canvas.restore();
}

/// The Safar S-road mark alone.
class SafarMark extends StatelessWidget {
  final double size;
  final Color road;
  final Color dash;

  const SafarMark({
    super.key,
    this.size = 32,
    this.road = AppTheme.brandTeal,
    this.dash = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _SafarMarkPainter(road: road, dash: dash),
    );
  }
}

class _SafarMarkPainter extends CustomPainter {
  final Color road;
  final Color dash;

  const _SafarMarkPainter({
    required this.road,
    required this.dash,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(math.min(size.width, size.height) / 108.0);
    canvas.translate(-41, -61);
    _paintRoad(canvas, road, dash);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SafarMarkPainter oldDelegate) =>
      road != oldDelegate.road || dash != oldDelegate.dash;
}

/// Rounded square Safar app icon with white road mark on brand teal.
class SafarAppIcon extends StatelessWidget {
  final double size;

  const SafarAppIcon({
    super.key,
    this.size = 32,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: const _SafarAppIconPainter(),
    );
  }
}

class _SafarAppIconPainter extends CustomPainter {
  const _SafarAppIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    canvas.save();
    canvas.scale(s / 122.0);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 122, 122),
        const Radius.circular(32),
      ),
      Paint()..color = AppTheme.brandTeal,
    );
    canvas.translate(23, 4);
    canvas.scale(0.94);
    _paintRoad(canvas, Colors.white, AppTheme.brandTeal);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SafarAppIconPainter oldDelegate) => false;
}

/// Safar wordmark: S-road followed by stroked letters `a f a r`.
class SafarWordmark extends StatelessWidget {
  final double height;
  final Color color;
  final Color dash;

  const SafarWordmark({
    super.key,
    this.height = 34,
    this.color = AppTheme.brandTeal,
    this.dash = AppTheme.mist,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(height * 304 / 104, height),
      painter: _SafarWordmarkPainter(color: color, dash: dash),
    );
  }
}

class _SafarWordmarkPainter extends CustomPainter {
  final Color color;
  final Color dash;

  const _SafarWordmarkPainter({
    required this.color,
    required this.dash,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.height / 104.0);
    canvas.translate(-4, -8);

    _paintRoad(canvas, color, dash);

    final letterPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // a
    canvas.drawCircle(const Offset(112, 77.5), 24, letterPaint);
    canvas.drawLine(const Offset(136, 53.5), const Offset(136, 101.5), letterPaint);

    // f
    final fPath = Path()
      ..moveTo(189, 21)
      ..lineTo(186, 21)
      ..arcToPoint(
        const Offset(169, 38),
        radius: const Radius.circular(17),
        clockwise: false,
      )
      ..lineTo(169, 101.5);
    canvas.drawPath(fPath, letterPaint);
    canvas.drawLine(const Offset(156, 56), const Offset(184, 56), letterPaint);

    // a
    canvas.drawCircle(const Offset(225, 77.5), 24, letterPaint);
    canvas.drawLine(const Offset(249, 53.5), const Offset(249, 101.5), letterPaint);

    // r
    canvas.drawLine(const Offset(276, 53.5), const Offset(276, 101.5), letterPaint);
    final rShoulder = Path()
      ..moveTo(276, 78)
      ..arcToPoint(
        const Offset(298, 53.5),
        radius: const Radius.circular(24),
        clockwise: true,
      );
    canvas.drawPath(rShoulder, letterPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SafarWordmarkPainter oldDelegate) =>
      color != oldDelegate.color || dash != oldDelegate.dash;
}

/// Locale-aware Safar brand logo with accessible semantics label.
class SafarLogo extends StatelessWidget {
  final String lang;
  final String semanticLabel;
  final double height;
  final Color dash;
  final Color color;

  const SafarLogo({
    super.key,
    required this.lang,
    required this.semanticLabel,
    this.height = 34,
    this.dash = AppTheme.mist,
    this.color = AppTheme.brandTeal,
  });

  @override
  Widget build(BuildContext context) {
    final Widget logo = lang == 'AM'
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SafarAppIcon(size: height),
              SizedBox(width: height * 0.24),
              Flexible(
                child: Text(
                  'ሳፋር',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: height * 0.62,
                    fontWeight: FontWeight.w600,
                    height: 1.0,
                  ),
                ),
              ),
            ],
          )
        : SafarWordmark(height: height, color: color, dash: dash);

    return Semantics(
      label: semanticLabel,
      excludeSemantics: true,
      child: logo,
    );
  }
}
