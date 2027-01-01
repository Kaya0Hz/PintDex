import 'dart:io';

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/widgets/beer_label_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// [full] fills every back-face field (purchase info, notes, five drinks).
BeerEntry _beer({String brewery = 'Hopline Brewing', bool full = false}) {
  final now = DateTime(2026, 10, 1);
  return BeerEntry(
    id: 'narrow',
    title: 'Sunset Hazy IPA',
    imagePath: '',
    imageScale: 1,
    imageOffsetX: 0,
    imageOffsetY: 0,
    type: BeerType.ipa,
    sweetnessRating: 6,
    bitternessRating: 8,
    bodyRating: 5,
    acidityRating: 3,
    overallRating: 9,
    brewery: brewery,
    style: 'IPA',
    abv: 6.5,
    ibu: 55,
    notes: full ? 'Tart raspberry, very bright and a little funky on the finish.' : '',
    flavorProfiles: const ['citrus', 'hop'],
    purchaseLocationType: PurchaseLocationType.values.first,
    purchaseLocation: full ? 'Corner Store on Main Street' : '',
    purchaseDate: full ? now : null,
    productFormat: ProductFormat.values.first,
    pricePerUnit: full ? 4.5 : null,
    totalCost: full ? 1075.5 : null,
    favorite: false,
    drinkHistory: full ? [for (var i = 0; i < 239; i++) now.subtract(Duration(days: i))] : [now],
    createdAt: now,
  );
}

void main() {
  group('backScoreIconSize', () {
    test('caps icons at 24px on wide rows', () {
      final size = backScoreIconSize(availableWidth: 400, availableHeight: 40);
      expect(size.width, 24);
      expect(size.height, 24);
    });

    test('fits ten icons plus spacing into the row width', () {
      final size = backScoreIconSize(availableWidth: 120, availableHeight: 40, spacing: 1);
      expect(size.width * beerRatingMax + (beerRatingMax - 1), lessThanOrEqualTo(120));
    });

    test('does not throw when the row is shorter than the 12px minimum', () {
      // Used to call clamp(12, maxHeight - 2) with an upper bound below 12.
      for (final height in [0.0, 5.0, 10.0, 13.9]) {
        final size = backScoreIconSize(availableWidth: 200, availableHeight: height);
        expect(size.height, lessThanOrEqualTo(height < 2 ? 0 : height - 2));
        expect(size.height, greaterThanOrEqualTo(0));
      }
    });

    test('handles zero, negative and unbounded space', () {
      expect(backScoreIconSize(availableWidth: 0, availableHeight: 0), Size.zero);
      expect(backScoreIconSize(availableWidth: -10, availableHeight: 20).width, 0);
      final unbounded = backScoreIconSize(availableWidth: double.infinity, availableHeight: double.infinity);
      expect(unbounded.width, 24);
      expect(unbounded.height, 24);
    });
  });

  for (final width in [140.0, 170.0, 200.0]) {
    testWidgets('label card back builds at ${width.toInt()}px wide without a clamp error', (tester) async {
      final errors = <Object>[];
      final previous = FlutterError.onError;
      FlutterError.onError = (details) => errors.add(details.exception);
      addTearDown(() => FlutterError.onError = previous);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildPintDexTheme(),
          home: Scaffold(
            body: Center(
              child: SizedBox(width: width, child: BeerLabelCard(beer: _beer())),
            ),
          ),
        ),
      );
      await tester.pump();

      FlutterError.onError = previous;
      expect(errors.whereType<ArgumentError>(), isEmpty);
    });
  }

  group('front stats column', () {
    // Measure with the real card font; the default test font draws every glyph
    // a full em wide and would exaggerate wrapping.
    setUpAll(() async {
      final loader = FontLoader('Special Elite')
        ..addFont(Future.value(ByteData.sublistView(File('assets/fonts/Special_Elite/SpecialElite-Regular.ttf').readAsBytesSync())));
      await loader.load();
    });

    Future<List<FlutterErrorDetails>> pumpFront(WidgetTester tester, double width, BeerEntry beer, {bool withBack = false}) async {
      // Tall enough that even the widest card (560 x 933) is sized by its width.
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildPintDexTheme(),
          home: Scaffold(
            body: Center(child: SizedBox(width: width, child: BeerLabelCard(beer: beer))),
          ),
        ),
      );
      await tester.pump();
      if (withBack) {
        // The back only lays out its panels once it is facing the viewer.
        await tester.tap(find.byType(BeerLabelCard));
        await tester.pumpAndSettle();
      }
      FlutterError.onError = previous;
      return errors;
    }

    // 2-column shelf on 360-412dp phones is ~150-190dp per card; 420 is the design size.
    const widths = [150.0, 175.0, 190.0, 210.0, 300.0, 380.0, 420.0, 560.0];

    for (final width in widths) {
      testWidgets('does not overflow at ${width.toInt()}px wide', (tester) async {
        final errors = await pumpFront(tester, width, _beer(brewery: 'The Extraordinarily Long Name Brewing Company'));
        expect(errors.map((e) => e.exceptionAsString()), isEmpty);
      });

      testWidgets('fits "Brewery:" and "Last had:" labels in the column at ${width.toInt()}px', (tester) async {
        await pumpFront(tester, width, _beer());
        // The stats column is 168 of the card's 420 design units wide; the
        // whole card is drawn at design size and scaled by width / 420.
        final scale = width / 420;
        for (final label in ['Brewery:', 'Last had:']) {
          final text = find.text(label);
          expect(text, findsOneWidget);
          final painter = TextPainter(
            text: TextSpan(text: label, style: tester.widget<Text>(text).style),
            textDirection: TextDirection.ltr,
          )..layout();
          addTearDown(painter.dispose);
          final rendered = tester.getRect(text);
          expect(rendered.width, lessThanOrEqualTo(168 * scale + 0.01), reason: '$label is clipped at $width');
          // One line, not "Brewe/ry:".
          expect(rendered.height, lessThan(painter.height * scale * 1.5), reason: '$label wraps at $width');
        }
      });

      testWidgets('back face lays out without errors at ${width.toInt()}px', (tester) async {
        final errors = await pumpFront(tester, width, _beer(brewery: 'The Extraordinarily Long Name Brewing Company', full: true), withBack: true);
        expect(errors.map((e) => e.exceptionAsString()), isEmpty);
      });
    }

    testWidgets('keeps the designed type sizes and scales the whole card uniformly', (tester) async {
      await pumpFront(tester, 420, _beer());
      expect(tester.widget<Text>(find.text('Brewery:')).style!.fontSize, 20);
      expect(tester.widget<Text>(find.text('Hopline Brewing')).style!.fontSize, 16);
      final design = tester.getRect(find.text('Brewery:'));
      for (final width in [210.0, 560.0]) {
        await pumpFront(tester, width, _beer());
        final rect = tester.getRect(find.text('Brewery:'));
        expect(rect.width / design.width, closeTo(width / 420, 0.01), reason: 'at $width');
        expect(rect.height / design.height, closeTo(width / 420, 0.01), reason: 'at $width');
      }
    });
  });

  group('back notes', () {
    Future<void> pumpBack(WidgetTester tester, String notes) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final base = _beer(full: true);
      final beer = BeerEntry.fromJson({...base.toJson(), 'notes': notes});
      await tester.pumpWidget(
        MaterialApp(
          theme: buildPintDexTheme(),
          home: Scaffold(body: Center(child: SizedBox(width: 420, child: BeerLabelCard(beer: beer)))),
        ),
      );
      await tester.tap(find.byType(BeerLabelCard));
      await tester.pumpAndSettle();
    }

    testWidgets('shows a note of the full $beerNotesMaxLength characters', (tester) async {
      final note = List.filled(beerNotesMaxLength, 'a').join();
      await pumpBack(tester, note);
      expect(find.text(note), findsOneWidget);
    });

    testWidgets('short notes keep the full size', (tester) async {
      await pumpBack(tester, 'Crisp.');
      final text = tester.widget<Text>(find.text('Crisp.'));
      expect(text.style!.fontSize, 16);
      expect(text.maxLines, 4);
    });

    testWidgets('long notes shrink and stop on the last printed line', (tester) async {
      // One long word per line at full size, whichever font the test has.
      const note = 'Chocolate blueberry raspberry pineapple tangerine grapefruit espresso';
      await pumpBack(tester, note);
      final finder = find.text(note);
      expect(tester.widget<Text>(finder).style!.fontSize, lessThan(16));
      final paragraph = tester.renderObject<RenderParagraph>(finder);
      final lines = paragraph.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: note.length)).map((box) => box.top).toSet();
      expect(lines.length, lessThanOrEqualTo(4));
    });

    testWidgets('shortens longer notes from old backups with an ellipsis', (tester) async {
      final note = List.filled(beerNotesMaxLength + 10, 'b').join();
      await pumpBack(tester, note);
      expect(find.text(note), findsNothing);
      expect(find.text('${note.substring(0, beerNotesMaxLength - 3)}...'), findsOneWidget);
    });
  });

  testWidgets('the back is only built while the card is turned', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildPintDexTheme(),
      home: Scaffold(body: Center(child: SizedBox(width: 420, child: BeerLabelCard(beer: _beer(full: true))))),
    ));
    await tester.pump();
    final back = find.text('DRINK HISTORY (LAST 5)', skipOffstage: false);
    expect(back, findsNothing);

    await tester.tap(find.byType(BeerLabelCard));
    await tester.pumpAndSettle();
    expect(back, findsOneWidget);

    await tester.tap(find.byType(BeerLabelCard));
    await tester.pumpAndSettle();
    expect(back, findsNothing);
  });

  group('purchase info', () {
    Future<void> pumpBack(WidgetTester tester, BeerEntry beer) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: buildPintDexTheme(),
        home: Scaffold(body: Center(child: SizedBox(width: 420, child: BeerLabelCard(beer: beer)))),
      ));
      await tester.tap(find.byType(BeerLabelCard));
      await tester.pumpAndSettle();
    }

    final twoDrinks = [DateTime(2026, 10, 1), DateTime(2026, 10, 2)];

    testWidgets('no place entered shows Not set, never the menu label', (tester) async {
      await pumpBack(tester, _beer().copyWith(purchaseLocationType: PurchaseLocationType.other, pricePerUnit: 5));
      expect(find.text('CUSTOM'), findsNothing);
      expect(find.text('Not set'), findsOneWidget);
    });

    testWidgets('a picked place type still shows its name', (tester) async {
      await pumpBack(tester, _beer().copyWith(purchaseLocationType: PurchaseLocationType.pub));
      expect(find.text('PUB'), findsOneWidget);
    });

    testWidgets('a long place ends with an ellipsis instead of vanishing', (tester) async {
      const place = 'The Very Long Named Neighbourhood Bottle Shop and Taproom on Main Street';
      await pumpBack(tester, _beer().copyWith(purchaseLocation: place));
      expect(tester.widget<Text>(find.text(place.toUpperCase())).overflow, TextOverflow.ellipsis);
    });

    testWidgets('a typed total cost is what the card shows', (tester) async {
      await pumpBack(tester, _beer().copyWith(pricePerUnit: 2.5, totalCost: 12.99, drinkHistory: twoDrinks));
      expect(find.text('\$2.50'), findsOneWidget);
      expect(find.text('\$12.99'), findsOneWidget);
      expect(find.text('\$5.00'), findsNothing);
    });

    testWidgets('with no total, the card works it out from the price', (tester) async {
      await pumpBack(tester, _beer().copyWith(pricePerUnit: 2.5, drinkHistory: twoDrinks));
      expect(find.text('\$5.00'), findsOneWidget);
    });
  });

  group('drink dates', () {
    Future<void> pumpCard(WidgetTester tester, List<DateTime> drinks, {bool back = false, AppSettings? settings, bool full = false}) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Widget app = MaterialApp(
        theme: buildPintDexTheme(),
        home: Scaffold(body: Center(child: SizedBox(width: 420, child: BeerLabelCard(beer: _beer(full: full).copyWith(drinkHistory: drinks))))),
      );
      if (settings != null) {
        app = AppSettingsScope(settings: settings, child: app);
      }
      await tester.pumpWidget(app);
      if (back) {
        await tester.tap(find.byType(BeerLabelCard));
      }
      await tester.pumpAndSettle();
    }

    testWidgets('"Last had" shows just the day for a drink added without a time', (tester) async {
      await pumpCard(tester, [DateTime(2024, 3, 9)]);
      expect(find.text('9 Mar 2024'), findsOneWidget);
    });

    testWidgets('"Last had" shows the time when the drink has one', (tester) async {
      await pumpCard(tester, [DateTime(2024, 3, 9, 18, 5)]);
      expect(find.text('9 Mar 2024 6:05pm'), findsOneWidget);
    });

    testWidgets('the back history leaves out the time for day-only drinks', (tester) async {
      await pumpCard(tester, [DateTime(2024, 3, 9), DateTime(2024, 4, 2, 21, 40)], back: true);
      expect(find.text('09 MAR 2024'), findsOneWidget);
      expect(find.text('02 APR 2024'), findsOneWidget);
      expect(find.text('9:40 PM'), findsOneWidget);
      expect(find.text('12:00 AM'), findsNothing);
    });

    testWidgets('month-first dates on the front and back', (tester) async {
      final settings = AppSettings()..dateStyle = DateStyle.monthFirst;
      await pumpCard(tester, [DateTime(2024, 3, 9, 18, 5)], settings: settings);
      expect(find.text('Mar 9, 2024 6:05pm'), findsOneWidget);

      await pumpCard(tester, [DateTime(2024, 3, 9)], settings: settings, back: true);
      expect(find.text('MAR 09, 2024'), findsOneWidget);
    });

    testWidgets('the back shows the chosen currency and serving unit', (tester) async {
      final settings = AppSettings()
        ..currencySymbol = '€'
        ..volumeUnit = VolumeUnit.usFlOz;
      // The fixture has a typed total, which differs from the single price.
      await pumpCard(tester, [DateTime(2024, 3, 9), DateTime(2024, 3, 10)], settings: settings, back: true, full: true);
      expect(find.text('€4.50'), findsOneWidget);
      expect(find.text('€1075.50'), findsOneWidget);
      expect(find.text('CAN 12 OZ'), findsOneWidget);
      expect(find.textContaining('\$'), findsNothing);
    });
  });

  group('flavor glow', () {
    (int, int) pngSize(String path) {
      final header = ByteData.sublistView(File(path).readAsBytesSync(), 16, 24);
      return (header.getUint32(0), header.getUint32(4));
    }

    test('every flavor icon has a baked glow with the padding the card expects', () {
      final icons = Directory('assets/flavor-profiles').listSync().whereType<File>().where((f) => f.path.endsWith('.png')).toList();
      expect(icons, isNotEmpty);
      for (final icon in icons) {
        final glowPath = flavorGlowAssetFor(icon.path.replaceAll(r'\', '/'));
        expect(File(glowPath).existsSync(), isTrue, reason: 'Missing $glowPath: run tool/art/generate_flavor_glows.py');
        final (iconW, iconH) = pngSize(icon.path);
        final (glowW, glowH) = pngSize(glowPath);
        // Icons are baked at 250 wide; the glow adds flavorGlowPad of that size on each side.
        final bakedH = iconH * 250 / iconW;
        expect(glowW, closeTo(250 * (1 + 2 * flavorGlowPad), 1), reason: glowPath);
        expect(glowH, closeTo(bakedH * (1 + 2 * flavorGlowPad), 2), reason: glowPath);
      }
    });

    testWidgets('notes stay between the red margin line and the edge of the paper', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const notes = 'Juicy, soft, dangerously easy to drink.';
      for (final width in [300.0, 380.0, 420.0, 560.0]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildPintDexTheme(),
            home: Scaffold(body: Center(child: SizedBox(width: width, child: BeerLabelCard(key: ValueKey(width), beer: _beer().copyWith(notes: notes))))),
          ),
        );
        await tester.pump();
        await tester.tap(find.byType(BeerLabelCard));
        await tester.pumpAndSettle();
        final card = tester.getRect(find.byType(BeerLabelCard));
        final text = tester.getRect(find.text(notes));
        final unit = card.width / 420;
        // The notes panel spans 200 to 395 of the card's 420 units, and the
        // red line is 14% across it (column 84 of the 600 in the image).
        final redLine = (200 + 195 * 0.14) * unit;
        expect(text.left - card.left, greaterThan(redLine + 2), reason: 'card $width wide');
        expect(text.left - card.left, lessThan(redLine + 9), reason: 'card $width wide');
        expect(text.right - card.left, closeTo((395 - 12) * unit, 0.5), reason: 'card $width wide');
      }
    });

    testWidgets('large phone text keeps the words inside their spots, front and back', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildPintDexTheme(),
          home: Scaffold(body: Center(child: SizedBox(width: 420, child: BeerLabelCard(beer: _beer(full: true))))),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byType(BeerLabelCard));
      await tester.pumpAndSettle();
      expect(find.text('BEER SCORECARD'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the card draws no live blur behind flavor icons', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildPintDexTheme(),
          home: Scaffold(body: Center(child: SizedBox(width: 300, child: BeerLabelCard(beer: _beer())))),
        ),
      );
      await tester.pump();
      expect(find.byType(ImageFiltered), findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);
    });
  });
}
