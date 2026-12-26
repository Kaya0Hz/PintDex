import 'package:beer_tracker/main.dart';
import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

BeerEntry _beer(int i) {
  final day = DateTime(2026, 10, 1);
  return BeerEntry(
    id: 'b$i',
    title: 'Beer $i',
    imagePath: '',
    imageScale: 1,
    imageOffsetX: 0,
    imageOffsetY: 0,
    type: BeerType.sour,
    sweetnessRating: 3,
    bitternessRating: 3,
    bodyRating: 3,
    acidityRating: 3,
    overallRating: 8 - i,
    brewery: 'Nickel Brook',
    style: 'Sour',
    abv: 4.0,
    ibu: 8,
    notes: '',
    flavorProfiles: const ['cherry'],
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

Future<AppSettings> _open(WidgetTester tester, {String? lastSeen, bool withBeer = false}) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final settings = AppSettings()..lastSeenAppVersion = lastSeen;
  await tester.pumpWidget(AppSettingsScope(
    settings: settings,
    child: MaterialApp(
      theme: buildPintDexTheme(),
      home: BeerHomePage(repository: BeerRepository(seedEntries: [if (withBeer) _beer(0)]), settings: settings),
    ),
  ));
  await tester.pumpAndSettle();
  return settings;
}

final Finder _welcome = find.text('Welcome to PintDex');
final Finder _new = find.text('New in PintDex $appVersion');

void main() {
  testWidgets('a first install gets the full welcome, once', (tester) async {
    final settings = await _open(tester);
    expect(_welcome, findsOneWidget);
    expect(_new, findsNothing);

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(_welcome, findsNothing);
    expect(_new, findsNothing);
    expect(settings.lastSeenAppVersion, appVersion);
  });

  testWidgets('an update shows only what is new', (tester) async {
    await _open(tester, lastSeen: '1.0.0', withBeer: true);
    expect(_new, findsOneWidget);
    expect(_welcome, findsNothing);
  });

  testWidgets('an update with an empty shelf still shows what is new', (tester) async {
    await _open(tester, lastSeen: '1.0.0');
    expect(_new, findsOneWidget);
    expect(_welcome, findsNothing);
  });

  testWidgets('someone with beers but no saved version is not new', (tester) async {
    await _open(tester, withBeer: true);
    expect(_new, findsOneWidget);
    expect(_welcome, findsNothing);
  });

  testWidgets('nothing shows when this version was already seen', (tester) async {
    await _open(tester, lastSeen: appVersion, withBeer: true);
    expect(_new, findsNothing);
    expect(_welcome, findsNothing);
  });
}
