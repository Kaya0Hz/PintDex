import 'package:beer_tracker/models/beer_entry.dart';

/// Everything the Stats page shows, worked out once from the beers. Ties are
/// broken the same way everywhere: higher rating, then more drinks, then
/// title, so the page never picks at random.
class ShelfStats {
  ShelfStats(List<BeerEntry> beers, {required DateTime now}) : beers = List.unmodifiable(beers) {
    _ranked = [...beers]..sort(_byRatingThenDrinks);
    _now = now;
  }

  final List<BeerEntry> beers;
  late final List<BeerEntry> _ranked;
  late final DateTime _now;

  static int _byRatingThenDrinks(BeerEntry a, BeerEntry b) {
    final rating = b.overallRating.compareTo(a.overallRating);
    if (rating != 0) return rating;
    final drinks = b.timesDrunk.compareTo(a.timesDrunk);
    if (drinks != 0) return drinks;
    return a.title.toLowerCase().compareTo(b.title.toLowerCase());
  }

  int get totalDrinks => beers.fold(0, (sum, beer) => sum + beer.timesDrunk);

  int get favorites => beers.where((beer) => beer.favorite).length;

  /// Overall rating out of 10, or 0 with no beers.
  double get averageRating => beers.isEmpty ? 0 : beers.fold<int>(0, (sum, beer) => sum + beer.overallRating) / beers.length;

  /// Low (1-3), Mid (4-6), Good (7-8), Great (9-10).
  List<int> get ratingBuckets {
    final buckets = List<int>.filled(4, 0);
    for (final beer in beers) {
      final value = beer.overallRating;
      buckets[value <= 3 ? 0 : value <= 6 ? 1 : value <= 8 ? 2 : 3] += 1;
    }
    return buckets;
  }

  int get breweryCount => beers.map((beer) => beer.brewery.trim().toLowerCase()).where((name) => name.isNotEmpty).toSet().length;

  /// Best rated first; the whole list for "Show all".
  List<BeerEntry> get ranked => _ranked;

  /// The most drunk beer and how many others have as many drinks.
  ({BeerEntry beer, int othersTied})? get mostDrunk {
    if (beers.isEmpty) return null;
    final most = beers.map((beer) => beer.timesDrunk).reduce((a, b) => a > b ? a : b);
    if (most == 0) return null;
    final tied = _ranked.where((beer) => beer.timesDrunk == most).toList();
    return (beer: tied.first, othersTied: tied.length - 1);
  }

  /// The beer with the latest drink, and when.
  ({BeerEntry beer, DateTime when})? get lastDrink {
    ({BeerEntry beer, DateTime when})? latest;
    for (final beer in beers) {
      final when = beer.lastDrank;
      if (when != null && (latest == null || when.isAfter(latest.when))) {
        latest = (beer: beer, when: when);
      }
    }
    return latest;
  }

  /// The best rated favorite.
  BeerEntry? get topFavorite {
    for (final beer in _ranked) {
      if (beer.favorite) return beer;
    }
    return null;
  }

  /// Drinks in each of the last 12 calendar months, oldest first; the last
  /// one is this month.
  List<({DateTime month, int drinks})> get drinksByMonth {
    final months = [for (var i = 11; i >= 0; i--) DateTime(_now.year, _now.month - i)];
    final counts = List<int>.filled(12, 0);
    for (final beer in beers) {
      for (final drink in beer.drinkHistory) {
        final index = months.indexWhere((month) => month.year == drink.year && month.month == drink.month);
        if (index != -1) counts[index] += 1;
      }
    }
    return [for (var i = 0; i < 12; i++) (month: months[i], drinks: counts[i])];
  }

  /// What a beer cost in all: the total cost when one was entered, otherwise
  /// the price per unit for each drink (as the card back shows it).
  static double? spentOn(BeerEntry beer) {
    final total = beer.totalCost;
    if (total != null) return total;
    final single = beer.pricePerUnit;
    return single == null ? null : single * beer.timesDrunk;
  }

  double get totalSpent => beers.fold(0.0, (sum, beer) => sum + (spentOn(beer) ?? 0));

  /// Total spent over the drinks of beers with a price, or null when no beer
  /// has one.
  double? get averagePerDrink {
    var spent = 0.0;
    var drinks = 0;
    for (final beer in beers) {
      final cost = spentOn(beer);
      if (cost != null && beer.timesDrunk > 0) {
        spent += cost;
        drinks += beer.timesDrunk;
      }
    }
    return drinks == 0 ? null : spent / drinks;
  }

  /// The beer with the highest price per unit.
  BeerEntry? get priciest {
    BeerEntry? best;
    for (final beer in beers) {
      final price = beer.pricePerUnit;
      if (price != null && (best == null || price > best.pricePerUnit!)) best = beer;
    }
    return best;
  }

  bool get hasPrices => beers.any((beer) => spentOn(beer) != null);

  double _average(int Function(BeerEntry beer) rating) => beers.isEmpty ? 0 : beers.fold<int>(0, (sum, beer) => sum + rating(beer)) / beers.length;

  /// Average sweetness, bitterness, body and acidity, each out of 10.
  ({double sweetness, double bitterness, double body, double acidity}) get taste => (
        sweetness: _average((beer) => beer.sweetnessRating),
        bitterness: _average((beer) => beer.bitternessRating),
        body: _average((beer) => beer.bodyRating),
        acidity: _average((beer) => beer.acidityRating),
      );

  /// Up to [limit] of [names] with how often each appears, most first, then
  /// by name.
  static List<({String name, int count})> _top(Iterable<String> names, int limit) {
    final counts = <String, int>{};
    for (final name in names) {
      counts[name] = (counts[name] ?? 0) + 1;
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount != 0 ? byCount : a.key.toLowerCase().compareTo(b.key.toLowerCase());
      });
    return [for (final entry in sorted.take(limit)) (name: entry.key, count: entry.value)];
  }

  /// The five flavors picked most often (as stored keys).
  List<({String name, int count})> get topFlavors => _top(beers.expand((beer) => beer.flavorProfiles.toSet()), 5);

  /// Every type on the shelf with its number of beers, most first.
  List<({BeerType type, int count})> get types {
    final counts = <BeerType, int>{};
    for (final beer in beers) {
      counts[beer.type] = (counts[beer.type] ?? 0) + 1;
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount != 0 ? byCount : a.key.label.compareTo(b.key.label);
      });
    return [for (final entry in sorted) (type: entry.key, count: entry.value)];
  }

  /// Up to five breweries by number of beers, with their average rating.
  /// Names match regardless of letter case; the first spelling is shown.
  List<({String name, int beers, double averageRating})> get topBreweries {
    final groups = <String, List<BeerEntry>>{};
    final spelling = <String, String>{};
    for (final beer in beers) {
      final name = beer.brewery.trim();
      if (name.isEmpty) continue;
      final key = name.toLowerCase();
      spelling.putIfAbsent(key, () => name);
      (groups[key] ??= []).add(beer);
    }
    final rows = [
      for (final entry in groups.entries)
        (
          name: spelling[entry.key]!,
          beers: entry.value.length,
          averageRating: entry.value.fold<int>(0, (sum, beer) => sum + beer.overallRating) / entry.value.length,
        ),
    ]..sort((a, b) {
        final byBeers = b.beers.compareTo(a.beers);
        if (byBeers != 0) return byBeers;
        final byRating = b.averageRating.compareTo(a.averageRating);
        return byRating != 0 ? byRating : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return rows.take(5).toList();
  }

  /// Up to five places beers were bought at: the typed or saved place, else
  /// the kind of place (Pub, Brewery...). Beers without either are left out.
  List<({String name, int count})> get topPlaces {
    final spelling = <String, String>{};
    final keys = <String>[];
    for (final beer in beers) {
      final typed = beer.purchaseLocation.trim();
      final name = typed.isNotEmpty
          ? typed
          : beer.purchaseLocationType == PurchaseLocationType.other
              ? ''
              : beer.purchaseLocationType.label;
      if (name.isEmpty) continue;
      final key = name.toLowerCase();
      spelling.putIfAbsent(key, () => name);
      keys.add(key);
    }
    return [for (final row in _top(keys, 5)) (name: spelling[row.name]!, count: row.count)];
  }
}
