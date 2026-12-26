import 'dart:io';

import 'package:beer_tracker/main.dart';
import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/widgets/picked_up_card.dart';
import 'package:beer_tracker/widgets/trophy_wall.dart';
import 'package:beer_tracker/widgets/beer_label_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

BeerEntry _beer(int i, {int rating = 5, bool favorite = true}) {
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
    overallRating: rating,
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
    favorite: favorite,
    drinkHistory: [day],
    createdAt: day,
  );
}

Finder _card(int i) => find.byKey(ValueKey('b$i'));

Future<BeerRepository> _open(WidgetTester tester, List<BeerEntry> beers, {double width = 412, double height = 2600, int columns = 2}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repository = BeerRepository(seedEntries: beers);
  final settings = AppSettings()
    ..lastSeenAppVersion = appVersion
    ..homeShelfColumns = columns;
  await tester.pumpWidget(MaterialApp(theme: buildPintDexTheme(), home: BeerHomePage(repository: repository, settings: settings)));
  await tester.pump();
  await tester.tap(find.byTooltip('Favorites'));
  await tester.pumpAndSettle();
  return repository;
}

final _five = [_beer(0, rating: 4), _beer(1, rating: 9), _beer(2, rating: 7), _beer(3, rating: 8), _beer(4, rating: 6), _beer(5, rating: 10, favorite: false)];

void main() {
  testWidgets('only favorites hang, the best rated on top and the rest ranked', (tester) async {
    await _open(tester, _five);
    expect(find.text('5 beers made the wall, best rated first.'), findsOneWidget);
    expect(_card(5), findsNothing);
    final top = tester.getRect(_card(1));
    expect(top.center.dx, closeTo(206, 1));
    expect(top.width, greaterThan(tester.getRect(_card(3)).width));
    expect(top.bottom, lessThan(tester.getRect(_card(3)).top));
    // 8 and 7 share a row, then 6 and 4.
    expect(tester.getCenter(_card(3)).dx, lessThan(tester.getCenter(_card(2)).dx));
    expect(tester.getCenter(_card(4)).dy, greaterThan(tester.getCenter(_card(2)).dy));
    for (final rank in ['#2', '#3', '#4', '#5']) {
      expect(find.text(rank), findsOneWidget);
    }
    expect(find.text('#1'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('taps reach the top card, also under its pins', (tester) async {
    await _open(tester, _five);
    await tester.tapAt(tester.getTopLeft(_card(1)) + const Offset(15, 8));
    await tester.pumpAndSettle();
    expect(find.byType(PickedUpCardPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('chains and string follow a flipping card and settle back', variant: TargetPlatformVariant.only(TargetPlatform.linux), (tester) async {
    await _open(tester, _five);
    final pins = find.byWidgetPredicate((w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName.endsWith('/pin.webp'));
    List<Rect> spots() => [for (final e in pins.evaluate()) tester.getRect(find.byElementPredicate((x) => x == e))];
    final before = spots();
    await tester.tapAt(tester.getCenter(_card(1)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 230));
    final during = spots();
    // The top card's two corner pins, then its wall pin.
    expect(during[0].center.dx, greaterThan(before[0].center.dx + 20));
    expect(during[1].center.dx, lessThan(before[1].center.dx - 20));
    expect(during[2], before[2], reason: 'the wall pin stays put');
    expect(during.last, before.last, reason: 'other cards stay put');
    await tester.pumpAndSettle();
    final after = spots();
    for (var i = 0; i < before.length; i++) {
      expect((after[i].topLeft - before[i].topLeft).distance, lessThan(0.5));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('losing the top beer moves the next one up', (tester) async {
    // Un-favoriting saves, so give the app a folder.
    final folder = Directory.systemTemp.createTempSync('favorites_page_test');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async => folder.path);
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
      folder.deleteSync(recursive: true);
    });
    final repository = await _open(tester, _five);
    await tester.runAsync(() => repository.toggleFavorite('b1'));
    await tester.pumpAndSettle();
    expect(find.text('4 beers made the wall, best rated first.'), findsOneWidget);
    expect(tester.getCenter(_card(3)).dx, closeTo(206, 1));
    expect(find.text('#5'), findsNothing);
  });

  testWidgets('a flipped card stays flipped when the ranks change', variant: TargetPlatformVariant.only(TargetPlatform.linux), (tester) async {
    final folder = Directory.systemTemp.createTempSync('favorites_page_test');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async => folder.path);
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
      folder.deleteSync(recursive: true);
    });
    final repository = await _open(tester, _five);
    final ranked = [for (final hung in tester.widgetList<BeerLabelCard>(find.byType(BeerLabelCard))) hung.beer.id];
    final third = find.byWidgetPredicate((widget) => widget is BeerLabelCard && widget.beer.id == ranked[2]);
    final back = find.descendant(of: third, matching: find.text('BEER SCORECARD'));
    await tester.tapAt(tester.getCenter(third));
    await tester.pumpAndSettle();
    expect(back, findsOneWidget);

    await tester.runAsync(() => repository.toggleFavorite(ranked[1]));
    await tester.pumpAndSettle();

    expect(back, findsOneWidget);
  });

  testWidgets('one favorite', (tester) async {
    await _open(tester, [_beer(0)]);
    expect(find.text('1 beer made the wall.'), findsOneWidget);
    expect(find.text('#2'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an empty wall says how to fill it', (tester) async {
    await _open(tester, [_beer(0, favorite: false)], height: 915);
    expect(find.text('Your best beers hang here.'), findsOneWidget);
    expect(find.text('THIS SPOT\nIS OPEN'), findsOneWidget);
    expect(find.byType(BeerCard), findsNothing);
  });

  testWidgets('one card per row hangs every card at the same size', (tester) async {
    await _open(tester, _five, height: 5000, columns: 1);
    expect(tester.getRect(_card(3)).width, closeTo(tester.getRect(_card(1)).width, 8)); // tilted a little
    expect(tester.getCenter(_card(3)).dx, closeTo(206, 2));
    expect(tester.takeException(), isNull);
  });

  for (final (name, width) in [('a small phone', 320.0), ('a tablet', 800.0), ('a wide window', 1600.0)]) {
    testWidgets('nothing overflows on $name, with large text or an empty wall', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _open(tester, [for (var i = 0; i < 14; i++) _beer(i)], width: width, height: 9000);
      expect(find.text('#14'), findsOneWidget);
      expect(tester.getCenter(_card(0)).dx, closeTo(width / 2, 1));
      expect(tester.takeException(), isNull);
      await _open(tester, const [], width: width);
      expect(find.byType(TrophyWall), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
