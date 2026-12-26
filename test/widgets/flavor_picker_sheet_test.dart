import 'dart:io';

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/widgets/flavor_picker_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opens the picker the way the editor does; [result] is read after it closes.
Future<List<String>? Function()> _open(WidgetTester tester, {List<String> initial = const [], Size size = const Size(412, 915)}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  List<String>? result;
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await showModalBottomSheet<List<String>>(
            context: context,
            isScrollControlled: true,
            enableDrag: false,
            backgroundColor: Colors.transparent,
            builder: (context) => FlavorPickerSheet(initial: initial),
          ),
          child: const Text('open'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return () => result;
}

Finder _flavor(String key) => find.byKey(ValueKey('flavor-$key'));
Finder _inPaddle(String key) => find.byKey(ValueKey('paddle-$key'));
final _done = find.byKey(const ValueKey('flavors-done'));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => WidgetController.hitTestWarningShouldBeFatal = true);
  tearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);

  test('every flavor is in one group and has its icon and glow', () {
    expect(availableFlavorProfiles.toSet(), hasLength(availableFlavorProfiles.length));
    for (final flavor in availableFlavorProfiles) {
      expect(File('assets/flavor-profiles/$flavor.png').existsSync(), isTrue, reason: flavor);
      expect(File('assets/flavor-profiles/glow/$flavor.png').existsSync(), isTrue, reason: flavor);
    }
  });

  test('flavors beers were saved with before are still there', () {
    expect(
      availableFlavorProfiles,
      containsAll([
        'banana', 'biscuit', 'bready', 'caramel', 'cherry', 'chocolate', 'citrus', 'coconut', 'coffee', 'earthy', 'floral', 'fruity', //
        'herbal', 'honey', 'hop', 'oak', 'peanut', 'pine', 'smokey', 'spicy', 'tart', 'tropical', 'vanilla', 'wheat',
      ]),
    );
  });

  test('labels read as words', () {
    expect(flavorProfileLabel('stone_fruit'), 'Stone fruit');
    expect(flavorProfileLabel('hop'), 'Hop');
  });

  testWidgets('picks land in the paddle, three at most, and Done returns them', (tester) async {
    final result = await _open(tester);
    for (final flavor in ['apple', 'cherry', 'lime', 'mango']) {
      await _tap(tester, _flavor(flavor));
    }
    expect(_inPaddle('lime'), findsOneWidget);
    expect(_inPaddle('mango'), findsNothing);
    expect(find.textContaining('Paddle is full'), findsOneWidget);
    await tester.tap(_done);
    await tester.pumpAndSettle();
    expect(result(), ['apple', 'cherry', 'lime']);
  });

  testWidgets('tapping a pick, on the shelf or in the paddle, takes it out', (tester) async {
    final result = await _open(tester, initial: ['apple', 'cherry', 'lime']);
    await _tap(tester, _flavor('apple'));
    await _tap(tester, _inPaddle('lime'));
    await tester.tap(_done);
    await tester.pumpAndSettle();
    expect(result(), ['cherry']);
  });

  testWidgets('a tag jumps to its shelves while the paddle and Done stay', (tester) async {
    await _open(tester, initial: ['apple']);
    expect(_flavor('cinnamon').hitTestable(), findsNothing);
    await _tap(tester, find.byKey(const ValueKey('tab-Spice')));
    expect(_flavor('cinnamon').hitTestable(), findsOneWidget);
    expect(_inPaddle('apple').hitTestable(), findsOneWidget);
    expect(_done.hitTestable(), findsOneWidget);
  });

  testWidgets('the last flavor scrolls clear of the Done plate', (tester) async {
    await _open(tester);
    await tester.drag(_flavor('apple'), const Offset(0, -5000));
    await tester.pumpAndSettle();
    expect(tester.getRect(_flavor(availableFlavorProfiles.last)).bottom, lessThanOrEqualTo(tester.getRect(_done).top + 14));
  });

  for (final size in [const Size(320, 480), const Size(800, 400), const Size(1200, 1000)]) {
    testWidgets('fits a ${size.width.toInt()} x ${size.height.toInt()} window', (tester) async {
      await _open(tester, initial: ['passion_fruit', 'marshmallow', 'grapefruit'], size: size);
      expect(tester.takeException(), isNull);
      expect(_done.hitTestable(), findsOneWidget);
    });
  }

  for (final (width, scale) in const [(320.0, 1.0), (360.0, 1.0), (384.0, 1.0), (400.0, 1.0), (412.0, 1.0), (360.0, 1.3), (412.0, 1.3), (320.0, 2.0)]) {
    testWidgets('the full paddle message can be read on ${width.toInt()} wide with text x$scale', (tester) async {
      final font = FontLoader('Special Elite')..addFont(Future.value(ByteData.sublistView(File('assets/fonts/Special_Elite/SpecialElite-Regular.ttf').readAsBytesSync())));
      await font.load();
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _open(tester, initial: ['hop', 'citrus', 'pine'], size: Size(width, 740));
      expect(find.text('FLAVORS'), findsOneWidget);

      await _tap(tester, _flavor('apple'));

      final message = tester.renderObject<RenderParagraph>(find.textContaining('Paddle is full'));
      expect(message.didExceedMaxLines, isFalse);
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });
  }
}
