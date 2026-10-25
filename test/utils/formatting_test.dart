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

  testWidgets('a purchase date without a time shows the day only', (tester) async {
    final context = await pumpContext(tester);
    expect(formatPurchaseDate(context, DateTime(2026, 10, 1)), 'Thu, Oct 1');
    expect(formatPurchaseDate(context, null), 'Not set');
  });

  testWidgets('a purchase date with a time shows both', (tester) async {
    final context = await pumpContext(tester);
    expect(formatPurchaseDate(context, DateTime(2026, 10, 1, 18, 30)), 'Thu, Oct 1 at 6:30 PM');
    expect(formatPurchaseDate(context, DateTime(2026, 10, 1, 0, 5)), 'Thu, Oct 1 at 12:05 AM');
  });
}
