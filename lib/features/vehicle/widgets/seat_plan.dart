import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../trips/models/vehicle_layout.dart';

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

/// One front-to-back row in a vehicle's portrait seat layout.
class SeatRowPlan {
  /// Whether the driver seat sits on the left of this row.
  final bool hasDriver;

  /// Seats on the left side before the aisle, or total seats when [hasAisle]
  /// is false.
  final int leftCount;

  /// Seats on the right side after the aisle (0 when [hasAisle] is false).
  final int rightCount;

  /// Whether an aisle separates left and right sides in this row.
  final bool hasAisle;

  /// 1-based passenger seat numbers in this row from left to right.
  final List<int> seatNumbers;

  const SeatRowPlan({
    required this.hasDriver,
    required this.leftCount,
    required this.rightCount,
    required this.hasAisle,
    required this.seatNumbers,
  });
}

/// Builds portrait front-to-back seat rows with seats numbered `1..capacity`
/// left to right: from the [registered] rows of this vehicle, or guessed with
/// [seatRows] when none are registered.
List<SeatRowPlan> seatRowPlans(
  int capacity, {
  List<VehicleSeatRow>? registered,
}) {
  if (registered != null) {
    var next = 1;
    return [
      for (final row in registered)
        SeatRowPlan(
          hasDriver: row.hasDriver,
          leftCount: row.hasAisle ? row.left : row.seats,
          rightCount: row.hasAisle ? row.right : 0,
          hasAisle: row.hasAisle,
          seatNumbers: List<int>.generate(row.seats, (_) => next++),
        ),
    ];
  }

  final rows = seatRows(capacity);
  if (rows.isEmpty) return const <SeatRowPlan>[];

  final isMinibus = capacity <= 18;
  final plans = <SeatRowPlan>[];
  var nextSeat = 1;

  if (isMinibus) {
    final frontCount = rows.first;
    plans.add(
      SeatRowPlan(
        hasDriver: true,
        leftCount: 0,
        rightCount: frontCount,
        hasAisle: true,
        seatNumbers: List<int>.generate(frontCount, (_) => nextSeat++),
      ),
    );
    for (var r = 1; r < rows.length; r++) {
      final count = rows[r];
      final isLast = r == rows.length - 1;
      final seats = List<int>.generate(count, (_) => nextSeat++);
      if (!isLast && count == 3) {
        plans.add(
          SeatRowPlan(
            hasDriver: false,
            leftCount: 2,
            rightCount: 1,
            hasAisle: true,
            seatNumbers: seats,
          ),
        );
      } else {
        plans.add(
          SeatRowPlan(
            hasDriver: false,
            leftCount: count,
            rightCount: 0,
            hasAisle: false,
            seatNumbers: seats,
          ),
        );
      }
    }
    return plans;
  }

  plans.add(
    const SeatRowPlan(
      hasDriver: true,
      leftCount: 0,
      rightCount: 0,
      hasAisle: true,
      seatNumbers: <int>[],
    ),
  );
  for (var r = 0; r < rows.length; r++) {
    final count = rows[r];
    final isLast = r == rows.length - 1;
    final seats = List<int>.generate(count, (_) => nextSeat++);
    if (!isLast && count == 4) {
      plans.add(
        SeatRowPlan(
          hasDriver: false,
          leftCount: 2,
          rightCount: 2,
          hasAisle: true,
          seatNumbers: seats,
        ),
      );
    } else {
      plans.add(
        SeatRowPlan(
          hasDriver: false,
          leftCount: count,
          rightCount: 0,
          hasAisle: false,
          seatNumbers: seats,
        ),
      );
    }
  }
  return plans;
}

/// Horizontal top-down diagram of the vehicle's driver seat and passenger rows,
/// facing right.
class SeatPlan extends StatelessWidget {
  final int seatCapacity;
  final List<VehicleSeatRow>? registeredRows;
  final String? semanticLabel;

  const SeatPlan({
    super.key,
    required this.seatCapacity,
    this.registeredRows,
    this.semanticLabel,
  });

  static const double maxPlanWidth = 560.0;
  static const double planHeight = 116.0;

  @override
  Widget build(BuildContext context) {
    if (seatCapacity <= 0) {
      return const SizedBox.shrink();
    }

    final rows = seatRowPlans(seatCapacity, registered: registeredRows);
    final label = semanticLabel ??
        AppLocalizations.translate('EN', 'seat_plan_label')
            .replaceAll('{count}', '$seatCapacity');

    return Semantics(
      container: true,
      label: label,
      image: true,
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.hasBoundedWidth
              ? math.min(constraints.maxWidth, maxPlanWidth)
              : 350.0;
          return SizedBox(
            width: width,
            height: planHeight,
            child: CustomPaint(
              painter: _HorizontalSeatPlanPainter(rows),
            ),
          );
        },
      ),
    );
  }
}

class _HorizontalSeatPlanPainter extends CustomPainter {
  final List<SeatRowPlan> rows;

  static const Color _passengerSeatColor = Color(0xFF5FA898);

  const _HorizontalSeatPlanPainter(this.rows);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final totalColumns = rows.length;
    final isShort = totalColumns <= 8;

    // Vehicle body.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Offset.zero & size,
        const Radius.circular(34),
      ),
      Paint()..color = AppTheme.brandTeal,
    );

    // Windscreen at the right.
    final windscreenW = math.min(26.0, size.width * 0.085);
    final windscreenRight = size.width - 10.0;
    final windscreenLeft = windscreenRight - windscreenW;
    final windscreen = Path()
      ..moveTo(windscreenLeft, 14)
      ..quadraticBezierTo(
        windscreenRight + 4,
        size.height / 2,
        windscreenLeft,
        size.height - 14,
      )
      ..quadraticBezierTo(
        windscreenLeft - 10,
        size.height / 2,
        windscreenLeft,
        14,
      )
      ..close();
    canvas.drawPath(windscreen, Paint()..color = AppTheme.pale);

    // Passenger floor.
    const floorLeft = 14.0;
    final floorRight = windscreenLeft - 8.0;
    final floorWidth = math.max(40.0, floorRight - floorLeft);
    const floorTop = 12.0;
    final floorHeight = size.height - 24.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(floorLeft, floorTop, floorWidth, floorHeight),
        const Radius.circular(20),
      ),
      Paint()..color = AppTheme.mist,
    );

    // Compute horizontal column positions from front (right) to back (left).
    final innerLeft = floorLeft + 10.0;
    final innerRight = floorRight - 10.0;
    final innerWidth = math.max(20.0, innerRight - innerLeft);
    const innerTop = floorTop + 4.0;
    final innerHeight = floorHeight - 8.0;

    final natSeatW = isShort ? 24.0 : 18.0;
    final natGap = isShort ? 20.0 : 8.0;
    final totalNaturalW =
        totalColumns * natSeatW + math.max(0, totalColumns - 1) * natGap;
    final xScale = totalNaturalW > innerWidth ? innerWidth / totalNaturalW : 1.0;
    final seatW = natSeatW * xScale;

    final maxColGap = isShort ? 40.0 : 20.0;
    final colGap = totalColumns <= 1
        ? 0.0
        : math.min(
            maxColGap,
            (innerWidth - totalColumns * seatW) / (totalColumns - 1),
          );
    final usedWidth =
        totalColumns * seatW + math.max(0, totalColumns - 1) * colGap;
    final rightStart = innerRight - (innerWidth - usedWidth) / 2.0 - seatW;

    double columnX(int colIndex) => rightStart - colIndex * (seatW + colGap);

    // Seats on both sides of the aisle share one height, so the aisle is straight.
    const seatGap = 3.0;
    const aisleGap = 10.0;
    final mostAcross = rows
        .where((row) => row.hasAisle)
        .fold<int>(1, (most, row) => math.max(most, _seatsAcross(row)));
    final seatH = math.min(
      22.0,
      (innerHeight - aisleGap - (mostAcross - 2) * seatGap) / mostAcross,
    );
    final blockH = math.min(
      innerHeight,
      mostAcross * seatH + (mostAcross - 2) * seatGap + aisleGap,
    );
    final top = innerTop + (innerHeight - blockH) / 2.0;
    final bottom = top + blockH;

    for (var r = 0; r < rows.length; r++) {
      final row = rows[r];
      final x = columnX(r);
      if (!row.hasAisle && !row.hasDriver) {
        _drawStackedColumn(
          canvas,
          x: x,
          innerTop: innerTop,
          innerHeight: innerHeight,
          count: row.seatNumbers.length,
          seatW: seatW,
          maxSeatH: math.min(20.0, seatH),
        );
        continue;
      }
      // The vehicle faces right, so its left side is at the top.
      final leftSide = (row.hasDriver ? 1 : 0) + row.leftCount;
      for (var i = 0; i < leftSide; i++) {
        _drawSeat(
          canvas,
          x,
          top + i * (seatH + seatGap),
          seatW,
          seatH,
          row.hasDriver && i == 0 ? AppTheme.accentAmber : _passengerSeatColor,
        );
      }
      for (var i = 0; i < row.rightCount; i++) {
        _drawSeat(
          canvas,
          x,
          bottom - seatH - i * (seatH + seatGap),
          seatW,
          seatH,
          _passengerSeatColor,
        );
      }
    }
  }

  static int _seatsAcross(SeatRowPlan row) =>
      row.seatNumbers.length + (row.hasDriver ? 1 : 0);

  void _drawStackedColumn(
    Canvas canvas, {
    required double x,
    required double innerTop,
    required double innerHeight,
    required int count,
    required double seatW,
    required double maxSeatH,
  }) {
    if (count <= 0) return;
    const minGap = 2.5;
    final seatH = math.min(
      maxSeatH,
      (innerHeight - (count - 1) * minGap) / count,
    );
    final gap = count <= 1
        ? 0.0
        : math.min(5.0, (innerHeight - count * seatH) / (count - 1));
    final totalH = count * seatH + (count - 1) * gap;
    final startY = innerTop + (innerHeight - totalH) / 2.0;
    for (var i = 0; i < count; i++) {
      _drawSeat(
        canvas,
        x,
        startY + i * (seatH + gap),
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
    final radius = Radius.circular((math.min(w, h) * 0.28).clamp(2.5, 6.0));
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), radius),
      Paint()..color = fill,
    );
    // Backrest strip on the left so seats face right toward the windscreen.
    final cushionW = (w * 0.24).clamp(2.0, 5.5);
    final inset = (h * 0.1).clamp(1.0, 2.5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          x + 1.0,
          y + inset,
          cushionW,
          h - inset * 2,
        ),
        Radius.circular(cushionW / 2),
      ),
      Paint()..color = AppTheme.heroDarkTeal.withValues(alpha: 0.20),
    );
  }

  @override
  bool shouldRepaint(covariant _HorizontalSeatPlanPainter oldDelegate) =>
      !identical(rows, oldDelegate.rows);
}
