import 'dart:io';
import 'dart:ui' as ui;

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/widgets/beer_bottle_rating.dart';
import 'package:beer_tracker/widgets/beer_editor_sheet.dart';
import 'package:beer_tracker/widgets/beer_label_card.dart';
import 'package:beer_tracker/widgets/framed_photo.dart';
import 'package:beer_tracker/widgets/grunge/grunge.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records the draft instead of writing to the app support directory,
/// which needs path_provider and is unavailable in widget tests.
class _RecordingRepository extends BeerRepository {
  _RecordingRepository() : super(seedEntries: const []);

  final List<({BeerEntry? existing, BeerDraft draft})> saves = [];
  final List<String> deletes = [];
  Object? failSaveWith;

  @override
  Future<void> upsertBeer({BeerEntry? existing, required BeerDraft draft}) async {
    if (failSaveWith != null) throw failSaveWith!;
    saves.add((existing: existing, draft: draft));
  }

  @override
  Future<void> deleteBeer(String id) async {
    deletes.add(id);
  }
}

final BeerEntry _existing = BeerEntry(
  id: 'beer-1',
  title: 'Sunset Hazy IPA',
  imagePath: '',
  imageScale: 1,
  imageOffsetX: 0,
  imageOffsetY: 0,
  type: BeerType.ipa,
  sweetnessRating: 4,
  bitternessRating: 7,
  bodyRating: 6,
  acidityRating: 3,
  overallRating: 8,
  brewery: 'Hopline Brewing',
  style: 'Hazy IPA',
  abv: 6.5,
  ibu: 45,
  notes: 'Juicy',
  flavorProfiles: const ['citrus', 'hop'],
  purchaseLocationType: PurchaseLocationType.pub,
  purchaseLocation: '',
  purchaseDate: DateTime(2026, 10, 1),
  productFormat: ProductFormat.can,
  pricePerUnit: 4.5,
  totalCost: 9,
  favorite: false,
  drinkHistory: [DateTime(2026, 10, 1)],
  createdAt: DateTime(2026, 9, 1),
);

/// Opens the sheet the way the home page does and returns the repository.
Future<_RecordingRepository> _openSheet(WidgetTester tester, {BeerEntry? initial, AppSettings? settings}) async {
  tester.view.physicalSize = const Size(412, 915) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  final repository = _RecordingRepository();
  final appSettings = settings ?? AppSettings();
  await tester.pumpWidget(
    MaterialApp(
      theme: buildPintDexTheme(),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (context) => BeerEditorSheet(repository: repository, settings: appSettings, initial: initial),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  expect(find.byType(BeerEditorSheet), findsOneWidget);
  return repository;
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  // Let pending caret scrolls from text entry finish before scrolling.
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Every piece of text under [root] must name a font, or the device falls
/// back to Roboto and breaks the look.
void _expectAllTextHasFont(WidgetTester tester, Finder root) {
  final texts = tester.widgetList<RichText>(find.descendant(of: root, matching: find.byType(RichText)));
  expect(texts, isNotEmpty);
  for (final text in texts) {
    expect(text.text.style?.fontFamily, isNotNull, reason: 'No font for "${text.text.toPlainText()}"');
  }
}

/// Stencil text must carry the typewriter fallback, so characters the stencil
/// font lacks never drop to the platform font on device.
void _expectStencilTextHasFallback(WidgetTester tester, Finder root) {
  final texts = tester.widgetList<RichText>(find.descendant(of: root, matching: find.byType(RichText)));
  for (final text in texts) {
    if (text.text.style?.fontFamily != stencilFontFamily) continue;
    expect(text.text.style?.fontFamilyFallback, stencilFontFallback, reason: 'No fallback for "${text.text.toPlainText()}"');
  }
}

void main() {
  // A tap that misses its target must fail the test, not just warn.
  setUp(() => WidgetController.hitTestWarningShouldBeFatal = true);
  tearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);

  testWidgets('new beer renders the grunge sheet without errors', (tester) async {
    await _openSheet(tester);

    expect(tester.takeException(), isNull);
    expect(find.widgetWithText(SprayHeader, 'ADD BEER'), findsOneWidget);
    // Panel titles are spray headers, drawn in capitals.
    for (final title in ['BEER', 'LABEL & SPECS', 'RATINGS', 'FLAVORS', 'PURCHASE DETAILS']) {
      expect(find.widgetWithText(GrungePanel, title), findsOneWidget, reason: title);
    }
    expect(find.byType(GrungeBackground), findsOneWidget);
    expect(find.byType(NeonButton), findsWidgets);
  });

  testWidgets('rating labels show in full inside their slot', (tester) async {
    await _openSheet(tester);
    for (final label in ['SWEETNESS', 'BITTERNESS', 'BODY', 'ACIDITY', 'OVERALL']) {
      final text = find.text(label);
      await tester.ensureVisible(text);
      await tester.pumpAndSettle();
      final paragraph = tester.renderObject<RenderParagraph>(find.descendant(of: text, matching: find.byType(RichText)));
      expect(paragraph.didExceedMaxLines, isFalse, reason: '$label is cut off');
      expect(tester.getRect(text).width, lessThanOrEqualTo(96), reason: '$label spills out of its slot');
    }
  });

  testWidgets('notes accept up to the card limit', (tester) async {
    await _openSheet(tester);
    final notes = tester.widget<TextField>(find.widgetWithText(TextField, 'Notes'));
    expect(notes.maxLength, beerNotesMaxLength);
    expect(beerNotesMaxLength, 70);
  });

  group('number fields', () {
    Finder field(String label) => find.widgetWithText(TextField, label);
    final save = find.widgetWithText(NeonButton, 'SAVE BEER');

    testWidgets('a comma works as the decimal mark', (tester) async {
      final repository = await _openSheet(tester);
      await tester.enterText(field('ABV'), '6,5');
      await tester.enterText(field('Price per unit'), '2,50');
      await tester.enterText(field('Total cost'), '12.99');
      await _tapVisible(tester, save);
      final draft = repository.saves.single.draft;
      expect(draft.abv, 6.5);
      expect(draft.pricePerUnit, 2.5);
      expect(draft.totalCost, 12.99);
    });

    testWidgets('empty number fields save as blank', (tester) async {
      final repository = await _openSheet(tester);
      await _tapVisible(tester, save);
      expect(repository.saves.single.draft.abv, isNull);
      expect(find.text('Check these numbers'), findsNothing);
    });

    for (final bad in ['1e999', '-5', 'abc']) {
      testWidgets('"$bad" is refused and names the field, and the form stays open', (tester) async {
        final repository = await _openSheet(tester);
        await tester.enterText(field('IBU'), bad);
        await _tapVisible(tester, save);
        expect(repository.saves, isEmpty);
        expect(find.text('Check these numbers'), findsOneWidget);
        expect(find.textContaining('IBU:'), findsOneWidget);
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(find.byType(BeerEditorSheet), findsOneWidget);
        expect(find.text('Saving...'.toUpperCase()), findsNothing);
      });
    }

    testWidgets('a failed save says so and lets you try again', (tester) async {
      final repository = await _openSheet(tester);
      repository.failSaveWith = Exception('disk full');
      await _tapVisible(tester, save);
      expect(find.text('Could not save this beer'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.byType(BeerEditorSheet), findsOneWidget);

      repository.failSaveWith = null;
      await _tapVisible(tester, save);
      expect(repository.saves, hasLength(1));
      expect(find.byType(BeerEditorSheet), findsNothing);
    });
  });

  testWidgets('the beer title stops at the limit the card can show', (tester) async {
    await _openSheet(tester);
    final title = find.widgetWithText(TextField, 'Beer title');
    expect(beerTitleMaxLength, 40);
    expect(tester.widget<TextField>(title).maxLength, beerTitleMaxLength);
    await tester.enterText(title, List.filled(50, 'a').join());
    await tester.pump();
    expect(tester.widget<TextField>(title).controller!.text.length, beerTitleMaxLength);
  });

  testWidgets('existing beer renders its values without errors', (tester) async {
    await _openSheet(tester, initial: _existing);

    expect(tester.takeException(), isNull);
    expect(find.widgetWithText(SprayHeader, 'EDIT BEER'), findsOneWidget);
    expect(find.text('Sunset Hazy IPA'), findsOneWidget);
    expect(find.text('Hopline Brewing'), findsOneWidget);
    expect(find.text('Citrus'), findsOneWidget);
  });

  testWidgets('quick guide expands without ListTile assertions', (tester) async {
    await _openSheet(tester);

    await _tapVisible(tester, find.text('QUICK GUIDE'));
    expect(tester.takeException(), isNull);
    expect(find.text('Body: how thick, heavy, or full it feels.'), findsOneWidget);
  });

  testWidgets('every label in the sheet uses an app font', (tester) async {
    await _openSheet(tester, initial: _existing);
    await _tapVisible(tester, find.text('QUICK GUIDE'));

    _expectAllTextHasFont(tester, find.byType(BeerEditorSheet));
    _expectStencilTextHasFallback(tester, find.byType(BeerEditorSheet));
    expect(find.widgetWithText(NeonButton, '1 OCT 2026'), findsOneWidget);
  });

  testWidgets('saving sends the edited draft and closes the sheet', (tester) async {
    final repository = await _openSheet(tester);

    await tester.enterText(find.widgetWithText(TextField, 'Beer title'), 'Forest Sour');
    await _tapVisible(tester, find.widgetWithText(ChoiceChip, 'Sour'));
    // First bottle of the overall row (the last rating on the sheet).
    final overall = find.byType(BeerBottleRating).last;
    await _tapVisible(tester, find.descendant(of: overall, matching: find.byType(InkWell)).first);
    await tester.enterText(find.widgetWithText(TextField, 'Brewery'), 'Moss Works');

    await _tapVisible(tester, find.widgetWithText(NeonButton, 'SAVE BEER'));

    expect(repository.saves, hasLength(1));
    final saved = repository.saves.single;
    expect(saved.existing, isNull);
    expect(saved.draft.title, 'Forest Sour');
    expect(saved.draft.type, BeerType.sour);
    expect(saved.draft.overallRating, 1);
    expect(saved.draft.brewery, 'Moss Works');
    expect(find.byType(BeerEditorSheet), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('saving an existing beer keeps its id and values', (tester) async {
    final repository = await _openSheet(tester, initial: _existing);

    await _tapVisible(tester, find.widgetWithText(NeonButton, 'SAVE BEER'));

    final saved = repository.saves.single;
    expect(saved.existing?.id, 'beer-1');
    expect(saved.draft.title, 'Sunset Hazy IPA');
    expect(saved.draft.type, BeerType.ipa);
    expect(saved.draft.overallRating, 8);
    expect(saved.draft.abv, 6.5);
    expect(saved.draft.ibu, 45);
    expect(saved.draft.flavorProfiles, ['citrus', 'hop']);
    expect(saved.draft.productFormat, ProductFormat.can);
    expect(saved.draft.purchaseDate, DateTime(2026, 10, 1));
  });

  group('purchase date and time', () {
    final purchaseButton = find.byWidgetPredicate((widget) => widget is NeonButton && widget.glyph == NeonGlyph.calendar);

    /// Opens the picker from the purchase button and picks the 15th.
    Future<void> pickThe15th(WidgetTester tester) async {
      await _tapVisible(tester, purchaseButton);
      await tester.tap(find.text('15'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Purchase time (optional)'), findsOneWidget);
    }

    Future<BeerDraft> save(WidgetTester tester, _RecordingRepository repository) async {
      await _tapVisible(tester, find.widgetWithText(NeonButton, 'SAVE BEER'));
      return repository.saves.single.draft;
    }

    testWidgets('skipping the time keeps just the day', (tester) async {
      final repository = await _openSheet(tester, initial: _existing);

      await pickThe15th(tester);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      expect(tester.widget<NeonButton>(purchaseButton).label, '15 Oct 2026');
      expect(find.widgetWithText(TextButton, 'Add time'), findsOneWidget);
      expect((await save(tester, repository)).purchaseDate, DateTime(2026, 10, 15));
    });

    testWidgets('a picked time is saved and shown on the button', (tester) async {
      final repository = await _openSheet(tester, initial: _existing.copyWith(purchaseDate: DateTime(2026, 10, 1, 18, 30)));
      expect(tester.widget<NeonButton>(purchaseButton).label, '1 Oct 2026');
      expect(find.widgetWithText(TextButton, 'At 6:30 PM'), findsOneWidget);

      await pickThe15th(tester);
      // The time picker starts at the beer's time; accept it.
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(tester.widget<NeonButton>(purchaseButton).label, '15 Oct 2026');
      expect(find.widgetWithText(TextButton, 'At 6:30 PM'), findsOneWidget);
      expect((await save(tester, repository)).purchaseDate, DateTime(2026, 10, 15, 18, 30));
    });

    testWidgets('changing the day and skipping the time keeps the old time', (tester) async {
      final repository = await _openSheet(tester, initial: _existing.copyWith(purchaseDate: DateTime(2026, 10, 1, 18, 30)));

      await pickThe15th(tester);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      expect((await save(tester, repository)).purchaseDate, DateTime(2026, 10, 15, 18, 30));
    });

    testWidgets('the time can be changed on its own, without picking the day again', (tester) async {
      final repository = await _openSheet(tester, initial: _existing);

      await _tapVisible(tester, find.widgetWithText(TextButton, 'Add time'));
      expect(find.text('Purchase time (optional)'), findsOneWidget);
      expect(find.byType(DatePickerDialog), findsNothing);
      // Type the time instead of using the dial.
      await tester.tap(find.byIcon(Icons.keyboard_outlined));
      await tester.pumpAndSettle();
      final fields = find.descendant(of: find.byType(TimePickerDialog), matching: find.byType(TextField));
      await tester.enterText(fields.at(0), '9');
      await tester.enterText(fields.at(1), '15');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      final draft = await save(tester, repository);
      expect(draft.purchaseDate?.year, 2026);
      expect(draft.purchaseDate?.month, 10);
      expect(draft.purchaseDate?.day, 1);
      expect(draft.purchaseDate?.minute, 15);
      expect(draft.purchaseDate?.hour, anyOf(9, 21));
    });

    testWidgets('cancelling the day changes nothing', (tester) async {
      final repository = await _openSheet(tester, initial: _existing);

      await _tapVisible(tester, purchaseButton);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('Purchase time (optional)'), findsNothing);
      expect((await save(tester, repository)).purchaseDate, DateTime(2026, 10, 1));
    });
  });

  group('nothing in the future', () {
    // Half past midnight, so "PM" is always still to come today.
    final now = DateTime(2026, 11, 10, 0, 30);
    setUp(() => editorClock = () => now);
    tearDown(() => editorClock = DateTime.now);

    final purchaseButton = find.byWidgetPredicate((widget) => widget is NeonButton && widget.glyph == NeonGlyph.calendar);

    Future<BeerDraft> save(WidgetTester tester, _RecordingRepository repository) async {
      await _tapVisible(tester, find.widgetWithText(NeonButton, 'SAVE BEER'));
      return repository.saves.single.draft;
    }

    /// In the open time picker, switches to PM (later today) and accepts.
    Future<void> pickLaterToday(WidgetTester tester) async {
      await tester.tap(find.text('PM'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }

    testWidgets('the purchase date picker stops at today', (tester) async {
      await _openSheet(tester);
      await _tapVisible(tester, purchaseButton);
      expect(tester.widget<DatePickerDialog>(find.byType(DatePickerDialog)).lastDate, DateTime(2026, 11, 10));
    });

    testWidgets('a beer that already has a future date still opens the picker, on today', (tester) async {
      await _openSheet(tester, initial: _existing.copyWith(purchaseDate: DateTime(2028, 1, 1)));
      await _tapVisible(tester, purchaseButton);
      expect(tester.takeException(), isNull);
      expect(tester.widget<DatePickerDialog>(find.byType(DatePickerDialog)).initialDate, DateTime(2026, 11, 10));
    });

    testWidgets('a purchase time later today is refused and the day stays', (tester) async {
      final repository = await _openSheet(tester);
      await _tapVisible(tester, purchaseButton);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await pickLaterToday(tester);

      expect(find.text('That time is still to come'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect((await save(tester, repository)).purchaseDate, DateTime(2026, 11, 10));
    });

    testWidgets('a past drink later today is refused', (tester) async {
      final repository = await _openSheet(tester, initial: _existing);
      final before = _existing.drinkHistory;
      await _tapVisible(tester, find.widgetWithText(NeonButton, 'ADD A PAST DRINK'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await pickLaterToday(tester);

      expect(find.text('That time is still to come'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect((await save(tester, repository)).drinkHistory, before);
    });

    testWidgets('a past drink earlier today is fine', (tester) async {
      final repository = await _openSheet(tester, initial: _existing);
      await _tapVisible(tester, find.widgetWithText(NeonButton, 'ADD A PAST DRINK'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(find.text('That time is still to come'), findsNothing);
      expect((await save(tester, repository)).drinkHistory, [..._existing.drinkHistory, now]);
    });
  });

  group('drinks', () {
    Finder inDatePicker(String text) => find.descendant(of: find.byType(DatePickerDialog), matching: find.text(text));
    final removeButtons = find.byTooltip('Remove drink');

    Future<BeerDraft> save(WidgetTester tester, _RecordingRepository repository) async {
      await _tapVisible(tester, find.widgetWithText(NeonButton, 'SAVE BEER'));
      return repository.saves.single.draft;
    }

    /// Adds a drink on the 1st of this month, skipping the time.
    Future<DateTime> addDrinkOnThe1st(WidgetTester tester) async {
      await _tapVisible(tester, find.widgetWithText(NeonButton, 'ADD A PAST DRINK'));
      expect(find.text('When did you have it?'), findsOneWidget);
      await tester.tap(inDatePicker('1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Drink time (optional)'), findsOneWidget);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      final now = DateTime.now();
      return DateTime(now.year, now.month, 1);
    }

    testWidgets('a new beer without a purchase date gets one drink now', (tester) async {
      final repository = await _openSheet(tester);
      expect(find.text('1 drink'), findsOneWidget);
      expect(find.text('Today, when you save'), findsOneWidget);

      final before = DateTime.now();
      final draft = await save(tester, repository);
      final after = DateTime.now();

      final drink = draft.drinkHistory!.single;
      expect(drink.isBefore(before), isFalse);
      expect(drink.isAfter(after), isFalse);
    });

    testWidgets("a new beer's first drink follows the purchase date", (tester) async {
      final repository = await _openSheet(tester);

      await _tapVisible(tester, find.widgetWithText(NeonButton, 'SET PURCHASE DATE'));
      // The 1st: the picker stops at today, so a later day may be greyed out.
      await tester.tap(inDatePicker('1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      final now = DateTime.now();
      final purchase = DateTime(now.year, now.month, 1);
      expect(find.textContaining('(purchase date)'), findsOneWidget);
      expect((await save(tester, repository)).drinkHistory, [purchase]);
    });

    testWidgets('an existing beer keeps its drinks when they are not touched', (tester) async {
      final repository = await _openSheet(tester, initial: _existing);
      expect(find.text('1 drink'), findsOneWidget);
      expect(find.text('1 Oct 2026'), findsOneWidget);

      expect((await save(tester, repository)).drinkHistory, [DateTime(2026, 10, 1)]);
    });

    testWidgets('a past drink can be added, with only a day', (tester) async {
      final repository = await _openSheet(tester, initial: _existing.copyWith(drinkHistory: [DateTime(2025, 1, 5, 20, 15)]));

      final added = await addDrinkOnThe1st(tester);

      expect(find.text('2 drinks'), findsOneWidget);
      expect((await save(tester, repository)).drinkHistory, [DateTime(2025, 1, 5, 20, 15), added]);
    });

    testWidgets('adding a drink to a new beer keeps its first drink', (tester) async {
      final repository = await _openSheet(tester);

      final added = await addDrinkOnThe1st(tester);

      final drinks = (await save(tester, repository)).drinkHistory!;
      expect(drinks, hasLength(2));
      expect(drinks.first, added);
      // The first drink was "now" when the list was edited.
      expect(DateTime.now().difference(drinks.last).inMinutes, lessThan(5));
    });

    testWidgets('removing a drink removes only that one, newest first', (tester) async {
      final older = DateTime(2025, 3, 1);
      final newer = DateTime(2025, 6, 1);
      // Two drinks with only a day share the same time on that day.
      final repository = await _openSheet(tester, initial: _existing.copyWith(drinkHistory: [older, newer, newer]));
      expect(find.text('3 drinks'), findsOneWidget);

      await _tapVisible(tester, removeButtons.first);

      expect(find.text('2 drinks'), findsOneWidget);
      expect((await save(tester, repository)).drinkHistory, [older, newer]);
    });

    testWidgets('removing the only drink of a new beer leaves none', (tester) async {
      final repository = await _openSheet(tester);

      await _tapVisible(tester, removeButtons);

      expect(find.text('No drinks yet'), findsOneWidget);
      expect((await save(tester, repository)).drinkHistory, isEmpty);
    });

    testWidgets('long histories fold to the newest five', (tester) async {
      await _openSheet(tester, initial: _existing.copyWith(drinkHistory: [for (var d = 1; d <= 8; d++) DateTime(2025, 5, d)]));
      expect(find.text('8 drinks'), findsOneWidget);
      expect(removeButtons, findsNWidgets(5));
      expect(find.text('8 May 2025'), findsOneWidget);
      expect(find.text('3 May 2025'), findsNothing);

      await _tapVisible(tester, find.widgetWithText(TextButton, 'Show all 8'));

      expect(removeButtons, findsNWidgets(8));
      expect(find.text('3 May 2025'), findsOneWidget);
    });
  });

  group('new beer defaults', () {
    Future<BeerDraft> save(WidgetTester tester, _RecordingRepository repository) async {
      await _tapVisible(tester, find.widgetWithText(NeonButton, 'SAVE BEER'));
      return repository.saves.single.draft;
    }

    testWidgets('Add beer starts on the default serving size and kind of place', (tester) async {
      final settings = AppSettings()
        ..defaultProductFormat = ProductFormat.tallCan
        ..defaultPurchaseSelection = 'type:pub';
      final repository = await _openSheet(tester, settings: settings);

      final draft = await save(tester, repository);
      expect(draft.productFormat, ProductFormat.tallCan);
      expect(draft.purchaseLocationType, PurchaseLocationType.pub);
      expect(draft.purchaseLocation, '');
    });

    testWidgets('a default saved place fills in Bought at', (tester) async {
      final settings = AppSettings()
        ..customPurchaseLocations = ['Corner Store']
        ..defaultPurchaseSelection = 'saved:Corner Store';
      final repository = await _openSheet(tester, settings: settings);

      final draft = await save(tester, repository);
      expect(draft.purchaseLocation, 'Corner Store');
    });

    testWidgets('a default place that was deleted leaves Bought at empty', (tester) async {
      final settings = AppSettings()..defaultPurchaseSelection = 'saved:Gone Shop';
      final repository = await _openSheet(tester, settings: settings);

      final draft = await save(tester, repository);
      expect(draft.purchaseLocation, '');
      expect(draft.purchaseLocationType, PurchaseLocationType.other);
      expect(tester.takeException(), isNull);
    });

    testWidgets('editing a beer keeps its own serving size and place', (tester) async {
      final settings = AppSettings()
        ..defaultProductFormat = ProductFormat.pint
        ..defaultPurchaseSelection = 'type:brewery';
      final repository = await _openSheet(tester, initial: _existing, settings: settings);

      final draft = await save(tester, repository);
      expect(draft.productFormat, ProductFormat.can);
      expect(draft.purchaseLocationType, PurchaseLocationType.pub);
    });
  });

  for (final (platform, hint) in [(TargetPlatform.android, 'Tap to capture'), (TargetPlatform.linux, 'Click to choose')]) {
    testWidgets('the empty photo tile suits ${platform.name}', variant: TargetPlatformVariant.only(platform), (tester) async {
      await _openSheet(tester);
      expect(find.text(hint), findsOneWidget);
    });
  }

  testWidgets('a new beer has no delete button', (tester) async {
    await _openSheet(tester);

    expect(find.widgetWithText(NeonButton, 'DELETE BEER'), findsNothing);
  });

  testWidgets('delete asks first, and cancel keeps the beer', (tester) async {
    final repository = await _openSheet(tester, initial: _existing);

    await _tapVisible(tester, find.widgetWithText(NeonButton, 'DELETE BEER'));
    expect(find.text('Delete beer?'), findsOneWidget);
    expect(find.textContaining('Sunset Hazy IPA'), findsWidgets);

    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();

    expect(repository.deletes, isEmpty);
    expect(find.byType(BeerEditorSheet), findsOneWidget);
  });

  testWidgets('confirming delete removes the beer and closes the sheet', (tester) async {
    final repository = await _openSheet(tester, initial: _existing);

    await _tapVisible(tester, find.widgetWithText(NeonButton, 'DELETE BEER'));
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(repository.deletes, ['beer-1']);
    expect(repository.saves, isEmpty);
    expect(find.byType(BeerEditorSheet), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('flavor picker opens, picks a flavor, and feeds the draft', (tester) async {
    final repository = await _openSheet(tester);

    await _tapVisible(tester, find.widgetWithText(NeonButton, 'CHOOSE'));
    expect(find.widgetWithText(SprayHeader, 'FLAVOR PROFILES'), findsOneWidget);
    expect(tester.takeException(), isNull);
    final picker = find.ancestor(of: find.text('Pick up to 3 flavors for the front card.'), matching: find.byType(SafeArea)).first;
    _expectAllTextHasFont(tester, picker);

    await _tapVisible(tester, find.text(flavorProfileLabel('citrus')));
    expect(find.widgetWithText(NeonButton, 'DONE 1 OF 3'), findsOneWidget);
    _expectStencilTextHasFallback(tester, picker);
    await _tapVisible(tester, find.widgetWithText(NeonButton, 'DONE 1 OF 3'));

    expect(find.widgetWithText(SprayHeader, 'FLAVOR PROFILES'), findsNothing);
    await _tapVisible(tester, find.widgetWithText(NeonButton, 'SAVE BEER'));
    expect(repository.saves.single.draft.flavorProfiles, ['citrus']);
  });

  testWidgets('flavor picker cancel leaves the selection unchanged', (tester) async {
    final repository = await _openSheet(tester, initial: _existing);

    await _tapVisible(tester, find.widgetWithText(NeonButton, 'CHOOSE'));
    await _tapVisible(tester, find.widgetWithText(NeonButton, 'CANCEL'));

    await _tapVisible(tester, find.widgetWithText(NeonButton, 'SAVE BEER'));
    expect(repository.saves.single.draft.flavorProfiles, ['citrus', 'hop']);
  });

  group('photo framing', () {
    /// A solid red PNG of [size] in a temp file, removed after the test.
    Future<String> writePhoto(WidgetTester tester, Size size) async {
      return (await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        Canvas(recorder).drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFF0000));
        final image = await recorder.endRecording().toImage(size.width.toInt(), size.height.toInt());
        final png = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
        final dir = await Directory.systemTemp.createTemp('pintdex_photo');
        addTearDown(() => dir.deleteSync(recursive: true));
        return (File('${dir.path}/photo.png')..writeAsBytesSync(png)).path;
      }))!;
    }

    /// Decodes [path] into the image cache in real time, so the editor finds it
    /// loaded (file reads started under the fake test clock never finish).
    Future<void> cachePhoto(WidgetTester tester, String path) async {
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() => precacheImage(FileImage(File(path)), tester.element(find.byType(SizedBox))));
    }

    // The photo's pixel size loads from disk; let that finish, then bring the
    // photo to the middle of the sheet, clear of the header.
    Future<void> settleImage(WidgetTester tester) async {
      await tester.pumpAndSettle();
      await tester.runAsync(() => Scrollable.ensureVisible(tester.element(find.byType(FramedPhoto)), alignment: 0.5));
      await tester.pumpAndSettle();
    }

    testWidgets('dragging a tall photo up frames it instead of scrolling the sheet', (tester) async {
      final path = await writePhoto(tester, const Size(60, 400));
      await cachePhoto(tester, path);
      final repository = await _openSheet(tester, initial: _existing.copyWith(imagePath: path));
      await settleImage(tester);
      final photo = find.byType(FramedPhoto);
      expect(photo, findsOneWidget);

      final scroll = tester.state<ScrollableState>(find.ancestor(of: photo, matching: find.byType(Scrollable)).first).position;
      final scrolledBefore = scroll.pixels;
      await tester.drag(photo, const Offset(0, -40));
      await tester.pumpAndSettle();
      expect(scroll.pixels, scrolledBefore, reason: 'the drag scrolled the sheet instead of moving the photo');

      await _tapVisible(tester, find.widgetWithText(NeonButton, 'SAVE BEER'));
      final draft = repository.saves.single.draft;
      // Dragging up reveals the lower part: alignment moves towards +1, never past it.
      expect(draft.imageOffsetY, greaterThan(0));
      expect(draft.imageOffsetY, lessThanOrEqualTo(1));
      // A tall photo fills the frame's width exactly, so it can't move sideways.
      expect(draft.imageOffsetX, 0);
      expect(draft.imageScale, 1);
    });

    testWidgets('the photo shows through the frame window, the same shape as on the card', (tester) async {
      final path = await writePhoto(tester, const Size(300, 300));
      await cachePhoto(tester, path);
      await _openSheet(tester, initial: _existing.copyWith(imagePath: path));
      await settleImage(tester);

      final frame = tester.getRect(find.byKey(const ValueKey('photo-frame')));
      final window = tester.getRect(find.byType(FramedPhoto));
      // The frame art fills the tile, which has the card frame's 180:304 shape.
      expect(frame.width / frame.height, closeTo(photoFrameWidth / photoFrameHeight, 0.01));
      // The photo sits inside it, 20 units in on every side: 140:264, as on the card.
      expect(window.left - frame.left, closeTo(frame.width * photoFrameInset / photoFrameWidth, 0.5));
      expect(frame.right - window.right, closeTo(frame.width * photoFrameInset / photoFrameWidth, 0.5));
      expect(window.top - frame.top, closeTo(frame.height * photoFrameInset / photoFrameHeight, 0.5));
      expect(frame.bottom - window.bottom, closeTo(frame.height * photoFrameInset / photoFrameHeight, 0.5));
      final editorShape = window.width / window.height;
      expect(editorShape, closeTo(140 / 264, 0.01));

      // The card's photo window has the same shape, so the framing matches.
      // (A fresh tree: reusing the app would keep the editor sheet open.)
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: Center(child: SizedBox(width: 300, child: BeerLabelCard(beer: _existing.copyWith(imagePath: path))))),
      ));
      await tester.pump();
      final card = tester.getRect(find.byType(FramedPhoto));
      expect(card.width / card.height, closeTo(editorShape, 0.01));
    });

    testWidgets('the mouse wheel zooms the photo and does not scroll the sheet', (tester) async {
      final path = await writePhoto(tester, const Size(300, 300));
      await cachePhoto(tester, path);
      final repository = await _openSheet(tester, initial: _existing.copyWith(imagePath: path));
      await settleImage(tester);
      final photo = find.byType(FramedPhoto);
      final scroll = tester.state<ScrollableState>(find.ancestor(of: photo, matching: find.byType(Scrollable)).first).position;
      final scrolledBefore = scroll.pixels;

      final mouse = TestPointer(1, PointerDeviceKind.mouse);
      mouse.hover(tester.getCenter(photo));
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, -200)));
      await tester.pumpAndSettle();
      expect(scroll.pixels, scrolledBefore, reason: 'the wheel scrolled the sheet instead of zooming');

      await _tapVisible(tester, find.widgetWithText(NeonButton, 'SAVE BEER'));
      expect(repository.saves.single.draft.imageScale, greaterThan(1));
    });

    testWidgets('the mouse wheel cannot zoom past the limits', (tester) async {
      final path = await writePhoto(tester, const Size(300, 300));
      await cachePhoto(tester, path);
      final repository = await _openSheet(tester, initial: _existing.copyWith(imagePath: path));
      await settleImage(tester);

      final mouse = TestPointer(1, PointerDeviceKind.mouse);
      mouse.hover(tester.getCenter(find.byType(FramedPhoto)));
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, -5000)));
      await tester.pumpAndSettle();

      await _tapVisible(tester, find.widgetWithText(NeonButton, 'SAVE BEER'));
      expect(repository.saves.single.draft.imageScale, framedPhotoMaxScale);
    });

    for (final (platform, hint) in [(TargetPlatform.android, 'Drag / pinch to frame'), (TargetPlatform.linux, 'Drag / scroll to frame')]) {
      testWidgets('the framing hint suits ${platform.name}', variant: TargetPlatformVariant.only(platform), (tester) async {
        final path = await writePhoto(tester, const Size(300, 300));
        await cachePhoto(tester, path);
        await _openSheet(tester, initial: _existing.copyWith(imagePath: path));
        await settleImage(tester);
        expect(find.text(hint), findsOneWidget);
      });
    }

    testWidgets('a tap on the photo still offers to pick another one', (tester) async {
      final path = await writePhoto(tester, const Size(60, 400));
      await cachePhoto(tester, path);
      await _openSheet(tester, initial: _existing.copyWith(imagePath: path));
      await settleImage(tester);
      await tester.tap(find.byType(FramedPhoto));
      await tester.pumpAndSettle();
      expect(find.text('Choose photo'), findsOneWidget);
    });
  });
}
