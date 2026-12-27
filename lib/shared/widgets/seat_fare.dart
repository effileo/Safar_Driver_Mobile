import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// The official price of one seat, marked as such so it is not mistaken for
/// what the driver earns from the whole trip.
class SeatFare extends StatelessWidget {
  final double fareEtb;
  final String perSeat;
  final TextStyle style;
  final CrossAxisAlignment alignment;

  const SeatFare({
    super.key,
    required this.fareEtb,
    required this.perSeat,
    required this.style,
    this.alignment = CrossAxisAlignment.end,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: alignment,
      children: [
        Text('${fareEtb.toStringAsFixed(0)} ETB', style: style),
        Text(
          perSeat,
          textAlign: switch (alignment) {
            CrossAxisAlignment.start => TextAlign.start,
            CrossAxisAlignment.center => TextAlign.center,
            _ => TextAlign.end,
          },
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }
}
