import 'package:flutter/material.dart';
import '../models/trip_model.dart';

class AssignedTripsScreen extends StatelessWidget {
  final List<DriverTripModel> trips;

  const AssignedTripsScreen({super.key, required this.trips});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: trips.length,
      itemBuilder: (context, index) {
        final t = trips[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            title: Text(t.route, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${t.id} • ${t.departureTime} • ${t.bookedSeats}/${t.capacity} seats'),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFDBEAFE),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                t.status,
                style: const TextStyle(color: Color(0xFF1E40AF), fontWeight: FontWeight.w700, fontSize: 12),
              ),
            ),
          ),
        );
      },
    );
  }
}
