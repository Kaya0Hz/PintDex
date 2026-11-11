import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/backup_export.dart';
import 'package:beer_tracker/services/csv_export.dart';
import 'package:flutter_test/flutter_test.dart';

BeerEntry _beer(String id, {DateTime? createdAt, String title = 'Jam Stand', String notes = '', String place = '', PurchaseLocationType placeType = PurchaseLocationType.other, List<DateTime>? drinks, DateTime? purchaseDate}) {
  final day = createdAt ?? DateTime(2026, 9, 1);
  return BeerEntry(
    id: id,
    title: title,
    imagePath: '',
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
    notes: notes,
    flavorProfiles: const ['citrus', 'hop'],
    purchaseLocationType: placeType,
    purchaseLocation: place,
    purchaseDate: purchaseDate,
    productFormat: ProductFormat.tallCan,
    pricePerUnit: 4.5,
    totalCost: null,
    favorite: true,
    drinkHistory: drinks ?? [day],
    createdAt: day,
  );
}

void main() {
  group('backup reminder', () {
    final now = DateTime(2026, 10, 25, 12);
    List<BeerEntry> beers(int count, {DateTime? createdAt}) => [for (var i = 0; i < count; i++) _beer('b$i', createdAt: createdAt)];

    test('needs five beers', () {
      expect(shouldRemindToBackUp(beers: beers(4), settings: AppSettings(), now: now), isFalse);
      expect(shouldRemindToBackUp(beers: beers(5), settings: AppSettings(), now: now), isTrue);
    });

    test('is quiet when switched off or snoozed', () {
      expect(shouldRemindToBackUp(beers: beers(9), settings: AppSettings()..backupReminder = false, now: now), isFalse);
      final snoozed = AppSettings()..backupReminderSnoozedUntil = now.add(const Duration(days: 1));
      expect(shouldRemindToBackUp(beers: beers(9), settings: snoozed, now: now), isFalse);
      final expired = AppSettings()..backupReminderSnoozedUntil = now.subtract(const Duration(minutes: 1));
      expect(shouldRemindToBackUp(beers: beers(9), settings: expired, now: now), isTrue);
    });

    test('after a backup: five new beers, or thirty days', () {
      final lastBackup = DateTime(2026, 10, 20);
      final settings = AppSettings()..lastBackupAt = lastBackup;
      final old = beers(6, createdAt: DateTime(2026, 9, 1));
      expect(shouldRemindToBackUp(beers: old, settings: settings, now: now), isFalse);

      final fourNew = [...old, for (var i = 0; i < 4; i++) _beer('n$i', createdAt: DateTime(2026, 10, 21))];
      expect(shouldRemindToBackUp(beers: fourNew, settings: settings, now: now), isFalse);
      final fiveNew = [...fourNew, _beer('n5', createdAt: DateTime(2026, 10, 22))];
      expect(shouldRemindToBackUp(beers: fiveNew, settings: settings, now: now), isTrue);

      expect(shouldRemindToBackUp(beers: old, settings: settings, now: lastBackup.add(const Duration(days: 30))), isFalse);
      expect(shouldRemindToBackUp(beers: old, settings: settings, now: lastBackup.add(const Duration(days: 31))), isTrue);
    });
  });

  test('last backup reads in calendar days', () {
    final now = DateTime(2026, 10, 25, 9);
    expect(lastBackupText(null, now), 'Last backup: never');
    expect(lastBackupText(DateTime(2026, 10, 25, 0, 5), now), 'Last backup: today');
    expect(lastBackupText(DateTime(2026, 10, 24, 23, 50), now), 'Last backup: yesterday');
    expect(lastBackupText(DateTime(2026, 10, 13), now), 'Last backup: 12 days ago');
    // Across a spring clock change, where one local day is 23 hours long.
    expect(lastBackupText(DateTime(2026, 3, 8, 1), DateTime(2026, 3, 9, 12)), 'Last backup: yesterday');
    expect(lastBackupText(DateTime(2026, 3, 1), DateTime(2026, 3, 11)), 'Last backup: 10 days ago');
  });

  test('file names are dated', () {
    expect(backupFileName(DateTime(2026, 3, 7)), 'pintdex-backup-2026-03-07.json');
    expect(csvFileName(DateTime(2026, 3, 7)), 'pintdex-beers-2026-03-07.csv');
  });

  group('CSV', () {
    List<String> lines(String csv) => csv.substring(1).split('\r\n');

    test('starts with a byte order mark and a header row, rows end in CRLF', () {
      final csv = beersToCsv([_beer('a')]);
      expect(csv.codeUnitAt(0), 0xFEFF);
      expect(csv.endsWith('\r\n'), isTrue);
      expect(lines(csv).first, startsWith('Title,Type,Brewery,Style,ABV,IBU,Sweetness,Bitterness,Body,Acidity,Overall,Flavors,Notes,Bought at'));
      expect(lines(csv).first, endsWith('Favorite,Times drunk,Last had,Drinks'));
    });

    test('a row has every field, readable', () {
      final csv = beersToCsv([
        _beer('a', place: 'Corner Store', purchaseDate: DateTime(2026, 9, 30), drinks: [DateTime(2026, 9, 30), DateTime(2026, 10, 2, 18, 5)]),
      ]);
      expect(lines(csv)[1], 'Jam Stand,Sour,Nickel Brook,Sour,5.5,10,6,2,4,8,7,Citrus; Hop,,Corner Store,2026-09-30,Tall can,4.50,,Yes,2,2026-10-02 18:05,2026-09-30; 2026-10-02 18:05');
    });

    test('commas, quotes and line breaks are quoted', () {
      final csv = beersToCsv([_beer('a', title: 'Hop, Skip "and" Jump', notes: 'Line one\nline two')]);
      final row = csv.substring(1).split('\r\n')[1];
      expect(row, startsWith('"Hop, Skip ""and"" Jump",Sour,'));
      expect(csv, contains('"Line one\nline two"'));
    });

    test('a kind of place stands in when no place name was typed', () {
      final csv = beersToCsv([_beer('a', placeType: PurchaseLocationType.pub), _beer('b')]);
      expect(lines(csv)[1], contains(',Pub,'));
      expect(lines(csv)[2].split(',')[13], '');
    });

    test('text a spreadsheet would read as a formula gets a leading apostrophe', () {
      final csv = beersToCsv([_beer('a', title: '=Hop, Skip', notes: '- crisp, dry')]);
      final row = lines(csv)[1];
      expect(row, startsWith('"\'=Hop, Skip",'));
      expect(row, contains(',"\'- crisp, dry",'));
      for (final start in ['+', '@']) {
        expect(lines(beersToCsv([_beer('a', notes: '${start}1')]))[1], contains(",'${start}1,"));
      }
      expect(lines(beersToCsv([_beer('a', notes: 'fine - really')]))[1], contains(',fine - really,'));
    });

    test('no beers is just the header', () {
      expect(lines(beersToCsv(const [])), hasLength(2));
    });
  });
}
