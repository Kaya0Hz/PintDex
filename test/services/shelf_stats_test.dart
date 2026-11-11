import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/shelf_stats.dart';
import 'package:flutter_test/flutter_test.dart';

BeerEntry _beer(String id, {int overall = 5, List<DateTime> drinks = const [], String brewery = '', double? price, double? total, String place = '', PurchaseLocationType placeType = PurchaseLocationType.other, bool favorite = false, List<String> flavors = const []}) {
  return BeerEntry(
    id: id,
    title: 'Beer $id',
    imagePath: '',
    imageScale: 1,
    imageOffsetX: 0,
    imageOffsetY: 0,
    type: BeerType.sour,
    sweetnessRating: 2,
    bitternessRating: 4,
    bodyRating: 6,
    acidityRating: 8,
    overallRating: overall,
    brewery: brewery,
    style: '',
    abv: null,
    ibu: null,
    notes: '',
    flavorProfiles: flavors,
    purchaseLocationType: placeType,
    purchaseLocation: place,
    purchaseDate: null,
    productFormat: ProductFormat.other,
    pricePerUnit: price,
    totalCost: total,
    favorite: favorite,
    drinkHistory: drinks,
    createdAt: DateTime(2026, 1, 1),
  );
}

void main() {
  test('the month chart crosses the new year: Feb last year to Jan this year', () {
    final stats = ShelfStats([
      _beer('a', drinks: [DateTime(2027, 1, 3), DateTime(2026, 12, 31, 23, 59), DateTime(2026, 2, 1), DateTime(2026, 1, 31)]),
    ], now: DateTime(2027, 1, 10));
    final months = stats.drinksByMonth;
    expect(months.first.month, DateTime(2026, 2));
    expect(months.last.month, DateTime(2027, 1));
    expect(months.last.drinks, 1);
    expect(months[10].drinks, 1); // Dec 2026
    expect(months.first.drinks, 1); // Feb 2026; Jan 2026 is off the chart
    expect(months.fold<int>(0, (sum, month) => sum + month.drinks), 3);
  });

  test('ties go to the better rated beer, then more drinks, then the title', () {
    final stats = ShelfStats([
      _beer('c', overall: 7, drinks: [DateTime(2026, 1, 1)]),
      _beer('a', overall: 7, drinks: [DateTime(2026, 1, 1)]),
      _beer('b', overall: 7, drinks: [DateTime(2026, 1, 1), DateTime(2026, 1, 2)]),
      _beer('d', overall: 9),
    ], now: DateTime(2026, 2, 1));
    expect(stats.ranked.map((beer) => beer.id), ['d', 'b', 'a', 'c']);
    expect(stats.mostDrunk!.beer.id, 'b');
    expect(stats.mostDrunk!.othersTied, 0);
  });

  test('no drinks at all: no most drunk and no last drink', () {
    final stats = ShelfStats([_beer('a')], now: DateTime(2026, 2, 1));
    expect(stats.mostDrunk, isNull);
    expect(stats.lastDrink, isNull);
  });

  test('spending: unit price times drinks, else the total; per drink only over priced drinks', () {
    final stats = ShelfStats([
      _beer('a', price: 3, drinks: [DateTime(2026, 1, 1), DateTime(2026, 1, 2)]),
      _beer('b', total: 12, drinks: [DateTime(2026, 1, 1)]),
      _beer('c', drinks: [DateTime(2026, 1, 1), DateTime(2026, 1, 2), DateTime(2026, 1, 3)]),
    ], now: DateTime(2026, 2, 1));
    expect(stats.totalSpent, 18);
    expect(stats.averagePerDrink, 6);
    expect(stats.priciest!.id, 'a');
    expect(ShelfStats([_beer('x')], now: DateTime(2026)).hasPrices, isFalse);
    expect(ShelfStats([_beer('x')], now: DateTime(2026)).averagePerDrink, isNull);
  });

  test('a typed total cost wins over price per unit times drinks', () {
    final beer = _beer('a', price: 2.5, total: 12.99, drinks: [DateTime(2026, 1, 1), DateTime(2026, 1, 2)]);
    expect(ShelfStats.spentOn(beer), 12.99);
    final stats = ShelfStats([beer], now: DateTime(2026, 2, 1));
    expect(stats.totalSpent, 12.99);
    expect(stats.averagePerDrink, closeTo(6.495, 0.001));
  });

  test('breweries and places match any letter case and keep the first spelling', () {
    final stats = ShelfStats([
      _beer('a', overall: 8, brewery: 'Hopline', place: 'Corner Store'),
      _beer('b', overall: 6, brewery: ' hopline ', place: 'corner store'),
      _beer('c', overall: 9, brewery: 'Wild Yard', placeType: PurchaseLocationType.pub),
      _beer('d'),
    ], now: DateTime(2026, 2, 1));
    expect(stats.breweryCount, 2);
    expect(stats.topBreweries.first, (name: 'Hopline', beers: 2, averageRating: 7.0));
    expect(stats.topPlaces, [(name: 'Corner Store', count: 2), (name: 'Pub', count: 1)]);
  });

  test('taste averages and top flavors (a flavor counts once per beer)', () {
    final stats = ShelfStats([
      _beer('a', flavors: const ['citrus', 'citrus', 'hop']),
      _beer('b', flavors: const ['citrus']),
    ], now: DateTime(2026, 2, 1));
    expect(stats.taste, (sweetness: 2.0, bitterness: 4.0, body: 6.0, acidity: 8.0));
    expect(stats.topFlavors, [(name: 'citrus', count: 2), (name: 'hop', count: 1)]);
  });

  test('top favorite is the best rated favorite', () {
    final stats = ShelfStats([
      _beer('a', overall: 6, favorite: true),
      _beer('b', overall: 9, favorite: true),
      _beer('c', overall: 10),
    ], now: DateTime(2026, 2, 1));
    expect(stats.topFavorite!.id, 'b');
  });
}
