import 'dart:io';

import 'package:beer_tracker/main.dart';
import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/widgets/beer_editor_sheet.dart';
import 'package:beer_tracker/widgets/beer_label_card.dart';
import 'package:beer_tracker/widgets/picked_up_card.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const MethodChannel _pathProvider = MethodChannel('plugins.flutter.io/path_provider');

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

// Only on the face that is turned to the viewer can this be hit.
final _backFace = find.text('DRINK HISTORY (LAST 5)').hitTestable();

void main() {
  late Directory supportDir;

  setUp(() {
    supportDir = Directory.systemTemp.createTempSync('pintdex_pick_up_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _pathProvider,
      (call) async => supportDir.path,
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_pathProvider, null);
    supportDir.deleteSync(recursive: true);
  });

  /// Pumps the home shelf on a Galaxy S22 Ultra sized screen, two cards a row.
  /// With [settings], the shelf sits under them as in the app.
  Future<BeerRepository> pumpShelf(WidgetTester tester, {AppSettings? settings}) async {
    tester.view.physicalSize = const Size(384, 854) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final repository = BeerRepository(seedEntries: [for (var i = 0; i < 4; i++) _beer(i)]);
    final shelfSettings = (settings ?? AppSettings())
      ..lastSeenAppVersion = appVersion
      ..homeShelfColumns = 2
      ..showHomeTips = false;
    await tester.pumpWidget(AppSettingsScope(
      settings: shelfSettings,
      child: MaterialApp(
        theme: buildPintDexTheme(ThemePreset.rusticPub),
        home: BeerHomePage(repository: repository, settings: shelfSettings),
      ),
    ));
    await tester.pump();
    await tester.scrollUntilVisible(find.byType(BeerCard).first, 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    return repository;
  }

  // The middle of the card is the photo and stats: no buttons there.
  Future<void> tapFirstCard(WidgetTester tester) async {
    await tester.tap(find.byType(BeerCard).first);
    await tester.pumpAndSettle();
  }

  Finder bigCard() => find.descendant(of: find.byType(PickedUpCardPage), matching: find.byType(BeerLabelCard));

  testWidgets('tapping a shelf card picks it up big, front first', (tester) async {
    await pumpShelf(tester);
    final shelfWidth = tester.getSize(find.byType(BeerCard).first).width;

    await tapFirstCard(tester);

    expect(find.byType(PickedUpCardPage), findsOneWidget);
    expect(bigCard(), findsOneWidget);
    expect(tester.getSize(bigCard()).width, greaterThan(shelfWidth * 1.8));
    expect(_backFace, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the shelf behind is only darkened, never blurred (blur showed as fuzz round the card)', (tester) async {
    await pumpShelf(tester);
    await tapFirstCard(tester);
    await tester.tap(bigCard());
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.byType(ImageFiltered), findsNothing);
    await tester.pumpAndSettle();
  });

  testWidgets('tapping the picked-up card flips it, and again flips it back', (tester) async {
    await pumpShelf(tester);
    await tapFirstCard(tester);

    await tester.tap(bigCard());
    await tester.pumpAndSettle();
    expect(_backFace, findsOneWidget);

    await tester.tap(bigCard());
    await tester.pumpAndSettle();
    expect(_backFace, findsNothing);
    expect(find.byType(PickedUpCardPage), findsOneWidget);
  });

  testWidgets('tapping outside the card puts it down', (tester) async {
    await pumpShelf(tester);
    await tapFirstCard(tester);

    // The top corner is shelf, not card.
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();

    expect(find.byType(PickedUpCardPage), findsNothing);
    expect(find.byType(BeerCard), findsWidgets);
  });

  testWidgets('swiping the card down puts it down', (tester) async {
    await pumpShelf(tester);
    await tapFirstCard(tester);

    await tester.fling(bigCard(), const Offset(0, 300), 1500);
    await tester.pumpAndSettle();

    expect(find.byType(PickedUpCardPage), findsNothing);
  });

  testWidgets('a short slow drag springs the card back instead', (tester) async {
    await pumpShelf(tester);
    await tapFirstCard(tester);
    final before = tester.getRect(bigCard());

    await tester.timedDrag(bigCard(), const Offset(0, 60), const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.byType(PickedUpCardPage), findsOneWidget);
    expect(tester.getRect(bigCard()), before);
  });

  testWidgets('the back gesture puts the card down', (tester) async {
    await pumpShelf(tester);
    await tapFirstCard(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(PickedUpCardPage), findsNothing);
  });

  testWidgets('tapping again while the card is going down does not close the shelf', (tester) async {
    await pumpShelf(tester);
    await tapFirstCard(tester);

    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();

    expect(find.byType(PickedUpCardPage), findsNothing);
    expect(find.byType(BeerHomePage), findsOneWidget);
  });

  testWidgets('DRINK on the picked-up card logs a drink and the count updates live', (tester) async {
    final repository = await pumpShelf(tester);
    final id = repository.entries.first.id;
    await tapFirstCard(tester);

    await tester.runAsync(() async {
      await tester.tap(find.descendant(of: bigCard(), matching: find.text('DRINK')).hitTestable());
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();

    expect(repository.entries.firstWhere((beer) => beer.id == id).timesDrunk, 2);
    expect(tester.widget<BeerLabelCard>(bigCard()).beer.timesDrunk, 2);
    expect(find.byType(PickedUpCardPage), findsOneWidget);
  });

  testWidgets('DRINK on a small shelf card still logs a drink without picking it up', (tester) async {
    final repository = await pumpShelf(tester);
    final id = repository.entries.first.id;

    await tester.runAsync(() async {
      await tester.tap(find.descendant(of: find.byType(BeerCard).first, matching: find.text('DRINK')).hitTestable());
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();

    expect(find.byType(PickedUpCardPage), findsNothing);
    expect(repository.entries.firstWhere((beer) => beer.id == id).timesDrunk, 2);
  });

  testWidgets('the shelf keeps an empty slot while the card is picked up', (tester) async {
    await pumpShelf(tester);
    await tapFirstCard(tester);

    // Hero swaps the shelf card for a same-sized placeholder until it lands.
    expect(find.descendant(of: find.byType(BeerCard).first, matching: find.byType(BeerLabelCard)), findsNothing);
    expect(find.byType(BeerCard), findsWidgets);
  });

  testWidgets('EDIT on the picked-up card puts it down and opens the editor', (tester) async {
    await pumpShelf(tester);
    await tapFirstCard(tester);

    await tester.tap(find.descendant(of: bigCard(), matching: find.text('EDIT')).hitTestable());
    await tester.pumpAndSettle();

    expect(find.byType(PickedUpCardPage), findsNothing);
    expect(find.byType(BeerEditorSheet), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('haptic buzz', () {
    late List<MethodCall> calls;
    setUp(() {
      calls = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call);
        return null;
      });
    });
    tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

    Iterable<MethodCall> buzzes() => calls.where((call) => call.method == 'HapticFeedback.vibrate');

    testWidgets('picking up a card and DRINK buzz lightly', (tester) async {
      await pumpShelf(tester);
      await tapFirstCard(tester);
      expect(buzzes().map((call) => call.arguments), ['HapticFeedbackType.lightImpact']);

      await tester.runAsync(() async {
        await tester.tap(find.descendant(of: bigCard(), matching: find.text('DRINK')).hitTestable());
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      expect(buzzes(), hasLength(2));
    });

    testWidgets('switched off in Settings, nothing buzzes', (tester) async {
      await pumpShelf(tester, settings: AppSettings()..haptics = false);
      await tapFirstCard(tester);
      await tester.runAsync(() async {
        await tester.tap(find.descendant(of: bigCard(), matching: find.text('DRINK')).hitTestable());
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();

      expect(find.byType(PickedUpCardPage), findsOneWidget);
      expect(buzzes(), isEmpty);
    });
  });

  testWidgets('reduce motion picks up and flips the card at once', (tester) async {
    tester.view.physicalSize = const Size(384, 854) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final settings = AppSettings()
      ..lastSeenAppVersion = appVersion
      ..showHomeTips = false
      ..reduceMotion = true;
    await tester.pumpWidget(BeerTrackerApp(repository: BeerRepository(seedEntries: [for (var i = 0; i < 4; i++) _beer(i)]), settings: settings));
    await tester.pump();
    await tester.scrollUntilVisible(find.byType(BeerCard).first, 200, scrollable: find.byType(Scrollable).first);
    await tester.pump();

    await tester.tap(find.byType(BeerCard).first);
    await tester.pump();
    await tester.pump();
    expect(find.byType(PickedUpCardPage), findsOneWidget);
    // Already all the way up: no flight to wait for.
    expect(tester.widget<PickedUpCardPage>(find.byType(PickedUpCardPage)).animation.isCompleted, isTrue);

    await tester.tap(bigCard());
    await tester.pump();
    expect(_backFace, findsOneWidget);
  });

  testWidgets('on Linux a tap still flips the card in place', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      await pumpShelf(tester);
      await tapFirstCard(tester);

      expect(find.byType(PickedUpCardPage), findsNothing);
      expect(find.descendant(of: find.byType(BeerCard), matching: find.byType(Hero)), findsNothing);
      expect(_backFace, findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
