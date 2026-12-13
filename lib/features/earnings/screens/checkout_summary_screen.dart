import 'package:flutter/material.dart';

class CheckoutSummaryScreen extends StatelessWidget {
  const CheckoutSummaryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        Card(
          child: ListTile(
            title: Text('TRP-2026-081 • Addis → Hawassa', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('Pending Station Operator Cash Checkout'),
            trailing: Text('14,300 ETB', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          ),
        ),
        SizedBox(height: 10),
        Card(
          child: ListTile(
            title: Text('TRP-2026-070 • Hawassa → Addis', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('Settled by Operator Abebe T.'),
            trailing: Text('26,000 ETB', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF166534))),
          ),
        ),
      ],
    );
  }
}
