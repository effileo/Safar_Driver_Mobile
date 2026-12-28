import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/time_window.dart';
import '../../../shared/widgets/highland.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../trips/models/trip_model.dart';

/// People who still need a seat, standing in line behind a minibus, for each
/// direction of one route. People who already booked are only mentioned.
class DemandQueueCard extends StatelessWidget {
  final DirectionDemand outbound;
  final DirectionDemand returnDirection;
  final String outboundDay;
  final String returnDay;
  final int seatCapacity;
  final String lang;
  final String Function(String) tr;

  /// Asks the station for a queue; null hides the buttons of that direction.
  final VoidCallback? onTakeOutbound;
  final VoidCallback? onTakeReturn;

  /// Whether this driver already waits for an answer about that queue.
  final bool askedOutbound;
  final bool askedReturn;
  final bool actionsDisabled;

  const DemandQueueCard({
    super.key,
    required this.outbound,
    required this.returnDirection,
    required this.outboundDay,
    required this.returnDay,
    required this.seatCapacity,
    required this.lang,
    required this.tr,
    this.onTakeOutbound,
    this.onTakeReturn,
    this.askedOutbound = false,
    this.askedReturn = false,
    this.actionsDisabled = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr('queue_title'),
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          _lane(
            'outbound',
            outbound,
            outboundDay,
            onTakeOutbound,
            askedOutbound,
          ),
          const Divider(height: 32),
          _lane(
            'return',
            returnDirection,
            returnDay,
            onTakeReturn,
            askedReturn,
          ),
        ],
      ),
    );
  }

  Widget _lane(
    String id,
    DirectionDemand direction,
    String day,
    VoidCallback? onTake,
    bool asked,
  ) {
    final people = direction.requestedSeats;
    final extra = people - seatCapacity;
    final notes = <String>[
      if (people > 0 && seatCapacity > 0)
        extra > 0
            ? tr('queue_more_than_full')
                .replaceAll('{seats}', '$seatCapacity')
                .replaceAll('{left}', '$extra')
            : tr('queue_fits')
                .replaceAll('{people}', '$people')
                .replaceAll('{seats}', '$seatCapacity'),
      if (direction.reservedSeats > 0)
        tr('queue_booked').replaceAll('{people}', '${direction.reservedSeats}'),
    ];

    return Column(
      key: Key('demand_queue_$id'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${direction.origin} → ${direction.destination} · $day',
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppTheme.textSecondary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          people == 0
              ? tr('queue_empty')
              : tr('queue_people').replaceAll('{people}', '$people'),
          key: Key('demand_queue_${id}_count'),
          style: TextStyle(
            fontSize: people == 0 ? 16 : 24,
            fontWeight: FontWeight.w800,
            color: people == 0 ? AppTheme.textMuted : AppTheme.coralText,
          ),
        ),
        if (people > 0) ...[
          const SizedBox(height: 10),
          QueueLine(people: people),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final slot in direction.timeWindows)
                if (slot.requestedSeats > 0)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppTheme.sand,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${TimeWindow.full(slot.label, lang, tr)}: ${slot.requestedSeats}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
            ],
          ),
        ],
        for (final note in notes) ...[
          const SizedBox(height: 6),
          Text(
            note,
            style: const TextStyle(
              fontSize: 13,
              height: 1.35,
              color: AppTheme.textMuted,
            ),
          ),
        ],
        if (people > 0 && asked) ...[
          const SizedBox(height: 12),
          Text(
            tr('queue_already_asked'),
            key: Key('queue_asked_$id'),
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppTheme.warningFg,
            ),
          ),
        ] else if (people > 0 && onTake != null) ...[
          const SizedBox(height: 12),
          PrimaryButton(
            key: Key('queue_take_$id'),
            label: tr('queue_ask_btn'),
            onPressed: actionsDisabled ? null : onTake,
          ),
        ],
      ],
    );
  }
}

/// One drawn person per waiting passenger, wrapping into further rows.
class QueueLine extends StatelessWidget {
  static const int maxDrawn = 60;
  static const double _busWidth = 96;
  static const double _step = 21;
  static const double _rowHeight = 54;

  final int people;

  const QueueLine({super.key, required this.people});

  @override
  Widget build(BuildContext context) {
    final drawn = math.min(people, maxDrawn);
    return ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, box) {
              final first = math.max(1, (box.maxWidth - _busWidth) ~/ _step);
              final next = math.max(1, box.maxWidth ~/ _step);
              final rows =
                  drawn <= first ? 1 : 1 + ((drawn - first) / next).ceil();
              return CustomPaint(
                size: Size(box.maxWidth, rows * _rowHeight),
                painter: _QueuePainter(drawn, first, next, rows),
              );
            },
          ),
          if (people > drawn)
            Text(
              '+${people - drawn}',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
              ),
            ),
        ],
      ),
    );
  }
}

class _QueuePainter extends CustomPainter {
  final int drawn;
  final int first;
  final int next;
  final int rows;

  const _QueuePainter(this.drawn, this.first, this.next, this.rows);

  @override
  void paint(Canvas canvas, Size size) {
    const rowHeight = QueueLine._rowHeight;
    final ground = Paint()
      ..color = AppTheme.sandLine
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var row = 0; row < rows; row++) {
      final y = (row + 1) * rowHeight - 5;
      canvas.drawLine(Offset(1, y), Offset(size.width - 1, y), ground);
    }

    const busScale = 0.44;
    canvas
      ..save()
      ..translate(QueueLine._busWidth - 8, rowHeight - 5 - 98 * busScale)
      // The minibus faces away from the people, as at the front of a queue.
      ..scale(-1, 1);
    paintMinibusSide(canvas, busScale);
    canvas.restore();

    for (var i = 0; i < drawn; i++) {
      final inFirst = i < first;
      final row = inFirst ? 0 : 1 + (i - first) ~/ next;
      final column = inFirst ? i : (i - first) % next;
      final left = inFirst ? QueueLine._busWidth : 0.0;
      paintPassenger(
        canvas,
        Offset(
          left + (column + 0.5) * QueueLine._step,
          (row + 1) * rowHeight - 6,
        ),
        42,
        i,
      );
    }
  }

  @override
  bool shouldRepaint(_QueuePainter old) =>
      old.drawn != drawn || old.first != first || old.next != next;
}
