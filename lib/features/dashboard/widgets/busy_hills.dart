import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/time_window.dart';
import '../../trips/models/trip_model.dart';

/// Smooth layered hills charting waiting passenger totals across time windows,
/// with an amber sun above the busiest window and window labels underneath.
class BusyHills extends StatelessWidget {
  final List<DemandTimeSlot> windows;
  final int peakIndex;

  const BusyHills({
    super.key,
    required this.windows,
    required this.peakIndex,
  });

  @override
  Widget build(BuildContext context) {
    if (windows.length < 2) {
      return const SizedBox.shrink();
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: SizedBox(
            height: 80,
            width: double.infinity,
            child: CustomPaint(
              painter: _BusyHillsPainter(
                windows: windows,
                peakIndex: peakIndex,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var i = 0; i < windows.length; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      TimeWindow.short(windows[i].label),
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight:
                            i == peakIndex ? FontWeight.w700 : FontWeight.w400,
                        color: i == peakIndex
                            ? AppTheme.coralText
                            : AppTheme.textMuted,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _BusyHillsPainter extends CustomPainter {
  final List<DemandTimeSlot> windows;
  final int peakIndex;

  const _BusyHillsPainter({
    required this.windows,
    required this.peakIndex,
  });

  static const Color _backHillColor = Color(0xFF7DBDAE);

  @override
  void paint(Canvas canvas, Size size) {
    if (windows.length < 2 || size.isEmpty) return;

    var maxWaiting = 0;
    for (final w in windows) {
      if (w.totalWaiting > maxWaiting) {
        maxWaiting = w.totalWaiting;
      }
    }

    final baseY = size.height;
    const minPeakY = 30.0;
    final maxLift = math.max(12.0, baseY - minPeakY);
    final colW = size.width / windows.length;

    final backPoints = <Offset>[];
    final frontPoints = <Offset>[];

    for (var i = 0; i < windows.length; i++) {
      final x = (i + 0.5) * colW;
      final ratio = maxWaiting > 0
          ? (windows[i].totalWaiting / maxWaiting).clamp(0.0, 1.0)
          : 0.0;
      final lift = math.max(4.0, ratio * maxLift);
      backPoints.add(Offset(x, baseY - lift));
      frontPoints.add(Offset(x, baseY - math.max(2.0, lift * 0.56)));
    }

    canvas
      ..save()
      ..clipRect(Offset.zero & size);

    if (maxWaiting > 0 && peakIndex >= 0 && peakIndex < backPoints.length) {
      final peak = backPoints[peakIndex];
      final sunCenter = Offset(peak.dx, math.max(16.0, peak.dy - 12.0));
      canvas
        ..drawCircle(
          sunCenter,
          16,
          Paint()..color = AppTheme.accentAmber.withValues(alpha: 0.25),
        )
        ..drawCircle(
          sunCenter,
          10,
          Paint()..color = AppTheme.accentAmber,
        );
    }

    canvas.drawPath(
      _buildSmoothHillPath(backPoints, size.width, baseY, minPeakY),
      Paint()..color = _backHillColor,
    );
    canvas.drawPath(
      _buildSmoothHillPath(frontPoints, size.width, baseY, minPeakY),
      Paint()..color = AppTheme.brandTeal,
    );

    canvas.restore();
  }

  Path _buildSmoothHillPath(
    List<Offset> points,
    double width,
    double baseY,
    double minY,
  ) {
    final pts = <Offset>[
      Offset(0, baseY),
      ...points,
      Offset(width, baseY),
    ];
    final path = Path()..moveTo(0, baseY);
    for (var i = 0; i < pts.length - 1; i++) {
      final p0 = i == 0 ? pts[0] : pts[i - 1];
      final p1 = pts[i];
      final p2 = pts[i + 1];
      final p3 = i + 2 < pts.length ? pts[i + 2] : pts[i + 1];

      final cp1x = p1.dx + (p2.dx - p0.dx) / 6;
      final cp1y = (p1.dy + (p2.dy - p0.dy) / 6).clamp(minY, baseY);
      final cp2x = p2.dx - (p3.dx - p1.dx) / 6;
      final cp2y = (p2.dy - (p3.dy - p1.dy) / 6).clamp(minY, baseY);
      path.cubicTo(cp1x, cp1y, cp2x, cp2y, p2.dx, p2.dy);
    }
    path
      ..lineTo(width, baseY)
      ..close();
    return path;
  }

  @override
  bool shouldRepaint(covariant _BusyHillsPainter oldDelegate) {
    if (peakIndex != oldDelegate.peakIndex ||
        windows.length != oldDelegate.windows.length) {
      return true;
    }
    for (var i = 0; i < windows.length; i++) {
      if (windows[i].totalWaiting != oldDelegate.windows[i].totalWaiting ||
          windows[i].label != oldDelegate.windows[i].label) {
        return true;
      }
    }
    return false;
  }
}
