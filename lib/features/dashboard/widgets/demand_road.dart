import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

/// Curved S-road showing waiting passengers as dots stacked above each station.
class DemandRoad extends StatelessWidget {
  final int outboundWaiting;
  final int returnWaiting;
  final String semanticLabel;

  const DemandRoad({
    super.key,
    required this.outboundWaiting,
    required this.returnWaiting,
    this.semanticLabel = '',
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: semanticLabel,
      image: true,
      excludeSemantics: true,
      child: SizedBox(
        height: 116,
        width: double.infinity,
        child: CustomPaint(
          painter: _DemandRoadPainter(
            outboundWaiting: outboundWaiting,
            returnWaiting: returnWaiting,
          ),
        ),
      ),
    );
  }
}

class _DemandRoadPainter extends CustomPainter {
  final int outboundWaiting;
  final int returnWaiting;

  const _DemandRoadPainter({
    required this.outboundWaiting,
    required this.returnWaiting,
  });

  static const Color _returnColor = Color(0xFF5FA898);
  static const int _maxDotsPerSide = 24;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final scaleY = size.height / 116.0;
    final leftX = math.min(20.0, size.width * 0.15);
    final rightX = math.max(size.width - leftX, leftX + 20.0);
    final span = rightX - leftX;

    final stationY = 88.0 * scaleY;
    final peakY = 40.0 * scaleY;
    final midY = 44.0 * scaleY;
    final midX = leftX + span * 0.5;
    final c2x = leftX + span * (54.0 / 232.0);
    final c3x = 2.0 * midX - c2x;
    final c3y = 2.0 * midY - peakY;

    final roadPath = Path()
      ..moveTo(leftX, stationY)
      ..cubicTo(
        leftX + span * (64.0 / 232.0),
        stationY,
        c2x,
        peakY,
        midX,
        midY,
      )
      ..cubicTo(
        c3x,
        c3y,
        rightX - span * (58.0 / 232.0),
        stationY,
        rightX,
        stationY,
      );

    canvas.drawPath(
      roadPath,
      Paint()
        ..color = AppTheme.brandTeal
        ..style = PaintingStyle.stroke
        ..strokeWidth = 16.0 * scaleY
        ..strokeCap = StrokeCap.round,
    );

    final dashPath = Path();
    final trim = 12.0 * scaleY;
    final dashLength = 7.0 * scaleY;
    final gapLength = 6.0 * scaleY;
    for (final metric in roadPath.computeMetrics()) {
      final start = math.min(trim, metric.length * 0.25);
      final limit = math.max(start, metric.length - trim);
      var distance = start;
      while (distance < limit) {
        final end = math.min(distance + dashLength, limit);
        dashPath.addPath(metric.extractPath(distance, end), Offset.zero);
        distance += dashLength + gapLength;
      }
    }

    canvas.drawPath(
      dashPath,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 * scaleY
        ..strokeCap = StrokeCap.butt,
    );

    final stationRadius = 11.0 * scaleY;
    final stationCoreRadius = 4.0 * scaleY;
    final whitePaint = Paint()..color = Colors.white;

    canvas.drawCircle(
      Offset(leftX, stationY),
      stationRadius,
      Paint()..color = AppTheme.accentAmber,
    );
    canvas.drawCircle(Offset(leftX, stationY), stationCoreRadius, whitePaint);

    canvas.drawCircle(
      Offset(rightX, stationY),
      stationRadius,
      Paint()..color = _returnColor,
    );
    canvas.drawCircle(Offset(rightX, stationY), stationCoreRadius, whitePaint);

    _paintCrowd(
      canvas: canvas,
      size: size,
      scaleY: scaleY,
      count: outboundWaiting,
      anchorX: leftX,
      isLeft: true,
      color: AppTheme.accentAmber,
    );
    _paintCrowd(
      canvas: canvas,
      size: size,
      scaleY: scaleY,
      count: returnWaiting,
      anchorX: rightX,
      isLeft: false,
      color: _returnColor,
    );
  }

  void _paintCrowd({
    required Canvas canvas,
    required Size size,
    required double scaleY,
    required int count,
    required double anchorX,
    required bool isLeft,
    required Color color,
  }) {
    final safeCount = math.max(0, count);
    if (safeCount == 0) return;

    final dotCount = math.min(safeCount, _maxDotsPerSide);
    final dotRadius = 3.8 * scaleY;
    final colStep = 10.5 * scaleY;
    final rowStep = 10.0 * scaleY;
    final baseDotY = 70.0 * scaleY;
    final dotPaint = Paint()..color = color;

    final double edgeX;
    if (isLeft) {
      edgeX = math.max(dotRadius + 1.0, anchorX - 14.0);
    } else {
      edgeX = math.min(size.width - dotRadius - 1.0, anchorX + 14.0);
    }

    for (var i = 0; i < dotCount; i++) {
      final col = i % 4;
      final row = i ~/ 4;
      final cx = isLeft ? edgeX + col * colStep : edgeX - col * colStep;
      final cy = baseDotY - row * rowStep;
      canvas.drawCircle(Offset(cx, cy), dotRadius, dotPaint);
    }

    if (safeCount > _maxDotsPerSide) {
      final overflow = safeCount - _maxDotsPerSide;
      final painter = TextPainter(
        text: TextSpan(
          text: '+$overflow',
          style: const TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontFamilyFallback: AppTheme.fontFamilyFallback,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            height: 1.0,
            color: AppTheme.textMuted,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: math.max(0.0, size.width / 2 - 4.0));

      final blockCenterX =
          isLeft ? edgeX + 1.5 * colStep : edgeX - 1.5 * colStep;
      final minX = isLeft ? 2.0 : size.width / 2 + 2.0;
      final maxX = isLeft
          ? math.max(minX, size.width / 2 - painter.width - 2.0)
          : math.max(minX, size.width - painter.width - 2.0);
      final textX = (blockCenterX - painter.width / 2).clamp(minX, maxX);
      final topDotEdge = baseDotY - 5 * rowStep - dotRadius;
      final textY = math.max(0.0, topDotEdge - painter.height - 2.0);

      painter.paint(canvas, Offset(textX, textY));
    }
  }

  @override
  bool shouldRepaint(covariant _DemandRoadPainter oldDelegate) =>
      outboundWaiting != oldDelegate.outboundWaiting ||
      returnWaiting != oldDelegate.returnWaiting;
}
