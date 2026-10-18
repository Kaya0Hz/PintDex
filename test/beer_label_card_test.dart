import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/widgets/beer_label_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

BeerEntry _beer() {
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
    brewery: 'Hopline Brewing',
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
}
