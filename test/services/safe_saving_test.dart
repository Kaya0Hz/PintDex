import 'dart:convert';
import 'dart:io';

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:cross_file/cross_file.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const MethodChannel _pathProvider = MethodChannel('plugins.flutter.io/path_provider');

BeerEntry _beer(String id, {String imagePath = ''}) {
  final day = DateTime(2026, 10, 1);
  return BeerEntry(
    id: id,
    title: 'Beer $id',
    imagePath: imagePath,
    imageScale: 1,
    imageOffsetX: 0,
    imageOffsetY: 0,
    type: BeerType.sour,
    sweetnessRating: 3,
    bitternessRating: 3,
    bodyRating: 3,
    acidityRating: 3,
    overallRating: 8,
    brewery: '',
    style: '',
    abv: null,
    ibu: null,
    notes: '',
    flavorProfiles: const [],
    purchaseLocationType: PurchaseLocationType.other,
    purchaseLocation: '',
    purchaseDate: null,
    productFormat: ProductFormat.can,
    pricePerUnit: null,
    totalCost: null,
    favorite: false,
    drinkHistory: [day],
    createdAt: day,
  );
}

BeerDraft _draft({XFile? image}) => BeerDraft(
      title: 'Saved',
      type: BeerType.sour,
      imageScale: 1,
      imageOffsetX: 0,
      imageOffsetY: 0,
      sweetnessRating: 1,
      bitternessRating: 1,
      bodyRating: 1,
      acidityRating: 1,
      overallRating: 1,
      brewery: '',
      style: '',
      abv: null,
      ibu: null,
      notes: '',
      flavorProfiles: const [],
      purchaseLocationType: PurchaseLocationType.other,
      purchaseLocation: '',
      purchaseDate: null,
      productFormat: ProductFormat.can,
      pricePerUnit: null,
      totalCost: null,
      image: image,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory sandbox;
  late Directory appData;
  late File beersFile;

  setUp(() {
    sandbox = Directory.systemTemp.createTempSync('pintdex_saving_test');
    appData = Directory(p.join(sandbox.path, 'app'))..createSync();
    beersFile = File(p.join(appData.path, 'beers.json'));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_pathProvider, (call) async => appData.path);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_pathProvider, null);
    sandbox.deleteSync(recursive: true);
  });

  List<File> damagedFiles() => appData.listSync().whereType<File>().where((f) => p.basename(f.path).startsWith('beers.damaged-')).toList();

  File sourcePhoto(String name, List<int> bytes) => File(p.join(sandbox.path, name))..writeAsBytesSync(bytes);

  final damaged = <String, List<int>>{
    'cut off mid-save': utf8.encode('[{"id":"a","title":"Be'),
    'cut off inside a letter': [0x5B, 0x22, 0xC3],
    'empty': const [],
    'the wrong shape': utf8.encode('{}'),
    'a beer missing its fields': utf8.encode('[{"id":1}]'),
  };

  damaged.forEach((name, bytes) {
    test('a beers file that is $name still opens, and the file is kept', () async {
      beersFile.writeAsBytesSync(bytes);
      final repository = BeerRepository();

      await repository.load();

      expect(repository.entries, isEmpty);
      expect(repository.takeDamagedFileNotice(), isTrue);
      expect(repository.takeDamagedFileNotice(), isFalse, reason: 'shown once');
      expect(damagedFiles().single.readAsBytesSync(), bytes);

      await repository.upsertBeer(draft: _draft());
      expect(damagedFiles().single.readAsBytesSync(), bytes, reason: 'later saves never overwrite it');
    });
  });

  test('a good file loads with no damage notice', () async {
    await BeerRepository(seedEntries: [_beer('a')]).recordDrink('a');
    final repository = BeerRepository();
    await repository.load();
    expect(repository.entries.single.timesDrunk, 2);
    expect(repository.takeDamagedFileNotice(), isFalse);
    expect(damagedFiles(), isEmpty);
  });

  test('saving leaves no temporary file behind', () async {
    await BeerRepository(seedEntries: [_beer('a')]).recordDrink('a');
    expect(File('${beersFile.path}.tmp').existsSync(), isFalse);
    expect(jsonDecode(beersFile.readAsStringSync()), hasLength(1));
  });

  test('a save that fails leaves the old file whole, undoes the change, and saving recovers', () async {
    final photo = sourcePhoto('new.png', [1, 2, 3]);
    final repository = BeerRepository(seedEntries: [_beer('a')]);
    await repository.recordDrink('a');
    final before = beersFile.readAsStringSync();

    // A folder where the temporary file goes makes the write fail.
    final blocker = Directory('${beersFile.path}.tmp')..createSync();
    await expectLater(repository.upsertBeer(draft: _draft(image: XFile(photo.path))), throwsA(isA<FileSystemException>()));

    expect(beersFile.readAsStringSync(), before);
    expect(repository.entries.map((b) => b.id), ['a']);
    expect(Directory(p.join(appData.path, 'images')).listSync(), isEmpty, reason: 'the unused photo copy is cleaned up');

    blocker.deleteSync();
    await repository.upsertBeer(draft: _draft());
    expect(jsonDecode(beersFile.readAsStringSync()), hasLength(2));
  });

  test('many quick saves all land, in order', () async {
    final repository = BeerRepository(seedEntries: [for (var i = 0; i < 40; i++) _beer('b$i')]);
    await Future.wait([for (var i = 0; i < 30; i++) repository.recordDrink('b${i % 3}')]);
    final list = jsonDecode(beersFile.readAsStringSync()) as List<dynamic>;
    final onDisk = list.fold<int>(0, (sum, beer) => sum + (beer['drinkHistory'] as List<dynamic>).length);
    expect(onDisk, 40 + 30);
  });

  test('replacing a photo deletes the old app copy', () async {
    final repository = BeerRepository();
    await repository.upsertBeer(draft: _draft(image: XFile(sourcePhoto('one.png', [1]).path)));
    final first = repository.entries.single;

    await repository.upsertBeer(existing: first, draft: _draft(image: XFile(sourcePhoto('two.png', [2]).path)));

    final images = Directory(p.join(appData.path, 'images')).listSync();
    expect(images.single.path, repository.entries.single.imagePath);
    expect(File(first.imagePath).existsSync(), isFalse);
    expect(File(repository.entries.single.imagePath).readAsBytesSync(), [2]);
  });

  test('editing without a new photo keeps the photo', () async {
    final repository = BeerRepository();
    await repository.upsertBeer(draft: _draft(image: XFile(sourcePhoto('one.png', [1]).path)));
    final first = repository.entries.single;
    await repository.upsertBeer(existing: first, draft: _draft());
    expect(repository.entries.single.imagePath, first.imagePath);
    expect(File(first.imagePath).existsSync(), isTrue);
  });
}
