import 'package:beer_tracker/services/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

String? _resolvedFamily(WidgetTester tester, String text) {
  final richText = tester.widget<RichText>(
    find.descendant(of: find.text(text), matching: find.byType(RichText)).first,
  );
  return richText.text.style?.fontFamily;
}

void main() {
  for (final preset in ThemePreset.values) {
    testWidgets('chip and segmented labels use Special Elite (${preset.label})', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildPintDexTheme(preset),
          home: Scaffold(
            body: Column(
              children: [
                const Chip(label: Text('Plain chip')),
                ChoiceChip(label: const Text('Choice chip'), selected: true, onSelected: (_) {}),
                FilterChip(label: const Text('Filter chip'), selected: false, onSelected: (_) {}),
                SegmentedButton<int>(
                  segments: const [ButtonSegment(value: 1, label: Text('Segment'))],
                  selected: const {1},
                  onSelectionChanged: (_) {},
                ),
              ],
            ),
          ),
        ),
      );

      for (final label in ['Plain chip', 'Choice chip', 'Filter chip', 'Segment']) {
        expect(_resolvedFamily(tester, label), 'Special Elite', reason: label);
      }
    });
  }
}
