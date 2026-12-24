import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/safar_brand.dart';

/// Scale applied to [paintMinibus] on the settlement road.
const double moneyRoadBusScale = 0.95;

/// Horizontal distance from the minibus center to its left body edge.
const double moneyRoadBusLeftExtent = 25.0 * moneyRoadBusScale;

/// Horizontal distance from the minibus center to its right shadow edge.
const double moneyRoadBusRightExtent = 27.0 * moneyRoadBusScale;

const double _busEdgePadding = 27.0;

/// Returns the horizontal center coordinate for the minibus along a road
/// of [width] at progress [fraction] in `0..1`, keeping the bus and its
/// shadow fully inside `[0, width]`.
double busCenterX(double width, double fraction) {
  if (width <= _busEdgePadding * 2) {
    return width / 2;
  }
  final clamped = fraction.isNaN ? 0.0 : fraction.clamp(0.0, 1.0).toDouble();
  const minX = _busEdgePadding;
  final maxX = width - _busEdgePadding;
  return minX + (maxX - minX) * clamped;
}

/// Progress road showing how much of [total] payout has been [received].
class MoneyRoad extends StatelessWidget {
  final double received;
  final double total;
  final String? semanticLabel;
  final double height;

  const MoneyRoad(
    this.received,
    this.total, {
    super.key,
    this.semanticLabel,
    this.height = 64,
  });

  static final NumberFormat _compactFormat = NumberFormat('#,##0');
  static final NumberFormat _decimalFormat = NumberFormat('#,##0.00');

  static String _formatAmount(double value) {
    if ((value - value.roundToDouble()).abs() < 0.005) {
      return _compactFormat.format(value.round());
    }
    return _decimalFormat.format(value);
  }

  @override
  Widget build(BuildContext context) {
    if (total <= 0) {
      return const SizedBox.shrink();
    }

    final clampedReceived = received.isNaN
        ? 0.0
        : received.clamp(0.0, total).toDouble();
    final label = semanticLabel ??
        AppLocalizations.translate('EN', 'money_road_label')
            .replaceAll('{paid}', _formatAmount(clampedReceived))
            .replaceAll('{total}', _formatAmount(total));

    return Semantics(
      container: true,
      label: label,
      excludeSemantics: true,
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: CustomPaint(
          painter: _MoneyRoadPainter(
            received: clampedReceived,
            total: total,
          ),
        ),
      ),
    );
  }
}

class _MoneyRoadPainter extends CustomPainter {
  final double received;
  final double total;

  const _MoneyRoadPainter({
    required this.received,
    required this.total,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (total <= 0 || size.width <= 0 || size.height <= 0) return;

    const double roadStrokeWidth = 20.0;
    const double leftX = 14.0;
    final double rightX = math.max(leftX + 1.0, size.width - 14.0);
    final double centerY = size.height / 2;
    final double fraction = (received / total).clamp(0.0, 1.0).toDouble();
    final double busX = busCenterX(size.width, fraction);

    // Base pale road.
    canvas.drawLine(
      Offset(leftX, centerY),
      Offset(rightX, centerY),
      Paint()
        ..color = AppTheme.pale
        ..style = PaintingStyle.stroke
        ..strokeWidth = roadStrokeWidth
        ..strokeCap = StrokeCap.round,
    );

    // Travelled brandTeal segment from the left end.
    if (fraction > 0) {
      final double travelledEndX =
          fraction >= 1.0 ? rightX : math.max(leftX, busX);
      canvas.drawLine(
        Offset(leftX, centerY),
        Offset(travelledEndX, centerY),
        Paint()
          ..color = AppTheme.brandTeal
          ..style = PaintingStyle.stroke
          ..strokeWidth = roadStrokeWidth
          ..strokeCap = StrokeCap.round,
      );
    }

    // Centerline white dashes.
    const double dashLength = 8.0;
    const double gapLength = 7.0;
    final double dashStart = leftX + 10.0;
    final double dashEnd = rightX - 10.0;
    if (dashEnd > dashStart) {
      final dashPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.butt;
      var x = dashStart;
      while (x < dashEnd) {
        final segmentEnd = math.min(x + dashLength, dashEnd);
        canvas.drawLine(
          Offset(x, centerY),
          Offset(segmentEnd, centerY),
          dashPaint,
        );
        x += dashLength + gapLength;
      }
    }

    // Amber station at the right end.
    final stationCenter = Offset(rightX, centerY);
    canvas.drawCircle(
      stationCenter,
      12.0,
      Paint()..color = AppTheme.accentAmber,
    );
    canvas.drawCircle(
      stationCenter,
      4.5,
      Paint()..color = Colors.white,
    );

    // Minibus positioned at received / total.
    canvas.save();
    canvas.translate(busX, centerY);
    paintMinibus(canvas, moneyRoadBusScale);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MoneyRoadPainter oldDelegate) =>
      received != oldDelegate.received || total != oldDelegate.total;
}
