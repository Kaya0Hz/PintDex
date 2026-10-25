import 'package:beer_tracker/main.dart';
import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

BeerEntry _beer(int i) {
  final day = DateTime(2026, 10, 1);
  return BeerEntry(
    id: 'b$i',
    title: 'Beer $i',
    imagePath: '',
    imageScale: 1,
    imageOffsetX: 0,
    imageOffsetY: 0,
    type: BeerType.sour,
    sweetnessRating: 3,
    bitternessRating: 3,
    bodyRating: 3,
    acidityRating: 3,
    overallRating: 8 - i,
    brewery: 'Nickel Brook',
    style: 'Sour',
    abv: 4.0,
    ibu: 8,
    notes: '',
    flavorProfiles: const ['cherry'],
    purchaseLocationType: PurchaseLocationType.values.first,
    purchaseLocation: '',
    purchaseDate: null,
    productFormat: ProductFormat.values.first,
    pricePerUnit: null,
    totalCost: null,
    favorite: false,
    drinkHistory: [day],
    createdAt: day,
  );
}

/// Pumps the home shelf at [width] and returns the first two cards' rects.
/// The whole home page sits inside a 5px margin.
Future<List<Rect>> _shelf(WidgetTester tester, {required double width, required int columns}) async {
  tester.view.physicalSize = Size(width, 900) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final settings = AppSettings()
    ..lastSeenAppVersion = appVersion
    ..homeShelfColumns = columns
    ..showHomeTips = false;
  await tester.pumpWidget(MaterialApp(
    theme: buildPintDexTheme(ThemePreset.rusticPub),
    home: BeerHomePage(repository: BeerRepository(seedEntries: [for (var i = 0; i < 4; i++) _beer(i)]), settings: settings),
  ));
  await tester.pump();
  final cards = find.byType(BeerCard);
  await tester.scrollUntilVisible(cards.first, 200, scrollable: find.byType(Scrollable).first);
  return [for (var i = 0; i < 2; i++) tester.getRect(cards.at(i))];
}

void main() {
  testWidgets('two cards on a phone use tight margins so the cards get the width', (tester) async {
    // Galaxy S22 Ultra at its default display size.
    final cards = await _shelf(tester, width: 384, columns: 2);
    // Flush with the page margin, like the masthead.
    expect(cards[0].left, closeTo(5, 0.5));
    expect(cards[1].left - cards[0].right, closeTo(8, 0.5));
    expect(384 - cards[1].right, closeTo(5, 0.5));
    expect(cards[0].width, closeTo((384 - 10 - 8) / 2, 0.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('one card per row keeps the roomy margins', (tester) async {
    final cards = await _shelf(tester, width: 384, columns: 1);
    expect(cards[0].left, closeTo(25, 0.5));
    expect(cards[0].width, closeTo(384 - 50, 0.5));
  });

  testWidgets('wide screens keep the roomy margins with two cards', (tester) async {
    final cards = await _shelf(tester, width: 800, columns: 2);
    expect(cards[0].left, closeTo(25, 0.5));
    expect(cards[1].left - cards[0].right, closeTo(18, 0.5));
  });
}
