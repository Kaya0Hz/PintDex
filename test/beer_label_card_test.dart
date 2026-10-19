import 'dart:io';

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/widgets/beer_label_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

BeerEntry _beer({String brewery = 'Hopline Brewing'}) {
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
    notes: '',
    flavorProfiles: const ['citrus', 'hop'],
    purchaseLocationType: PurchaseLocationType.values.first,
    purchaseLocation: '',
    purchaseDate: null,
    productFormat: ProductFormat.values.first,
    pricePerUnit: null,
    totalCost: null,
    favorite: false,
    drinkHistory: [now],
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
          theme: buildPintDexTheme(ThemePreset.rusticPub),
          home: Scaffold(
            body: Center(
              child: SizedBox(width: width, child: BeerLabelCard(beer: _beer(), frontOnly: false)),
            ),
          ),
        ),
      );
      await tester.pump();

      FlutterError.onError = previous;
      expect(errors.whereType<ArgumentError>(), isEmpty);
    });
  }

  group('frontStatTextScale', () {
    test('follows the card scale below the design width', () {
      expect(frontStatTextScale(0.5), 0.5);
      expect(frontStatTextScale(190 / 420), closeTo(0.452, 0.001));
    });

    test('is capped at the design size', () {
      expect(frontStatTextScale(1), 1);
      expect(frontStatTextScale(1.6), 1);
    });

    test('falls back to the design size for degenerate input', () {
      expect(frontStatTextScale(0), 1);
      expect(frontStatTextScale(-1), 1);
      expect(frontStatTextScale(double.infinity), 1);
      expect(frontStatTextScale(double.nan), 1);
    });
  });

  group('front stats column', () {
    // Measure with the real card font; the default test font draws every glyph
    // a full em wide and would exaggerate wrapping.
    setUpAll(() async {
      final loader = FontLoader('Special Elite')
        ..addFont(Future.value(ByteData.sublistView(File('assets/fonts/Special_Elite/SpecialElite-Regular.ttf').readAsBytesSync())));
      await loader.load();
    });

    Future<List<FlutterErrorDetails>> pumpFront(WidgetTester tester, double width, BeerEntry beer) async {
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildPintDexTheme(ThemePreset.rusticPub),
          home: Scaffold(
            body: Center(child: SizedBox(width: width, child: BeerLabelCard(beer: beer))),
          ),
        ),
      );
      await tester.pump();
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
        // The stats column is 168 of the card's 420 design units wide.
        final columnWidth = width * 168 / 420;
        for (final label in ['Brewery:', 'Last had:']) {
          final text = find.text(label);
          expect(text, findsOneWidget);
          final painter = TextPainter(
            text: TextSpan(text: label, style: tester.widget<Text>(text).style),
            textDirection: TextDirection.ltr,
          )..layout();
          addTearDown(painter.dispose);
          expect(painter.width, lessThanOrEqualTo(columnWidth), reason: '$label is clipped at $width');
        }
      });
    }

    testWidgets('keeps the designed type sizes at full width', (tester) async {
      await pumpFront(tester, 420, _beer());
      expect(tester.widget<Text>(find.text('Brewery:')).style!.fontSize, 20);
      expect(tester.widget<Text>(find.text('Hopline Brewing')).style!.fontSize, 16);
    });

    testWidgets('shrinks type with the card instead of wrapping', (tester) async {
      await pumpFront(tester, 210, _beer());
      expect(tester.widget<Text>(find.text('Brewery:')).style!.fontSize, closeTo(10, 0.01));
      expect(tester.widget<Text>(find.text('Hopline Brewing')).style!.fontSize, closeTo(8, 0.01));
    });

    testWidgets('does not grow type past the design size on wide cards', (tester) async {
      await pumpFront(tester, 560, _beer());
      expect(tester.widget<Text>(find.text('Brewery:')).style!.fontSize, 20);
    });
  });
}
