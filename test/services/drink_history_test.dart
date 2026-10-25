import 'dart:io';

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const MethodChannel _pathProvider = MethodChannel('plugins.flutter.io/path_provider');

BeerDraft _draft({List<DateTime>? drinkHistory, String purchaseLocation = ''}) => BeerDraft(
      title: 'Jam Stand',
      type: BeerType.sour,
      imageScale: 1,
      imageOffsetX: 0,
      imageOffsetY: 0,
      sweetnessRating: 6,
      bitternessRating: 2,
      bodyRating: 4,
      acidityRating: 8,
      overallRating: 7,
      brewery: '',
      style: '',
      abv: null,
      ibu: null,
      notes: '',
      flavorProfiles: const [],
      purchaseLocationType: PurchaseLocationType.values.first,
      purchaseLocation: purchaseLocation,
      purchaseDate: null,
      productFormat: ProductFormat.values.first,
      pricePerUnit: null,
      totalCost: null,
      drinkHistory: drinkHistory,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory appData;

  setUp(() {
    appData = Directory.systemTemp.createTempSync('pintdex_drinks_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_pathProvider, (call) async => appData.path);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_pathProvider, null);
    appData.deleteSync(recursive: true);
  });

  test('a new beer saves the drinks it was given, oldest first', () async {
    final repository = BeerRepository();
    await repository.upsertBeer(draft: _draft(drinkHistory: [DateTime(2025, 6, 1), DateTime(2024, 2, 3, 19, 30)]));

    final beer = repository.entries.single;
    expect(beer.drinkHistory, [DateTime(2024, 2, 3, 19, 30), DateTime(2025, 6, 1)]);
    expect(beer.lastDrank, DateTime(2025, 6, 1));
    expect(beer.timesDrunk, 2);
  });

  test('without drinks, a new beer starts with one now and an edit keeps them', () async {
    final repository = BeerRepository();
    final before = DateTime.now();
    await repository.upsertBeer(draft: _draft());
    final created = repository.entries.single;
    expect(created.drinkHistory.single.isBefore(before), isFalse);

    await repository.upsertBeer(existing: created, draft: _draft());
    expect(repository.entries.single.drinkHistory, created.drinkHistory);
  });

  test('an edit can replace the drinks', () async {
    final repository = BeerRepository();
    await repository.upsertBeer(draft: _draft(drinkHistory: [DateTime(2025, 6, 1)]));

    await repository.upsertBeer(existing: repository.entries.single, draft: _draft(drinkHistory: const []));

    expect(repository.entries.single.drinkHistory, isEmpty);
  });

  test('renaming a place renames it on matching beers, any letter case', () async {
    final repository = BeerRepository();
    for (final place in ['Corner Store', 'corner store ', 'Elsewhere']) {
      await repository.upsertBeer(draft: _draft(purchaseLocation: place));
    }
    var notified = 0;
    repository.addListener(() => notified++);

    await repository.renamePurchaseLocation('Corner Store', 'Corner Market');

    expect(repository.entries.map((beer) => beer.purchaseLocation).toList()..sort(), ['Corner Market', 'Corner Market', 'Elsewhere']);
    expect(notified, 1);

    await repository.renamePurchaseLocation('Nowhere', 'Somewhere');
    expect(notified, 1);
  });

  test('deleting one of two same-day drinks keeps the other', () async {
    final day = DateTime(2025, 6, 1);
    final repository = BeerRepository();
    await repository.upsertBeer(draft: _draft(drinkHistory: [day, day]));

    await repository.removeDrink(repository.entries.single.id, day);

    expect(repository.entries.single.drinkHistory, [day]);
  });
}
