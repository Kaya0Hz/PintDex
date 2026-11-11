import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/utils/formatting.dart';

const _columns = [
  'Title', 'Type', 'Brewery', 'Style', 'ABV', 'IBU', 'Sweetness', 'Bitterness', 'Body', 'Acidity', 'Overall', 'Flavors', //
  'Notes', 'Bought at', 'Purchase date', 'Serving size', 'Price per unit', 'Total cost', 'Favorite', 'Times drunk', 'Last had', 'Drinks',
];

/// A spreadsheet of [beers], one row each, that Excel and Google Sheets open
/// as is: RFC 4180 quoting, CRLF rows, and a UTF-8 byte order mark so Excel
/// reads accents right. Dates read 2026-10-01 18:30, or the day alone when no
/// time was set; the Drinks column lists every drink, separated by "; ".
String beersToCsv(List<BeerEntry> beers) {
  final rows = [
    _columns,
    for (final beer in beers)
      [
        beer.title,
        beer.type.label,
        beer.brewery,
        beer.style,
        _number(beer.abv),
        _number(beer.ibu),
        '${beer.sweetnessRating}',
        '${beer.bitternessRating}',
        '${beer.bodyRating}',
        '${beer.acidityRating}',
        '${beer.overallRating}',
        beer.flavorProfiles.map(flavorProfileLabel).join('; '),
        beer.notes,
        _boughtAt(beer),
        _date(beer.purchaseDate),
        beer.productFormat.label,
        _money(beer.pricePerUnit),
        _money(beer.totalCost),
        beer.favorite ? 'Yes' : 'No',
        '${beer.timesDrunk}',
        _date(beer.lastDrank),
        beer.drinkHistory.map(_date).join('; '),
      ],
  ];
  return '﻿${rows.map((row) => row.map(_cell).join(',')).join('\r\n')}\r\n';
}

/// Spreadsheets read a cell starting with one of these as a formula, so a
/// note like "- crisp" would show as an error.
const _formulaStarts = {'=', '+', '-', '@', '\t', '\r'};

String _cell(String raw) {
  final value = raw.isNotEmpty && _formulaStarts.contains(raw[0]) ? "'$raw" : raw;
  if (value.contains(RegExp(r'[",\r\n]'))) {
    return '"${value.replaceAll('"', '""')}"';
  }
  return value;
}

String _number(double? value) {
  if (value == null) return '';
  return value == value.roundToDouble() ? value.toStringAsFixed(0) : '$value';
}

String _money(double? value) => value == null ? '' : value.toStringAsFixed(2);

String _boughtAt(BeerEntry beer) {
  final place = beer.purchaseLocation.trim();
  if (place.isNotEmpty) return place;
  return beer.purchaseLocationType == PurchaseLocationType.other ? '' : beer.purchaseLocationType.label;
}

String _two(int value) => value.toString().padLeft(2, '0');

String _date(DateTime? value) {
  if (value == null) return '';
  final day = '${value.year}-${_two(value.month)}-${_two(value.day)}';
  return hasTimeOfDay(value) ? '$day ${_two(value.hour)}:${_two(value.minute)}' : day;
}
