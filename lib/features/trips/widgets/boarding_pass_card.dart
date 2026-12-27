import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ethiopian_time.dart';
import '../../../shared/widgets/seat_fare.dart';
import '../../../shared/widgets/highland.dart';
import '../../../shared/widgets/status_badge.dart';
import '../models/trip_model.dart';
import 'trip_scene.dart';

/// Boarding pass hero card for the driver's next upcoming trip.
class BoardingPassCard extends StatefulWidget {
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

  @override
  State<BoardingPassCard> createState() => _BoardingPassCardState();
}

class _BoardingPassCardState extends State<BoardingPassCard> {
  final GlobalKey _dottedLineKey = GlobalKey();
  static final RegExp _timeSplitPattern = RegExp(r'^(.*?)(?:,\s*)?(\d{2}:\d{2})$');

  @override
  Widget build(BuildContext context) {
    final trip = widget.trip;
    final tr = widget.tr;
    final occupancy = trip.capacity > 0
        ? (trip.bookedSeats / trip.capacity).clamp(0.0, 1.0)
        : 0.0;
    final shortId = trip.id.length > 13 ? trip.id.substring(0, 13) : trip.id;
    final originalDep = trip.plannedDeparture != null
        ? EthiopianTime.formatDeparture(
            trip.plannedDeparture!,
            now: widget.now,
            lang: widget.lang,
          )
        : (trip.departureTime.isEmpty
            ? tr('scheduled_word')
            : trip.departureTime);
    final newDepInstant = trip.effectiveEstimatedDeparture;
    final newDep = newDepInstant != null
        ? EthiopianTime.formatDeparture(
            newDepInstant,
            now: widget.now,
            lang: widget.lang,
          )
        : null;
    final effectiveDeparture = newDepInstant ?? trip.plannedDeparture;

    final timeMatch = _timeSplitPattern.firstMatch(originalDep.trim());
    final depDatePrefix = timeMatch?.group(1)?.trim() ?? '';
    final depClockTime = timeMatch?.group(2);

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

    final hasDelayBox = trip.hasDelay ||
        (trip.delayOrCancelNote != null && trip.delayOrCancelNote!.isNotEmpty);
    final hasOperatorNote =
        trip.approvalReason != null && trip.approvalReason!.isNotEmpty;

    final seatsText =
        '${trip.capacity > 0 ? '${trip.bookedSeats}/${trip.capacity}' : '${trip.bookedSeats}'} ${tr('seats_lower')}';

    return _TicketClip(
      dottedLineKey: _dottedLineKey,
      child: Material(
        color: AppTheme.surfaceWhite,
        child: InkWell(
          onTap: widget.onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 176,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    TripScene(
                      effectiveDeparture,
                      horizon: 92,
                      seed: 70,
                    ),
                    Positioned(
                      top: 14,
                      left: 16,
                      right: 16,
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (trip.approvalCode != null)
                            StatusBadge(
                              label: trip.approvalCode!,
                              tone: trip.approvalDecision == 'Rejected'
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
                          if (trip.hasDelay && trip.status != 'Delayed')
                            StatusBadge(
                              label: tr('status_delayed'),
                              tone: StatusTone.warning,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const TibebBand(height: 14),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('from_label'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: AppTheme.textMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            originLabel,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              height: 1.15,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          if (showOriginStation) ...[
                            const SizedBox(height: 2),
                            Text(
                              originStation,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w400,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (hasOriginDest && destinationLabel.isNotEmpty) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              tr('to_label'),
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: AppTheme.textMuted,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              destinationLabel,
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                height: 1.15,
                                color: AppTheme.brandTeal,
                              ),
                            ),
                            if (showDestStation) ...[
                              const SizedBox(height: 2),
                              Text(
                                destStation,
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w400,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(
                key: _dottedLineKey,
                height: 28,
                width: double.infinity,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 22),
                  child: Center(
                    child: ExcludeSemantics(
                      child: SizedBox(
                        height: 2,
                        width: double.infinity,
                        child: CustomPaint(painter: _DottedLinePainter()),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.end,
                        spacing: 14,
                        runSpacing: 10,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                depDatePrefix.isNotEmpty
                                    ? '${tr('dep_short')}: $depDatePrefix'
                                    : tr('dep_short'),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w400,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                              const SizedBox(height: 2),
                              if (depClockTime != null)
                                Text(
                                  depClockTime,
                                  style: const TextStyle(
                                    fontSize: 30,
                                    fontWeight: FontWeight.w800,
                                    height: 1.1,
                                    color: AppTheme.coral,
                                  ),
                                )
                              else
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    originalDep,
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      height: 1.15,
                                      color: AppTheme.coral,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          if (trip.officialFareEtb > 0)
                            SeatFare(fareEtb: trip.officialFareEtb, perSeat: tr('per_seat'), alignment: CrossAxisAlignment.start, style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                height: 1.15,
                                color: AppTheme.brandTeal,
                              ),),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                shortId,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              if (trip.plateNo.isNotEmpty)
                                Text(
                                  trip.plateNo,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w400,
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (hasDelayBox || hasOperatorNote) ...[
                      const SizedBox(height: 12),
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
                    if (trip.capacity > 0) ...[
                      const SizedBox(height: 14),
                      _SeatDotsBar(
                        capacity: trip.capacity,
                        bookedSeats: trip.bookedSeats,
                        occupancy: occupancy,
                      ),
                    ],
                    const SizedBox(height: 10),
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
                              fontWeight: FontWeight.w500,
                              color: AppTheme.textMuted,
                            ),
                          ),
                          if (widget.onTap != null)
                            Text(
                              '${tr('open_manifest_btn')} →',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.brandTeal,
                              ),
                            ),
                        ],
                      ),
                    ),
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

  const _SeatDotsBar({
    required this.capacity,
    required this.bookedSeats,
    required this.occupancy,
  });

  @override
  Widget build(BuildContext context) {
    if (capacity > 24) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: LinearProgressIndicator(
          value: occupancy,
          minHeight: 8,
          backgroundColor: AppTheme.sand,
          valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.accentAmber),
        ),
      );
    }

    final booked = bookedSeats.clamp(0, capacity);
    final gap = capacity > 18 ? 3.0 : 4.0;
    final radius = capacity > 18 ? 3.0 : 5.0;
    return Row(
      children: [
        for (var i = 0; i < capacity; i++) ...[
          if (i > 0) SizedBox(width: gap),
          Expanded(
            child: AspectRatio(
              aspectRatio: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: i < booked ? AppTheme.accentAmber : AppTheme.sand,
                  borderRadius: BorderRadius.circular(radius),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _DottedLinePainter extends CustomPainter {
  const _DottedLinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final y = size.height / 2;
    final path = Path()
      ..moveTo(0, y)
      ..lineTo(size.width, y);
    canvas.drawPath(
      highlandDashes(path, 2, 7),
      Paint()
        ..color = AppTheme.sandLine
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _DottedLinePainter oldDelegate) => false;
}

class _BoardingPassClipper extends CustomClipper<Path> {
  static const double cornerRadius = 28;
  static const double notchRadius = 14;
  final double notchY;

  const _BoardingPassClipper({
    required this.notchY,
  });

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    final r = math.min(cornerRadius, math.min(w / 2, h / 2));
    final nr = math.min(notchRadius, w / 4);
    final ny = notchY.clamp(r + nr, math.max(r + nr, h - r - nr));

    return Path()
      ..moveTo(r, 0)
      ..lineTo(w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, ny - nr)
      ..arcToPoint(
        Offset(w, ny + nr),
        radius: Radius.circular(nr),
        clockwise: false,
      )
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..lineTo(0, ny + nr)
      ..arcToPoint(
        Offset(0, ny - nr),
        radius: Radius.circular(nr),
        clockwise: false,
      )
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..close();
  }

  @override
  bool shouldReclip(covariant _BoardingPassClipper old) =>
      notchY != old.notchY;
}

class _TicketClip extends SingleChildRenderObjectWidget {
  final GlobalKey dottedLineKey;

  const _TicketClip({
    required this.dottedLineKey,
    required super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTicketClip(dottedLineKey);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderTicketClip renderObject,
  ) {
    renderObject.dottedLineKey = dottedLineKey;
  }
}

class _RenderTicketClip extends RenderProxyBox {
  GlobalKey dottedLineKey;
  final LayerHandle<ClipPathLayer> _clipPathLayer =
      LayerHandle<ClipPathLayer>();

  _RenderTicketClip(this.dottedLineKey);

  @override
  void dispose() {
    _clipPathLayer.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) return;
    var notchY = size.height * 0.65;
    final target = dottedLineKey.currentContext?.findRenderObject();
    if (target is RenderBox && target.attached && target.hasSize) {
      final transform = target.getTransformTo(this);
      notchY = MatrixUtils.transformPoint(
        transform,
        Offset(0, target.size.height / 2),
      ).dy;
    }
    final path = _BoardingPassClipper(notchY: notchY).getClip(size);
    _clipPathLayer.layer = context.pushClipPath(
      needsCompositing,
      offset,
      Offset.zero & size,
      path,
      super.paint,
      oldLayer: _clipPathLayer.layer,
    );
  }
}
