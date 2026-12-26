import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/widgets/beer_card_colors.dart';
import 'package:beer_tracker/widgets/beer_label_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

List<double> _apply(List<double> matrix, List<double> rgb) => [
      for (var row = 0; row < 3; row++) [for (var i = 0; i < 3; i++) matrix[row * 5 + i] * rgb[i]].reduce((a, b) => a + b),
    ];

double _contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance() + 0.05, b.computeLuminance() + 0.05);
  return x > y ? x / y : y / x;
}

BeerEntry _beer(BeerType type) => BeerEntry(
      id: 'a',
      title: 'Test Beer',
      imagePath: '',
      imageScale: 1,
      imageOffsetX: 0,
      imageOffsetY: 0,
      type: type,
      sweetnessRating: 5,
      bitternessRating: 5,
      bodyRating: 5,
      acidityRating: 5,
      overallRating: 5,
      brewery: 'Hopline Brewing',
      style: '',
      abv: null,
      ibu: null,
      notes: '',
      flavorProfiles: const [],
      purchaseLocationType: PurchaseLocationType.other,
      purchaseLocation: '',
      purchaseDate: null,
      productFormat: ProductFormat.other,
      pricePerUnit: null,
      totalCost: null,
      favorite: false,
      drinkHistory: const [],
      createdAt: DateTime(2026),
    );

void main() {
  final realTypes = BeerType.values.where((type) => type != BeerType.all);

  test('the matrix turns purple and green into the two colours and keeps greys', () {
    const purpleTo = Color(0xFF3D80C8);
    const greenTo = Color(0xFF93C4EA);
    final matrix = cardArtMatrix(purpleTo, greenTo);
    final purple = _apply(matrix, [0x80 / 255, 0x33 / 255, 0xA8 / 255]);
    final green = _apply(matrix, [0x8C / 255, 0x9E / 255, 0x2E / 255]);
    for (final (i, want) in [purpleTo.r, purpleTo.g, purpleTo.b].indexed) {
      expect(purple[i], closeTo(want, 0.001));
    }
    for (final (i, want) in [greenTo.r, greenTo.g, greenTo.b].indexed) {
      expect(green[i], closeTo(want, 0.001));
    }
    for (final grey in [0.0, 0.3, 1.0]) {
      expect(_apply(matrix, [grey, grey, grey]), everyElement(closeTo(grey, 0.001)));
    }
    expect(matrix.sublist(15), [0, 0, 0, 1, 0]);
  });

  test('every type has its own colours and only sour keeps the original', () {
    expect(BeerCardColors.forType(BeerType.sour), same(BeerCardColors.original));
    final values = {for (final type in realTypes) BeerCardColors.forType(type).value};
    expect(values.length, realTypes.length);
  });

  test('text stays readable on the board', () {
    for (final type in realTypes) {
      final colors = BeerCardColors.forType(type);
      expect(_contrast(colors.value, const Color(0xFF101010)), greaterThan(4.5), reason: '${type.name} value');
      expect(_contrast(colors.label, const Color(0xFF101010)), greaterThan(2.9), reason: '${type.name} label');
    }
  });

  testWidgets('a card follows its type, and the setting turns that off', (tester) async {
    Future<Color?> brewery(AppSettings? settings) async {
      Widget app = MaterialApp(
        theme: buildPintDexTheme(),
        home: Scaffold(body: Center(child: SizedBox(width: 300, child: BeerLabelCard(beer: _beer(BeerType.lager))))),
      );
      if (settings != null) {
        app = AppSettingsScope(settings: settings, child: app);
      }
      await tester.pumpWidget(app);
      await tester.pump();
      expect(tester.takeException(), isNull);
      return tester.widget<Text>(find.text('Hopline Brewing')).style?.color;
    }

    expect(await brewery(null), BeerCardColors.forType(BeerType.lager).value);
    expect(await brewery(AppSettings()), BeerCardColors.forType(BeerType.lager).value);
    expect(await brewery(AppSettings()..cardColorsByType = false), BeerCardColors.original.value);
  });

  testWidgets('only the paint on the back follows the type', (tester) async {
    Future<Set<String>> tintedArt(BeerType type) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: Center(child: SizedBox(width: 300, child: BeerLabelCard(key: ValueKey(type), beer: _beer(type))))),
      ));
      await tester.tap(find.byType(BeerLabelCard));
      await tester.pumpAndSettle();
      expect(find.text('BEER SCORECARD'), findsOneWidget);
      return {
        for (final box in tester.widgetList<DecoratedBox>(find.byType(DecoratedBox)))
          if (box.decoration case BoxDecoration(image: DecorationImage(:final ResizeImage image, colorFilter: _?)))
            (image.imageProvider as AssetImage).assetName,
      };
    }

    final lager = await tintedArt(BeerType.lager);
    expect(lager, contains('assets/back-card/notes-splash.png'));
    // The board, the paper and the history panel keep their own colours.
    expect(lager.where((asset) => asset.contains('paper') || asset.contains('base-board') || asset.contains('background')), isEmpty);
    expect(lager, contains('assets/back-card/last-drank-paint.png'));
    expect(await tintedArt(BeerType.sour), isEmpty);
  });
}
