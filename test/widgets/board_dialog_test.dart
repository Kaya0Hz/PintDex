import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/widgets/grunge/board.dart';
import 'package:beer_tracker/widgets/grunge/board_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<List<String>> open(WidgetTester tester, {Size size = const Size(384, 853), double textScale = 1, double keyboard = 0, bool off = false}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final tapped = <String>[];
    await tester.pumpWidget(MaterialApp(
      theme: buildPintDexTheme(),
      home: BoardDialog(
        title: 'Export a backup first?',
        actions: [
          PaintStrip(label: 'Cancel', paint: StripPaint.off, onTap: () => tapped.add('Cancel')),
          PaintStrip(label: 'Export backup', paint: StripPaint.green, onTap: off ? null : () => tapped.add('Export')),
        ],
        content: TextField(decoration: boardFieldDecoration(label: 'Name', error: 'Already saved')),
      ),
    ));
    return tapped;
  }

  for (final (size, scale, keyboard) in const [(Size(320, 480), 2.0, 220.0), (Size(640, 340), 2.0, 180.0), (Size(320, 568), 1.0, 0.0), (Size(1600, 900), 1.0, 0.0)]) {
    testWidgets('every button can be reached at ${size.width.toInt()}x${size.height.toInt()}, text x$scale, keyboard ${keyboard.toInt()}', (tester) async {
      final tapped = await open(tester, size: size, textScale: scale, keyboard: keyboard);
      expect(tester.takeException(), isNull);
      for (final label in ['Cancel', 'Export backup']) {
        await tester.ensureVisible(find.text(label));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
      }
      expect(tapped, ['Cancel', 'Export']);
    });
  }

  testWidgets('a button that is off does nothing and says so', (tester) async {
    final handle = tester.ensureSemantics();
    final tapped = await open(tester, off: true);
    await tester.tap(find.text('Export backup'));
    expect(tapped, isEmpty);
    expect(tester.getSemantics(find.text('Export backup')), matchesSemantics(label: 'Export backup', isButton: true, hasEnabledState: true, isEnabled: false));
    handle.dispose();
  });
}
