import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ethiopian_time.dart';
import '../../../shared/widgets/highland.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../trips/models/trip_model.dart';

/// Asks the station operator for the queue of one direction on one day.
/// Pops `true` once the request is saved.
class QueueRequestSheet extends StatefulWidget {
  final DirectionDemand direction;

  /// Ethiopian calendar day of the queue; only its date fields are used.
  final DateTime day;
  final String dayLabel;
  final List<DriverVehicleSummary> vehicles;
  final DateTime licenseExpiry;
  final DateTime Function() now;
  final String lang;
  final String Function(String) tr;
  final ValueListenable<bool>? isOfflineListenable;
  final Future<void> Function(String vehicleId, DateTime departure) onSubmit;

  const QueueRequestSheet({
    super.key,
    required this.direction,
    required this.day,
    required this.dayLabel,
    required this.vehicles,
    required this.licenseExpiry,
    required this.now,
    required this.lang,
    required this.tr,
    required this.onSubmit,
    this.isOfflineListenable,
  });

  /// The start of the busiest waiting time, or the soonest time a driver can
  /// normally leave when that is later on the same day.
  static TimeOfDay defaultTime(
    DirectionDemand direction,
    DateTime day,
    DateTime now,
  ) {
    DemandTimeSlot? busiest;
    for (final slot in direction.timeWindows) {
      if (slot.requestedSeats > (busiest?.requestedSeats ?? 0)) busiest = slot;
    }
    final hour = int.tryParse(busiest?.windowKey.split('-').first ?? '');
    final wanted = TimeOfDay(hour: (hour ?? 8).clamp(0, 23), minute: 0);
    final soonest = EthiopianTime.toEthiopianWall(
      EthiopianTime.defaultAnnounceDeparture(now: now),
    );
    final wantedAt =
        DateTime.utc(day.year, day.month, day.day, wanted.hour, wanted.minute);
    final isSameDay = soonest.year == day.year &&
        soonest.month == day.month &&
        soonest.day == day.day;
    return isSameDay && wantedAt.isBefore(soonest)
        ? TimeOfDay(hour: soonest.hour, minute: soonest.minute)
        : wanted;
  }

  @override
  State<QueueRequestSheet> createState() => _QueueRequestSheetState();
}

class _QueueRequestSheetState extends State<QueueRequestSheet> {
  late DriverVehicleSummary _vehicle = widget.vehicles.first;
  late TimeOfDay _time =
      QueueRequestSheet.defaultTime(widget.direction, widget.day, widget.now());
  bool _isSending = false;
  String? _serverError;

  String _tr(String key) => widget.tr(key);

  DateTime get _departure => EthiopianTime.fromEthiopianWall(
        widget.day.year,
        widget.day.month,
        widget.day.day,
        _time.hour,
        _time.minute,
      );

  String? _problem() {
    final departure = _departure;
    if (!departure.isAfter(widget.now().toUtc())) {
      return _tr('announce_past_time_error');
    }
    if (widget.licenseExpiry.toUtc().isBefore(departure)) {
      return _tr('error_license_expires_before_departure');
    }
    if (_vehicle.permitExpiry.toUtc().isBefore(departure)) {
      return _tr('error_permit_expires_before_departure');
    }
    return null;
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _time = picked;
      _serverError = null;
    });
  }

  Future<void> _send() async {
    if (_isSending || _problem() != null) {
      setState(() {});
      return;
    }
    setState(() {
      _isSending = true;
      _serverError = null;
    });
    try {
      await widget.onSubmit(_vehicle.id, _departure);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _serverError = AppLocalizations.formatApiError(e, widget.tr);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final direction = widget.direction;
    final error = _problem() ?? _serverError;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const TibebBand(height: 14),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _tr('queue_ask_btn'),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.brandTeal,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip:
                              MaterialLocalizations.of(context).closeButtonTooltip,
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close, size: 20),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${direction.origin} → ${direction.destination} · ${widget.dayLabel}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _tr('queue_people')
                          .replaceAll('{people}', '${direction.requestedSeats}'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.coralText,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (widget.vehicles.length > 1) ...[
                      DropdownButtonFormField<String>(
                        key: const Key('queue_vehicle_dropdown'),
                        isExpanded: true,
                        initialValue: _vehicle.id,
                        decoration: InputDecoration(
                          labelText: _tr('vehicle_select_label'),
                        ),
                        items: [
                          for (final v in widget.vehicles)
                            DropdownMenuItem(
                              value: v.id,
                              child: Text(
                                '${v.plateNo} · ${v.seatCapacity} ${_tr('seats_word')}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: _isSending
                            ? null
                            : (id) => setState(() {
                                  _vehicle = widget.vehicles.firstWhere(
                                    (v) => v.id == id,
                                    orElse: () => _vehicle,
                                  );
                                  _serverError = null;
                                }),
                      ),
                      const SizedBox(height: 14),
                    ],
                    Text(
                      '${_tr('departure_time_label')} · ${_tr('ethiopian_time_label')}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      key: const Key('queue_time_btn'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        backgroundColor: AppTheme.surfaceWhite,
                        foregroundColor: AppTheme.textPrimary,
                        side: const BorderSide(color: AppTheme.sandLine),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: _isSending ? null : _pickTime,
                      icon: const Icon(
                        Icons.schedule_rounded,
                        size: 18,
                        color: AppTheme.brandTeal,
                      ),
                      label: Text(EthiopianTime.formatTime(_departure)),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      _tr('queue_ask_note'),
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        error,
                        key: const Key('queue_sheet_error'),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.dangerFg,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    ListenableBuilder(
                      listenable:
                          Listenable.merge([widget.isOfflineListenable]),
                      builder: (context, _) {
                        final offline =
                            widget.isOfflineListenable?.value ?? false;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (offline) ...[
                              Text(
                                _tr('action_disabled_offline'),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.warningFg,
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],
                            PrimaryButton(
                              key: const Key('queue_send_btn'),
                              label: _tr('queue_send_btn'),
                              isLoading: _isSending,
                              onPressed: offline ? null : _send,
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
