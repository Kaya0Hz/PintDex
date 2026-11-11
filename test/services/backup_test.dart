import 'dart:convert';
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
    imageScale: 1.5,
    imageOffsetX: 0.25,
    imageOffsetY: -0.5,
    type: BeerType.sour,
    sweetnessRating: 3,
    bitternessRating: 4,
    bodyRating: 2,
    acidityRating: 5,
    overallRating: 8,
    brewery: 'Nickel Brook',
    style: 'Berliner Weisse',
    abv: 4.0,
    ibu: 8,
    notes: 'Tart raspberry',
    flavorProfiles: const ['cherry', 'tart'],
    purchaseLocationType: PurchaseLocationType.values.first,
    purchaseLocation: 'Corner Store',
    purchaseDate: day,
    productFormat: ProductFormat.values.first,
    pricePerUnit: 4.5,
    totalCost: 9,
    favorite: true,
    drinkHistory: [day, day.add(const Duration(days: 1))],
    createdAt: day,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory sandbox;
  late Directory appData;

  setUp(() {
    sandbox = Directory.systemTemp.createTempSync('pintdex_backup_test');
    appData = Directory(p.join(sandbox.path, 'app'))..createSync();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_pathProvider, (call) async => appData.path);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_pathProvider, null);
    sandbox.deleteSync(recursive: true);
  });

  String writeBackup(Object json) => (File(p.join(sandbox.path, 'backup.json'))..writeAsStringSync(jsonEncode(json))).path;

  test('a backup carries the photo, so a reinstall gets it back', () async {
    final photoBytes = List<int>.generate(4096, (i) => (i * 37) % 256);
    final original = File(p.join(sandbox.path, 'old-install', 'photo.png'))
      ..createSync(recursive: true)
      ..writeAsBytesSync(photoBytes);
    final beer = _beer('jam', original.path);
    final backupPath = p.join(sandbox.path, 'pintdex-backup.json');
    await BeerRepository(seedEntries: [beer]).exportBackup(backupPath);

    final json = jsonDecode(File(backupPath).readAsStringSync()) as Map<String, dynamic>;
    expect(json['version'], 2);
    expect((json['photos'] as Map)['jam']['extension'], '.png');

    // Uninstalling deletes the app's files, photo included.
    original.parent.deleteSync(recursive: true);

    final fresh = BeerRepository();
    expect(await fresh.importBackup(backupPath), 1);
    final restored = fresh.entries.single;
    expect(restored.imagePath, startsWith(p.join(appData.path, 'images')));
    expect(restored.imagePath, endsWith('.png'));
    expect(File(restored.imagePath).readAsBytesSync(), photoBytes);
    // Everything else comes back unchanged.
    expect(restored.copyWith(imagePath: beer.imagePath).toJson(), beer.toJson());
  });

  test('beers without a photo, or whose photo file is gone, still back up', () async {
    final backupPath = p.join(sandbox.path, 'b.json');
    await BeerRepository(seedEntries: [_beer('none', ''), _beer('gone', p.join(sandbox.path, 'missing.jpg'))]).exportBackup(backupPath);
    final json = jsonDecode(File(backupPath).readAsStringSync()) as Map<String, dynamic>;
    expect((json['beers'] as List), hasLength(2));
    expect(json['photos'], isEmpty);
  });

  test('older backups without photos import as before', () async {
    final v1 = writeBackup({'version': 1, 'beers': [_beer('a', '/old/path/a.jpg').toJson()]});
    final repository = BeerRepository();
    expect(await repository.importBackup(v1), 1);
    expect(repository.entries.single.imagePath, '/old/path/a.jpg');

    final bareList = writeBackup([_beer('b', '').toJson()]);
    expect(await repository.importBackup(bareList), 1);
    expect(repository.entries.single.id, 'b');
  });

  test('a crafted photo extension cannot escape the images folder', () async {
    final backup = writeBackup({
      'version': 2,
      'beers': [_beer('x', '').toJson()],
      'photos': {
        'x': {'extension': '/../../../escaped.sh', 'data': base64Encode([1, 2, 3])},
      },
    });
    final repository = BeerRepository();
    await repository.importBackup(backup);
    final path = repository.entries.single.imagePath;
    expect(p.dirname(path), p.join(appData.path, 'images'));
    expect(p.extension(path), '.jpg');
    expect(File(path).readAsBytesSync(), [1, 2, 3]);
    expect(File(p.join(sandbox.path, 'escaped.sh')).existsSync(), isFalse);
  });

  test('a damaged photo is skipped but the beer still imports', () async {
    final backup = writeBackup({
      'version': 2,
      'beers': [_beer('y', '/old/y.jpg').toJson()],
      'photos': {
        'y': {'extension': '.jpg', 'data': 'not base64 at all!!'},
      },
    });
    final repository = BeerRepository();
    expect(await repository.importBackup(backup), 1);
    expect(repository.entries.single.imagePath, '/old/y.jpg');
  });

  test('restored photos never overwrite each other', () async {
    final backup = writeBackup({
      'version': 2,
      'beers': [for (final id in ['a', 'b', 'c', 'd']) _beer(id, '').toJson()],
      'photos': {
        for (final (i, id) in ['a', 'b', 'c', 'd'].indexed) id: {'extension': '.jpg', 'data': base64Encode([i])},
      },
    });
    final repository = BeerRepository();
    await repository.importBackup(backup);
    final paths = repository.entries.map((b) => b.imagePath).toSet();
    expect(paths, hasLength(4));
    for (final beer in repository.entries) {
      expect(File(beer.imagePath).readAsBytesSync(), [['a', 'b', 'c', 'd'].indexOf(beer.id)]);
    }
  });

  group('a file that is not a backup changes nothing', () {
    final notBackups = <String, String>{
      'an empty object': '{}',
      'a settings file': '{"showHomeTips":true,"currencySymbol":"\$"}',
      'an empty list': '[]',
      'a string': '"hello"',
      'a number': '42',
      'text that is not JSON': 'not json',
      'a backup with no beers': '{"version":2,"beers":[]}',
      'a list of the wrong things': '[1,2]',
      'a beer missing its fields': '{"beers":[{"id":"x"}]}',
      'a value JSON cannot save': jsonEncode({'beers': [_beer('x', '').toJson()]}).replaceFirst('"abv":4.0', '"abv":1e999'),
    };
    notBackups.forEach((name, content) {
      test(name, () async {
        expect(content, isNot(contains('"abv":4.0')));
        final repository = BeerRepository(seedEntries: [_beer('keep', '')]);
        await repository.recordDrink('keep');
        final saved = File(p.join(appData.path, 'beers.json')).readAsStringSync();
        final file = File(p.join(sandbox.path, 'wrong.json'))..writeAsStringSync(content);

        await expectLater(repository.importBackup(file.path), throwsA(isA<BackupFormatException>()));

        expect(repository.entries.single.id, 'keep');
        expect(File(p.join(appData.path, 'beers.json')).readAsStringSync(), saved);
      });
    });
  });

  test('importing again replaces the app photo copies instead of piling up', () async {
    final original = File(p.join(sandbox.path, 'gallery', 'photo.png'))
      ..createSync(recursive: true)
      ..writeAsBytesSync([9, 9, 9]);
    final repository = BeerRepository(seedEntries: [_beer('jam', original.path)]);
    final backup = p.join(sandbox.path, 'backup.json');
    await repository.exportBackup(backup);

    for (var i = 0; i < 3; i++) {
      await repository.importBackup(backup);
    }

    final images = Directory(p.join(appData.path, 'images')).listSync();
    expect(images, hasLength(1));
    expect(repository.entries.single.imagePath, images.single.path);
    expect(File(repository.entries.single.imagePath).readAsBytesSync(), [9, 9, 9]);
    expect(original.existsSync(), isTrue, reason: 'a photo outside the app is never deleted');
  });
}
