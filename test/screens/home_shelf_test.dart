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

  group('wide windows', () {
    Future<void> pumpHome(WidgetTester tester, {required double width}) async {
      tester.view.physicalSize = Size(width, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final settings = AppSettings()
        ..lastSeenAppVersion = appVersion
        ..showHomeTips = false;
      await tester.pumpWidget(MaterialApp(
        theme: buildPintDexTheme(ThemePreset.rusticPub),
        home: BeerHomePage(repository: BeerRepository(seedEntries: [for (var i = 0; i < 12; i++) _beer(i)]), settings: settings),
      ));
      await tester.pump();
    }

    Finder asset(String path) => find.byWidgetPredicate((widget) {
          if (widget is! Image || widget.image is! ResizeImage) return false;
          final provider = (widget.image as ResizeImage).imageProvider;
          return provider is AssetImage && provider.assetName == path;
        });
    const header = 'assets/top-title-background-v1.png';
    const bar = 'assets/bottom-section-background-v1.png';
    // The header art is drawn at 1.05x inside its clip.
    const headerZoom = 1.05;

    int cardsInFirstRow(WidgetTester tester) {
      final tops = [for (final element in find.byType(BeerCard).evaluate()) tester.getTopLeft(find.byWidget(element.widget)).dy];
      return tops.where((top) => (top - tops.first).abs() < 1).length;
    }

    for (final (width, columns) in [(980.0, 3), (1280.0, 4), (1600.0, 5), (2400.0, 5)]) {
      testWidgets('$columns cards across at ${width.toInt()} wide', (tester) async {
        await pumpHome(tester, width: width);
        expect(cardsInFirstRow(tester), columns);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('the cards fill the window: no side panel', (tester) async {
      await pumpHome(tester, width: 1600);
      final rights = [for (final element in find.byType(BeerCard).evaluate()) tester.getTopRight(find.byWidget(element.widget)).dx];
      expect(rights.reduce((a, b) => a > b ? a : b), greaterThan(1550));
      expect(find.text('Most drunk'), findsNothing);
      expect(find.textContaining('Desktop shelf mode'), findsNothing);
    });

    testWidgets('the header is a centered banner, not stretched', (tester) async {
      await pumpHome(tester, width: 1600);
      final rect = tester.getRect(asset(header));
      expect(rect.width / headerZoom, closeTo(600, 1));
      expect(rect.height / headerZoom, closeTo(200, 1));
      expect(rect.center.dx, closeTo(800, 1));
    });

    testWidgets('the bottom bar is a centered dock, not stretched', (tester) async {
      await pumpHome(tester, width: 1600);
      final rect = tester.getRect(asset(bar));
      expect(rect.width, lessThanOrEqualTo(420));
      expect(rect.height, 88);
      expect(rect.center.dx, closeTo(800, 1));
    });

    testWidgets('on a phone the header and bar are as before', (tester) async {
      await pumpHome(tester, width: 384);
      final headerRect = tester.getRect(asset(header));
      expect(headerRect.width / headerZoom, closeTo(374, 1));
      expect(headerRect.height / headerZoom, closeTo(125, 1));
      expect(tester.getRect(asset(bar)).width, closeTo(382, 1));
    });
  });
}
