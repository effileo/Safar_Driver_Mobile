import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ethiopian_time.dart';
import '../services/earnings_service.dart';

/// Where the money of one trip is: paid by passengers and held by the station,
/// the trip approved, then sent to the driver's account.
class TransferSteps extends StatelessWidget {
  final TripSettlementModel trip;
  final String Function(double) formatAmount;
  final String lang;
  final String Function(String) tr;

  const TransferSteps({
    super.key,
    required this.trip,
    required this.formatAmount,
    required this.lang,
    required this.tr,
  });

  @override
  Widget build(BuildContext context) {
    final hasMoney = trip.netDriverPayoutEtb > 0;
    final paidByPassengers = trip.netDriverPayoutEtb + trip.taxEtb;
    final settled = trip.settlementStatus.trim().toUpperCase() == 'SETTLED';
    final sentAmount = settled && trip.settledTotalEtb <= 0
        ? trip.netDriverPayoutEtb
        : trip.settledTotalEtb;
    final sent = sentAmount > 0;
    final fullySent = sent && (settled || trip.outstandingEtb <= 0);
    final last = trip.payments.isEmpty ? null : trip.payments.first;
    final verifier = trip.verifiedByOperatorName;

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
            tr('transfer_title'),
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppTheme.brandTeal,
            ),
          ),
          const SizedBox(height: 14),
          _Step(
            key: const Key('transfer_step_held'),
            done: hasMoney,
            title: hasMoney
                ? tr('transfer_held')
                    .replaceAll('{amount}', formatAmount(paidByPassengers))
                : tr('transfer_no_money'),
            detail: hasMoney && !fullySent ? tr('transfer_held_detail') : null,
          ),
          _Step(
            key: const Key('transfer_step_approved'),
            done: trip.isApproved,
            title: tr(trip.isApproved
                ? 'transfer_approved'
                : 'transfer_waiting_approval'),
          ),
          _Step(
            key: const Key('transfer_step_sent'),
            done: fullySent,
            isLast: true,
            title: !sent
                ? tr('transfer_next')
                : fullySent
                    ? tr('transfer_sent').replaceAll(
                        '{amount}', formatAmount(sentAmount))
                    : tr('transfer_partly')
                        .replaceAll('{paid}', formatAmount(sentAmount))
                        .replaceAll(
                            '{total}', formatAmount(trip.netDriverPayoutEtb)),
            detail: !sent
                ? null
                : [
                    if (last != null)
                      '${EthiopianTime.formatShortDate(last.paidAt, lang: lang)}, ${EthiopianTime.formatTime(last.paidAt)}',
                    if (verifier != null && verifier.trim().isNotEmpty)
                      '${tr('confirmed_by_prefix')} $verifier',
                  ].join(' · '),
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  final bool done;
  final bool isLast;
  final String title;
  final String? detail;

  const _Step({
    super.key,
    required this.done,
    required this.title,
    this.detail,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    final hasDetail = detail != null && detail!.isNotEmpty;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Icon(
                done ? Icons.check_circle_rounded : Icons.schedule_rounded,
                size: 24,
                color: done ? AppTheme.brandTeal : AppTheme.accentAmber,
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 3,
                    margin: const EdgeInsets.symmetric(vertical: 3),
                    decoration: BoxDecoration(
                      color: done ? AppTheme.brandTeal : AppTheme.sandLine,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 2, bottom: isLast ? 0 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.3,
                      fontWeight: done ? FontWeight.w700 : FontWeight.w500,
                      color:
                          done ? AppTheme.textPrimary : AppTheme.textSecondary,
                    ),
                  ),
                  if (hasDetail)
                    Text(
                      detail!,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: AppTheme.textMuted,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
