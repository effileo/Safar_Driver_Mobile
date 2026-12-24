import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ethiopian_time.dart';
import '../../../shared/widgets/safar_brand.dart';
import '../../../shared/widgets/status_badge.dart';
import '../models/trip_model.dart';

/// Boarding pass hero card for the driver's next upcoming trip.
class BoardingPassCard extends StatelessWidget {
  final DriverTripModel trip;
  final DateTime now;
  final String lang;
  final String Function(String) tr;
  final VoidCallback? onTap;

  const BoardingPassCard({
    super.key,
    required this.trip,
    required this.now,
    required this.lang,
    required this.tr,
    this.onTap,
  });

  static const Color _stubColor = Color(0xFF0B4B44);
  static const Color _freeSeatColor = Color(0xFF3F7F76);

  @override
  Widget build(BuildContext context) {
    final occupancy = trip.capacity > 0
        ? (trip.bookedSeats / trip.capacity).clamp(0.0, 1.0)
        : 0.0;
    final shortId = trip.id.length > 13 ? trip.id.substring(0, 13) : trip.id;
    final originalDep = trip.plannedDeparture != null
        ? EthiopianTime.formatDeparture(
            trip.plannedDeparture!,
            now: now,
            lang: lang,
          )
        : (trip.departureTime.isEmpty ? tr('scheduled_word') : trip.departureTime);
    final newDepInstant = trip.effectiveEstimatedDeparture;
    final newDep = newDepInstant != null
        ? EthiopianTime.formatDeparture(newDepInstant, now: now, lang: lang)
        : null;

    final hasOriginDest =
        trip.origin.isNotEmpty || trip.destination.isNotEmpty;
    final originLabel = trip.origin.isNotEmpty ? trip.origin : trip.route;
    final destinationLabel =
        trip.destination.isNotEmpty ? trip.destination : '';
    final originStation = trip.originStationName.trim();
    final showOriginStation =
        originStation.isNotEmpty && originStation != originLabel.trim();
    final destStation = trip.destinationStationName.trim();
    final showDestStation =
        destStation.isNotEmpty && destStation != destinationLabel.trim();

    final metaParts = <String>[
      if (trip.plateNo.isNotEmpty) trip.plateNo,
      if (trip.officialFareEtb > 0)
        '${trip.officialFareEtb.toStringAsFixed(0)} ETB',
    ];
    final hasDelayBox = trip.hasDelay ||
        (trip.delayOrCancelNote != null && trip.delayOrCancelNote!.isNotEmpty);
    final hasOperatorNote =
        trip.approvalReason != null && trip.approvalReason!.isNotEmpty;

    final seatsText =
        '${trip.capacity > 0 ? '${trip.bookedSeats}/${trip.capacity}' : '${trip.bookedSeats}'} ${tr('seats_lower')}';

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppTheme.heroDarkTeal.withValues(alpha: 0.14),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        color: AppTheme.brandTeal,
        borderRadius: BorderRadius.circular(28),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 20, 20, 16),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(
                        width: 62,
                        child: ExcludeSemantics(
                          child: CustomPaint(
                            painter: _TripRoadPainter(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: double.infinity,
                                  child: Wrap(
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 8,
                                    runSpacing: 4,
                                    children: [
                                      Text(
                                        '${tr('dep_short')}: $originalDep',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w400,
                                          color: AppTheme.pale,
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _stubColor,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          shortId,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                            color: AppTheme.pale,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    if (trip.approvalCode != null)
                                      StatusBadge(
                                        label: trip.approvalCode!,
                                        tone:
                                            trip.approvalDecision == 'Rejected'
                                                ? StatusTone.danger
                                                : StatusTone.success,
                                        showDot: false,
                                      ),
                                    if (trip.isFlagged)
                                      StatusBadge(
                                        label: tr('flagged_status'),
                                        tone: StatusTone.danger,
                                      ),
                                    StatusBadge.fromStatus(
                                      trip.status,
                                      tr: tr,
                                    ),
                                    if (trip.hasDelay &&
                                        trip.status != 'Delayed')
                                      StatusBadge(
                                        label: tr('status_delayed'),
                                        tone: StatusTone.warning,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  originLabel,
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w400,
                                    height: 1.15,
                                    color: Colors.white,
                                  ),
                                ),
                                if (showOriginStation) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    originStation,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w400,
                                      color: AppTheme.pale,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (metaParts.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Text(
                                metaParts.join(' • '),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w400,
                                  color: AppTheme.pale,
                                ),
                              ),
                            ],
                            if (hasOriginDest && destinationLabel.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    destinationLabel,
                                    style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w400,
                                      height: 1.15,
                                      color: Colors.white,
                                    ),
                                  ),
                                  if (showDestStation) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      destStation,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w400,
                                        color: AppTheme.pale,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (hasDelayBox || hasOperatorNote)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (hasDelayBox)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.warningBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.warningBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (trip.hasDelay)
                                Text(
                                  newDep != null
                                      ? '${tr('total_delay_label')}: +${trip.totalDelayMinutes} ${tr('min_short')} • ${tr('new_departure_label')}: $newDep'
                                      : '${tr('total_delay_label')}: +${trip.totalDelayMinutes} ${tr('min_short')}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.warningFg,
                                  ),
                                ),
                              if (trip.delayOrCancelNote != null &&
                                  trip.delayOrCancelNote!.isNotEmpty) ...[
                                if (trip.hasDelay) const SizedBox(height: 2),
                                Text(
                                  AppLocalizations.formatDelayOrCancelNote(
                                    trip.delayOrCancelNote!,
                                    tr,
                                  ),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: AppTheme.warningFg,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      if (hasOperatorNote) ...[
                        if (hasDelayBox) const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.dangerBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.dangerBorder),
                          ),
                          child: Text(
                            '${tr('operator_note_prefix')}: ${trip.approvalReason!}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: AppTheme.dangerFg,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              Container(
                color: _stubColor,
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Text(
                            seatsText,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w400,
                              color: AppTheme.pale,
                            ),
                          ),
                          if (onTap != null)
                            Text(
                              '${tr('open_manifest_btn')} →',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: Colors.white,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (trip.capacity > 0) ...[
                      const SizedBox(height: 10),
                      _SeatDotsBar(
                        capacity: trip.capacity,
                        bookedSeats: trip.bookedSeats,
                        occupancy: occupancy,
                        freeColor: _freeSeatColor,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SeatDotsBar extends StatelessWidget {
  final int capacity;
  final int bookedSeats;
  final double occupancy;
  final Color freeColor;

  const _SeatDotsBar({
    required this.capacity,
    required this.bookedSeats,
    required this.occupancy,
    required this.freeColor,
  });

  @override
  Widget build(BuildContext context) {
    if (capacity > 24) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: LinearProgressIndicator(
          value: occupancy,
          minHeight: 8,
          backgroundColor: freeColor,
          valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.accentAmber),
        ),
      );
    }

    final booked = bookedSeats.clamp(0, capacity);
    return Row(
      children: [
        for (var i = 0; i < capacity; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: Container(
              height: 8,
              decoration: BoxDecoration(
                color: i < booked ? AppTheme.accentAmber : freeColor,
                borderRadius: BorderRadius.circular(9),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _TripRoadPainter extends CustomPainter {
  const _TripRoadPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 40) return;

    final sx = size.width / 62.0;
    const topY = 14.0;
    final bottomY = size.height - 14.0;
    final midY = (topY + bottomY) / 2.0;
    final span = bottomY - topY;

    final roadPath = Path()
      ..moveTo(31 * sx, topY)
      ..cubicTo(
        31 * sx,
        topY + span * 0.27,
        14 * sx,
        topY + span * 0.33,
        24 * sx,
        midY,
      )
      ..cubicTo(
        34 * sx,
        topY + span * 0.67,
        38 * sx,
        topY + span * 0.81,
        31 * sx,
        bottomY,
      );

    canvas.drawPath(
      roadPath,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 15
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    final dashPaint = Paint()
      ..color = AppTheme.brandTeal
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.butt;

    for (final metric in roadPath.computeMetrics()) {
      final start = math.min(12.0, metric.length * 0.15);
      final endLimit = math.max(start, metric.length - 12.0);
      var dist = start;
      const dashLen = 7.0;
      const gapLen = 6.0;
      final dashed = Path();
      while (dist < endLimit) {
        final segEnd = math.min(dist + dashLen, endLimit);
        dashed.addPath(metric.extractPath(dist, segEnd), Offset.zero);
        dist += dashLen + gapLen;
      }
      canvas.drawPath(dashed, dashPaint);
    }

    final stationPaint = Paint()..color = AppTheme.accentAmber;
    canvas.drawCircle(Offset(31 * sx, topY), 11, stationPaint);
    canvas.drawCircle(Offset(31 * sx, bottomY), 11, stationPaint);

    for (final metric in roadPath.computeMetrics()) {
      final tangent = metric.getTangentForOffset(metric.length * 0.5);
      if (tangent != null) {
        canvas.save();
        canvas.translate(tangent.position.dx, tangent.position.dy);
        canvas.rotate(math.atan2(tangent.vector.dy, tangent.vector.dx));
        paintMinibus(canvas, 0.62);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TripRoadPainter oldDelegate) => false;
}
