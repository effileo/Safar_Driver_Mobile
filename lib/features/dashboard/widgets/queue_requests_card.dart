import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ethiopian_time.dart';
import '../../../shared/widgets/status_badge.dart';
import '../models/queue_request.dart';

/// The driver's coming queue requests and the station operator's answers.
class QueueRequestsCard extends StatelessWidget {
  final List<QueueRequest> requests;
  final String? cancellingId;

  /// Null while changes are not possible, for example offline.
  final ValueChanged<QueueRequest>? onCancel;
  final DateTime now;
  final String lang;
  final String Function(String) tr;

  const QueueRequestsCard({
    super.key,
    required this.requests,
    required this.now,
    required this.lang,
    required this.tr,
    this.cancellingId,
    this.onCancel,
  });

  (String, StatusTone) _status(QueueRequestStatus status) => switch (status) {
        QueueRequestStatus.pending => ('queue_status_pending', StatusTone.warning),
        QueueRequestStatus.approved => ('status_approved', StatusTone.success),
        QueueRequestStatus.rejected => ('status_rejected', StatusTone.danger),
        QueueRequestStatus.cancelled => ('status_cancelled', StatusTone.neutral),
        QueueRequestStatus.expired => ('queue_status_expired', StatusTone.neutral),
      };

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
            tr('queue_my_requests'),
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary,
            ),
          ),
          for (final (index, request) in requests.indexed) ...[
            if (index == 0) const SizedBox(height: 14) else const Divider(height: 28),
            _row(request),
          ],
        ],
      ),
    );
  }

  Widget _row(QueueRequest request) {
    final (labelKey, tone) = _status(request.status);
    final when = EthiopianTime.formatDeparture(
      request.plannedDeparture,
      now: now,
      lang: lang,
    );
    final reason = request.rejectionReason;
    return Column(
      key: Key('queue_request_${request.id}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${request.origin} → ${request.destination}',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '$when · ${request.plateNo}',
          style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 8),
        StatusBadge(label: tr(labelKey), tone: tone),
        if (request.status == QueueRequestStatus.rejected && reason != null) ...[
          const SizedBox(height: 6),
          Text(
            tr('alert_reason').replaceAll('{reason}', reason),
            style: const TextStyle(fontSize: 13, color: AppTheme.dangerFg),
          ),
        ],
        if (request.status == QueueRequestStatus.pending) ...[
          const SizedBox(height: 4),
          TextButton(
            key: Key('queue_cancel_${request.id}'),
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.dangerFg,
              padding: EdgeInsets.zero,
              minimumSize: const Size(48, 44),
            ),
            onPressed: onCancel == null || cancellingId != null
                ? null
                : () => onCancel!(request),
            child: Text(tr('queue_cancel_btn')),
          ),
        ],
      ],
    );
  }
}
