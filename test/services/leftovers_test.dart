import 'dart:io';

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:cross_file/cross_file.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const MethodChannel _pathProvider = MethodChannel('plugins.flutter.io/path_provider');

BeerDraft _draft(XFile? image) => BeerDraft(
      title: 'Forest Sour',
      type: BeerType.sour,
      sweetnessRating: 5,
      bitternessRating: 1,
      bodyRating: 4,
      acidityRating: 9,
      overallRating: 7,
      imageScale: 1,
      imageOffsetX: 0,
      imageOffsetY: 0,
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
  late Directory files;
  late Directory cache;

  void useFolders(Directory support, Directory temporary) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _pathProvider,
      (call) async => call.method == 'getTemporaryDirectory' ? temporary.path : support.path,
    );
  }

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    sandbox = Directory.systemTemp.createTempSync('pintdex_leftovers_test');
    files = Directory(p.join(sandbox.path, 'files'))..createSync();
    cache = Directory(p.join(sandbox.path, 'cache'))..createSync();
    useFolders(files, cache);
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_pathProvider, null);
    sandbox.deleteSync(recursive: true);
  });

  /// What the Android pickers leave behind: files, and files in a folder.
  File leaveCopies() {
    File(p.join(cache.path, 'a1b2', 'pintdex-backup.json'))
      ..createSync(recursive: true)
      ..writeAsStringSync('{}');
    return File(p.join(cache.path, 'scaled_photo.jpg'))..writeAsBytesSync([1, 2, 3]);
  }

  test('erase all data leaves no photo, backup copy or draft behind', () async {
    final repository = BeerRepository();
    final photo = leaveCopies();
    await repository.upsertBeer(draft: _draft(XFile(photo.path)));
    await repository.saveEditorDraft({'text': 'secret'});
    File(p.join(files.path, 'editor-draft.json.tmp')).writeAsStringSync('{"text":"half a se');

    await repository.eraseAll();

    expect(cache.listSync(), isEmpty);
    expect(cache.existsSync(), isTrue);
    expect(files.listSync(recursive: true).map((item) => p.basename(item.path)), ['beers.json']);
    expect(File(p.join(files.path, 'beers.json')).readAsStringSync(), '[]');
  });

  test('clearing copies keeps the beer and its photo', () async {
    final repository = BeerRepository();
    await repository.upsertBeer(draft: _draft(XFile(leaveCopies().path)));

    await repository.clearPickedCopies();

    expect(cache.listSync(), isEmpty);
    expect(File(repository.entries.single.imagePath).readAsBytesSync(), [1, 2, 3]);
  });

  test('a computer’s shared temporary folder is never touched', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    final photo = leaveCopies();
    final repository = BeerRepository();
    await repository.clearPickedCopies();
    await repository.eraseAll();
    expect(photo.existsSync(), isTrue);
  });

  test('beers are safe even if the cache folder holds or is the data folder', () async {
    for (final temporary in [files, sandbox]) {
      useFolders(files, temporary);
      final repository = BeerRepository();
      await repository.upsertBeer(draft: _draft(null));
      await repository.clearPickedCopies();
      expect(File(p.join(files.path, 'beers.json')).existsSync(), isTrue);
    }
  });

  test('a draft is kept, read back and cleared', () async {
    final repository = BeerRepository();
    expect(await repository.readEditorDraft(), isNull);
    await repository.saveEditorDraft({'beerId': 'a'});
    expect(await BeerRepository().readEditorDraft(), {'beerId': 'a'});
    await repository.clearEditorDraft();
    expect(await repository.readEditorDraft(), isNull);
  });

  test('an unreadable draft is dropped, not shown on every start', () async {
    for (final contents in ['{"text":["a', '[]', '']) {
      final file = File(p.join(files.path, 'editor-draft.json'))..writeAsStringSync(contents);
      expect(await BeerRepository().readEditorDraft(), isNull, reason: contents);
      expect(file.existsSync(), isFalse, reason: contents);
    }
  });
}
