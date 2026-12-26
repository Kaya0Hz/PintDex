import 'dart:io';

import 'package:beer_tracker/main.dart';
import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/android_file_saver.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/utils/slogans.dart';
import 'package:beer_tracker/widgets/picked_up_card.dart';
import 'package:beer_tracker/widgets/trophy_wall.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const MethodChannel _pathProvider = MethodChannel('plugins.flutter.io/path_provider');

BeerEntry _beer(String id, String title, {required int rating, required int day, bool favorite = false}) {
  return BeerEntry(
    id: id,
    title: title,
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
    brewery: '',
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
    drinkHistory: [DateTime(2026, 10, day)],
    createdAt: DateTime(2026, 10, day),
  );
}

// Best: Cherry, Amber, Bock. A-Z: Amber, Bock, Cherry. Oldest: Bock, Cherry, Amber.
final _beers = [
  _beer('a', 'Amber', rating: 7, day: 3),
  _beer('b', 'Bock', rating: 5, day: 1, favorite: true),
  _beer('c', 'Cherry', rating: 9, day: 2),
];

void main() {
  late Directory appData;

  setUp(() {
    appData = Directory.systemTemp.createTempSync('pintdex_home_settings_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_pathProvider, (call) async => appData.path);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_pathProvider, null);
    appData.deleteSync(recursive: true);
  });

  Future<AppSettings> pumpHome(WidgetTester tester, AppSettings settings, {List<BeerEntry>? beers}) async {
    tester.view.physicalSize = const Size(384, 1800) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    settings
      ..lastSeenAppVersion = appVersion
      ..showHomeTips = false;
    await tester.pumpWidget(MaterialApp(
      theme: buildPintDexTheme(),
      home: BeerHomePage(repository: BeerRepository(seedEntries: beers ?? _beers), settings: settings),
    ));
    await tester.pump();
    return settings;
  }

  List<String> shelfTitles(WidgetTester tester) =>
      [for (final card in tester.widgetList<BeerCard>(find.byType(BeerCard, skipOffstage: false))) card.beer.title];

  testWidgets('the shelf opens in the saved sort', (tester) async {
    await pumpHome(tester, AppSettings()..shelfSortMode = BeerSortMode.title);
    expect(shelfTitles(tester), ['Amber', 'Bock', 'Cherry']);
  });

  testWidgets('the default sort is newest first (most recently added)', (tester) async {
    await pumpHome(tester, AppSettings());
    expect(shelfTitles(tester), ['Amber', 'Cherry', 'Bock']);
  });

  testWidgets('10 to 1 still sorts by rating', (tester) async {
    await pumpHome(tester, AppSettings()..shelfSortMode = BeerSortMode.best);
    expect(shelfTitles(tester), ['Cherry', 'Amber', 'Bock']);
  });

  testWidgets('beers added at the same moment keep a steady order (by title)', (tester) async {
    await pumpHome(tester, AppSettings(), beers: [
      _beer('z', 'Zwickel', rating: 5, day: 4),
      _beer('y', 'Altbier', rating: 5, day: 4),
      _beer('x', 'Kolsch', rating: 5, day: 1),
    ]);
    expect(shelfTitles(tester), ['Altbier', 'Zwickel', 'Kolsch']);
  });

  testWidgets('changing settings while the shelf is open re-sorts and filters it', (tester) async {
    final settings = await pumpHome(tester, AppSettings());

    await tester.runAsync(() => settings.setShelfSortMode(BeerSortMode.oldest));
    await tester.pump();
    expect(shelfTitles(tester), ['Bock', 'Cherry', 'Amber']);

    await tester.runAsync(() => settings.setShowFavoritesOnlyOnHome(true));
    await tester.pump();
    expect(shelfTitles(tester), ['Bock']);
  });

  testWidgets('Open on Favorites starts the shelf filtered', (tester) async {
    await pumpHome(tester, AppSettings()..showFavoritesOnlyOnHome = true);
    expect(shelfTitles(tester), ['Bock']);
    expect(find.text('Favorites only'), findsOneWidget);
  });

  testWidgets('the slogan: rotating, kept, or off', (tester) async {
    await pumpHome(tester, AppSettings()..heroSloganIndex = heroSlogans.length + 2);
    expect(find.text(heroSlogans[2]), findsOneWidget);

    await pumpHome(tester, AppSettings()
      ..sloganMode = SloganMode.fixed
      ..fixedSloganIndex = 5
      ..heroSloganIndex = 1);
    expect(find.text(heroSlogans[5]), findsOneWidget);
    expect(find.text(heroSlogans[1]), findsNothing);

    await pumpHome(tester, AppSettings()..sloganMode = SloganMode.off);
    for (final slogan in heroSlogans) {
      expect(find.text(slogan), findsNothing);
    }
    expect(tester.takeException(), isNull);
  });

  group('backup reminder', () {
    final five = [for (var i = 1; i <= 5; i++) _beer('r$i', 'Beer $i', rating: 5, day: i)];
    final banner = find.text('TIME FOR A BACKUP');

    testWidgets('five beers and no backup: the home screen says so; Later hides it for a week', (tester) async {
      final settings = await pumpHome(tester, AppSettings(), beers: five);
      expect(banner, findsOneWidget);
      expect(find.textContaining('Last backup: never.'), findsOneWidget);

      final before = DateTime.now();
      await tester.runAsync(() async {
        await tester.tap(find.text('Later'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();

      expect(banner, findsNothing);
      final until = settings.backupReminderSnoozedUntil!;
      expect(until.difference(before).inHours, inInclusiveRange(167, 168));
    });

    testWidgets('fewer than five beers, a fresh backup, or the reminder off: nothing', (tester) async {
      await pumpHome(tester, AppSettings());
      expect(banner, findsNothing);
      await pumpHome(tester, AppSettings()..lastBackupAt = DateTime.now(), beers: five);
      expect(banner, findsNothing);
      await pumpHome(tester, AppSettings()..backupReminder = false, beers: five);
      expect(banner, findsNothing);
    });

    testWidgets('Back up now exports and the reminder goes away', variant: TargetPlatformVariant.only(TargetPlatform.android), (tester) async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(androidFilesChannel, (call) async {
        calls.add(call);
        return true;
      });
      addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(androidFilesChannel, null));
      final settings = await pumpHome(tester, AppSettings(), beers: five);

      await tester.tap(find.text('BACK UP NOW'));
      for (var i = 0; i < 100 && find.text('Backup exported').evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      await tester.pump();

      expect(calls.single.method, 'saveAs');
      expect((calls.single.arguments as Map)['mimeType'], 'application/json');
      expect(settings.lastBackupAt, isNotNull);
      expect(banner, findsNothing);
      expect(find.text('Backup exported'), findsOneWidget);
    });
  });

  Finder bottomIcon(String path) => find.byWidgetPredicate((widget) {
        if (widget is! Image || widget.image is! ResizeImage) return false;
        final provider = (widget.image as ResizeImage).imageProvider;
        return provider is AssetImage && provider.assetName == path;
      });

  testWidgets('on a wide window the search box is centered, not stretched', (tester) async {
    await pumpHome(tester, AppSettings());
    tester.view.physicalSize = const Size(1600, 1800);
    tester.view.devicePixelRatio = 1;
    await tester.pump();
    await tester.tap(bottomIcon('assets/search-beer-icon-v2.png'));
    await tester.pumpAndSettle();
    final box = tester.getRect(find.byType(TextField));
    expect(box.width, closeTo(600, 1));
    expect(box.center.dx, closeTo(800, 1));
  });

  testWidgets('a very long search can still be cleared with its button', (tester) async {
    await pumpHome(tester, AppSettings());
    await tester.tap(bottomIcon('assets/search-beer-icon-v2.png'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'x' * 200);
    await tester.pumpAndSettle();
    await tester.tap(bottomIcon('assets/main-page-icon-v2.png'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(shelfTitles(tester), isEmpty);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(shelfTitles(tester), hasLength(3));
  });

  testWidgets('Favorites opens on the trophy wall', (tester) async {
    await pumpHome(tester, AppSettings());
    await tester.tap(bottomIcon('assets/purple-heart-icon-v1.png'));
    await tester.pumpAndSettle();
    expect(find.byType(TrophyWall), findsOneWidget);
    expect(find.text('FAVORITES'), findsOneWidget);
  });

  testWidgets('the same beer can be picked up on the next page while it still flies back', variant: TargetPlatformVariant.only(TargetPlatform.android), (tester) async {
    await pumpHome(tester, AppSettings());
    final bock = find.byWidgetPredicate((widget) => widget is BeerCard && widget.beer.id == 'b');
    await tester.tapAt(tester.getTopLeft(bock) + const Offset(90, 150));
    await tester.pumpAndSettle();
    expect(find.byType(PickedUpCardPage), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(bottomIcon('assets/purple-heart-icon-v1.png'));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(tester.getTopLeft(bock) + const Offset(90, 150));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(PickedUpCardPage), findsOneWidget);
  });

  testWidgets('large text does not squeeze the numbers at the top of the shelf', (tester) async {
    await pumpHome(tester, AppSettings());
    final number = find.text('3').first;
    final before = tester.getRect(number);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pump();
    expect(tester.getRect(number).height, closeTo(before.height, 0.1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a flipped card stays flipped when the shelf order changes', (tester) async {
    final settings = await pumpHome(tester, AppSettings()..shelfSortMode = BeerSortMode.title);
    final amber = find.byWidgetPredicate((widget) => widget is BeerCard && widget.beer.id == 'a');
    final amberBack = find.descendant(of: amber, matching: find.text('BEER SCORECARD'));
    await tester.tapAt(tester.getTopLeft(amber) + const Offset(90, 150));
    await tester.pumpAndSettle();
    expect(amberBack, findsOneWidget);

    await tester.runAsync(() => settings.setShelfSortMode(BeerSortMode.best));
    await tester.pumpAndSettle();

    expect(shelfTitles(tester), ['Cherry', 'Amber', 'Bock']);
    expect(amberBack, findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('a sort picked in Filters is remembered', (tester) async {
    final settings = await pumpHome(tester, AppSettings());

    final search = find.byWidgetPredicate((widget) {
      if (widget is! Image || widget.image is! ResizeImage) return false;
      final provider = (widget.image as ResizeImage).imageProvider;
      return provider is AssetImage && provider.assetName == 'assets/search-beer-icon-v2.png';
    });
    await tester.tap(search);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('A-Z'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(settings.shelfSortMode, BeerSortMode.title);
    expect(shelfTitles(tester), ['Amber', 'Bock', 'Cherry']);
  });
}
