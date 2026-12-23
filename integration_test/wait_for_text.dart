import 'package:flutter_test/flutter_test.dart';

/// A Firestore snapshot can arrive after the last frame of a route transition.
Future<void> waitForText(WidgetTester tester, String label) async {
  final target = find.text(label);
  final clock = Stopwatch()..start();
  while (target.evaluate().isEmpty &&
      clock.elapsed < const Duration(seconds: 10)) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(target, findsOneWidget);
}
