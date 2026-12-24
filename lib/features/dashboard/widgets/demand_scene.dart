import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/highland.dart';

/// Dawn highland landscape with a roadside crowd of waiting passengers on
/// either side of the centre column.
class DemandScene extends StatelessWidget {
  final int outboundWaiting;
  final int returnWaiting;
  final String? semanticLabel;
  final double horizon;
  final double roadTop;

  const DemandScene({
    super.key,
    required this.outboundWaiting,
    required this.returnWaiting,
    this.semanticLabel,
    this.horizon = 140,
    this.roadTop = 232,
  });

  @override
  Widget build(BuildContext context) {
    return HighlandScene(
      time: DayTime.dawn,
      horizon: horizon,
      sun: (size) => Offset(size.width * 0.5, 104),
      sunRadius: 24,
      seed: 52,
      repaintKey: Object.hash(outboundWaiting, returnWaiting, horizon, roadTop),
      semanticLabel: semanticLabel,
      foreground: _paintForeground,
    );
  }

  void _paintForeground(Canvas canvas, Size size) {
    final scrimRect = Rect.fromLTWH(0, 0, size.width, 130);
    canvas.drawRect(
      scrimRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppTheme.heroDarkTeal.withValues(alpha: 0.45),
            AppTheme.heroDarkTeal.withValues(alpha: 0.0),
          ],
        ).createShader(scrimRect),
    );

    paintHighlandRoad(canvas, size.width, roadTop, height: 40);

    final colWidth = math.min(size.width, 640.0);
    final xOffset = (size.width - colWidth) / 2;
    final leftEdge = xOffset + 20.0;
    final rightEdge = xOffset + colWidth - 20.0;
    final innerWidth = math.max(0.0, colWidth - 40.0);
    // Keep outbound and return groups separated even on narrow 320/360 px screens.
    final maxGroupSpan = math.max(40.0, (innerWidth - 28.0) / 2);
    final step = ((maxGroupSpan - 24.0) / 7.5).clamp(10.0, 20.0);

    _paintGroup(
      canvas: canvas,
      count: outboundWaiting,
      edgeX: leftEdge,
      isLeft: true,
      step: step,
      xOffset: xOffset,
      colWidth: colWidth,
      colorSeedOffset: 0,
    );
    _paintGroup(
      canvas: canvas,
      count: returnWaiting,
      edgeX: rightEdge,
      isLeft: false,
      step: step,
      xOffset: xOffset,
      colWidth: colWidth,
      colorSeedOffset: 3,
    );
  }

  void _paintGroup({
    required Canvas canvas,
    required int count,
    required double edgeX,
    required bool isLeft,
    required double step,
    required double xOffset,
    required double colWidth,
    required int colorSeedOffset,
  }) {
    if (count <= 0) return;
    final shown = math.min(count, 16);
    final backCount = shown <= 4 ? 0 : (shown + 1) ~/ 2;
    final frontCount = shown - backCount;
    final dir = isLeft ? 1.0 : -1.0;
    final startX = edgeX + dir * 12.0;

    for (var i = 0; i < backCount; i++) {
      final x = startX + dir * (i * step);
      paintPassenger(canvas, Offset(x, roadTop - 12), 44, i + colorSeedOffset);
    }

    final frontStagger = backCount > 0 ? step * 0.5 : 0.0;
    for (var i = 0; i < frontCount; i++) {
      final x = startX + dir * (i * step + frontStagger);
      paintPassenger(
        canvas,
        Offset(x, roadTop + 2),
        50,
        backCount + i + colorSeedOffset,
      );
    }

    if (count > 16) {
      final overflow = count - 16;
      final painter = TextPainter(
        text: TextSpan(
          text: '+$overflow',
          style: const TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontFamilyFallback: AppTheme.fontFamilyFallback,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Colors.white,
            height: 1.0,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();

      final cols = math.max(backCount, frontCount);
      final groupSpan = cols <= 1
          ? 0.0
          : (cols - 1) * step +
              (backCount > 0 && frontCount > 0 ? step * 0.5 : 0.0);
      final groupCenterX = startX + dir * (groupSpan / 2);
      final textX = (groupCenterX - painter.width / 2).clamp(
        xOffset + 12.0,
        math.max(xOffset + 12.0, xOffset + colWidth - 12.0 - painter.width),
      ).toDouble();
      final textY = roadTop - 12 - 44 * 1.09 - painter.height - 4;
      painter.paint(canvas, Offset(textX, textY));
    }
  }
}
