import 'package:flutter_test/flutter_test.dart';
import 'package:safar_driver_mobile/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('Driver app smoke test renders SAFAR DRIVER sign-in', (WidgetTester tester) async {
    await tester.pumpWidget(const SafarDriverApp(skipAutoRestore: true));
    expect(find.bySemanticsLabel('SAFAR DRIVER'), findsOneWidget);
  });
}
