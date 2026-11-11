import 'dart:io';

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const MethodChannel _pathProvider = MethodChannel('plugins.flutter.io/path_provider');

BeerEntry _beer(String id, String imagePath) {
  final day = DateTime(2026, 10, 1);
  return BeerEntry(
    id: id,
    title: 'Jam Stand',
    imagePath: imagePath,
    imageScale: 1,
    imageOffsetX: 0,
    imageOffsetY: 0,
    type: BeerType.sour,
    sweetnessRating: 6,
    bitternessRating: 2,
    bodyRating: 4,
    acidityRating: 8,
    overallRating: 7,
    brewery: 'Nickel Brook',
    style: 'Sour',
    abv: 5.5,
    ibu: 10,
    notes: '',
    flavorProfiles: const ['raspberry'],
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory sandbox;
  late Directory appData;

  setUp(() {
    sandbox = Directory.systemTemp.createTempSync('pintdex_delete_test');
    appData = Directory(p.join(sandbox.path, 'app'))..createSync();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_pathProvider, (call) async => appData.path);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_pathProvider, null);
    sandbox.deleteSync(recursive: true);
  });

  File photo(String dir, String name) => File(p.join(dir, name))
    ..createSync(recursive: true)
    ..writeAsBytesSync([1, 2, 3]);

  test('deleting a beer removes it, saves, and deletes the photo the app owns', () async {
    final owned = photo(p.join(appData.path, 'images'), 'a.jpg');
    final repository = BeerRepository(seedEntries: [_beer('a', owned.path), _beer('b', '')]);
    var notified = 0;
    repository.addListener(() => notified++);

    await repository.deleteBeer('a');

    expect(repository.entries.map((beer) => beer.id), ['b']);
    expect(notified, 1);
    expect(owned.existsSync(), isFalse);
    // Saved to disk, so it stays deleted after a restart.
    final reloaded = BeerRepository();
    await reloaded.load();
    expect(reloaded.entries.map((beer) => beer.id), ['b']);
  });

  test('a photo outside the app folder (e.g. the gallery) is never deleted', () async {
    final gallery = photo(p.join(sandbox.path, 'DCIM'), 'beer.jpg');
    final repository = BeerRepository(seedEntries: [_beer('a', gallery.path)]);

    await repository.deleteBeer('a');

    expect(repository.entries, isEmpty);
    expect(gallery.existsSync(), isTrue);
  });

  test('a photo another beer still uses is kept', () async {
    final shared = photo(p.join(appData.path, 'images'), 'shared.jpg');
    final repository = BeerRepository(seedEntries: [_beer('a', shared.path), _beer('b', shared.path)]);

    await repository.deleteBeer('a');

    expect(shared.existsSync(), isTrue);
  });

  test('erase all removes every beer and the app photo folder, and stays erased', () async {
    final owned = photo(p.join(appData.path, 'images'), 'a.jpg');
    final gallery = photo(p.join(sandbox.path, 'DCIM'), 'beer.jpg');
    final repository = BeerRepository(seedEntries: [_beer('a', owned.path), _beer('b', gallery.path)]);

    await repository.eraseAll();

    expect(repository.entries, isEmpty);
    expect(Directory(p.join(appData.path, 'images')).existsSync(), isFalse);
    expect(gallery.existsSync(), isTrue);
    final reloaded = BeerRepository();
    await reloaded.load();
    expect(reloaded.entries, isEmpty);
  });

  test('erase all also removes damaged beer files kept aside, and nothing else', () async {
    File(p.join(appData.path, 'beers.json')).writeAsStringSync('[{"id":"damaged');
    final repository = BeerRepository();
    await repository.load();
    final settings = File(p.join(appData.path, 'app_settings.json'))..writeAsStringSync('{}');
    final older = File(p.join(appData.path, 'beers.damaged-1.json'))..writeAsStringSync('[]');

    await repository.eraseAll();

    final left = appData.listSync().map((item) => p.basename(item.path)).toSet();
    expect(left.where((name) => name.startsWith('beers.damaged-')), isEmpty);
    expect(older.existsSync(), isFalse);
    expect(settings.existsSync(), isTrue);
  });

  test('a missing photo file or unknown id does not throw', () async {
    final repository = BeerRepository(seedEntries: [_beer('a', p.join(appData.path, 'images', 'gone.jpg'))]);

    await repository.deleteBeer('nope');
    expect(repository.entries, hasLength(1));
    await repository.deleteBeer('a');
    expect(repository.entries, isEmpty);
  });
}
