import 'dart:io';

import 'package:beer_tracker/main.dart';
import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/widgets/picked_up_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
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
    theme: buildPintDexTheme(),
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

  testWidgets('the bottom menu names its buttons for tooltips and screen readers', (tester) async {
    final semantics = tester.ensureSemantics();
    await _shelf(tester, width: 384, columns: 2);
    for (final label in ['Shelf', 'Favorites', 'Add beer', 'Search', 'Stats']) {
      expect(find.byTooltip(label), findsOneWidget);
      final node = tester.getSemantics(find.bySemanticsLabel(label));
      expect(node.hasFlag(SemanticsFlag.isButton), isTrue, reason: label);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue, reason: label);
      expect(node.hasFlag(SemanticsFlag.isSelected), label == 'Shelf', reason: label);
    }
    semantics.dispose();
  });

  testWidgets('a damaged save file explains the empty shelf, once', (tester) async {
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final dir = (await tester.runAsync(() => Directory.systemTemp.createTemp('pintdex_home')))!;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async => dir.path);
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      dir.deleteSync(recursive: true);
    });
    final repository = BeerRepository();
    await tester.runAsync(() async {
      await File('${dir.path}/beers.json').writeAsString('[{"id":"a","ti');
      await repository.load();
    });
    final settings = AppSettings()
      ..lastSeenAppVersion = appVersion
      ..showHomeTips = false;
    await tester.pumpWidget(MaterialApp(theme: buildPintDexTheme(), home: BeerHomePage(repository: repository, settings: settings)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Saved beers could not be read'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Saved beers could not be read'), findsNothing);
    expect(repository.takeDamagedFileNotice(), isFalse);
  });

  group('shelf filters', () {
    BeerEntry typed(int i, BeerType type) => _beer(i).copyWith(type: type);
    final tag = find.byWidgetPredicate((widget) => widget.runtimeType.toString() == '_FilterTag');

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    Future<void> pumpHome(WidgetTester tester, BeerRepository repository, AppSettings settings) async {
      tester.view.physicalSize = const Size(412, 1400) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(theme: buildPintDexTheme(), home: BeerHomePage(repository: repository, settings: settings)));
      await settle(tester);
    }

    AppSettings settings() => AppSettings()
      ..lastSeenAppVersion = appVersion
      ..showHomeTips = false;

    testWidgets('a type filter set on Search shows on the shelf and can be removed there', (tester) async {
      await pumpHome(tester, BeerRepository(seedEntries: [typed(0, BeerType.sour), typed(1, BeerType.ale), typed(2, BeerType.ale)]), settings());
      expect(find.byType(BeerCard), findsNWidgets(3));
      expect(tag, findsNothing);

      await tester.tap(find.byTooltip('Search'));
      await settle(tester);
      await tester.tap(find.text('Filters'));
      await settle(tester);
      await tester.tap(find.widgetWithText(FilterChip, 'Sour'));
      await settle(tester);
      await tester.tap(find.text('Apply'));
      await settle(tester);
      await tester.tap(find.byTooltip('Shelf'));
      await settle(tester);

      expect(find.byType(BeerCard), findsOneWidget);
      expect(find.text('Type: Sour'), findsOneWidget);
      await tester.tap(find.descendant(of: tag, matching: find.byIcon(Icons.close_rounded)));
      await settle(tester);
      expect(find.byType(BeerCard), findsNWidgets(3));
      expect(tag, findsNothing);
    });

    testWidgets('search finds a beer by the kind of place it was bought at', (tester) async {
      // Names that don't contain the words searched for.
      final atPub = _beer(0).copyWith(title: 'Alpha', purchaseLocationType: PurchaseLocationType.pub);
      final named = _beer(1).copyWith(title: 'Bravo', purchaseLocationType: PurchaseLocationType.other, purchaseLocation: 'Corner Store');
      final unnamed = _beer(2).copyWith(title: 'Charlie', purchaseLocationType: PurchaseLocationType.other);
      await pumpHome(tester, BeerRepository(seedEntries: [atPub, named, unnamed]), settings());
      await tester.tap(find.byTooltip('Search'));
      await settle(tester);

      Future<List<String>> results(String query) async {
        await tester.enterText(find.byType(TextField), query);
        await settle(tester);
        return [for (final card in tester.widgetList<BeerCard>(find.byType(BeerCard))) card.beer.title];
      }

      expect(await results('pub'), ['Alpha']);
      expect(await results('corner'), ['Bravo']);
      expect(await results('custom'), isEmpty, reason: 'the menu label for no place is not searchable');
    });

    testWidgets('Clear filters also turns off Favorites only when it empties the shelf', (tester) async {
      final appSettings = settings()..showFavoritesOnlyOnHome = true;
      await pumpHome(tester, BeerRepository(seedEntries: [_beer(0)]), appSettings);
      expect(find.byType(BeerCard), findsNothing);

      await tester.tap(find.text('Clear filters'));
      await settle(tester);

      expect(appSettings.showFavoritesOnlyOnHome, isFalse);
      expect(find.byType(BeerCard), findsOneWidget);
    });
  });

  group('home tips', () {
    Future<void> pumpTips(WidgetTester tester) async {
      tester.view.physicalSize = const Size(384, 900) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: buildPintDexTheme(),
        home: BeerHomePage(repository: BeerRepository(seedEntries: [_beer(0)]), settings: AppSettings()..lastSeenAppVersion = appVersion),
      ));
      await tester.pump();
    }

    testWidgets('Android tips match what the app does', variant: TargetPlatformVariant.only(TargetPlatform.android), (tester) async {
      await pumpTips(tester);
      expect(find.text('Tap a card to pick it up'), findsOneWidget);
      expect(find.text('Add past drinks in Edit'), findsOneWidget);
      expect(find.text('Back up from Settings'), findsOneWidget);
      expect(find.textContaining('zoom'), findsNothing);
    });

    testWidgets('Linux says click and flip', variant: TargetPlatformVariant.only(TargetPlatform.linux), (tester) async {
      await pumpTips(tester);
      expect(find.text('Click a card to flip it'), findsOneWidget);
      expect(find.textContaining('zoom'), findsNothing);
    });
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
        theme: buildPintDexTheme(),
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

    testWidgets('cards show and respond beside the dock: no invisible wall', (tester) async {
      await pumpHome(tester, width: 1600);
      // A card runs down behind the dock's row...
      final bottoms = [for (final element in find.byType(BeerCard).evaluate()) tester.getBottomLeft(find.byWidget(element.widget)).dy];
      expect(bottoms.reduce((a, b) => a > b ? a : b), greaterThan(1400 - 88));
      // ...and a tap beside the dock lands on it.
      await tester.tapAt(const Offset(100, 1380));
      await tester.pumpAndSettle();
      expect(find.byType(PickedUpCardPage), findsOneWidget);
    });

    testWidgets('the last cards can scroll clear of the dock', (tester) async {
      await pumpHome(tester, width: 1600);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -5000));
      await tester.pumpAndSettle();
      final bottoms = [for (final element in find.byType(BeerCard).evaluate()) tester.getBottomLeft(find.byWidget(element.widget)).dy];
      expect(bottoms.reduce((a, b) => a > b ? a : b), lessThanOrEqualTo(1400 - 88));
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
