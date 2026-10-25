import 'dart:convert';
import 'dart:io';

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/screens/beer_detail_page.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/widgets/grunge/grunge.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const Size _phone = Size(412, 915);

BeerEntry _beer({bool favorite = false, int drinks = 2}) {
  final day = DateTime(2026, 10, 1);
  return BeerEntry(
    id: 'beer-1',
    title: 'Sunset Hazy IPA',
    imagePath: '',
    imageScale: 1,
    imageOffsetX: 0,
    imageOffsetY: 0,
    type: BeerType.ipa,
    sweetnessRating: 2,
    bitternessRating: 7,
    bodyRating: 5,
    acidityRating: 3,
    overallRating: 9,
    brewery: 'Hopline Brewing',
    style: 'Hazy IPA',
    abv: 6.5,
    ibu: 45,
    notes: 'Bright and juicy.',
    flavorProfiles: const ['citrus', 'hop'],
    purchaseLocationType: PurchaseLocationType.values.first,
    purchaseLocation: 'Corner Store',
    purchaseDate: day,
    productFormat: ProductFormat.can,
    pricePerUnit: 4.5,
    totalCost: 9,
    favorite: favorite,
    drinkHistory: [for (var i = 0; i < drinks; i++) day.subtract(Duration(days: i))],
    createdAt: day,
  );
}

void main() {
  late Directory supportDir;

  setUp(() {
    supportDir = Directory.systemTemp.createTempSync('pintdex_detail_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => supportDir.path,
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      null,
    );
    supportDir.deleteSync(recursive: true);
  });

  // [tall] lays out every lazily built panel at once, for counting them.
  Future<void> pumpPage(WidgetTester tester, BeerRepository repository, AppSettings settings, {bool tall = false}) async {
    tester.view.physicalSize = (tall ? const Size(412, 3200) : _phone) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildPintDexTheme(settings.themePreset),
      home: BeerDetailPage(repository: repository, settings: settings, beerId: 'beer-1'),
    ));
    await tester.pump();
  }

  /// Runs [action], then lets the repository's real file writes finish and
  /// waits for its change notification before rebuilding.
  Future<void> untilSaved(WidgetTester tester, BeerRepository repository, Future<void> Function() action) async {
    var notified = false;
    void listener() => notified = true;
    repository.addListener(listener);
    await action();
    // The write starts in the test's fake-async zone: give real I/O time to
    // complete, then pump so the zone runs the continuations it queued.
    for (var i = 0; i < 200 && !notified; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
    repository.removeListener(listener);
    expect(notified, isTrue, reason: 'repository never finished saving');
    await tester.pump();
  }

  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(finder, 300, scrollable: find.byType(Scrollable).first);
    await tester.pump();
  }

  testWidgets('renders the grunge layout on a phone without errors', (tester) async {
    await pumpPage(tester, BeerRepository(seedEntries: [_beer()]), AppSettings());
    expect(tester.takeException(), isNull);

    await pumpPage(tester, BeerRepository(seedEntries: [_beer()]), AppSettings(), tall: true);

    expect(tester.takeException(), isNull);
    expect(find.byType(GrungeBackground), findsOneWidget);
    expect(find.widgetWithText(SprayHeader, 'SUNSET HAZY IPA'), findsOneWidget);
    expect(find.widgetWithText(NeonButton, 'DRINK AGAIN'), findsOneWidget);
    expect(find.byTooltip('Edit beer'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    // Ratings, notes, beer details, purchase details, drink history.
    expect(find.byType(GrungePanel, skipOffstage: false), findsNWidgets(5));
  });

  testWidgets('settings hide the optional panels', (tester) async {
    final settings = AppSettings()
      ..showAdvancedBeerInfo = false
      ..showPurchaseDetails = false
      ..showDrinkHistory = false;
    await pumpPage(tester, BeerRepository(seedEntries: [_beer()]), settings, tall: true);

    expect(find.byType(GrungePanel, skipOffstage: false), findsNWidgets(3));
    expect(find.widgetWithText(SprayHeader, 'Beer details', skipOffstage: false), findsNothing);
    expect(find.widgetWithText(SprayHeader, 'Drink history', skipOffstage: false), findsNothing);
    // Times drunk stays visible, as before the restyle.
    expect(find.text('TIMES DRUNK', skipOffstage: false), findsOneWidget);
  });

  testWidgets('every text on the page resolves to an app font', (tester) async {
    await pumpPage(tester, BeerRepository(seedEntries: [_beer(drinks: 7)]), AppSettings(), tall: true);

    // A leaf span inherits the nearest fontFamily above it in the span tree.
    final missing = <String>[];
    void visit(InlineSpan span, String? inherited) {
      final family = span.style?.fontFamily ?? inherited;
      if (span is TextSpan) {
        if (span.text != null && span.text!.trim().isNotEmpty && family == null) {
          missing.add(span.text!);
        }
        for (final child in span.children ?? const <InlineSpan>[]) {
          visit(child, family);
        }
      }
    }

    for (final element in find.byType(RichText, skipOffstage: false).evaluate()) {
      visit((element.widget as RichText).text, null);
    }
    expect(missing, isEmpty, reason: 'Text without fontFamily falls back to the platform font');
  });

  testWidgets('favorite button toggles, saves and swaps the heart art', (tester) async {
    final repository = BeerRepository(seedEntries: [_beer()]);
    await pumpPage(tester, repository, AppSettings());

    String? heartAsset() {
      final button = find.ancestor(of: find.byType(Image), matching: find.byType(IconButton));
      for (final element in button.evaluate()) {
        final icon = (element.widget as IconButton).icon;
        if (icon is! Image) continue;
        final provider = icon.image;
        final asset = provider is ResizeImage ? provider.imageProvider : provider;
        if (asset is AssetImage) return asset.assetName;
      }
      return null;
    }

    expect(heartAsset(), 'assets/favorites-not-v1.png');

    await untilSaved(tester, repository, () => tester.tap(find.byTooltip('Favorite')));

    expect(repository.entries.single.favorite, isTrue);
    expect(find.byTooltip('Unfavorite'), findsOneWidget);
    expect(heartAsset(), 'assets/favorites-yes-v1.png');
    final saved = jsonDecode(File('${supportDir.path}/beers.json').readAsStringSync()) as List<dynamic>;
    expect((saved.single as Map<String, dynamic>)['favorite'], isTrue);
  });

  testWidgets('drink again logs a drink straight away when confirmation is off', (tester) async {
    final repository = BeerRepository(seedEntries: [_beer(drinks: 2)]);
    await pumpPage(tester, repository, AppSettings()..confirmDrinkAgain = false);

    await untilSaved(tester, repository, () => tester.tap(find.widgetWithText(NeonButton, 'DRINK AGAIN')));

    expect(repository.entries.single.drinkHistory, hasLength(3));
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('drink again asks first when confirmation is on', (tester) async {
    final repository = BeerRepository(seedEntries: [_beer(drinks: 2)]);
    await pumpPage(tester, repository, AppSettings()..confirmDrinkAgain = true);

    await tester.tap(find.widgetWithText(NeonButton, 'DRINK AGAIN'));
    await tester.pumpAndSettle();
    expect(find.text('Add drink entry?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repository.entries.single.drinkHistory, hasLength(2));

    await tester.tap(find.widgetWithText(NeonButton, 'DRINK AGAIN'));
    await tester.pumpAndSettle();
    await untilSaved(tester, repository, () async {
      await tester.tap(find.text('Log it'));
      await tester.pumpAndSettle();
    });
    expect(repository.entries.single.drinkHistory, hasLength(3));
  });

  testWidgets('drink history lists recent drinks, folds older ones and deletes', (tester) async {
    final repository = BeerRepository(seedEntries: [_beer(drinks: 7)]);
    await pumpPage(tester, repository, AppSettings(), tall: true);

    expect(find.byTooltip('Delete drink', skipOffstage: false), findsNWidgets(5));
    expect(find.text('Older drinks (2)', skipOffstage: false), findsOneWidget);

    final delete = find.byTooltip('Delete drink', skipOffstage: false).first;
    await scrollTo(tester, delete);
    await untilSaved(tester, repository, () => tester.tap(delete));
    expect(repository.entries.single.drinkHistory, hasLength(6));
    expect(find.text('Older drinks (1)', skipOffstage: false), findsOneWidget);
  });

  testWidgets('purchase details expand without ListTile assertions', (tester) async {
    await pumpPage(tester, BeerRepository(seedEntries: [_beer()]), AppSettings());

    final tile = find.text('More purchase details', skipOffstage: false);
    await scrollTo(tester, tile);
    expect(find.text('TOTAL COST'), findsNothing);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('TOTAL COST'), findsOneWidget);
  });

  testWidgets('rating bottles keep one size across rows on a phone', (tester) async {
    await pumpPage(tester, BeerRepository(seedEntries: [_beer()]), AppSettings(), tall: true);

    final boxes = find.descendant(of: find.byType(Table), matching: find.byType(FittedBox));
    expect(boxes, findsNWidgets(5));
    final widths = [for (final e in boxes.evaluate()) tester.getSize(find.byWidget(e.widget)).width];
    expect(widths.toSet(), hasLength(1));
  });

  testWidgets('shows a fallback for a missing beer', (tester) async {
    await pumpPage(tester, BeerRepository(), AppSettings());
    expect(find.text('Beer not found'), findsOneWidget);
  });

  testWidgets('deleting the beer from its editor closes the page', (tester) async {
    tester.view.physicalSize = _phone * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final repository = BeerRepository(seedEntries: [_beer()]);
    final settings = AppSettings();
    await tester.pumpWidget(MaterialApp(
      theme: buildPintDexTheme(settings.themePreset),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (context) => BeerDetailPage(repository: repository, settings: settings, beerId: 'beer-1')),
            ),
            child: const Text('shelf'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('shelf'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Edit beer'));
    await tester.pumpAndSettle();
    final delete = find.widgetWithText(NeonButton, 'DELETE BEER');
    await tester.ensureVisible(delete);
    await tester.pumpAndSettle();
    await tester.tap(delete);
    await tester.pumpAndSettle();
    await untilSaved(tester, repository, () => tester.tap(find.widgetWithText(FilledButton, 'Delete')));
    await tester.pumpAndSettle();

    expect(repository.entries, isEmpty);
    expect(find.byType(BeerDetailPage), findsNothing);
    expect(find.text('Beer not found'), findsNothing);
    expect(find.text('shelf'), findsOneWidget);
  });
}
