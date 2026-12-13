import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../trips/models/trip_model.dart';
import '../../trips/services/trip_service.dart';

class DriverHomeScreen extends StatelessWidget {
  final void Function(String route, String time) onAnnounceTrip;

  const DriverHomeScreen({super.key, required this.onAnnounceTrip});

  void _openAnnounceSheet(BuildContext context) {
    String selectedRoute = 'Addis Ababa → Hawassa';
    String selectedTime = '10:30 AM';

    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Announce Intended Trip', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text('Vehicle: AA-3-48210 (44 seats) • NID & License Verified'),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: selectedRoute,
              items: const [
                DropdownMenuItem(value: 'Addis Ababa → Hawassa', child: Text('Addis Ababa → Hawassa (650 ETB)')),
                DropdownMenuItem(value: 'Hawassa → Addis Ababa', child: Text('Hawassa → Addis Ababa (650 ETB)')),
                DropdownMenuItem(value: 'Addis Ababa → Adama', child: Text('Addis Ababa → Adama (220 ETB)')),
              ],
              onChanged: (v) => selectedRoute = v ?? selectedRoute,
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentAmber),
              onPressed: () {
                onAnnounceTrip(selectedRoute, selectedTime);
                Navigator.of(ctx).pop();
              },
              child: const Text('Publish Trip Across All Channels'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: const Color(0xFFF0FDFA),
          child: const Padding(
            padding: EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Dawit Bekele • Plate AA-3-48210', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                SizedBox(height: 4),
                Text('NID: FIN-8841-2094 • License valid until 2028-04-12'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text('Live Outbound & Return Demand', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 8),
        ...DriverTripService.demandList.map((RouteDemandSummary d) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(d.route, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Outbound: ${d.outboundBooked} booked • ${d.outboundRequests} requests'),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('Return: ${d.returnBooked} booked • ${d.returnRequests} requests'),
                  ],
                ),
              ),
            )),
        const SizedBox(height: 10),
        ElevatedButton.icon(
          onPressed: () => _openAnnounceSheet(context),
          icon: const Icon(Icons.campaign_outlined),
          label: const Text('Announce Intended Trip'),
        ),
      ],
    );
  }
}
