import 'dart:convert';
import 'dart:io';

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/screens/settings_page.dart';
import 'package:beer_tracker/services/android_file_saver.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/backup_export.dart';
import 'package:beer_tracker/utils/slogans.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/widgets/grunge/grunge.dart';
import 'package:beer_tracker/widgets/grunge/board_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const MethodChannel _pathProvider = MethodChannel('plugins.flutter.io/path_provider');

late Directory _supportDir;

Future<AppSettings> _pumpSettings(
  WidgetTester tester, {
  AppSettings? settings,
  BeerRepository? repository,
  double height = 915,
  double width = 412,
}) async {
  tester.view.physicalSize = Size(width, height) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final appSettings = settings ?? AppSettings();
  await tester.pumpWidget(
    MaterialApp(
      theme: buildPintDexTheme(),
      home: SettingsPage(repository: repository ?? BeerRepository(), settings: appSettings),
    ),
  );
  await tester.pump();
  return appSettings;
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 120, scrollable: find.byType(Scrollable).first);
  // Centre it so the tap never lands on the viewport edge.
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pump();
}

void main() {
  setUp(() {
    _supportDir = Directory.systemTemp.createTempSync('pintdex_settings_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _pathProvider,
      (call) async => _supportDir.path,
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_pathProvider, null);
    _supportDir.deleteSync(recursive: true);
  });

  testWidgets('renders every section on a phone', (tester) async {
    await _pumpSettings(tester);
    const titles = [
      'Shelf',
      'Cards & dates',
      'Feel',
      'Stats',
      'New beer defaults',
      'Saved places',
      'Backup',
      'About',
      'Danger zone',
    ];
    for (final title in titles) {
      // Titles are stencilled in capitals.
      await tester.scrollUntilVisible(find.text(title.toUpperCase()), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text(title.toUpperCase()), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'while showing $title');
    }
  });

  testWidgets('nothing overflows on a small phone with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pumpSettings(tester, width: 320, height: 10000);
    // Painting is part of the check, so wait for the art.
    await tester.runAsync(() async {
      for (final element in find.byType(Container).evaluate()) {
        final decoration = (element.widget as Container).decoration;
        if (decoration is BoxDecoration && decoration.image != null) await precacheImage(decoration.image!.image, element);
      }
    });
    await tester.pump();
    expect(find.text('Erase all data'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sliders show on and off, and only Erase is red', (tester) async {
    // Tall enough that the list builds every section.
    await _pumpSettings(tester, height: 6000);
    int count(String asset) => find
        .byWidgetPredicate((w) =>
            (w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == asset) ||
            (w is Container && w.decoration is BoxDecoration && (w.decoration! as BoxDecoration).image?.image == AssetImage(asset)))
        .evaluate()
        .length;
    expect(find.byType(GrungeBackground), findsOneWidget);
    expect(count('assets/settings/switch-on.png') + count('assets/settings/switch-off.png'), 11);
    expect(count('assets/settings/strip-red.png'), 1);

    final off = count('assets/settings/switch-off.png');
    await tester.tap(find.text('Reduce motion'));
    await tester.pump();
    expect(count('assets/settings/switch-off.png'), off - 1);
    expect(find.byType(Switch), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every label uses an app font', (tester) async {
    await _pumpSettings(tester, height: 3000);
    final settingsTexts = find.descendant(of: find.byType(SettingsPage), matching: find.byType(RichText));
    expect(settingsTexts, findsWidgets);
    for (final element in settingsTexts.evaluate()) {
      final text = element.widget as RichText;
      // Icon glyphs are drawn as text in the icon font.
      if (text.text.style?.fontFamily == 'MaterialIcons') continue;
      expect(
        text.text.style?.fontFamily,
        anyOf('Special Elite', stencilFontFamily),
        reason: '"${text.text.toPlainText()}" would fall back to the platform font',
      );
    }
  });

  testWidgets('switches flip their settings and persist them', (tester) async {
    final settings = await _pumpSettings(tester);
    final toggles = <String, bool Function()>{
      'Card colors by type': () => settings.cardColorsByType,
      'Show home tips': () => settings.showHomeTips,
      'Haptic buzz': () => settings.haptics,
      'Reduce motion': () => settings.reduceMotion,
    };
    // In page order: the helper only scrolls down.
    toggles['Drinks over time'] = () => settings.statsDrinksOverTime;
    toggles['Spending'] = () => settings.statsSpending;
    toggles['Your taste'] = () => settings.statsTaste;
    toggles['Types & breweries'] = () => settings.statsTypesBreweries;
    toggles['Where you buy'] = () => settings.statsPlaces;
    toggles['Backup reminder'] = () => settings.backupReminder;
    for (final entry in toggles.entries) {
      final before = entry.value();
      await _tapVisible(tester, find.text(entry.key));
      expect(entry.value(), !before, reason: entry.key);
      expect(tester.takeException(), isNull);
    }

    // Saves run on real IO from the fake-async zone: alternate real waits with
    // pumps so both sides make progress, then read back the file.
    final file = File('${_supportDir.path}/app_settings.json');
    Map<String, dynamic>? saved;
    for (var i = 0; i < 100 && saved == null; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
      if (file.existsSync()) {
        final raw = file.readAsStringSync();
        if (raw.isNotEmpty) {
          final json = jsonDecode(raw) as Map<String, dynamic>;
          if (json['showHomeTips'] == settings.showHomeTips && json['haptics'] == settings.haptics && json['cardColorsByType'] == settings.cardColorsByType && json['reduceMotion'] == settings.reduceMotion && json['backupReminder'] == settings.backupReminder && json['statsPlaces'] == settings.statsPlaces) {
            saved = json;
          }
        }
      }
    }
    expect(saved, isNotNull, reason: 'settings were not written to disk');
    // The removed options are no longer written.
    for (final key in ['showAdvancedBeerInfo', 'showPurchaseDetails', 'showDrinkHistory', 'confirmDrinkAgain']) {
      expect(saved!.containsKey(key), isFalse, reason: key);
    }
  });

  testWidgets('the panel-hiding and confirm-drink options are gone', (tester) async {
    await _pumpSettings(tester, height: 3000);
    for (final title in ['Profile sections', 'Behavior', 'Show advanced beer info', 'Show purchase details', 'Show drink history', 'Confirm drink logging']) {
      expect(find.text(title, skipOffstage: false), findsNothing, reason: title);
      expect(find.text(title.toUpperCase(), skipOffstage: false), findsNothing, reason: title);
    }
  });

  testWidgets('shelf layout toggles between one and two cards', (tester) async {
    final settings = await _pumpSettings(tester);
    expect(settings.homeShelfColumns, 2);
    await _tapVisible(tester, find.text('1 card'));
    expect(settings.homeShelfColumns, 1);
    await _tapVisible(tester, find.text('2 cards'));
    expect(settings.homeShelfColumns, 2);
  });

  testWidgets('shelf sort and Open on Favorites change their settings', (tester) async {
    final settings = await _pumpSettings(tester);
    expect(settings.shelfSortMode, BeerSortMode.newest);

    await _tapVisible(tester, find.text('Oldest'));
    expect(settings.shelfSortMode, BeerSortMode.oldest);
    await _tapVisible(tester, find.text('A-Z'));
    expect(settings.shelfSortMode, BeerSortMode.title);
    await _tapVisible(tester, find.text('10 to 1'));
    expect(settings.shelfSortMode, BeerSortMode.best);
    await _tapVisible(tester, find.text('Newest'));
    expect(settings.shelfSortMode, BeerSortMode.newest);

    expect(settings.showFavoritesOnlyOnHome, isFalse);
    await _tapVisible(tester, find.text('Open on Favorites'));
    expect(settings.showFavoritesOnlyOnHome, isTrue);
  });

  testWidgets('date style, currency and serving units change their settings', (tester) async {
    final settings = await _pumpSettings(tester);
    expect(settings.dateStyle, DateStyle.dayFirst);
    await _tapVisible(tester, find.text('Oct 1, 2026'));
    expect(settings.dateStyle, DateStyle.monthFirst);
    await _tapVisible(tester, find.text('1 Oct 2026'));
    expect(settings.dateStyle, DateStyle.dayFirst);

    expect(settings.currencySymbol, '\$');
    await _tapVisible(tester, find.text('€'));
    expect(settings.currencySymbol, '€');
    await _tapVisible(tester, find.text('kr'));
    expect(settings.currencySymbol, 'kr');

    expect(settings.volumeUnit, VolumeUnit.ml);
    await _tapVisible(tester, find.text('US fl oz'));
    expect(settings.volumeUnit, VolumeUnit.usFlOz);
  });

  testWidgets('the home slogan can rotate, be kept, or be turned off', (tester) async {
    final settings = await _pumpSettings(tester, height: 3000);
    expect(settings.sloganMode, SloganMode.rotate);
    expect(find.text('Tap to choose another'), findsNothing);

    await _tapVisible(tester, find.text('Keep'));
    expect(settings.sloganMode, SloganMode.fixed);
    await _tapVisible(tester, find.text('Tap to choose another'));
    await tester.tap(find.text(heroSlogans[3]));
    await tester.pumpAndSettle();
    expect(settings.fixedSloganIndex, 3);
    expect(find.text('"${heroSlogans[3]}"'), findsOneWidget);

    await _tapVisible(tester, find.text('Off'));
    expect(settings.sloganMode, SloganMode.off);
    expect(find.text('Tap to choose another'), findsNothing);
  });

  group('saved places and new beer defaults', () {
    BeerEntry beerAt(String id, String place) => BeerEntry(
          id: id,
          title: 'Beer $id',
          imagePath: '',
          imageScale: 1,
          imageOffsetX: 0,
          imageOffsetY: 0,
          type: BeerType.sour,
          sweetnessRating: 3,
          bitternessRating: 3,
          bodyRating: 3,
          acidityRating: 3,
          overallRating: 7,
          brewery: '',
          style: '',
          abv: null,
          ibu: null,
          notes: '',
          flavorProfiles: const [],
          purchaseLocationType: PurchaseLocationType.other,
          purchaseLocation: place,
          purchaseDate: null,
          productFormat: ProductFormat.other,
          pricePerUnit: null,
          totalCost: null,
          favorite: false,
          drinkHistory: [DateTime(2026, 10, 1)],
          createdAt: DateTime(2026, 10, 1),
        );

    testWidgets('with nothing saved, says how to save a place', (tester) async {
      await _pumpSettings(tester, height: 3400);
      expect(find.textContaining('None yet.'), findsOneWidget);
    });

    testWidgets('renaming a place renames it on the beers bought there too', (tester) async {
      final settings = AppSettings()..customPurchaseLocations = ['Corner Store', 'Hop Shop'];
      final repository = BeerRepository(seedEntries: [beerAt('a', 'Corner Store'), beerAt('b', 'corner store'), beerAt('c', 'Elsewhere')]);
      await _pumpSettings(tester, settings: settings, repository: repository, height: 3400);

      await _tapVisible(tester, find.byTooltip('Rename Corner Store'));
      await tester.enterText(find.descendant(of: find.byType(BoardDialog), matching: find.byType(TextField)), 'Hop Shop');
      await tester.pump();
      expect(find.text('Already saved'), findsOneWidget);
      expect(tester.widget<PaintStrip>(find.widgetWithText(PaintStrip, 'Save')).onTap, isNull);

      await tester.enterText(find.descendant(of: find.byType(BoardDialog), matching: find.byType(TextField)), '  Corner Market ');
      await tester.pump();
      await tester.tap(find.widgetWithText(PaintStrip, 'Save'));
      await tester.pumpAndSettle();

      expect(settings.customPurchaseLocations, ['Corner Market', 'Hop Shop']);
      expect(repository.entries.map((beer) => beer.purchaseLocation), ['Corner Market', 'Corner Market', 'Elsewhere']);
    });

    testWidgets('deleting a place asks first and leaves the beers alone', (tester) async {
      final settings = AppSettings()
        ..customPurchaseLocations = ['Corner Store']
        ..defaultPurchaseSelection = 'saved:Corner Store';
      final repository = BeerRepository(seedEntries: [beerAt('a', 'Corner Store')]);
      await _pumpSettings(tester, settings: settings, repository: repository, height: 3400);

      await _tapVisible(tester, find.byTooltip('Delete Corner Store'));
      await tester.tap(find.widgetWithText(PaintStrip, 'Cancel'));
      await tester.pumpAndSettle();
      expect(settings.customPurchaseLocations, ['Corner Store']);

      await _tapVisible(tester, find.byTooltip('Delete Corner Store'));
      await tester.tap(find.widgetWithText(PaintStrip, 'Delete'));
      await tester.pumpAndSettle();

      expect(settings.customPurchaseLocations, isEmpty);
      expect(settings.defaultPurchaseSelection, isNull);
      expect(repository.entries.single.purchaseLocation, 'Corner Store');
      expect(tester.takeException(), isNull);
    });

    testWidgets('the defaults dropdowns set the serving size and place', (tester) async {
      final settings = AppSettings()..customPurchaseLocations = ['Corner Store'];
      await _pumpSettings(tester, settings: settings, height: 3400);

      await _tapVisible(tester, find.widgetWithText(DropdownButtonFormField<ProductFormat>, 'Other'));
      await tester.tap(find.text('Tall can').last);
      await tester.pumpAndSettle();
      expect(settings.defaultProductFormat, ProductFormat.tallCan);

      await _tapVisible(tester, find.widgetWithText(DropdownButtonFormField<String?>, 'Custom (type it each time)'));
      await tester.tap(find.text('Corner Store').last);
      await tester.pumpAndSettle();
      expect(settings.defaultPurchaseSelection, 'saved:Corner Store');

      await _tapVisible(tester, find.widgetWithText(DropdownButtonFormField<String?>, 'Corner Store'));
      await tester.tap(find.text('Custom (type it each time)').last);
      await tester.pumpAndSettle();
      expect(settings.defaultPurchaseSelection, isNull);
    });
  });

  testWidgets('About shows the version and opens the licenses page', (tester) async {
    await _pumpSettings(tester, height: 8000);
    expect(find.textContaining('PintDex v$appVersion.'), findsOneWidget);

    await _tapVisible(tester, find.text('Open source licenses'));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
  });

  for (final (platform, line) in [
    (TargetPlatform.android, 'Tap a spot to fill it in'),
    (TargetPlatform.linux, 'Click a spot to fill it in'),
  ]) {
    testWidgets('release notes use the right word for tapping on ${platform.name}', variant: TargetPlatformVariant.only(platform), (tester) async {
      await _pumpSettings(tester);
      await _tapVisible(tester, find.text('View release notes'));
      await tester.pumpAndSettle();
      expect(find.textContaining(line), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('on a wide window the page is centered, not stretched', (tester) async {
    await _pumpSettings(tester, width: 1600);
    final panel = tester.getRect(find.byKey(const ValueKey('section-Shelf')));
    expect(panel.width, closeTo(640, 1));
    expect(panel.center.dx, closeTo(800, 1));
  });

  testWidgets('on a phone the page still fills the width', (tester) async {
    await _pumpSettings(tester);
    expect(tester.getRect(find.byKey(const ValueKey('section-Shelf'))).width, closeTo(412 - 28, 1));
  });

  testWidgets('Cards across shows on a phone, not on a wide window', (tester) async {
    const label = 'Cards across';
    await _pumpSettings(tester);
    expect(find.text(label), findsOneWidget);

    await _pumpSettings(tester, width: 1280);
    expect(find.text(label), findsNothing);
    expect(find.text('Newest'), findsOneWidget);
  });

  testWidgets('release notes open the feature log and mark it seen', (tester) async {
    final settings = await _pumpSettings(tester);
    await tester.scrollUntilVisible(find.text('View release notes'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('There are new release notes waiting for you.'), findsOneWidget);

    await _tapVisible(tester, find.text('View release notes'));
    await tester.pumpAndSettle();
    expect(find.text('NEW IN $appVersion'), findsOneWidget);
    expect(find.textContaining('Long-press'), findsNothing);

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(settings.lastSeenAppVersion, appVersion);
    expect(find.text('You are up to date on this device.'), findsOneWidget);
  });

  group('export on Android', () {
    final android = TargetPlatformVariant.only(TargetPlatform.android);
    late List<MethodCall> calls;
    late String? backupAtSave;
    late List<int>? bytesAtSave;
    late bool tempExistedAtSave;

    /// [reply] answers the native "Save as": true (saved), false (cancelled) or throws.
    void mockSaveAs(Future<bool> Function() reply) {
      calls = [];
      backupAtSave = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(androidFilesChannel, (call) async {
        calls.add(call);
        final source = File((call.arguments as Map)['sourcePath'] as String);
        tempExistedAtSave = source.existsSync();
        backupAtSave = tempExistedAtSave ? source.readAsStringSync() : null;
        bytesAtSave = tempExistedAtSave ? source.readAsBytesSync() : null;
        return reply();
      });
      addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(androidFilesChannel, null));
    }

    // Export writes real files; give that IO real time until [done] holds.
    Future<void> waitFor(WidgetTester tester, bool Function() done) async {
      for (var i = 0; i < 100 && !done(); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
    }

    testWidgets('hands a complete backup to the system Save as screen', variant: android, (tester) async {
      mockSaveAs(() async => true);
      await _pumpSettings(tester);
      await _tapVisible(tester, find.text('Export backup'));
      await waitFor(tester, () => find.text('Backup exported').evaluate().isNotEmpty);

      expect(calls, hasLength(1));
      final args = calls.single.arguments as Map;
      expect(calls.single.method, 'saveAs');
      expect(args['suggestedName'], matches(RegExp(r'^pintdex-backup-\d{4}-\d{2}-\d{2}\.json$')));
      expect(args['mimeType'], 'application/json');
      expect(tempExistedAtSave, isTrue);
      expect((jsonDecode(backupAtSave!) as Map)['version'], 2);
      expect(find.text('Backup exported'), findsOneWidget);
      // The temporary copy in the app's cache is cleaned up.
      await waitFor(tester, () => !File(args['sourcePath'] as String).existsSync());
      expect(File(args['sourcePath'] as String).existsSync(), isFalse);
    });

    testWidgets('a backup updates "Last backup"; cancelling does not', variant: android, (tester) async {
      mockSaveAs(() async => false);
      final settings = await _pumpSettings(tester, height: 4000);
      expect(find.text('Last backup: never'), findsOneWidget);
      await _tapVisible(tester, find.text('Export backup'));
      await waitFor(tester, () => calls.isNotEmpty);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
      expect(settings.lastBackupAt, isNull);

      mockSaveAs(() async => true);
      await _tapVisible(tester, find.text('Export backup'));
      await waitFor(tester, () => find.text('Backup exported').evaluate().isNotEmpty);
      await waitFor(tester, () => settings.lastBackupAt != null);
      expect(settings.lastBackupAt, isNotNull);
      expect(find.text('Last backup: today'), findsOneWidget);
    });

    testWidgets('the spreadsheet goes to Save as as a CSV, and is not a backup', variant: android, (tester) async {
      mockSaveAs(() async => true);
      final settings = await _pumpSettings(tester, height: 4000);
      await _tapVisible(tester, find.text('Export CSV'));
      await waitFor(tester, () => find.text('Spreadsheet exported').evaluate().isNotEmpty);

      final args = calls.single.arguments as Map;
      expect(args['mimeType'], 'text/csv');
      expect(args['suggestedName'], matches(RegExp(r'^pintdex-beers-\d{4}-\d{2}-\d{2}\.csv$')));
      // UTF-8 byte order mark (reading it as a string would drop it).
      expect(bytesAtSave!.take(3), [0xEF, 0xBB, 0xBF]);
      expect(backupAtSave, contains('Title,Type,Brewery'));
      expect(settings.lastBackupAt, isNull);
    });

    group('erase all data', () {
      BeerEntry beer(String id) => BeerEntry(
            id: id,
            title: 'Beer $id',
            imagePath: '',
            imageScale: 1,
            imageOffsetX: 0,
            imageOffsetY: 0,
            type: BeerType.sour,
            sweetnessRating: 3,
            bitternessRating: 3,
            bodyRating: 3,
            acidityRating: 3,
            overallRating: 7,
            brewery: '',
            style: '',
            abv: null,
            ibu: null,
            notes: '',
            flavorProfiles: const [],
            purchaseLocationType: PurchaseLocationType.other,
            purchaseLocation: '',
            purchaseDate: null,
            productFormat: ProductFormat.other,
            pricePerUnit: null,
            totalCost: null,
            favorite: false,
            drinkHistory: [DateTime(2026, 10, 1)],
            createdAt: DateTime(2026, 10, 1),
          );

      Future<(BeerRepository, AppSettings)> pumpWithBeers(WidgetTester tester) async {
        final repository = BeerRepository(seedEntries: [beer('a'), beer('b')]);
        final settings = AppSettings()
          ..customPurchaseLocations = ['Corner Store']
          ..defaultPurchaseSelection = 'saved:Corner Store'
          ..lastBackupAt = DateTime(2026, 10, 1)
          ..dateStyle = DateStyle.monthFirst
          ..currencySymbol = '€';
        Directory('${_supportDir.path}/images').createSync(recursive: true);
        File('${_supportDir.path}/images/a.jpg').writeAsBytesSync([1, 2, 3]);
        await _pumpSettings(tester, settings: settings, repository: repository, height: 6000);
        return (repository, settings);
      }

      Future<void> startErase(WidgetTester tester) async {
        await _tapVisible(tester, find.text('Erase all data'));
        await tester.pumpAndSettle();
        expect(find.text('EXPORT A BACKUP FIRST?'), findsOneWidget);
      }

      testWidgets('cancel at the first or second step erases nothing', variant: android, (tester) async {
        final (repository, settings) = await pumpWithBeers(tester);

        await startErase(tester);
        await tester.tap(find.widgetWithText(PaintStrip, 'Cancel'));
        await tester.pumpAndSettle();
        expect(repository.entries, hasLength(2));

        await startErase(tester);
        await tester.tap(find.widgetWithText(PaintStrip, 'Skip'));
        await tester.pumpAndSettle();
        expect(find.text('ERASE ALL DATA?'), findsOneWidget);
        await tester.tap(find.widgetWithText(PaintStrip, 'Cancel'));
        await tester.pumpAndSettle();
        expect(repository.entries, hasLength(2));
        expect(settings.customPurchaseLocations, ['Corner Store']);
      });

      testWidgets('Erase stays off until ERASE is typed, then erases beers, photos and places only', variant: android, (tester) async {
        final (repository, settings) = await pumpWithBeers(tester);
        await startErase(tester);
        await tester.tap(find.widgetWithText(PaintStrip, 'Skip'));
        await tester.pumpAndSettle();

        PaintStrip erase() => tester.widget<PaintStrip>(find.widgetWithText(PaintStrip, 'Erase'));
        expect(erase().onTap, isNull);
        await tester.enterText(find.byType(TextField), 'eras');
        await tester.pump();
        expect(erase().onTap, isNull);
        await tester.enterText(find.byType(TextField), 'erase');
        await tester.pump();
        expect(erase().onTap, isNotNull);

        await tester.tap(find.widgetWithText(PaintStrip, 'Erase'));
        await waitFor(tester, () => find.text('All beers erased').evaluate().isNotEmpty);

        expect(repository.entries, isEmpty);
        expect(Directory('${_supportDir.path}/images').existsSync(), isFalse);
        expect(settings.customPurchaseLocations, isEmpty);
        expect(settings.defaultPurchaseSelection, isNull);
        expect(settings.lastBackupAt, isNull);
        // Everything else is kept.
        expect(settings.dateStyle, DateStyle.monthFirst);
        expect(settings.currencySymbol, '€');
      });

      testWidgets('choosing Export backup and not saving it stops the erase', variant: android, (tester) async {
        mockSaveAs(() async => false);
        final (repository, _) = await pumpWithBeers(tester);
        await startErase(tester);
        await tester.tap(find.descendant(of: find.byType(BoardDialog), matching: find.text('Export backup')));
        await waitFor(tester, () => calls.isNotEmpty);
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pumpAndSettle();

        expect(find.text('ERASE ALL DATA?'), findsNothing);
        expect(repository.entries, hasLength(2));
      });

      testWidgets('a failed backup stops the erase too', variant: android, (tester) async {
        mockSaveAs(() async => throw PlatformException(code: 'write_failed', message: 'disk full'));
        final (repository, _) = await pumpWithBeers(tester);
        await startErase(tester);
        await tester.tap(find.descendant(of: find.byType(BoardDialog), matching: find.text('Export backup')));
        await waitFor(tester, () => find.textContaining('Could not export the backup').evaluate().isNotEmpty);
        await tester.pumpAndSettle();

        expect(find.text('ERASE ALL DATA?'), findsNothing);
        expect(repository.entries, hasLength(2));
      });

      testWidgets('a saved backup moves on to the erase step', variant: android, (tester) async {
        mockSaveAs(() async => true);
        await pumpWithBeers(tester);
        await startErase(tester);
        await tester.tap(find.descendant(of: find.byType(BoardDialog), matching: find.text('Export backup')));
        await waitFor(tester, () => find.text('ERASE ALL DATA?').evaluate().isNotEmpty);
        expect(find.text('ERASE ALL DATA?'), findsOneWidget);
      });
    });

    testWidgets('cancelling the Save as screen says nothing', variant: android, (tester) async {
      mockSaveAs(() async => false);
      await _pumpSettings(tester);
      await _tapVisible(tester, find.text('Export backup'));
      await waitFor(tester, () => calls.isNotEmpty);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
      expect(calls, hasLength(1));
      expect(find.text('Backup exported'), findsNothing);
      expect(find.textContaining('Could not export'), findsNothing);
    });

    testWidgets('a failed save shows an error instead of failing silently', variant: android, (tester) async {
      mockSaveAs(() async => throw PlatformException(code: 'write_failed', message: 'disk full'));
      await _pumpSettings(tester);
      await _tapVisible(tester, find.text('Export backup'));
      await waitFor(tester, () => find.textContaining('Could not export the backup').evaluate().isNotEmpty);
      expect(find.textContaining('Could not export the backup'), findsOneWidget);
      expect(find.textContaining('disk full'), findsOneWidget);
    });
  });

  test('backup file names are dated', () {
    expect(backupFileName(DateTime(2026, 3, 7)), 'pintdex-backup-2026-03-07.json');
  });
}

