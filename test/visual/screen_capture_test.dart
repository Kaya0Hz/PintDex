// Renders the main screens to PNG files for visual review.
//
// Skipped by default. Run with:
//   flutter test test/visual/screen_capture_test.dart --dart-define=CAPTURE_DIR=/abs/out/dir
//
// Text that resolves to no fontFamily renders as solid boxes (the test font),
// which flags labels that would fall back to the platform font on device.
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
import 'package:beer_tracker/widgets/feature_log_dialog.dart';
import 'package:beer_tracker/widgets/grunge/grunge.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const String _captureDir = String.fromEnvironment('CAPTURE_DIR');
const Size _phoneSize = Size(412, 915);

BeerEntry _beer(int i, String title, BeerType type, int overall, List<String> flavors, {bool favorite = false}) {
  final now = DateTime(2026, 10, 1);
  return BeerEntry(
    id: 'beer-$i',
    title: title,
    imagePath: '',
    imageScale: 1,
    imageOffsetX: 0,
    imageOffsetY: 0,
    type: type,
    sweetnessRating: (i % 5) + 1,
    bitternessRating: ((i + 2) % 5) + 1,
    bodyRating: ((i + 1) % 5) + 1,
    acidityRating: ((i + 3) % 5) + 1,
    overallRating: overall,
    brewery: 'Hopline Brewing',
    style: type.name,
    abv: 5.5 + i,
    ibu: 30.0 + i * 5,
    notes: 'Bright, a little funky, would pour again.',
    flavorProfiles: flavors,
    purchaseLocationType: PurchaseLocationType.values[i % PurchaseLocationType.values.length],
    purchaseLocation: 'Corner Store',
    purchaseDate: now.subtract(Duration(days: i * 3)),
    productFormat: ProductFormat.values[i % ProductFormat.values.length],
    pricePerUnit: 4.5 + i,
    totalCost: 9.0 + i,
    favorite: favorite,
    drinkHistory: [now.subtract(Duration(days: i)), now.subtract(Duration(days: i + 7))],
    createdAt: now.subtract(Duration(days: i * 4)),
  );
}

final List<BeerEntry> _seed = [
  _beer(0, 'Sunset Hazy IPA', BeerType.ipa, 5, ['citrus', 'tropical', 'hop'], favorite: true),
  _beer(1, 'Forest Sour', BeerType.sour, 4, ['cherry', 'tart']),
  _beer(2, 'Midnight Stout', BeerType.stout, 5, ['coffee', 'chocolate', 'oak'], favorite: true),
  _beer(3, 'Amber Lager', BeerType.lager, 3, ['caramel', 'bready']),
];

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

Future<void> _capture(WidgetTester tester, Widget screen, String name, {Future<void> Function(WidgetTester)? prepare}) async {
  final boundaryKey = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundaryKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildPintDexTheme(),
        home: screen,
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
  await prepare?.call(tester);

  // Decode every asset image on screen before capturing.
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      final image = element.widget as Image;
      await precacheImage(image.image, element);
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
    final boundary = boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$_captureDir/$name.png');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  final skip = _captureDir.isEmpty ? 'Set --dart-define=CAPTURE_DIR to capture screens' : null;

  setUpAll(() async {
    if (skip == null) {
      await _loadFonts();
    }
  });

  Future<void> run(WidgetTester tester, String name, Widget Function(BeerRepository, AppSettings) build, {Size size = _phoneSize, Future<void> Function(WidgetTester)? prepare}) async {
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final repository = BeerRepository(seedEntries: _seed);
    final settings = AppSettings();
    await _capture(tester, build(repository, settings), name, prepare: prepare);
  }

  testWidgets('favorites', skip: skip != null, (tester) async {
    final wall = [
      for (final (i, (title, type, overall, flavors)) in const [
        ('Midnight Stout', BeerType.stout, 9, ['coffee', 'chocolate', 'oak']),
        ('Sunset Hazy IPA', BeerType.ipa, 8, ['citrus', 'tropical', 'hop']),
        ('Forest Sour', BeerType.sour, 8, ['cherry', 'tart']),
        ('Harbor Lager', BeerType.lager, 7, ['bready', 'honey']),
        ('Red Fox Ale', BeerType.ale, 7, ['caramel', 'biscuit', 'pine']),
      ].indexed)
        _beer(i, title, type, overall, flavors, favorite: true),
    ];
    Future<void> shoot(String name, List<BeerEntry> beers, Size size, {int columns = 2}) => run(
          tester,
          name,
          size: size,
          (_, s) => BeerHomePage(
            key: ValueKey(name),
            repository: BeerRepository(seedEntries: beers),
            settings: s
              ..lastSeenAppVersion = appVersion
              ..homeShelfColumns = columns,
          ),
          prepare: (tester) async {
            await tester.tap(find.byTooltip('Favorites'));
            await tester.pumpAndSettle();
          },
        );
    await shoot('favorites', wall, const Size(412, 1560));
    await shoot('favorites-empty', const [], _phoneSize);
    await shoot('favorites-one-column', wall, const Size(412, 1560), columns: 1);
    await shoot('favorites-wide', wall, const Size(1400, 1300));
  });

  // Frozen partway through a flip: the wall must show beside the card, and
  // the chains and string turn along.
  for (final (name, title, at) in [
    ('favorites-flip-early', 'MIDNIGHT STOUT', 0.32),
    ('favorites-flip', 'MIDNIGHT STOUT', 0.42),
    ('favorites-flip-late', 'MIDNIGHT STOUT', 0.62),
    ('favorites-flip-string', 'FOREST SOUR', 0.36),
  ]) {
    testWidgets(name, skip: skip != null, variant: TargetPlatformVariant.only(TargetPlatform.linux), (tester) async {
      await run(
        tester,
        name,
        size: const Size(412, 1100),
        (_, s) => BeerHomePage(
          repository: BeerRepository(seedEntries: [
            _beer(0, 'Midnight Stout', BeerType.stout, 9, ['coffee', 'chocolate'], favorite: true),
            _beer(1, 'Forest Sour', BeerType.sour, 8, ['cherry', 'tart'], favorite: true),
            _beer(2, 'Harbor Lager', BeerType.lager, 7, ['honey'], favorite: true),
          ]),
          settings: s..lastSeenAppVersion = appVersion,
        ),
        prepare: (tester) async {
          await tester.tap(find.byTooltip('Favorites'));
          await tester.pumpAndSettle();
          // Slow enough that the capture's own waits (550 ms) end [at] this
          // far into the 560 ms flip.
          timeDilation = 550 / (at * 560);
          await tester.tapAt(tester.getCenter(find.text(title)));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 150));
        },
      );
      timeDilation = 1;
    });
  }

  testWidgets('home', skip: skip != null, (tester) async {
    await run(tester, 'home', (r, s) => BeerHomePage(repository: r, settings: s..lastSeenAppVersion = appVersion));
  });

  for (final back in [false, true]) {
    testWidgets('card colors by type, ${back ? 'back' : 'front'}', skip: skip != null, (tester) async {
      final types = BeerType.values.where((type) => type != BeerType.all).toList();
      await run(
        tester,
        'card-colors-${back ? 'back' : 'front'}',
        size: const Size(1500, 1010),
        (r, s) => Scaffold(
          body: GrungeBackground(
            child: Wrap(
              children: [
                for (final (i, type) in types.indexed)
                  SizedBox(
                    width: 300,
                    height: 500,
                    child: BeerLabelCard(
                      key: ValueKey(type),
                      beer: _beer(i, '${type.label} beer', type, 8, ['citrus', 'tropical', 'hop'], favorite: i.isEven),
                      onDrink: () async {},
                      onEdit: () {},
                    ),
                  ),
              ],
            ),
          ),
        ),
        prepare: back ? (tester) async {
          for (final type in types) {
            await tester.tap(find.byKey(ValueKey(type)));
          }
          await tester.pumpAndSettle();
        } : null,
      );
    });
  }

  testWidgets('stats', skip: skip != null, (tester) async {
    await run(tester, 'stats', (r, s) => StatsPage(repository: r, settings: s));
    // The whole page, longer than any phone.
    await run(tester, 'stats-all', (r, s) => StatsPage(repository: r, settings: s), size: const Size(412, 2900));
  });

  testWidgets('settings', skip: skip != null, (tester) async {
    await run(tester, 'settings', (r, s) => SettingsPage(repository: r, settings: s));
    // The whole page, longer than any phone.
    await run(tester, 'settings-all', (r, s) => SettingsPage(repository: r, settings: s), size: const Size(412, 3500));
  });

  testWidgets('editor-new', skip: skip != null, (tester) async {
    await run(
      tester,
      'editor-new',
      (r, s) => Scaffold(backgroundColor: Colors.black54, body: BeerEditorSheet(repository: r, settings: s)),
    );
  });

  testWidgets('editor-small', skip: skip != null, (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await run(
      tester,
      'editor-small',
      size: const Size(320, 640),
      (r, s) => Scaffold(backgroundColor: Colors.black54, body: BeerEditorSheet(repository: r, settings: s, initial: _seed[0])),
    );
    expect(tester.takeException(), isNull);
  });

  for (final initial in [null, _seed[0]]) {
    final name = initial == null ? 'editor-throw-away' : 'editor-undo';
    testWidgets(name, skip: skip != null, (tester) async {
      await run(
        tester,
        name,
        (r, s) => Scaffold(backgroundColor: Colors.black54, body: BeerEditorSheet(repository: r, settings: s, initial: initial)),
        prepare: (tester) async {
          await tester.tap(find.byKey(const ValueKey('type-stout')));
          await tester.pump(const Duration(milliseconds: 500));
          await tester.tap(find.text('Cancel'));
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
        },
      );
    });
  }

  testWidgets('whats-new', skip: skip != null, (tester) async {
    await run(
      tester,
      'whats-new',
      (r, s) => Builder(builder: (context) => Scaffold(body: TextButton(onPressed: () => showFeatureLogDialog(context, version: appVersion), child: const Text('open')))),
      prepare: (tester) async {
        await tester.tap(find.text('open'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
      },
    );
  });

  testWidgets('editor-wide', skip: skip != null, (tester) async {
    await run(
      tester,
      'editor-wide',
      size: const Size(1400, 900),
      (r, s) => Scaffold(backgroundColor: Colors.black54, body: BeerEditorSheet(repository: r, settings: s)),
    );
  });

  testWidgets('editor-existing', skip: skip != null, (tester) async {
    await run(
      tester,
      'editor-existing',
      (r, s) => Scaffold(backgroundColor: Colors.black54, body: BeerEditorSheet(repository: r, settings: s, initial: _seed[0])),
    );
  });

  for (final (name, taps) in [
    ('editor-back', ['flip']),
    ('picker', ['edit-flavors']),
    ('picker-spice', ['edit-flavors', 'flavor-hop', 'tab-Spice']),
    ('picker-sweet', ['edit-flavors', 'tab-Sweet']),
    ('picker-mix', ['edit-flavors', 'flavor-citrus', 'flavor-tropical', 'flavor-hop', 'flavor-watermelon', 'flavor-creamy', 'flavor-marshmallow', 'tab-Fruit']),
    ('picker-mix2', ['edit-flavors', 'flavor-citrus', 'flavor-tropical', 'flavor-hop', 'flavor-banana', 'flavor-pear', 'flavor-pepper', 'tab-Fruit']),
    ('editor-name', ['edit-title']),
    ('editor-abv', ['edit-abv']),
    ('editor-brewery', ['edit-brewery']),
    ('editor-notes', ['flip', 'edit-notes']),
    ('editor-purchase', ['flip', 'edit-purchase']),
    ('editor-drinks', ['flip', 'edit-drinks']),
  ]) {
    testWidgets(name, skip: skip != null, (tester) async {
      await run(
        tester,
        name,
        (r, s) => Scaffold(backgroundColor: Colors.black54, body: BeerEditorSheet(repository: r, settings: s, initial: _seed[0])),
        prepare: (tester) async {
          for (final tap in taps) {
            final target = tap == 'flip' ? find.text('FLIP').hitTestable() : find.byKey(ValueKey(tap));
            await tester.ensureVisible(target);
            await tester.pump(const Duration(milliseconds: 500));
            await tester.tap(target);
            await tester.pump();
            await tester.pump(const Duration(seconds: 1));
          }
        },
      );
    });
  }

  testWidgets('kit', skip: skip != null, (tester) async {
    await run(tester, 'kit', (r, s) => const _KitGallery());
  });
}

/// Every grunge kit widget and asset on one page.
class _KitGallery extends StatelessWidget {
  const _KitGallery();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GrungeBackground(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
          children: [
            GrungePanel(
              title: 'Panel green',
              trailing: NeonIconButton(glyph: NeonGlyph.edit, onPressed: () {}),
              child: const Text('Cracked board with a sprayed frame.'),
            ),
            const SizedBox(height: 14),
            GrungePanel(
              tone: NeonTone.purple,
              title: 'Panel purple',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final tone in NeonTone.values)
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [for (final glyph in NeonGlyph.values) NeonIcon(glyph, tone: tone, size: 40)],
                    ),
                  const NeonDivider(),
                  NeonButton(label: 'Save beer', glyph: NeonGlyph.save, filled: true, expand: true, onPressed: () {}),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      NeonButton(label: 'Export', glyph: NeonGlyph.download, onPressed: () {}),
                      const SizedBox(width: 10),
                      const NeonButton(label: 'Off', tone: NeonTone.purple, onPressed: null),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [SprayHeader('Ratings'), SprayHeader('Flavors', tone: NeonTone.green), SprayHeader('A much longer header')],
            ),
            const SizedBox(height: 14),
            const SizedBox(height: 110, child: GrungePanel(child: SizedBox.shrink())),
          ],
        ),
      ),
    );
  }
}
