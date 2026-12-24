import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ethiopian_time.dart';
import '../../../shared/widgets/highland.dart';

const ColorFilter _greyscaleFilter = ColorFilter.matrix(<double>[
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0, 0, 0, 1, 0,
]);

/// Highland landscape with road and minibus whose sky reflects [departure]
/// in Ethiopian time (UTC+3), defaulting to [DayTime.noon] when null.
class TripScene extends StatelessWidget {
  final DateTime? departure;
  final DayTime? time;
  final double? horizon;
  final double bottomInset;
  final int seed;
  final bool compact;
  final bool luggage;
  final bool showAcacia;
  final bool greyscale;
  final bool topScrim;
  final String? semanticLabel;

  const TripScene(
    this.departure, {
    super.key,
    this.time,
    this.horizon,
    this.bottomInset = 0,
    this.seed = 70,
    this.compact = false,
    this.luggage = true,
    this.showAcacia = true,
    this.greyscale = false,
    this.topScrim = false,
    this.semanticLabel,
  });

  /// Returns the [DayTime] sky for [departure] in Ethiopian local time (UTC+3),
  /// or [DayTime.noon] when [departure] is null.
  static DayTime skyForDeparture(DateTime? departure) {
    if (departure == null) return DayTime.noon;
    final wall = EthiopianTime.toEthiopianWall(departure);
    return DayTime.fromHour(wall.hour);
  }

  DayTime get resolvedTime => time ?? skyForDeparture(departure);

  @override
  Widget build(BuildContext context) {
    final sky = resolvedTime;
    Widget scene = HighlandScene(
      time: sky,
      horizon: horizon,
      sun: (size) {
        if (compact) {
          final hz = horizon ?? size.height * 0.50;
          return Offset(size.width * 0.62, hz * 0.58);
        }
        final contentLeft = (size.width - math.min(size.width, 640.0)) / 2;
        final contentWidth = math.min(size.width, 640.0);
        final hz = horizon ?? size.height * 0.54;
        return Offset(
          contentLeft + contentWidth * 0.67,
          hz * 0.88,
        );
      },
      sunRadius: compact ? 9.0 : 20.0,
      seed: seed,
      repaintKey: Object.hash(
        sky,
        horizon,
        bottomInset,
        compact,
        luggage,
        showAcacia,
      ),
      semanticLabel: semanticLabel,
      foreground: (canvas, size) {
        if (compact) {
          final roadH = math.max(12.0, math.min(18.0, size.height * 0.16));
          final roadTop =
              size.height - roadH - math.max(6.0, size.height * 0.08);
          paintHighlandRoad(
            canvas,
            size.width,
            roadTop,
            height: roadH,
            color: const Color(0xFF0A2F2A),
          );
          final maxScaleW = (size.width - 14) / minibusSideSize.width;
          final maxScaleH = (size.height * 0.48) / minibusSideSize.height;
          final busScale = math.max(
            0.18,
            math.min(0.36, math.min(maxScaleW, maxScaleH)),
          );
          final busW = minibusSideSize.width * busScale;
          final busH = minibusSideSize.height * busScale;
          final busX = (size.width - busW) / 2;
          final busY = roadTop + roadH * 0.55 - busH;
          canvas
            ..save()
            ..translate(busX, busY);
          paintMinibusSide(canvas, busScale, luggage: luggage);
          canvas.restore();
          return;
        }

        final visibleBottom = math.max(60.0, size.height - bottomInset);
        final contentLeft = (size.width - math.min(size.width, 640.0)) / 2;
        final contentWidth = math.min(size.width, 640.0);
        final roadH = bottomInset > 0 ? 32.0 : 38.0;
        final roadTop = visibleBottom - roadH;

        if (showAcacia) {
          final acaciaX = bottomInset > 0
              ? contentLeft + contentWidth - 34
              : contentLeft + 36;
          paintAcacia(
            canvas,
            Offset(acaciaX, roadTop + 12),
            bottomInset > 0 ? 0.58 : 0.70,
            color: AppTheme.heroDarkTeal,
          );
        }

        paintHighlandRoad(
          canvas,
          size.width,
          roadTop,
          height: roadH,
          color: const Color(0xFF082A26),
        );

        final busScale = bottomInset > 0
            ? math.min(0.62, (contentWidth * 0.42) / minibusSideSize.width)
            : math.min(0.72, (contentWidth * 0.48) / minibusSideSize.width);
        final busW = minibusSideSize.width * busScale;
        final busH = minibusSideSize.height * busScale;
        final busX = bottomInset > 0
            ? contentLeft + contentWidth - busW - 44
            : contentLeft + contentWidth * 0.34;
        final busY = roadTop + roadH * 0.55 - busH;
        canvas
          ..save()
          ..translate(busX, busY);
        paintMinibusSide(canvas, busScale, luggage: luggage);
        canvas.restore();
      },
    );

    if (topScrim && sky != DayTime.night) {
      scene = Stack(
        fit: StackFit.expand,
        children: [
          scene,
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 112,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppTheme.heroDarkTeal.withValues(alpha: 0.45),
                      AppTheme.heroDarkTeal.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (greyscale) {
      scene = ColorFiltered(
        colorFilter: _greyscaleFilter,
        child: scene,
      );
    }

    return scene;
  }
}
