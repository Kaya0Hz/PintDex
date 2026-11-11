import 'dart:convert';
import 'dart:io';

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const MethodChannel _pathProvider = MethodChannel('plugins.flutter.io/path_provider');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory appData;

  setUp(() {
    appData = Directory.systemTemp.createTempSync('pintdex_settings_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_pathProvider, (call) async => appData.path);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_pathProvider, null);
    appData.deleteSync(recursive: true);
  });

  Future<AppSettings> loadFrom(Map<String, Object?> json) async {
    File('${appData.path}/app_settings.json').writeAsStringSync(jsonEncode(json));
    final settings = AppSettings();
    await settings.load();
    return settings;
  }

  test('a settings file from 0.1.3 still loads, removed options and all', () async {
    final settings = await loadFrom({
      'themePreset': 'rusticPub',
      'showAdvancedBeerInfo': false,
      'showPurchaseDetails': false,
      'showDrinkHistory': false,
      'confirmDrinkAgain': true,
      'showFavoritesOnlyOnHome': true,
      'showHomeTips': false,
      'homeShelfColumns': 1,
      'heroSloganIndex': 4,
      'lastSeenAppVersion': '0.1.3',
      'customPurchaseLocations': ['Corner Store'],
    });

    expect(settings.showFavoritesOnlyOnHome, isTrue);
    expect(settings.showHomeTips, isFalse);
    expect(settings.homeShelfColumns, 1);
    expect(settings.customPurchaseLocations, ['Corner Store']);
    // Settings that did not exist yet get their defaults.
    expect(settings.shelfSortMode, BeerSortMode.newest);
  });

  test('the shelf sort is saved and loaded back', () async {
    final settings = AppSettings();
    await settings.setShelfSortMode(BeerSortMode.oldest);

    final reloaded = AppSettings();
    await reloaded.load();
    expect(reloaded.shelfSortMode, BeerSortMode.oldest);
  });

  test('a currency the app cannot draw falls back to the dollar', () async {
    final settings = await loadFrom({'currencySymbol': '₹'});
    expect(settings.currencySymbol, '\$');
  });

  test('date style, currency and serving unit are saved and loaded back', () async {
    final settings = AppSettings();
    await settings.setDateStyle(DateStyle.monthFirst);
    await settings.setCurrencySymbol('kr');
    await settings.setVolumeUnit(VolumeUnit.usFlOz);

    final reloaded = AppSettings();
    await reloaded.load();
    expect(reloaded.dateStyle, DateStyle.monthFirst);
    expect(reloaded.currencySymbol, 'kr');
    expect(reloaded.volumeUnit, VolumeUnit.usFlOz);
  });

  group('saved places', () {
    test('rename keeps the order and refuses empty or taken names', () async {
      final settings = AppSettings()..customPurchaseLocations = ['Corner Store', 'Hop Shop'];
      expect(await settings.renameCustomPurchaseLocation('Corner Store', '   '), isFalse);
      expect(await settings.renameCustomPurchaseLocation('Corner Store', 'hop shop'), isFalse);
      expect(await settings.renameCustomPurchaseLocation('Nowhere', 'Fine'), isFalse);
      expect(settings.customPurchaseLocations, ['Corner Store', 'Hop Shop']);

      expect(await settings.renameCustomPurchaseLocation('Corner Store', ' Corner Market '), isTrue);
      expect(settings.customPurchaseLocations, ['Corner Market', 'Hop Shop']);
      // Fixing only the letter case is fine.
      expect(await settings.renameCustomPurchaseLocation('Hop Shop', 'HOP shop'), isTrue);
      expect(settings.customPurchaseLocations, ['Corner Market', 'HOP shop']);
    });

    test('the Add beer default follows a rename and goes with a delete', () async {
      final settings = AppSettings()
        ..customPurchaseLocations = ['Corner Store']
        ..defaultPurchaseSelection = 'saved:Corner Store';
      await settings.renameCustomPurchaseLocation('Corner Store', 'Corner Market');
      expect(settings.defaultPurchaseSelection, 'saved:Corner Market');

      await settings.removeCustomPurchaseLocation('Corner Market');
      expect(settings.customPurchaseLocations, isEmpty);
      expect(settings.defaultPurchaseSelection, isNull);
    });

    test('a default pointing at a kind of place survives deleting a saved place', () async {
      final settings = AppSettings()
        ..customPurchaseLocations = ['Corner Store']
        ..defaultPurchaseSelection = 'type:pub';
      await settings.removeCustomPurchaseLocation('Corner Store');
      expect(settings.defaultPurchaseSelection, 'type:pub');
    });
  });

  test('new beer defaults are saved and loaded back; junk is ignored', () async {
    final settings = AppSettings();
    await settings.setDefaultProductFormat(ProductFormat.tallCan);
    await settings.setDefaultPurchaseSelection('type:brewery');
    final reloaded = AppSettings();
    await reloaded.load();
    expect(reloaded.defaultProductFormat, ProductFormat.tallCan);
    expect(reloaded.defaultPurchaseSelection, 'type:brewery');

    final junk = await loadFrom({'defaultProductFormat': 'keg', 'defaultPurchaseSelection': 'moon'});
    expect(junk.defaultProductFormat, ProductFormat.other);
    expect(junk.defaultPurchaseSelection, isNull);
  });

  test('an unknown stored sort falls back to the default', () async {
    final settings = await loadFrom({'shelfSortMode': 'shuffle'});
    expect(settings.shelfSortMode, BeerSortMode.newest);
  });

  for (final damaged in ['{"showHomeTi', '', '[1]', '{"showHomeTips":"yes"}']) {
    test('a damaged settings file ($damaged) leaves the defaults and still opens', () async {
      File('${appData.path}/app_settings.json').writeAsStringSync(damaged);
      final settings = AppSettings();
      await settings.load();
      expect(settings.showHomeTips, isTrue);
    });
  }

  test('quick changes save in order, leaving the last one on disk', () async {
    final settings = AppSettings();
    await Future.wait([for (var i = 0; i < 21; i++) settings.setShowHomeTips(i.isOdd)]);
    expect(settings.showHomeTips, isFalse);
    final reloaded = AppSettings();
    await reloaded.load();
    expect(reloaded.showHomeTips, isFalse);
    expect(File('${appData.path}/app_settings.json.tmp').existsSync(), isFalse);
  });
}
