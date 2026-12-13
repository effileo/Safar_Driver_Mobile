import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'features/dashboard/screens/driver_home_screen.dart';
import 'features/earnings/screens/checkout_summary_screen.dart';
import 'features/trips/models/trip_model.dart';
import 'features/trips/screens/assigned_trips_screen.dart';
import 'features/trips/services/trip_service.dart';

void main() {
  runApp(const SafarDriverApp());
}

class SafarDriverApp extends StatelessWidget {
  const SafarDriverApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SAFAR Driver',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const DriverShell(),
    );
  }
}

class DriverShell extends StatefulWidget {
  const DriverShell({super.key});

  @override
  State<DriverShell> createState() => _DriverShellState();
}

class _DriverShellState extends State<DriverShell> {
  int _tab = 0;
  final List<DriverTripModel> _trips = List.of(DriverTripService.initialTrips);

  @override
  Widget build(BuildContext context) {
    final pages = [
      DriverHomeScreen(
        onAnnounceTrip: (route, time) {
          setState(() {
            _trips.insert(
              0,
              DriverTripModel(
                id: 'TRP-2026-${100 + _trips.length}',
                route: route,
                departureTime: time,
                bookedSeats: 0,
                capacity: 44,
                status: 'Announced',
              ),
            );
            _tab = 1;
          });
        },
      ),
      AssignedTripsScreen(trips: _trips),
      const CheckoutSummaryScreen(),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('SAFAR Driver')),
      body: pages[_tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.analytics_outlined), label: 'Demand'),
          NavigationDestination(icon: Icon(Icons.directions_bus_outlined), label: 'My Trips'),
          NavigationDestination(icon: Icon(Icons.payments_outlined), label: 'Settlements'),
        ],
      ),
    );
  }
}
