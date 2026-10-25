import 'dart:convert';
import 'dart:io';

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
    expect(settings.shelfSortMode, BeerSortMode.best);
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

  test('an unknown stored sort falls back to the default', () async {
    final settings = await loadFrom({'shelfSortMode': 'shuffle'});
    expect(settings.shelfSortMode, BeerSortMode.best);
  });
}
