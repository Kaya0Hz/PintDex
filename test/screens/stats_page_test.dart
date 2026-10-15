import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/screens/stats_page.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/widgets/grunge/grunge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

BeerEntry _beer(String id, String title, {required int overall, required int drinks, bool favorite = false, String brewery = ''}) {
  final day = DateTime(2026, 9, 1);
  return BeerEntry(
    id: id,
    title: title,
    imagePath: '',
    imageScale: 1,
    imageOffsetX: 0,
    imageOffsetY: 0,
    type: BeerType.ipa,
    sweetnessRating: 3,
    bitternessRating: 3,
    bodyRating: 3,
    acidityRating: 3,
    overallRating: overall,
    brewery: brewery,
    style: '',
    abv: null,
    ibu: null,
    notes: '',
    flavorProfiles: const [],
    purchaseLocationType: PurchaseLocationType.values.first,
    purchaseLocation: '',
    purchaseDate: null,
    productFormat: ProductFormat.values.first,
    pricePerUnit: null,
    totalCost: null,
    favorite: favorite,
    drinkHistory: [for (var i = 0; i < drinks; i++) day.add(Duration(days: i))],
    createdAt: day,
  );
}

final List<BeerEntry> _seed = [
  _beer('a', 'Amber Lager', overall: 3, drinks: 1, brewery: 'Hopline'),
  _beer('b', 'Midnight Stout', overall: 9, drinks: 4, favorite: true, brewery: 'Hopline'),
  _beer('c', 'Forest Sour', overall: 6, drinks: 2, favorite: true, brewery: 'Wild Yard'),
];

Future<void> _pumpStats(WidgetTester tester, List<BeerEntry> beers) async {
  tester.view.physicalSize = const Size(412, 915) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildPintDexTheme(ThemePreset.rusticPub),
      home: StatsPage(repository: BeerRepository(seedEntries: beers)),
    ),
  );
  await tester.pump();
}

/// The number shown under a counter label in the "At a glance" panel.
String _counterValue(WidgetTester tester, String label) {
  final tile = find.ancestor(of: find.text(label), matching: find.byType(Stack)).first;
  final texts = tester.widgetList<Text>(find.descendant(of: tile, matching: find.byType(Text))).map((t) => t.data).toList();
  return texts.last!;
}

void main() {
  testWidgets('renders seeded stats on a phone without errors', (tester) async {
    await _pumpStats(tester, _seed);
    expect(tester.takeException(), isNull);
    expect(find.byType(GrungeBackground), findsOneWidget);
    expect(find.text('A quick read on how the shelf is drinking right now.'), findsOneWidget);
    for (final title in ['Stats', 'Cellar pulse', 'At a glance', 'Highlights', 'Top beers']) {
      await tester.scrollUntilVisible(find.widgetWithText(SprayHeader, title), 200);
      expect(find.widgetWithText(SprayHeader, title), findsOneWidget, reason: title);
    }
    expect(find.ancestor(of: find.widgetWithText(SprayHeader, 'Top beers'), matching: find.byType(GrungePanel)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('counts beers, drinks, favorites and average', (tester) async {
    await _pumpStats(tester, _seed);
    expect(_counterValue(tester, 'Beers'), '3');
    expect(_counterValue(tester, 'Drinks'), '7');
    expect(_counterValue(tester, 'Favorites'), '2');
    expect(_counterValue(tester, 'Avg'), '6.0');
    expect(find.text('Low 1'), findsOneWidget);
    expect(find.text('Mid 1'), findsOneWidget);
    expect(find.text('Good 0'), findsOneWidget);
    expect(find.text('Great 1'), findsOneWidget);
  });

  testWidgets('shows highlights', (tester) async {
    await _pumpStats(tester, _seed);
    expect(find.text('Midnight Stout (4)'), findsOneWidget);
    expect(find.text('2'), findsWidgets); // unique breweries (also the favorites counter)
    expect(find.text('Midnight Stout'), findsWidgets);
  });

  testWidgets('ranks top beers by overall rating', (tester) async {
    await _pumpStats(tester, _seed);
    await tester.scrollUntilVisible(find.text('Amber Lager'), 200);
    final stout = tester.getTopLeft(find.text('9/10 · ${BeerType.ipa.label}')).dy;
    final sour = tester.getTopLeft(find.text('6/10 · ${BeerType.ipa.label}')).dy;
    final lager = tester.getTopLeft(find.text('3/10 · ${BeerType.ipa.label}')).dy;
    expect(stout, lessThan(sour));
    expect(sour, lessThan(lager));
    expect(find.bySemanticsLabel('Top beer'), findsOneWidget);
    expect(find.text('#2'), findsOneWidget);
    expect(find.text('#3'), findsOneWidget);
    expect(find.text('4 drinks'), findsOneWidget);
    expect(find.text('1 drink'), findsOneWidget);
  });

  testWidgets('rating bar segments are painted at full height', (tester) async {
    await _pumpStats(tester, _seed);
    final bar = find.byKey(const ValueKey('rating-bar'));
    final segments = find.descendant(of: bar, matching: find.byType(ColoredBox));
    expect(segments, findsNWidgets(4));
    for (final element in segments.evaluate()) {
      expect(element.size!.height, greaterThan(0));
    }
  });

  testWidgets('empty shelf shows friendly placeholders', (tester) async {
    await _pumpStats(tester, const []);
    expect(tester.takeException(), isNull);
    expect(find.text('No beers tracked yet. Stats wake up after your first label.'), findsOneWidget);
    expect(_counterValue(tester, 'Beers'), '0');
    expect(_counterValue(tester, 'Avg'), '0.0');
    expect(find.text('None'), findsOneWidget);
    expect(find.text('None yet'), findsNWidgets(2));
    await tester.scrollUntilVisible(find.text('Add a few beers to see rankings.'), 200);
    expect(find.text('Add a few beers to see rankings.'), findsOneWidget);
  });

  testWidgets('long beer titles do not overflow', (tester) async {
    await _pumpStats(tester, [
      _beer('x', 'An Extraordinarily Long Barrel Aged Imperial Breakfast Stout With Maple', overall: 8, drinks: 3, favorite: true),
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every label uses an app font', (tester) async {
    await _pumpStats(tester, _seed);
    for (final richText in tester.widgetList<RichText>(find.byType(RichText))) {
      final span = richText.text;
      if (span is TextSpan && span.toPlainText().trim().isEmpty) continue;
      expect(span.style?.fontFamily, isNotNull, reason: 'No fontFamily for "${span.toPlainText()}"');
    }
  });
}
