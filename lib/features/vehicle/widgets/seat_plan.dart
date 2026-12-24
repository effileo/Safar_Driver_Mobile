import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';

/// Computes passenger seats per row from front to back (driver not counted).
///
/// Up to 18 seats (minibus): up to 2 beside the driver, then rows of 3, and a
/// final row of up to 4 so the sum matches [capacity].
/// Above 18 seats (bus): none beside the driver, rows of 4, and a final row of
/// up to 5 so the sum matches [capacity].
List<int> seatRows(int capacity) {
  if (capacity <= 0) return const <int>[];
  if (capacity <= 18) {
    final front = math.min(2, capacity);
    final rows = <int>[front];
    var remaining = capacity - front;
    while (remaining > 4) {
      rows.add(3);
      remaining -= 3;
    }
    if (remaining > 0) {
      rows.add(remaining);
    }
    return rows;
  }

  final rows = <int>[];
  var remaining = capacity;
  while (remaining > 5) {
    rows.add(4);
    remaining -= 4;
  }
  if (remaining > 0) {
    rows.add(remaining);
  }
  return rows;
}

/// Top-down diagram of the vehicle's driver seat and passenger seat rows.
class SeatPlan extends StatelessWidget {
  final int seatCapacity;
  final String? semanticLabel;

  const SeatPlan({
    super.key,
    required this.seatCapacity,
    this.semanticLabel,
  });

  static const double planWidth = 138.0;
  static const double maxHeight = 330.0;

  @override
  Widget build(BuildContext context) {
    if (seatCapacity <= 0) {
      return const SizedBox.shrink();
    }

    final rows = seatRows(seatCapacity);
    final metrics = _SeatPlanMetrics.from(
      seatCapacity: seatCapacity,
      rows: rows,
    );
    final label = semanticLabel ??
        AppLocalizations.translate('EN', 'seat_plan_label')
            .replaceAll('{count}', '$seatCapacity');

    return Semantics(
      container: true,
      label: label,
      image: true,
      excludeSemantics: true,
      child: SizedBox(
        width: planWidth,
        height: metrics.totalHeight,
        child: CustomPaint(
          painter: _SeatPlanPainter(
            seatCapacity: seatCapacity,
            rows: rows,
            metrics: metrics,
          ),
        ),
      ),
    );
  }
}

class _SeatPlanMetrics {
  final bool isMinibus;
  final int totalRows;
  final double seatWidth;
  final double seatHeight;
  final double rowGap;
  final double totalHeight;

  const _SeatPlanMetrics({
    required this.isMinibus,
    required this.totalRows,
    required this.seatWidth,
    required this.seatHeight,
    required this.rowGap,
    required this.totalHeight,
  });

  factory _SeatPlanMetrics.from({
    required int seatCapacity,
    required List<int> rows,
  }) {
    final isMinibus = seatCapacity <= 18;
    final totalRows = isMinibus ? rows.length : 1 + rows.length;
    final baseSeatWidth = isMinibus ? 21.0 : 17.5;
    final baseSeatHeight = isMinibus ? 22.0 : 18.0;
    final baseRowGap = isMinibus ? 18.0 : 10.0;

    final naturalRowsHeight =
        totalRows * baseSeatHeight + math.max(0, totalRows - 1) * baseRowGap;
    const maxRowsHeight = SeatPlan.maxHeight - 104.0;

    final scale = naturalRowsHeight > maxRowsHeight
        ? maxRowsHeight / naturalRowsHeight
        : 1.0;

    final seatHeight = baseSeatHeight * scale;
    final rowGap = baseRowGap * scale;
    final seatWidth = baseSeatWidth * scale.clamp(0.75, 1.0);
    final rowsHeight =
        totalRows * seatHeight + math.max(0, totalRows - 1) * rowGap;
    final totalHeight = math.min(SeatPlan.maxHeight, 104.0 + rowsHeight);

    return _SeatPlanMetrics(
      isMinibus: isMinibus,
      totalRows: totalRows,
      seatWidth: seatWidth,
      seatHeight: seatHeight,
      rowGap: rowGap,
      totalHeight: totalHeight,
    );
  }
}

class _SeatPlanPainter extends CustomPainter {
  final int seatCapacity;
  final List<int> rows;
  final _SeatPlanMetrics metrics;

  static const Color _passengerSeatColor = Color(0xFF7DBDAE);
  static const double _floorLeft = 18.0;
  static const double _floorWidth = 102.0;
  static const double _centerX = 69.0;

  const _SeatPlanPainter({
    required this.seatCapacity,
    required this.rows,
    required this.metrics,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bodyHeight = size.height - 16.0;
    final floorHeight = bodyHeight - 72.0;

    final shadowPaint = Paint()
      ..color = AppTheme.heroDarkTeal.withValues(alpha: 0.13);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(8, 10, 122, bodyHeight),
        const Radius.circular(34),
      ),
      shadowPaint,
    );

    final tealPaint = Paint()..color = AppTheme.brandTeal;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(1, 66, 12, 24),
        const Radius.circular(6),
      ),
      tealPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(125, 66, 12, 24),
        const Radius.circular(6),
      ),
      tealPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(8, 4, 122, bodyHeight),
        const Radius.circular(34),
      ),
      tealPaint,
    );

    final windscreen = Path()
      ..moveTo(20, 56)
      ..quadraticBezierTo(24, 20, 69, 20)
      ..quadraticBezierTo(114, 20, 118, 56)
      ..quadraticBezierTo(69, 42, 20, 56)
      ..close();
    canvas.drawPath(windscreen, Paint()..color = AppTheme.pale);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(_floorLeft, 64, _floorWidth, floorHeight),
        const Radius.circular(20),
      ),
      Paint()..color = AppTheme.mist,
    );

    final seatW = metrics.seatWidth;
    final seatH = metrics.seatHeight;
    final pitch = seatH + metrics.rowGap;
    const firstRowY = 72.0;

    if (metrics.isMinibus) {
      // Front row: driver front-left + up to 2 passenger seats on the right.
      _drawSeat(canvas, 26, firstRowY, seatW, seatH, AppTheme.accentAmber);
      final frontPassengers = rows.first;
      if (frontPassengers >= 1) {
        _drawSeat(
          canvas,
          frontPassengers == 1 ? 92 : 68,
          firstRowY,
          seatW,
          seatH,
          _passengerSeatColor,
        );
      }
      if (frontPassengers >= 2) {
        _drawSeat(canvas, 92, firstRowY, seatW, seatH, _passengerSeatColor);
      }

      for (var r = 1; r < rows.length; r++) {
        final y = firstRowY + r * pitch;
        final count = rows[r];
        final isLast = r == rows.length - 1;
        if (!isLast && count == 3) {
          _drawSeat(canvas, 26, y, seatW, seatH, _passengerSeatColor);
          _drawSeat(canvas, 50, y, seatW, seatH, _passengerSeatColor);
          _drawSeat(canvas, 92, y, seatW, seatH, _passengerSeatColor);
        } else {
          _drawCenteredRow(
            canvas,
            y: y,
            count: count,
            seatW: seatW,
            seatH: seatH,
            gap: 3.0,
          );
        }
      }
    } else {
      // Bus (> 18 seats): driver alone in front-left, then rows of 4 + last row.
      _drawSeat(canvas, 22, firstRowY, seatW, seatH, AppTheme.accentAmber);

      for (var r = 0; r < rows.length; r++) {
        final y = firstRowY + (r + 1) * pitch;
        final count = rows[r];
        final isLast = r == rows.length - 1;
        if (!isLast && count == 4) {
          // Two seats left, central aisle, two seats right.
          final innerGap = seatW * 0.16;
          final aisleGap =
              (_floorWidth - 12.0 - 4 * seatW - 2 * innerGap).clamp(10.0, 22.0);
          final totalW = 4 * seatW + 2 * innerGap + aisleGap;
          final startX = _centerX - totalW / 2.0;
          _drawSeat(canvas, startX, y, seatW, seatH, _passengerSeatColor);
          _drawSeat(
            canvas,
            startX + seatW + innerGap,
            y,
            seatW,
            seatH,
            _passengerSeatColor,
          );
          final rightX = startX + 2 * seatW + innerGap + aisleGap;
          _drawSeat(canvas, rightX, y, seatW, seatH, _passengerSeatColor);
          _drawSeat(
            canvas,
            rightX + seatW + innerGap,
            y,
            seatW,
            seatH,
            _passengerSeatColor,
          );
        } else {
          _drawCenteredRow(
            canvas,
            y: y,
            count: count,
            seatW: seatW,
            seatH: seatH,
            gap: count >= 5 ? 2.0 : 3.0,
          );
        }
      }
    }
  }

  void _drawCenteredRow(
    Canvas canvas, {
    required double y,
    required int count,
    required double seatW,
    required double seatH,
    required double gap,
  }) {
    final totalW = count * seatW + math.max(0, count - 1) * gap;
    final startX = _centerX - totalW / 2.0;
    for (var i = 0; i < count; i++) {
      _drawSeat(
        canvas,
        startX + i * (seatW + gap),
        y,
        seatW,
        seatH,
        _passengerSeatColor,
      );
    }
  }

  void _drawSeat(
    Canvas canvas,
    double x,
    double y,
    double w,
    double h,
    Color fill,
  ) {
    final radius = Radius.circular((w * 0.28).clamp(3.0, 6.0));
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), radius),
      Paint()..color = fill,
    );
    final cushionH = (h * 0.27).clamp(2.5, 6.0);
    final inset = (w * 0.1).clamp(1.0, 2.5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          x + inset,
          y + h - cushionH,
          w - inset * 2,
          cushionH,
        ),
        Radius.circular(cushionH / 2),
      ),
      Paint()..color = AppTheme.heroDarkTeal.withValues(alpha: 0.2),
    );
  }

  @override
  bool shouldRepaint(covariant _SeatPlanPainter oldDelegate) =>
      seatCapacity != oldDelegate.seatCapacity;
}
