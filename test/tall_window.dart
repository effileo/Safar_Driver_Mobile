import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pages are lazy lists, so content below the test window is never built.
/// Gives the test a window tall enough to build the whole page.
void useTallWindow(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}
