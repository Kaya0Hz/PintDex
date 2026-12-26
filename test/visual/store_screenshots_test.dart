// Renders the README and F-Droid screenshots from made-up demo beers.
//
// Skipped by default. To regenerate, from the repo root (the PNGs are big,
// so the script saves them as JPEGs in the fastlane folder):
//   flutter test test/visual/store_screenshots_test.dart --dart-define=SCREENSHOT_DIR=/tmp/pintdex-shots
//   python3 tool/art/screenshots_to_jpeg.py /tmp/pintdex-shots
//
// Only demo data and the bundled can art go in: never real beers or photos,
// so nothing personal can end up on GitHub or F-Droid. Look at every image
// before committing it.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:beer_tracker/main.dart';
import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/screens/settings_page.dart';
import 'package:beer_tracker/screens/stats_page.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/widgets/beer_editor_sheet.dart';
import 'package:beer_tracker/widgets/beer_label_card.dart';
import 'package:beer_tracker/widgets/flavor_picker_sheet.dart';
import 'package:beer_tracker/widgets/picked_up_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const String _outDir = String.fromEnvironment('SCREENSHOT_DIR');

// A Galaxy S22 at its default resolution: 384 dp wide, 1080 x 2400 px.
const double _pixelRatio = 1080 / 384;
const Size _screen = Size(384, 2400 / _pixelRatio);

/// Eight made-up beers, added over the last few months, with drinks spread
/// across the year so the Stats chart has something to show.
List<BeerEntry> _demoBeers(DateTime now) {
  BeerEntry beer(
    int i,
    String title,
    BeerType type,
    String brewery,
    String style, {
    required int overall,
    required List<int> ratings,
    required List<String> flavors,
    required ProductFormat format,
    required double price,
    required String place,
    required int addedDaysAgo,
    required List<int> drinkDaysAgo,
    String notes = '',
    bool favorite = false,
  }) {
    DateTime daysAgo(int days) => DateTime(now.year, now.month, now.day - days, 19, 30 - i);
    return BeerEntry(
      id: 'demo-$i',
      title: title,
      imagePath: '',
      imageScale: 1,
      imageOffsetX: 0,
      imageOffsetY: 0,
      type: type,
      sweetnessRating: ratings[0],
      bitternessRating: ratings[1],
      bodyRating: ratings[2],
      acidityRating: ratings[3],
      overallRating: overall,
      brewery: brewery,
      style: style,
      abv: 4.2 + i * 0.6,
      ibu: 12.0 + i * 7,
      notes: notes,
      flavorProfiles: flavors,
      purchaseLocationType: PurchaseLocationType.other,
      purchaseLocation: place,
      purchaseDate: DateTime(now.year, now.month, now.day - addedDaysAgo),
      productFormat: format,
      pricePerUnit: price,
      totalCost: null,
      favorite: favorite,
      drinkHistory: [for (final days in drinkDaysAgo) daysAgo(days)]..sort(),
      createdAt: daysAgo(addedDaysAgo),
    );
  }

  return [
    beer(0, 'Sunset Hazy IPA', BeerType.ipa, 'Hopline Brewing', 'Hazy IPA',
        overall: 9, ratings: [5, 7, 6, 4], flavors: ['citrus', 'tropical', 'hop'], format: ProductFormat.tallCan, price: 5.25,
        place: 'Corner Bottle Shop', addedDaysAgo: 3, drinkDaysAgo: [3, 1], notes: 'Juicy, soft, dangerously easy to drink.', favorite: true),
    beer(1, 'Forest Sour', BeerType.sour, 'Wild Yard', 'Kettle Sour',
        overall: 7, ratings: [6, 2, 4, 9], flavors: ['cherry', 'tart', 'fruity'], format: ProductFormat.can, price: 4.75,
        place: 'Corner Bottle Shop', addedDaysAgo: 12, drinkDaysAgo: [12, 40, 70]),
    beer(2, 'Midnight Stout', BeerType.stout, 'Old Mill Ales', 'Imperial Stout',
        overall: 10, ratings: [7, 5, 9, 2], flavors: ['coffee', 'chocolate', 'oak'], format: ProductFormat.bottle, price: 7.50,
        place: 'The Taproom', addedDaysAgo: 26, drinkDaysAgo: [26, 60, 95, 130, 170], notes: 'Rich and roasty, like a mocha.', favorite: true),
    beer(3, 'Amber Waves', BeerType.amber, 'Old Mill Ales', 'Amber Ale',
        overall: 6, ratings: [5, 4, 5, 3], flavors: ['caramel', 'bready'], format: ProductFormat.pint, price: 6.00,
        place: 'The Taproom', addedDaysAgo: 41, drinkDaysAgo: [41, 100]),
    beer(4, 'Summer Wheat', BeerType.wheat, 'Hopline Brewing', 'Hefeweizen',
        overall: 8, ratings: [6, 2, 5, 4], flavors: ['banana', 'wheat', 'citrus'], format: ProductFormat.can, price: 4.25,
        place: 'Corner Bottle Shop', addedDaysAgo: 55, drinkDaysAgo: [55, 150, 200, 240], favorite: true),
    beer(5, 'Crisp Pils', BeerType.pilsner, 'Lakeside Brewery', 'Czech Pilsner',
        overall: 7, ratings: [3, 5, 3, 3], flavors: ['bready', 'herbal'], format: ProductFormat.bottle, price: 3.75,
        place: 'Lakeside Brewery', addedDaysAgo: 80, drinkDaysAgo: [80, 120, 210, 280]),
    beer(6, 'Pine Ridge Porter', BeerType.porter, 'Lakeside Brewery', 'Robust Porter',
        overall: 8, ratings: [5, 5, 8, 2], flavors: ['chocolate', 'smokey', 'pine'], format: ProductFormat.draft, price: 6.50,
        place: 'Lakeside Brewery', addedDaysAgo: 110, drinkDaysAgo: [110, 180], favorite: true),
    beer(7, 'Honey Lager', BeerType.lager, 'Wild Yard', 'Helles',
        overall: 5, ratings: [7, 2, 3, 2], flavors: ['honey', 'floral'], format: ProductFormat.can, price: 3.50,
        place: 'Corner Bottle Shop', addedDaysAgo: 140, drinkDaysAgo: [140, 260, 300]),
  ];
}

Future<void> _loadFonts() async {
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '';
  final materialFonts = '$flutterRoot/bin/cache/artifacts/material_fonts';
  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final path in paths) {
      final file = File(path);
      if (file.existsSync()) {
        loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
      }
    }
    await loader.load();
  }

  await load('Special Elite', ['assets/fonts/Special_Elite/SpecialElite-Regular.ttf']);
  await load('Black Ops One', ['assets/fonts/Black_Ops_One/BlackOpsOne-Regular.ttf']);
  await load('Roboto', ['$materialFonts/Roboto-Regular.ttf', '$materialFonts/Roboto-Bold.ttf']);
  await load('MaterialIcons', ['$materialFonts/MaterialIcons-Regular.otf']);
}

/// Shows [screen] like the app does (under the settings scope), runs [act]
/// (taps), then saves it as [name] at the phone's full resolution.
Future<void> _shoot(
  WidgetTester tester,
  String name,
  AppSettings settings,
  Widget screen, {
  Future<void> Function()? act,
}) async {
  tester.view.physicalSize = _screen * _pixelRatio;
  tester.view.devicePixelRatio = _pixelRatio;
  addTearDown(tester.view.reset);
  final key = GlobalKey();
  await tester.pumpWidget(AppSettingsScope(
    settings: settings,
    child: RepaintBoundary(
      key: key,
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildPintDexTheme(), home: screen),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 400));
  if (act != null) {
    await act();
  }
  // Decode every image on screen in real time (decodes started under the
  // test clock never finish), then capture.
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      await precacheImage((element.widget as Image).image, element);
    }
    for (final element in find.byType(DecoratedBox).evaluate()) {
      final decoration = (element.widget as DecoratedBox).decoration;
      if (decoration is BoxDecoration && decoration.image != null) {
        await precacheImage(decoration.image!.image, element);
      }
    }
  });
  await tester.pump(const Duration(milliseconds: 400));
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: _pixelRatio);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$_outDir/$name.png');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  final skip = _outDir.isEmpty ? 'Set --dart-define=SCREENSHOT_DIR to render the store screenshots' : null;
  final now = DateTime.now();

  setUpAll(() async {
    if (skip == null) {
      await _loadFonts();
    }
  });

  /// Settings as a first-time user sees them, minus the pop-ups: release
  /// notes already seen, a recent backup (no reminder banner), no tips.
  AppSettings settings() => AppSettings()
    ..lastSeenAppVersion = appVersion
    ..lastBackupAt = now
    ..showHomeTips = false
    ..sloganMode = SloganMode.fixed;

  BeerRepository repository() => BeerRepository(seedEntries: _demoBeers(now));

  // Taken as on an Android phone, where cards are picked up.
  final android = TargetPlatformVariant.only(TargetPlatform.android);

  testWidgets('1 shelf', skip: skip != null, variant: android, (tester) async {
    final s = settings();
    await _shoot(tester, '1_shelf', s, BeerHomePage(repository: repository(), settings: s));
  });

  Future<void> pickUpFirst(WidgetTester tester) async {
    await tester.tap(find.byType(BeerCard).first);
    await tester.pumpAndSettle();
  }

  testWidgets('2 card front', skip: skip != null, variant: android, (tester) async {
    final s = settings();
    await _shoot(tester, '2_card_front', s, BeerHomePage(repository: repository(), settings: s), act: () => pickUpFirst(tester));
  });

  testWidgets('3 card back', skip: skip != null, variant: android, (tester) async {
    final s = settings();
    await _shoot(tester, '3_card_back', s, BeerHomePage(repository: repository(), settings: s), act: () async {
      await pickUpFirst(tester);
      await tester.tap(find.descendant(of: find.byType(PickedUpCardPage), matching: find.byType(BeerLabelCard)));
      await tester.pumpAndSettle();
    });
  });

  testWidgets('4 edit beer', skip: skip != null, variant: android, (tester) async {
    // The bundled can art stands in for a label photo.
    final photo = (await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('pintdex_screenshot');
      addTearDown(() => dir.deleteSync(recursive: true));
      return File('assets/cards/shared/default-photo-v1.png').copy('${dir.path}/photo.png');
    }))!;
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() => precacheImage(FileImage(photo), tester.element(find.byType(SizedBox))));
    final s = settings();
    final beer = _demoBeers(now).first.copyWith(imagePath: photo.path);
    await _shoot(tester, '4_edit_beer', s, Scaffold(
      backgroundColor: const Color(0xFF111111),
      body: BeerEditorSheet(repository: repository(), settings: s, initial: beer),
    ));
  });

  testWidgets('5 stats', skip: skip != null, variant: android, (tester) async {
    final s = settings();
    await _shoot(tester, '5_stats', s, StatsPage(repository: repository(), settings: s, now: now));
  });

  testWidgets('6 settings', skip: skip != null, variant: android, (tester) async {
    final s = settings();
    await _shoot(tester, '6_settings', s, SettingsPage(repository: repository(), settings: s));
  });

  testWidgets('7 favorites', skip: skip != null, variant: android, (tester) async {
    final s = settings();
    await _shoot(tester, '7_favorites', s, BeerHomePage(repository: repository(), settings: s), act: () async {
      await tester.tap(find.byTooltip('Favorites'));
      await tester.pumpAndSettle();
    });
  });

  testWidgets('8 flavors', skip: skip != null, variant: android, (tester) async {
    final s = settings();
    // Tests draw soft shadows as hard shapes; the picks need their real glow.
    debugDisableShadows = false;
    await _shoot(tester, '8_flavors', s, const Scaffold(
      backgroundColor: Color(0xFF111111),
      body: FlavorPickerSheet(initial: ['citrus', 'tropical', 'hop']),
    ));
    debugDisableShadows = true;
  });
}
