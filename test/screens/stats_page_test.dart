import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/screens/stats_page.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/widgets/grunge/grunge.dart';
import 'package:beer_tracker/widgets/picked_up_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

BeerEntry _beer(
  String id,
  String title, {
  required int overall,
  required int drinks,
  bool favorite = false,
  String brewery = '',
  List<DateTime>? drinkDates,
  double? price,
  double? total,
  BeerType type = BeerType.ipa,
  List<String> flavors = const [],
  String place = '',
}) {
  final day = DateTime(2026, 9, 1);
  return BeerEntry(
    id: id,
    title: title,
    imagePath: '',
    imageScale: 1,
    imageOffsetX: 0,
    imageOffsetY: 0,
    type: type,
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
    flavorProfiles: flavors,
    purchaseLocationType: PurchaseLocationType.values.first,
    purchaseLocation: place,
    purchaseDate: null,
    productFormat: ProductFormat.values.first,
    pricePerUnit: price,
    totalCost: total,
    favorite: favorite,
    drinkHistory: drinkDates ?? [for (var i = 0; i < drinks; i++) day.add(Duration(days: i))],
    createdAt: day,
  );
}

final List<BeerEntry> _seed = [
  _beer('a', 'Amber Lager', overall: 3, drinks: 1, brewery: 'Hopline'),
  _beer('b', 'Midnight Stout', overall: 9, drinks: 4, favorite: true, brewery: 'Hopline'),
  _beer('c', 'Forest Sour', overall: 6, drinks: 2, favorite: true, brewery: 'Wild Yard'),
];

Future<AppSettings> _pumpStats(WidgetTester tester, List<BeerEntry> beers, {AppSettings? settings, DateTime? now, double height = 915, double width = 412}) async {
  tester.view.physicalSize = Size(width, height) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final appSettings = settings ?? AppSettings();
  // Under the settings scope, as in the app, so prices use the chosen currency.
  await tester.pumpWidget(
    AppSettingsScope(
      settings: appSettings,
      child: MaterialApp(
        theme: buildPintDexTheme(),
        home: StatsPage(repository: BeerRepository(seedEntries: beers), settings: appSettings, now: now ?? DateTime(2026, 10, 25)),
      ),
    ),
  );
  await tester.pump();
  return appSettings;
}

/// The number beside a label on the scoreboard.
String _counterValue(WidgetTester tester, String label) => tester.widget<Text>(find.byKey(ValueKey('count-$label'))).data!;

void main() {
  testWidgets('renders seeded stats on a phone without errors', (tester) async {
    await _pumpStats(tester, _seed);
    expect(tester.takeException(), isNull);
    expect(find.byType(GrungeBackground), findsOneWidget);
    // 7 drinks in September; "today" is 25 Oct 2026.
    expect(find.text('7 drinks of 3 beers from 2 breweries, none this month.'), findsOneWidget);
    for (final title in ['STATS', 'HIGHLIGHTS', 'DRINKS OVER TIME', 'SPENDING', 'YOUR TASTE', 'TYPES & BREWERIES', 'WHERE YOU BUY', 'TOP BEERS']) {
      await tester.scrollUntilVisible(find.text(title), 200);
      expect(find.text(title), findsOneWidget, reason: title);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('counts beers, drinks, favorites and the average out of 10', (tester) async {
    await _pumpStats(tester, _seed);
    expect(_counterValue(tester, 'Beers'), '3');
    expect(_counterValue(tester, 'Drinks'), '7');
    expect(_counterValue(tester, 'Favorites'), '2');
    expect(_counterValue(tester, 'Average /10'), '6.0');
    expect(find.text('Low 1'), findsOneWidget);
    expect(find.text('Mid 1'), findsOneWidget);
    expect(find.text('Good 0'), findsOneWidget);
    expect(find.text('Great 1'), findsOneWidget);
  });

  testWidgets('highlights name the beer, the date and the best favorite', (tester) async {
    await _pumpStats(tester, _seed);
    expect(find.text('Midnight Stout (4)'), findsOneWidget);
    expect(find.text('Midnight Stout, 4 Sep 2026'), findsOneWidget);
    expect(find.text('Midnight Stout (9/10)'), findsOneWidget);
    expect(find.text('2'), findsWidgets); // unique breweries (also the favorites counter)
  });

  testWidgets('a tie for most drunk says so, and picks the best rated', (tester) async {
    await _pumpStats(tester, [
      _beer('a', 'Amber Lager', overall: 3, drinks: 3),
      _beer('b', 'Bock', overall: 8, drinks: 3),
      _beer('c', 'Cider', overall: 5, drinks: 1),
    ]);
    expect(find.text('Bock (3) +1 tied'), findsOneWidget);
  });

  testWidgets('ranks top beers by overall rating', (tester) async {
    await _pumpStats(tester, _seed);
    await tester.scrollUntilVisible(find.text('Amber Lager'), 200);
    final stout = tester.getTopLeft(find.text('9/10 · ${BeerType.ipa.label}')).dy;
    final sour = tester.getTopLeft(find.text('6/10 · ${BeerType.ipa.label}')).dy;
    final lager = tester.getTopLeft(find.text('3/10 · ${BeerType.ipa.label}')).dy;
    expect(stout, lessThan(sour));
    expect(sour, lessThan(lager));
    expect(find.bySemanticsLabel(RegExp('^Top beer')), findsOneWidget);
    expect(find.text('#2'), findsOneWidget);
    expect(find.text('#3'), findsOneWidget);
    expect(find.text('4 drinks'), findsOneWidget);
    expect(find.text('1 drink'), findsOneWidget);
  });

  testWidgets('top beers shows five, then all on request; long ranks fit their slot', (tester) async {
    await _pumpStats(tester, [
      for (var i = 0; i < 12; i++) _beer('r$i', 'Beer $i', overall: 10 - i % 10, drinks: 1),
    ], height: 6000);
    expect(find.text('#5'), findsOneWidget);
    expect(find.text('#6'), findsNothing);

    await tester.tap(find.text('Show all 12'));
    await tester.pump();
    await tester.scrollUntilVisible(find.text('#12'), 200);
    final rank = tester.getRect(find.text('#12'));
    final single = tester.getRect(find.text('#2'));
    expect(rank.width, lessThanOrEqualTo(40));
    expect(rank.height, lessThanOrEqualTo(single.height));
    expect(find.text('Show top 5'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the rating bar only has slices for groups with beers, sized by share', (tester) async {
    await _pumpStats(tester, [
      for (var i = 0; i < 3; i++) _beer('l$i', 'Low $i', overall: 2, drinks: 1),
      _beer('g', 'Great', overall: 10, drinks: 1),
    ]);
    final segments = find.descendant(of: find.byKey(const ValueKey('rating-bar')), matching: find.byType(PaintBar));
    expect(segments, findsNWidgets(2));
    final widths = [for (final element in segments.evaluate()) element.size!.width];
    expect(widths[0] / widths[1], closeTo(3, 0.1));
    for (final element in segments.evaluate()) {
      expect(element.size!.height, greaterThan(0));
    }
  });

  testWidgets('rating buckets use four distinct colours shared by bar and legend', (tester) async {
    // One beer in each group, so every colour is drawn.
    await _pumpStats(tester, [
      for (final (i, overall) in [(0, 2), (1, 5), (2, 8), (3, 10)]) _beer('b$i', 'Beer $i', overall: overall, drinks: 1),
    ]);
    final segments = tester
        .widgetList<PaintBar>(find.descendant(of: find.byKey(const ValueKey('rating-bar')), matching: find.byType(PaintBar)))
        .map((box) => box.color)
        .toList();
    final dots = tester
        .widgetList<Container>(find.descendant(of: find.byKey(const ValueKey('rating-legend')), matching: find.byType(Container)))
        .map((dot) => (dot.decoration! as BoxDecoration).color!)
        .toList();
    expect(segments, hasLength(4));
    expect(dots, segments, reason: 'Each legend dot must match its bar segment');

    int channel(double v) => (v * 255).round();
    for (var i = 0; i < segments.length; i++) {
      expect(segments[i].a, 1.0, reason: 'Bucket $i must be opaque, not a faded twin of another bucket');
      for (var j = i + 1; j < segments.length; j++) {
        final a = segments[i];
        final b = segments[j];
        final dr = channel(a.r) - channel(b.r);
        final dg = channel(a.g) - channel(b.g);
        final db = channel(a.b) - channel(b.b);
        expect(dr * dr + dg * dg + db * db, greaterThanOrEqualTo(80 * 80), reason: 'Buckets $i and $j look alike');
      }
    }
  });

  testWidgets('drinks over time: this month, last month, and bars by month', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pumpStats(tester, [
      _beer('a', 'Amber', overall: 5, drinks: 0, drinkDates: [DateTime(2026, 10, 2), DateTime(2026, 10, 20), DateTime(2025, 11, 5)]),
      // October 2025 is 13 months back: off the chart.
      _beer('b', 'Bock', overall: 5, drinks: 0, drinkDates: [DateTime(2026, 9, 1), DateTime(2026, 9, 2), DateTime(2026, 9, 3), DateTime(2025, 10, 31)]),
    ], height: 3000);
    expect(find.text('This month 2 · Last month 3'), findsOneWidget);
    double height(int index) => tester.getSize(find.byKey(ValueKey('month-bar-$index'))).height;
    expect(height(11), closeTo(80 * 2 / 3, 0.5)); // Oct 2026
    expect(height(10), 80); // Sep 2026, the busiest
    expect(height(0), closeTo(80 / 3, 0.5)); // Nov 2025
    expect(height(5), 0);
    expect(find.bySemanticsLabel('Oct 2026: 2 drinks'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('spending adds up per-drink prices and totals, in the chosen currency', (tester) async {
    await _pumpStats(
      tester,
      [
        _beer('a', 'Amber', overall: 5, drinks: 2, price: 4.5),
        _beer('b', 'Bock', overall: 5, drinks: 4, total: 20),
        _beer('c', 'Cider', overall: 5, drinks: 1),
      ],
      settings: AppSettings()..currencySymbol = '€',
      height: 3000,
    );
    expect(find.text('€29.00'), findsOneWidget); // 2 × 4.50 + 20
    expect(find.text('€4.83'), findsOneWidget); // 29 over 6 priced drinks
    expect(find.text('Amber (€4.50)'), findsOneWidget);
  });

  testWidgets('without prices, spending says how to get them', (tester) async {
    await _pumpStats(tester, _seed, height: 3000);
    expect(find.text('Add prices in Edit beer to see what your shelf cost.'), findsOneWidget);
  });

  testWidgets('taste, types, breweries and places', (tester) async {
    await _pumpStats(tester, [
      _beer('a', 'Amber', overall: 8, drinks: 1, brewery: 'Hopline', type: BeerType.sour, flavors: const ['citrus', 'hop'], place: 'Corner Store'),
      _beer('b', 'Bock', overall: 6, drinks: 1, brewery: 'hopline', type: BeerType.sour, flavors: const ['citrus'], place: 'corner store'),
      _beer('c', 'Cider', overall: 4, drinks: 1, brewery: 'Wild Yard', type: BeerType.lager),
    ], height: 4000);
    expect(find.text('3.0/10'), findsNWidgets(4)); // every taste average
    expect(find.text('Citrus'), findsOneWidget);
    expect(find.text('Hop'), findsOneWidget);
    expect(find.text(BeerType.sour.label), findsOneWidget);
    expect(find.text(BeerType.lager.label), findsOneWidget);
    expect(find.text('Hopline'), findsOneWidget);
    expect(find.text('2 beers · 7.0/10'), findsOneWidget);
    expect(find.text('Corner Store'), findsOneWidget);
    expect(find.text('2 beers'), findsOneWidget);
  });

  testWidgets('Settings can hide each extra section', (tester) async {
    final settings = AppSettings()
      ..statsDrinksOverTime = false
      ..statsSpending = false
      ..statsTaste = false
      ..statsTypesBreweries = false
      ..statsPlaces = false;
    await _pumpStats(tester, _seed, settings: settings, height: 4000);
    for (final title in ['DRINKS OVER TIME', 'SPENDING', 'YOUR TASTE', 'TYPES & BREWERIES', 'WHERE YOU BUY']) {
      expect(find.text(title), findsNothing, reason: title);
    }
    expect(find.text('TOP BEERS'), findsOneWidget);
  });

  testWidgets('tapping a beer picks it up', (tester) async {
    await _pumpStats(tester, _seed, height: 4000);
    await tester.tap(find.text('Midnight Stout (4)'));
    await tester.pumpAndSettle();
    expect(find.byType(PickedUpCardPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty shelf shows friendly placeholders', (tester) async {
    await _pumpStats(tester, const [], height: 4000);
    expect(tester.takeException(), isNull);
    expect(find.text('No beers tracked yet. Stats wake up after your first label.'), findsOneWidget);
    expect(_counterValue(tester, 'Beers'), '0');
    expect(_counterValue(tester, 'Average /10'), '0.0');
    expect(find.text('None'), findsOneWidget);
    expect(find.text('None yet'), findsNWidgets(2));
    expect(find.text('This month 0 · Last month 0'), findsOneWidget);
    expect(find.text('Add a few beers to see rankings.'), findsOneWidget);
    expect(find.text('Rate a few beers to see your taste.'), findsOneWidget);
  });

  testWidgets('on a wide window the page is centered', (tester) async {
    await _pumpStats(tester, _seed, width: 1600);
    final panel = tester.getRect(find.byKey(const ValueKey('section-Highlights')));
    expect(panel.width, closeTo(640, 1));
    expect(panel.center.dx, closeTo(800, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('on a phone the page still fills the width', (tester) async {
    await _pumpStats(tester, _seed);
    expect(tester.getRect(find.byKey(const ValueKey('section-Highlights'))).width, closeTo(412 - 24, 1));
  });

  testWidgets('nothing overflows on a small phone with large text and many drinks', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pumpStats(tester, [
      _beer('a', 'Amber', overall: 8, drinks: 1240, brewery: 'Hopline', type: BeerType.sour, flavors: const ['dark_fruit', 'grapefruit', 'passion_fruit'], place: 'Corner Store', price: 4.5),
      _beer('b', 'Bock', overall: 2, drinks: 1, brewery: 'Wild Yard', type: BeerType.lager, flavors: const ['marshmallow', 'gone_flavor'], place: 'Hop Shop', price: 900),
      for (var i = 0; i < 60; i++) _beer('c$i', 'Cider $i', overall: 10, drinks: 1),
    ], width: 320, height: 9000);
    // Painting is part of the check, so wait for the art.
    await tester.runAsync(() async {
      for (final element in find.byType(Container).evaluate()) {
        final decoration = (element.widget as Container).decoration;
        if (decoration is BoxDecoration && decoration.image != null) await precacheImage(decoration.image!.image, element);
      }
    });
    await tester.pump();
    // One low score among 62 beers is a sliver of the bar, too thin for ragged ends.
    final slices = find.descendant(of: find.byKey(const ValueKey('rating-bar')), matching: find.byType(PaintBar));
    expect(tester.getSize(slices.first).width, inExclusiveRange(0, PaintBar.minLength));
    expect(find.text('Marshmallow'), findsOneWidget);
    expect(_counterValue(tester, 'Drinks'), '1301');
    expect(tester.takeException(), isNull);
  });

  testWidgets('long beer titles do not overflow', (tester) async {
    await _pumpStats(tester, [
      _beer('x', 'An Extraordinarily Long Barrel Aged Imperial Breakfast Stout With Maple', overall: 8, drinks: 3, favorite: true, price: 12.5, place: 'An Extremely Long Bottle Shop Name On Main Street'),
    ], height: 4000);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every label uses an app font', (tester) async {
    await _pumpStats(tester, _seed, height: 4000);
    for (final richText in tester.widgetList<RichText>(find.byType(RichText))) {
      final span = richText.text;
      if (span is TextSpan && span.toPlainText().trim().isEmpty) continue;
      expect(span.style?.fontFamily, isNotNull, reason: 'No fontFamily for "${span.toPlainText()}"');
    }
  });

  testWidgets('values keep their room on a small phone with slightly larger text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pumpStats(tester, _seed, width: 320, height: 3000);

    final value = find.text('Midnight Stout (4)');
    expect(tester.getTopLeft(value).dy, greaterThan(tester.getTopLeft(find.text('Most drunk')).dy));
    expect(tester.takeException(), isNull);
  });
}
