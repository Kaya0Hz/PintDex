import 'package:beer_tracker/utils/formatting.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<BuildContext> pumpContext(WidgetTester tester) async {
    late BuildContext captured;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) {
      captured = context;
      return const SizedBox();
    })));
    return captured;
  }

  testWidgets('a date picked without a time shows the day only', (tester) async {
    final context = await pumpContext(tester);
    expect(formatDateTime(context, DateTime(2026, 10, 1)), 'Oct 1, 2026');
    expect(formatDateTime(context, null), 'Not set');
  });

  testWidgets('a date with a time shows both', (tester) async {
    final context = await pumpContext(tester);
    expect(formatDateTime(context, DateTime(2026, 10, 1, 18, 30)), 'Oct 1, 2026 at 6:30 PM');
    expect(formatDateTime(context, DateTime(2026, 10, 1, 0, 5)), 'Oct 1, 2026 at 12:05 AM');
  });

  test('only exact midnight counts as no time', () {
    expect(hasTimeOfDay(DateTime(2026, 10, 1)), isFalse);
    expect(hasTimeOfDay(DateTime(2026, 10, 1, 0, 0, 12)), isTrue);
    expect(hasTimeOfDay(DateTime(2026, 10, 1, 0, 0, 0, 0, 7)), isTrue);
    expect(hasTimeOfDay(DateTime(2026, 10, 1, 13)), isTrue);
  });
}
