enum BeerType {
  all,
  sour,
  ale,
  stout,
  lager,
  ipa,
  porter,
  wheat,
  pilsner,
  amber,
  other,
}

extension BeerTypeLabel on BeerType {
  String get label => switch (this) {
        BeerType.all => 'All types',
        BeerType.sour => 'Sour',
        BeerType.ale => 'Ale',
        BeerType.stout => 'Stout',
        BeerType.lager => 'Lager',
        BeerType.ipa => 'IPA',
        BeerType.porter => 'Porter',
        BeerType.wheat => 'Wheat',
        BeerType.pilsner => 'Pilsner',
        BeerType.amber => 'Amber',
        BeerType.other => 'Other',
      };

  String get storageKey => name;

  static BeerType fromJsonValue(Object? value) {
    if (value is String) {
      for (final entry in BeerType.values) {
        if (entry.name == value) {
          return entry;
        }
      }
    }
    return BeerType.ale;
  }
}

const int beerRatingMax = 10;

/// Longest tasting note the editor accepts and the card back shows in full.
const int beerNotesMaxLength = 70;

/// Longest beer name the editor accepts: the card shrinks a name to fit its
/// banner on one line, and longer ones get too small to read on the shelf.
const int beerTitleMaxLength = 40;

const String _legacyFlavorKey = 'flavorRating';
const String _legacySournessKey = 'sournessRating';
const String _legacyMaltinessKey = 'maltinessRating';
const String _legacyHoppinessKey = 'hoppinessRating';

const String _breweryKey = 'brewery';
const String _styleKey = 'style';
const String _abvKey = 'abv';
const String _ibuKey = 'ibu';
const String _notesKey = 'notes';
const String _flavorProfilesKey = 'flavorProfiles';
const String _purchaseLocationTypeKey = 'purchaseLocationType';
const String _purchaseLocationKey = 'purchaseLocation';
const String _legacyPurchasedFromKey = 'purchasedFrom';
const String _purchaseDateKey = 'purchaseDate';
const String _productFormatKey = 'productFormat';
const String _pricePerUnitKey = 'pricePerUnit';
const String _totalCostKey = 'totalCost';
const String _favoriteKey = 'favorite';
const String _drinkHistoryKey = 'drinkHistory';
const String _imageScaleKey = 'imageScale';
const String _imageOffsetXKey = 'imageOffsetX';
const String _imageOffsetYKey = 'imageOffsetY';

enum PurchaseLocationType {
  bottleShop,
  brewery,
  pub,
  bar,
  other,
}

enum ProductFormat {
  can,
  bottle,
  tallCan,
  glass,
  pint,
  draft,
  other,
}

extension ProductFormatLabel on ProductFormat {
  String get label => switch (this) {
        ProductFormat.can => 'Can',
        ProductFormat.bottle => 'Bottle',
        ProductFormat.tallCan => 'Tall can',
        ProductFormat.glass => 'Glass',
        ProductFormat.pint => 'Pint',
        ProductFormat.draft => 'Draft',
        ProductFormat.other => 'Other',
      };

  String get storageKey => name;

  static ProductFormat fromJsonValue(Object? value) {
    if (value is String) {
      for (final entry in ProductFormat.values) {
        if (entry.name == value) {
          return entry;
        }
      }
    }
    return ProductFormat.other;
  }
}

extension PurchaseLocationTypeLabel on PurchaseLocationType {
  String get label => switch (this) {
        PurchaseLocationType.bottleShop => 'Bottle shop',
        PurchaseLocationType.brewery => 'Brewery',
        PurchaseLocationType.pub => 'Pub',
        PurchaseLocationType.bar => 'Bar',
        PurchaseLocationType.other => 'Custom',
      };

  String get storageKey => name;

  static PurchaseLocationType fromJsonValue(Object? value) {
    if (value is String) {
      for (final entry in PurchaseLocationType.values) {
        if (entry.name == value) {
          return entry;
        }
      }
    }
    return PurchaseLocationType.other;
  }
}

/// The flavors a beer can have, in the groups the flavor picker shows them in.
/// A key names its icon file and is what beers are saved with, so never rename one.
const List<({String label, List<String> flavors})> flavorGroups = [
  (
    label: 'Fruit',
    flavors: [
      'apple',
      'banana',
      'berry',
      'cherry',
      'citrus',
      'dark_fruit',
      'fruity',
      'grapefruit',
      'lime',
      'mango',
      'passion_fruit',
      'pear',
      'stone_fruit',
      'tart',
      'tropical',
      'vinous',
      'watermelon',
    ],
  ),
  (
    label: 'Sweet',
    flavors: [
      'bubblegum',
      'caramel',
      'chocolate',
      'creamy',
      'honey',
      'licorice',
      'maple',
      'marshmallow',
      'vanilla',
    ],
  ),
  (
    label: 'Malt & roast',
    flavors: [
      'biscuit',
      'bready',
      'coffee',
      'corn',
      'oat',
      'roasty',
      'wheat',
    ],
  ),
  (
    label: 'Nuts & wood',
    flavors: [
      'bourbon',
      'coconut',
      'nutty',
      'oak',
      'peanut',
      'pine',
      'smokey',
    ],
  ),
  (
    label: 'Spice',
    flavors: [
      'cinnamon',
      'clove',
      'coriander',
      'ginger',
      'nutmeg',
      'pepper',
      'pumpkin',
      'salt',
      'spicy',
    ],
  ),
  (
    label: 'Plants & funk',
    flavors: [
      'cucumber',
      'earthy',
      'floral',
      'funky',
      'herbal',
      'hibiscus',
      'hop',
      'juniper',
    ],
  ),
];

final List<String> availableFlavorProfiles = [for (final group in flavorGroups) ...group.flavors];

/// 'stone_fruit' reads as "Stone fruit".
String flavorProfileLabel(String key) => key.isEmpty ? key : key[0].toUpperCase() + key.substring(1).replaceAll('_', ' ');

class BeerEntry {
  const BeerEntry({
    required this.id,
    required this.title,
    required this.imagePath,
    required this.imageScale,
    required this.imageOffsetX,
    required this.imageOffsetY,
    required this.type,
    required this.sweetnessRating,
    required this.bitternessRating,
    required this.bodyRating,
    required this.acidityRating,
    required this.overallRating,
    required this.brewery,
    required this.style,
    required this.abv,
    required this.ibu,
    required this.notes,
    required this.flavorProfiles,
    required this.purchaseLocationType,
    required this.purchaseLocation,
    required this.purchaseDate,
    required this.productFormat,
    required this.pricePerUnit,
    required this.totalCost,
    required this.favorite,
    required this.drinkHistory,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String imagePath;
  final double imageScale;
  final double imageOffsetX;
  final double imageOffsetY;
  final BeerType type;
  final int sweetnessRating;
  final int bitternessRating;
  final int bodyRating;
  final int acidityRating;
  final int overallRating;
  final String brewery;
  final String style;
  final double? abv;
  final double? ibu;
  final String notes;
  final List<String> flavorProfiles;
  final PurchaseLocationType purchaseLocationType;
  final String purchaseLocation;
  final DateTime? purchaseDate;
  final ProductFormat productFormat;
  final double? pricePerUnit;
  final double? totalCost;
  final bool favorite;
  final List<DateTime> drinkHistory;
  final DateTime createdAt;

  BeerEntry copyWith({
    String? title,
    String? imagePath,
    double? imageScale,
    double? imageOffsetX,
    double? imageOffsetY,
    BeerType? type,
    int? sweetnessRating,
    int? bitternessRating,
    int? bodyRating,
    int? acidityRating,
    int? overallRating,
    String? brewery,
    String? style,
    double? abv,
    double? ibu,
    String? notes,
    List<String>? flavorProfiles,
    PurchaseLocationType? purchaseLocationType,
    String? purchaseLocation,
    DateTime? purchaseDate,
    ProductFormat? productFormat,
    double? pricePerUnit,
    double? totalCost,
    bool? favorite,
    List<DateTime>? drinkHistory,
  }) {
    return BeerEntry(
      id: id,
      title: title ?? this.title,
      imagePath: imagePath ?? this.imagePath,
      imageScale: imageScale ?? this.imageScale,
      imageOffsetX: imageOffsetX ?? this.imageOffsetX,
      imageOffsetY: imageOffsetY ?? this.imageOffsetY,
      type: type ?? this.type,
      sweetnessRating: sweetnessRating ?? this.sweetnessRating,
      bitternessRating: bitternessRating ?? this.bitternessRating,
      bodyRating: bodyRating ?? this.bodyRating,
      acidityRating: acidityRating ?? this.acidityRating,
      overallRating: overallRating ?? this.overallRating,
      brewery: brewery ?? this.brewery,
      style: style ?? this.style,
      abv: abv ?? this.abv,
      ibu: ibu ?? this.ibu,
      notes: notes ?? this.notes,
      flavorProfiles: flavorProfiles ?? this.flavorProfiles,
      purchaseLocationType: purchaseLocationType ?? this.purchaseLocationType,
      purchaseLocation: purchaseLocation ?? this.purchaseLocation,
      purchaseDate: purchaseDate ?? this.purchaseDate,
      productFormat: productFormat ?? this.productFormat,
      pricePerUnit: pricePerUnit ?? this.pricePerUnit,
      totalCost: totalCost ?? this.totalCost,
      favorite: favorite ?? this.favorite,
      drinkHistory: drinkHistory ?? this.drinkHistory,
      createdAt: createdAt,
    );
  }

  int get timesDrunk => drinkHistory.length;

  DateTime? get lastDrank => drinkHistory.isEmpty ? null : drinkHistory.last;

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'imagePath': imagePath,
        _imageScaleKey: imageScale,
        _imageOffsetXKey: imageOffsetX,
        _imageOffsetYKey: imageOffsetY,
        'type': type.storageKey,
        'sweetnessRating': sweetnessRating,
        'bitternessRating': bitternessRating,
        'bodyRating': bodyRating,
        'acidityRating': acidityRating,
        'overallRating': overallRating,
        _breweryKey: brewery,
        _styleKey: style,
        _abvKey: abv,
        _ibuKey: ibu,
        _notesKey: notes,
        _flavorProfilesKey: flavorProfiles,
        _purchaseLocationTypeKey: purchaseLocationType.storageKey,
        _purchaseLocationKey: purchaseLocation,
        _legacyPurchasedFromKey: purchaseLocation,
        _purchaseDateKey: purchaseDate?.toIso8601String(),
        _productFormatKey: productFormat.storageKey,
        _pricePerUnitKey: pricePerUnit,
        _totalCostKey: totalCost,
        _favoriteKey: favorite,
        _drinkHistoryKey: drinkHistory.map((item) => item.toIso8601String()).toList(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory BeerEntry.fromJson(Map<String, dynamic> json) {
    return BeerEntry(
      id: json['id'] as String,
      title: json['title'] as String,
      imagePath: json['imagePath'] as String,
      imageScale: _toNullableDouble(json[_imageScaleKey]) ?? 1.0,
      imageOffsetX: _toNullableDouble(json[_imageOffsetXKey]) ?? 0.0,
      imageOffsetY: _toNullableDouble(json[_imageOffsetYKey]) ?? 0.0,
      type: BeerTypeLabel.fromJsonValue(json['type']),
      sweetnessRating: _toRating(json['sweetnessRating'] ?? json[_legacyFlavorKey]),
      bitternessRating: _toRating(json['bitternessRating'] ?? json[_legacyHoppinessKey] ?? json[_legacyFlavorKey]),
      bodyRating: _toRating(json['bodyRating'] ?? json[_legacyMaltinessKey] ?? json[_legacyFlavorKey]),
      acidityRating: _toRating(json['acidityRating'] ?? json[_legacySournessKey]),
      overallRating: _toRating(json['overallRating']),
      brewery: (json[_breweryKey] as String?) ?? '',
      style: (json[_styleKey] as String?) ?? '',
      abv: _toNullableDouble(json[_abvKey]),
      ibu: _toNullableDouble(json[_ibuKey]),
      notes: (json[_notesKey] as String?) ?? '',
      flavorProfiles: _toFlavorProfiles(json[_flavorProfilesKey]),
      purchaseLocationType: PurchaseLocationTypeLabel.fromJsonValue(json[_purchaseLocationTypeKey]),
      purchaseLocation: (json[_purchaseLocationKey] as String?) ?? (json[_legacyPurchasedFromKey] as String?) ?? '',
      purchaseDate: _toNullableDateTime(json[_purchaseDateKey]),
      productFormat: ProductFormatLabel.fromJsonValue(json[_productFormatKey]),
      pricePerUnit: _toNullableDouble(json[_pricePerUnitKey]),
      totalCost: _toNullableDouble(json[_totalCostKey]),
      favorite: json[_favoriteKey] as bool? ?? false,
      drinkHistory: _toDrinkHistory(json[_drinkHistoryKey]),
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }

  static int _toRating(Object? value) {
    final raw = value is num ? value.toInt() : 0;
    return raw.clamp(1, beerRatingMax);
  }

  static double? _toNullableDouble(Object? value) {
    if (value is num) {
      return value.toDouble();
    }
    if (value is String && value.trim().isNotEmpty) {
      return double.tryParse(value);
    }
    return null;
  }

  static DateTime? _toNullableDateTime(Object? value) {
    if (value is String && value.trim().isNotEmpty) {
      return DateTime.tryParse(value);
    }
    return null;
  }

  static List<DateTime> _toDrinkHistory(Object? value) {
    if (value is List) {
      return value
          .map((item) => item is String ? DateTime.tryParse(item) : null)
          .whereType<DateTime>()
          .toList()
        ..sort();
    }
    return const [];
  }

  static List<String> _toFlavorProfiles(Object? value) {
    if (value is List) {
      return value
          .whereType<String>()
          .map((item) => item.trim().toLowerCase())
          .where((item) => availableFlavorProfiles.contains(item))
          .toSet()
          .toList();
    }
    return const [];
  }
}
