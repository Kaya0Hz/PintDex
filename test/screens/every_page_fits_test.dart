import 'dart:io';

import 'package:beer_tracker/main.dart';
import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/widgets/grunge/board.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

BeerEntry _beer(int i) => BeerEntry(
      id: 'b$i',
      title: i == 0 ? 'A Very Long Beer Name That Goes On And On' : 'Beer $i',
      imagePath: '',
      imageScale: 1,
      imageOffsetX: 0,
      imageOffsetY: 0,
      type: BeerType.values[i % BeerType.values.length],
      sweetnessRating: 3,
      bitternessRating: 3,
      bodyRating: 3,
      acidityRating: 3,
      overallRating: 8,
      brewery: 'Nickel Brook Brewing Company of Somewhere Far',
      style: 'Sour',
      abv: 14.25,
      ibu: 120,
      notes: 'Tart, bright, and a bit longer than one line of notes.',
      flavorProfiles: const ['cherry', 'citrus', 'hop'],
      purchaseLocationType: PurchaseLocationType.values.first,
      purchaseLocation: '',
      purchaseDate: null,
      productFormat: ProductFormat.values.first,
      pricePerUnit: 1200,
      totalCost: 12000,
      favorite: true,
      drinkHistory: [DateTime(2026, 10, 1)],
      createdAt: DateTime(2026, 10, 1),
    );

Future<void> _open(WidgetTester tester, {required Size size, double statusBar = 0, double textScale = 1, int beers = 3}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = FakeViewPadding(top: statusBar, bottom: 24);
  tester.view.viewPadding = FakeViewPadding(top: statusBar, bottom: 24);
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final settings = AppSettings()..lastSeenAppVersion = appVersion;
  await tester.pumpWidget(AppSettingsScope(
    settings: settings,
    child: MaterialApp(
      theme: buildPintDexTheme(),
      home: BeerHomePage(repository: BeerRepository(seedEntries: [for (var i = 0; i < beers; i++) _beer(i)]), settings: settings),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _nav(String label) => find.bySemanticsLabel(label).last;

void main() {
  // The real fonts: the tests' stand-in font is much wider.
  setUpAll(() async {
    for (final (family, file) in [('Special Elite', 'Special_Elite/SpecialElite-Regular.ttf'), ('Black Ops One', 'Black_Ops_One/BlackOpsOne-Regular.ttf')]) {
      final font = ByteData.sublistView(File('assets/fonts/$file').readAsBytesSync());
      await (FontLoader(family)..addFont(Future.value(font))).load();
    }
  });

  final android = TargetPlatformVariant.only(TargetPlatform.android);

  for (final statusBar in [0.0, 24.0, 48.8]) {
    testWidgets('nothing sits under a $statusBar high status bar', variant: android, (tester) async {
      await _open(tester, size: const Size(412, 915), statusBar: statusBar);
      double top(Finder finder) => tester.getRect(finder).top;
      expect(top(find.byTooltip('Settings')), greaterThanOrEqualTo(statusBar));

      await _tap(tester, _nav('Search'));
      expect(top(find.text('Search').first), greaterThanOrEqualTo(statusBar));

      await _tap(tester, _nav('Add beer'));
      expect(top(find.byType(PageTitle)), greaterThanOrEqualTo(statusBar));
      expect(top(find.text('Cancel')), greaterThanOrEqualTo(statusBar));

      await _tap(tester, find.byKey(const ValueKey('edit-flavors')));
      expect(top(find.byType(PageTitle).last), greaterThanOrEqualTo(statusBar));
    });
  }

  for (final size in const [Size(320, 568), Size(360, 640), Size(412, 915), Size(915, 412), Size(800, 1280), Size(1280, 800)]) {
    for (final textScale in [1.0, 1.15, 1.3, 1.5, 2.0]) {
      for (final beers in [0, 3]) {
        testWidgets('every page fits ${size.width.toInt()}x${size.height.toInt()}, text $textScale, $beers beers', variant: android, (tester) async {
          await _open(tester, size: size, statusBar: 32, textScale: textScale, beers: beers);
          expect(tester.takeException(), isNull, reason: 'shelf');
          for (final page in ['Favorites', 'Stats', 'Search']) {
            await _tap(tester, _nav(page));
            expect(tester.takeException(), isNull, reason: page);
          }
          await _tap(tester, find.text('Filters'));
          expect(tester.takeException(), isNull, reason: 'Filters');
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField), 'no such beer');
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'no results');
          await _tap(tester, _nav('Shelf'));
          expect(tester.takeException(), isNull, reason: 'filtered shelf');
          await _tap(tester, find.byTooltip('Settings'));
          expect(tester.takeException(), isNull, reason: 'Settings');
          await tester.scrollUntilVisible(find.text('Erase all data'), 400, scrollable: find.byType(Scrollable).last);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'Settings, scrolled');
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          await _tap(tester, _nav('Add beer'));
          expect(tester.takeException(), isNull, reason: 'New beer');
        });
      }
    }
  }
}
