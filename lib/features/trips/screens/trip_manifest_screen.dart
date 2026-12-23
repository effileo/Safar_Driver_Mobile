import 'package:flutter/material.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/language_switcher.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/status_badge.dart';
import '../models/trip_model.dart';
import '../services/trip_service.dart';

/// Trip Manifest & Delay/Cancel Alert screen matching Figma Driver / 06 & 07.
class TripManifestScreen extends StatefulWidget {
  final String tripId;
  final TripService? tripService;
  final LanguageController languageController;
  final TripManifestResponse? initialManifest;
  final VoidCallback? onTripUpdated;
  final VoidCallback? onOpenUssdSimulator;

  const TripManifestScreen({
    super.key,
    required this.tripId,
    this.tripService,
    required this.languageController,
    this.initialManifest,
    this.onTripUpdated,
    this.onOpenUssdSimulator,
  });

  @override
  State<TripManifestScreen> createState() => _TripManifestScreenState();
}

class _TripManifestScreenState extends State<TripManifestScreen> {
  TripManifestResponse? _manifestData;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _manifestData = widget.initialManifest;
    if (widget.tripService != null && widget.initialManifest == null) {
      _loadManifest();
    }
  }

  Future<void> _loadManifest() async {
    final service = widget.tripService;
    if (service == null) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await service.fetchTripManifest(widget.tripId);
      if (!mounted) return;
      setState(() => _manifestData = result);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _openDelayCancelSheet({required bool startInCancelMode}) async {
    final data = _manifestData;
    if (data == null) return;

    final updated = await showModalBottomSheet<TripStatusUpdateResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _DelayCancelSheet(
        trip: data.trip,
        tripService: widget.tripService,
        languageController: widget.languageController,
        startInCancelMode: startInCancelMode,
      ),
    );

    if (updated == null || !mounted) return;
    widget.onTripUpdated?.call();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppTheme.elevatedSurface,
        content: Text(
          updated.status == 'Cancelled'
              ? 'Trip cancelled. ${updated.notificationsSent} notified, ${updated.refundsInitiated} refund(s) initiated.'
              : 'Delay alert sent to ${updated.notificationsSent} passenger(s).',
        ),
      ),
    );
    await _loadManifest();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.languageController,
      builder: (context, _) {
        final tr = widget.languageController.tr;
        final data = _manifestData;
        final trip = data?.trip;
        final isMutable = trip != null &&
            !const {'Arrived', 'Cancelled', 'Departed'}.contains(trip.status);

        return Scaffold(
          appBar: AppBar(
            title: Text(tr('my_trips_manifest')),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: LanguageSwitcher(
                    currentLang: widget.languageController.lang,
                    onSelected: widget.languageController.setLanguage,
                  ),
                ),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: _loadManifest,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_isLoading) const LinearProgressIndicator(minHeight: 2),
                if (_errorMessage != null)
                  Card(
                    color: AppTheme.dangerBg,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            _errorMessage!,
                            style: const TextStyle(color: AppTheme.dangerFg, fontSize: 13),
                          ),
                          if (trip == null) ...[
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    key: const Key('manifest_retry_btn'),
                                    onPressed: _loadManifest,
                                    child: Text(tr('retry_btn')),
                                  ),
                                ),
                                if (widget.onOpenUssdSimulator != null) ...[
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: ElevatedButton(
                                      key: const Key('manifest_ussd_fallback_btn'),
                                      onPressed: widget.onOpenUssdSimulator,
                                      child: const Text('*842#'),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                if (trip != null) ...[
                  _buildTripSummaryCard(trip, isMutable, tr),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${tr('passenger_manifest')} (${data!.manifest.length})',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          color: AppTheme.textMuted,
                        ),
                      ),
                      Text(
                        '${trip.bookedSeats} ${tr('confirmed_word')}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.primaryTeal,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (data.manifest.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          tr('no_passengers_yet'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppTheme.textSecondary),
                        ),
                      ),
                    )
                  else
                    ...data.manifest.map(_buildPassengerTile),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTripSummaryCard(
    DriverTripModel trip,
    bool isMutable,
    String Function(String) tr,
  ) {
    final shortId = trip.id.length > 13 ? trip.id.substring(0, 13) : trip.id;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  shortId,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textMuted,
                  ),
                ),
                Wrap(
                  spacing: 6,
                  children: [
                    if (trip.approvalCode != null)
                      StatusBadge(
                        label: trip.approvalCode!,
                        tone: StatusTone.success,
                        showDot: false,
                      ),
                    StatusBadge.fromStatus(trip.status),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trip.departureTime.isEmpty ? tr('scheduled_word') : trip.departureTime,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      trip.origin.isNotEmpty ? trip.origin : trip.route,
                      style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.canvasBg,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppTheme.borderSlate),
                  ),
                  child: Text(
                    trip.capacity > 0
                        ? '${trip.bookedSeats} / ${trip.capacity} ${tr('seats_word')}'
                        : '${trip.bookedSeats} ${tr('seats_word')}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${trip.officialFareEtb.toStringAsFixed(0)} ETB',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.primaryTeal,
                      ),
                    ),
                    Text(
                      trip.destination,
                      style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                    ),
                  ],
                ),
              ],
            ),
            if (trip.delayOrCancelNote != null && trip.delayOrCancelNote!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                key: const Key('manifest_delay_cancel_note'),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: trip.status == 'Cancelled' ? AppTheme.dangerBg : AppTheme.warningBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: trip.status == 'Cancelled'
                        ? AppTheme.dangerBorder
                        : AppTheme.warningBorder,
                  ),
                ),
                child: Text(
                  trip.delayOrCancelNote!,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: trip.status == 'Cancelled' ? AppTheme.dangerFg : AppTheme.warningFg,
                  ),
                ),
              ),
            ],
            if (isMutable) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('manifest_report_delay_btn'),
                      onPressed: () => _openDelayCancelSheet(startInCancelMode: false),
                      child: Text(tr('report_delay')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('manifest_cancel_trip_btn'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.dangerFg,
                        side: const BorderSide(color: AppTheme.dangerBorder),
                      ),
                      onPressed: () => _openDelayCancelSheet(startInCancelMode: true),
                      child: Text(tr('cancel_trip')),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPassengerTile(ManifestPassengerItem item) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppTheme.mintSurface,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'S${item.seatNo}',
                style: const TextStyle(
                  color: AppTheme.primaryTeal,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.passengerName,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${item.bookingCode} • ${item.channelLabel}',
                    style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                  ),
                ],
              ),
            ),
            StatusBadge.fromStatus(item.status),
          ],
        ),
      ),
    );
  }
}

class _DelayCancelSheet extends StatefulWidget {
  final DriverTripModel trip;
  final TripService? tripService;
  final LanguageController languageController;
  final bool startInCancelMode;

  const _DelayCancelSheet({
    required this.trip,
    required this.tripService,
    required this.languageController,
    required this.startInCancelMode,
  });

  @override
  State<_DelayCancelSheet> createState() => _DelayCancelSheetState();
}

class _DelayCancelSheetState extends State<_DelayCancelSheet> {
  final TextEditingController _customReasonCtrl = TextEditingController();
  String _selectedReason = 'Traffic / Highway';
  int _selectedDelayMinutes = 30;
  bool _isSubmitting = false;
  String? _sheetError;

  @override
  void dispose() {
    _customReasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitUpdate(String targetStatus) async {
    final reasonText = _customReasonCtrl.text.trim().isNotEmpty
        ? _customReasonCtrl.text.trim()
        : _selectedReason;

    if (widget.tripService == null) {
      Navigator.of(context).pop();
      return;
    }

    setState(() {
      _isSubmitting = true;
      _sheetError = null;
    });

    try {
      final res = await widget.tripService!.reportDelayOrCancel(
        tripId: widget.trip.id,
        status: targetStatus,
        reason: reasonText,
        delayMinutes: targetStatus == 'Delayed' ? _selectedDelayMinutes : null,
      );
      if (!mounted) return;
      Navigator.of(context).pop(res);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _sheetError = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final trip = widget.trip;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.languageController.tr('delay_cancel_title'),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trip.route,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${trip.bookedSeats} ${widget.languageController.tr('booked_notify_suffix')}',
                      style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (!widget.startInCancelMode) ...[
              Text(
                widget.languageController.tr('delay_reason_label'),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textMuted,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: ['Traffic / Highway', 'Mechanical Check', 'Road / Weather']
                    .map((reason) {
                  final selected = _selectedReason == reason;
                  return ChoiceChip(
                    label: Text(reason),
                    selected: selected,
                    showCheckmark: false,
                    selectedColor: AppTheme.warningBg,
                    backgroundColor: AppTheme.elevatedSurface,
                    side: BorderSide(
                      color: selected ? AppTheme.warningFg : AppTheme.borderSlate,
                    ),
                    labelStyle: TextStyle(
                      color: selected ? AppTheme.warningFg : AppTheme.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                    onSelected: (_) => setState(() => _selectedReason = reason),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Text(
                widget.languageController.tr('estimated_delay_label'),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textMuted,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [15, 30, 60].map((mins) {
                  final selected = _selectedDelayMinutes == mins;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text('+$mins ${widget.languageController.tr('min_short')}'),
                        selected: selected,
                        showCheckmark: false,
                        selectedColor: AppTheme.warningBg,
                        backgroundColor: AppTheme.elevatedSurface,
                        side: BorderSide(
                          color: selected ? AppTheme.warningFg : AppTheme.borderSlate,
                        ),
                        labelStyle: TextStyle(
                          color: selected ? AppTheme.warningFg : AppTheme.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                        onSelected: (_) => setState(() => _selectedDelayMinutes = mins),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              Text(
                widget.languageController.tr('delay_alerts_channels'),
                style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 12),
              PrimaryButton(
                key: const Key('confirm_send_delay_btn'),
                label:
                    '${widget.languageController.tr('send_delay_alert')} (+${_selectedDelayMinutes}m)',
                variant: PrimaryButtonVariant.amber,
                isLoading: _isSubmitting,
                onPressed: () => _submitUpdate('Delayed'),
              ),
              const SizedBox(height: 16),
            ],
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.dangerBg.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.dangerBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    widget.languageController.tr('need_cancel_trip'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppTheme.dangerFg,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.languageController.tr('cancel_refund_note'),
                    style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const Key('cancel_reason_field'),
                    controller: _customReasonCtrl,
                    decoration: InputDecoration(
                      hintText: widget.languageController.tr('cancel_reason_hint'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  PrimaryButton(
                    key: const Key('confirm_cancel_trip_btn'),
                    label: widget.languageController.tr('request_cancellation'),
                    variant: PrimaryButtonVariant.danger,
                    isLoading: _isSubmitting,
                    onPressed: () => _submitUpdate('Cancelled'),
                  ),
                ],
              ),
            ),
            if (_sheetError != null) ...[
              const SizedBox(height: 10),
              Text(
                _sheetError!,
                style: const TextStyle(color: AppTheme.dangerFg, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
