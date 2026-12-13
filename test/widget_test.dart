import 'package:flutter_test/flutter_test.dart';
import 'package:safar_driver_mobile/main.dart';

void main() {
  testWidgets('Driver app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const SafarDriverApp());
    expect(find.text('SAFAR Driver'), findsOneWidget);
  });
}
