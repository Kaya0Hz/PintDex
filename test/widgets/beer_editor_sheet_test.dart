import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/widgets/beer_editor_sheet.dart';
import 'package:beer_tracker/widgets/beer_label_card.dart';
import 'package:beer_tracker/widgets/flavor_picker_sheet.dart';
import 'package:beer_tracker/widgets/framed_photo.dart';
import 'package:beer_tracker/widgets/grunge/grunge.dart';
import 'package:flutter/gestures.dart';
import 'package:beer_tracker/widgets/grunge/board_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records the draft instead of writing to the app support directory,
/// which needs path_provider and is unavailable in widget tests.
class _RecordingRepository extends BeerRepository {
  _RecordingRepository() : super(seedEntries: const []);

  final List<({BeerEntry? existing, BeerDraft draft})> saves = [];
  final List<String> deletes = [];
  Map<String, dynamic>? draft;

  @override
  Future<void> saveEditorDraft(Map<String, dynamic> draft) async => this.draft = jsonDecode(jsonEncode(draft)) as Map<String, dynamic>;

  @override
  Future<void> clearEditorDraft() async => draft = null;
  Object? failSaveWith;

  /// Holds saves and deletes up until it completes.
  Completer<void>? hold;

  @override
  Future<void> upsertBeer({BeerEntry? existing, required BeerDraft draft}) async {
    if (failSaveWith != null) throw failSaveWith!;
    await hold?.future;
    saves.add((existing: existing, draft: draft));
  }

  @override
  Future<void> deleteBeer(String id) async {
    await hold?.future;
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
Future<_RecordingRepository> _openSheet(WidgetTester tester, {BeerEntry? initial, AppSettings? settings, Map<String, dynamic>? draft}) async {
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
              builder: (context) => BeerEditorSheet(repository: repository, settings: appSettings, initial: initial, draft: draft),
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

/// Save on whichever side of the card is up.
Finder get _saveButton => find.text('SAVE').hitTestable();

Future<void> _save(WidgetTester tester) => _tapVisible(tester, _saveButton);

Future<void> _flip(WidgetTester tester) => _tapVisible(tester, find.text('FLIP').hitTestable());

Future<void> _tapSpot(WidgetTester tester, String name) => _tapVisible(tester, find.byKey(ValueKey('edit-$name')));

Future<void> _closeSlip(WidgetTester tester) => _tapVisible(tester, find.widgetWithText(TextButton, 'Done'));

/// Taps a spot on the card's front, types on the slip and closes it.
Future<void> _fill(WidgetTester tester, String name, String text) async {
  await _tapSpot(tester, name);
  await tester.enterText(find.byType(TextField), text);
  await _closeSlip(tester);
}

Future<void> _openPurchase(WidgetTester tester) async {
  await _flip(tester);
  await _tapSpot(tester, 'purchase');
}

Future<void> _openDrinks(WidgetTester tester) async {
  await _flip(tester);
  await _tapSpot(tester, 'drinks');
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

  testWidgets('large text on a small phone stays inside the card, front and back', (tester) async {
    await _openSheet(tester);
    tester.view.physicalSize = const Size(320, 640) * tester.view.devicePixelRatio;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final hint = tester.getRect(find.textContaining('anything on the card'));
    expect(hint.left, greaterThanOrEqualTo(0));
    expect(hint.right, lessThanOrEqualTo(320));
    await _fill(tester, 'style', 'Hazy IPA');
    expect(tester.takeException(), isNull);
    await _flip(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new beer starts as a blank card with spots to fill in', (tester) async {
    await _openSheet(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('NEW BEER'), findsOneWidget);
    expect(find.byType(BeerLabelCard), findsOneWidget);
    expect(find.text('NAME YOUR BEER'), findsOneWidget);
    for (final spot in ['title', 'abv', 'ibu', 'brewery', 'style', 'flavors']) {
      expect(find.byKey(ValueKey('edit-$spot')), findsOneWidget, reason: spot);
    }
    await _flip(tester);
    expect(tester.takeException(), isNull);
    for (final spot in ['purchase', 'notes', 'drinks']) {
      expect(find.byKey(ValueKey('edit-$spot')).hitTestable(), findsOneWidget, reason: spot);
    }
  });

  testWidgets('a tap on the bare card does not flip it', (tester) async {
    await _openSheet(tester);
    await tester.tapAt(tester.getTopLeft(find.byType(BeerLabelCard)) + const Offset(8, 200));
    await tester.pumpAndSettle();
    expect(find.text('BEER SCORECARD'), findsNothing);
  });

  testWidgets('Next walks through the lines on the front', (tester) async {
    final repository = await _openSheet(tester);
    await _tapSpot(tester, 'title');
    for (final text in ['Forest Sour', '6.5', '12', 'Moss Works']) {
      await tester.enterText(find.byType(TextField), text);
      await _tapVisible(tester, find.widgetWithText(TextButton, 'Next'));
    }
    await tester.enterText(find.byType(TextField), 'Wild ale');
    expect(find.widgetWithText(TextButton, 'Next'), findsNothing);
    await _closeSlip(tester);
    expect(find.text('FOREST SOUR'), findsOneWidget);
    await _save(tester);
    final draft = repository.saves.single.draft;
    expect((draft.title, draft.abv, draft.ibu, draft.brewery, draft.style), ('Forest Sour', 6.5, 12, 'Moss Works', 'Wild ale'));
  });

  testWidgets('sliding over the mugs scores, and stays within 1 to 10', (tester) async {
    final repository = await _openSheet(tester);
    await _flip(tester);
    final mugs = find.byKey(const ValueKey('score-bitter'));
    final rect = tester.getRect(mugs);
    await tester.dragFrom(rect.centerLeft + const Offset(4, 0), Offset(rect.width + 60, 0));
    await tester.pumpAndSettle();
    expect(find.text('10/10'), findsOneWidget);
    await tester.dragFrom(rect.center, Offset(-rect.width, 0));
    await tester.pumpAndSettle();
    await _save(tester);
    expect(repository.saves.single.draft.bitternessRating, 1);
  });

  testWidgets('a short window scrolls instead of overflowing', (tester) async {
    await _openSheet(tester);
    tester.view.physicalSize = const Size(700, 400) * 2;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _tapVisible(tester, find.text('SAVE'));
    expect(find.byType(BeerEditorSheet), findsNothing);
  });

  testWidgets('notes accept up to the card limit', (tester) async {
    await _openSheet(tester);
    await _flip(tester);
    await _tapSpot(tester, 'notes');
    final notes = tester.widget<TextField>(find.byType(TextField));
    expect(notes.maxLength, beerNotesMaxLength);
    expect(beerNotesMaxLength, 70);
  });

  group('number fields', () {
    Finder field(String label) => find.widgetWithText(TextField, label);

    testWidgets('a comma works as the decimal mark', (tester) async {
      final repository = await _openSheet(tester);
      await _fill(tester, 'abv', '6,5');
      await _openPurchase(tester);
      await tester.enterText(field('Price per unit'), '2,50');
      await tester.enterText(field('Total cost'), '12.99');
      await _closeSlip(tester);
      await _save(tester);
      final draft = repository.saves.single.draft;
      expect(draft.abv, 6.5);
      expect(draft.pricePerUnit, 2.5);
      expect(draft.totalCost, 12.99);
    });

    testWidgets('empty number fields save as blank', (tester) async {
      final repository = await _openSheet(tester);
      await _save(tester);
      expect(repository.saves.single.draft.abv, isNull);
      expect(find.text('CHECK THESE NUMBERS'), findsNothing);
    });

    for (final bad in ['1e999', '-5', 'abc']) {
      testWidgets('"$bad" is refused and names the field, and the form stays open', (tester) async {
        final repository = await _openSheet(tester);
        await _fill(tester, 'ibu', bad);
        await _save(tester);
        expect(repository.saves, isEmpty);
        expect(find.text('CHECK THESE NUMBERS'), findsOneWidget);
        expect(find.textContaining('IBU: use a plain number'), findsOneWidget);
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(find.byType(BeerEditorSheet), findsOneWidget);
        expect(find.text('SAVING...'), findsNothing);
      });
    }

    testWidgets('a failed save says so and lets you try again', (tester) async {
      final repository = await _openSheet(tester);
      repository.failSaveWith = Exception('disk full');
      await _save(tester);
      expect(find.text('COULD NOT SAVE THIS BEER'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.byType(BeerEditorSheet), findsOneWidget);

      repository.failSaveWith = null;
      await _save(tester);
      expect(repository.saves, hasLength(1));
      expect(find.byType(BeerEditorSheet), findsNothing);
    });
  });

  testWidgets('the beer title stops at the limit the card can show', (tester) async {
    await _openSheet(tester);
    await _tapSpot(tester, 'title');
    final title = find.byType(TextField);
    expect(beerTitleMaxLength, 40);
    expect(tester.widget<TextField>(title).maxLength, beerTitleMaxLength);
    await tester.enterText(title, List.filled(50, 'a').join());
    await tester.pump();
    expect(tester.widget<TextField>(title).controller!.text.length, beerTitleMaxLength);
  });

  testWidgets('existing beer renders its values without errors', (tester) async {
    await _openSheet(tester, initial: _existing);

    expect(tester.takeException(), isNull);
    expect(find.text('EDIT BEER'), findsOneWidget);
    expect(find.text('SUNSET HAZY IPA'), findsOneWidget);
    expect(find.text('Hopline Brewing'), findsOneWidget);
    expect(find.text('Citrus'), findsOneWidget);
  });

  testWidgets('the back explains what the scores mean', (tester) async {
    await _openSheet(tester);
    await _flip(tester);
    await _tapVisible(tester, find.textContaining('What do they mean?'));
    expect(tester.takeException(), isNull);
    expect(find.text('Body: how thick, heavy, or full it feels.'), findsOneWidget);
  });

  testWidgets('every label in the sheet uses an app font', (tester) async {
    await _openSheet(tester, initial: _existing);
    _expectAllTextHasFont(tester, find.byType(BeerEditorSheet));
    await _openPurchase(tester);
    _expectAllTextHasFont(tester, find.byType(BottomSheet).last);
    _expectAllTextHasFont(tester, find.byType(BeerEditorSheet));
    _expectStencilTextHasFallback(tester, find.byType(BeerEditorSheet));
    expect(find.widgetWithText(OutlinedButton, '1 Oct 2026'), findsOneWidget);
  });

  testWidgets('saving sends the edited draft and closes the sheet', (tester) async {
    final repository = await _openSheet(tester);

    await _fill(tester, 'title', 'Forest Sour');
    await _tapVisible(tester, find.byKey(const ValueKey('type-sour')));
    await _fill(tester, 'brewery', 'Moss Works');
    await _flip(tester);
    await tester.tapAt(tester.getRect(find.byKey(const ValueKey('score-overall'))).centerLeft + const Offset(4, 0));
    await tester.pumpAndSettle();
    await _save(tester);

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

    await _save(tester);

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
    final purchaseButton = find.byKey(const ValueKey('purchase-date'));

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
      if (find.widgetWithText(TextButton, 'Done').evaluate().isNotEmpty) await _closeSlip(tester);
      await _save(tester);
      return repository.saves.single.draft;
    }

    testWidgets('skipping the time keeps just the day', (tester) async {
      final repository = await _openSheet(tester, initial: _existing);
      await _openPurchase(tester);

      await pickThe15th(tester);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      expect(find.descendant(of: purchaseButton, matching: find.text('15 Oct 2026')), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Add time'), findsOneWidget);
      expect((await save(tester, repository)).purchaseDate, DateTime(2026, 10, 15));
    });

    testWidgets('a picked time is saved and shown on the button', (tester) async {
      final repository = await _openSheet(tester, initial: _existing.copyWith(purchaseDate: DateTime(2026, 10, 1, 18, 30)));
      await _openPurchase(tester);
      expect(find.descendant(of: purchaseButton, matching: find.text('1 Oct 2026')), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'At 6:30 PM'), findsOneWidget);

      await pickThe15th(tester);
      // The time picker starts at the beer's time; accept it.
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(find.descendant(of: purchaseButton, matching: find.text('15 Oct 2026')), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'At 6:30 PM'), findsOneWidget);
      expect((await save(tester, repository)).purchaseDate, DateTime(2026, 10, 15, 18, 30));
    });

    testWidgets('typing a time fits its window with large text', (tester) async {
      await _openSheet(tester, initial: _existing.copyWith(purchaseDate: DateTime(2026, 10, 1, 18, 30)));
      await _openPurchase(tester);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      await pickThe15th(tester);

      await tester.tap(find.byIcon(Icons.keyboard_outlined));
      await tester.pumpAndSettle();

      expect(find.text('Minute'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('changing the day and skipping the time keeps the old time', (tester) async {
      final repository = await _openSheet(tester, initial: _existing.copyWith(purchaseDate: DateTime(2026, 10, 1, 18, 30)));
      await _openPurchase(tester);

      await pickThe15th(tester);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      expect((await save(tester, repository)).purchaseDate, DateTime(2026, 10, 15, 18, 30));
    });

    testWidgets('the time can be changed on its own, without picking the day again', (tester) async {
      final repository = await _openSheet(tester, initial: _existing);
      await _openPurchase(tester);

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
      await _openPurchase(tester);

      await _tapVisible(tester, purchaseButton);
      await tester.tap(find.descendant(of: find.byType(DatePickerDialog), matching: find.text('Cancel')));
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

    final purchaseButton = find.byKey(const ValueKey('purchase-date'));

    Future<BeerDraft> save(WidgetTester tester, _RecordingRepository repository) async {
      if (find.widgetWithText(TextButton, 'Done').evaluate().isNotEmpty) await _closeSlip(tester);
      await _save(tester);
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
      await _openPurchase(tester);
      await _tapVisible(tester, purchaseButton);
      expect(tester.widget<DatePickerDialog>(find.byType(DatePickerDialog)).lastDate, DateTime(2026, 11, 10));
    });

    testWidgets('a beer that already has a future date still opens the picker, on today', (tester) async {
      await _openSheet(tester, initial: _existing.copyWith(purchaseDate: DateTime(2028, 1, 1)));
      await _openPurchase(tester);
      await _tapVisible(tester, purchaseButton);
      expect(tester.takeException(), isNull);
      expect(tester.widget<DatePickerDialog>(find.byType(DatePickerDialog)).initialDate, DateTime(2026, 11, 10));
    });

    testWidgets('a purchase time later today is refused and the day stays', (tester) async {
      final repository = await _openSheet(tester);
      await _openPurchase(tester);
      await _tapVisible(tester, purchaseButton);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await pickLaterToday(tester);

      expect(find.text('THAT TIME IS STILL TO COME'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect((await save(tester, repository)).purchaseDate, DateTime(2026, 11, 10));
    });

    testWidgets('a past drink later today is refused', (tester) async {
      final repository = await _openSheet(tester, initial: _existing);
      await _openDrinks(tester);
      final before = _existing.drinkHistory;
      await _tapVisible(tester, find.widgetWithText(OutlinedButton, 'Add a past drink'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await pickLaterToday(tester);

      expect(find.text('THAT TIME IS STILL TO COME'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect((await save(tester, repository)).drinkHistory, before);
    });

    testWidgets('a past drink earlier today is fine', (tester) async {
      final repository = await _openSheet(tester, initial: _existing);
      await _openDrinks(tester);
      await _tapVisible(tester, find.widgetWithText(OutlinedButton, 'Add a past drink'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(find.text('THAT TIME IS STILL TO COME'), findsNothing);
      expect((await save(tester, repository)).drinkHistory, [..._existing.drinkHistory, now]);
    });
  });

  group('drinks', () {
    Finder inDatePicker(String text) => find.descendant(of: find.byType(DatePickerDialog), matching: find.text(text));
    final removeButtons = find.byTooltip('Remove drink');

    Future<BeerDraft> save(WidgetTester tester, _RecordingRepository repository) async {
      if (find.widgetWithText(TextButton, 'Done').evaluate().isNotEmpty) await _closeSlip(tester);
      await _save(tester);
      return repository.saves.single.draft;
    }

    /// Adds a drink on the 1st of this month, skipping the time.
    Future<DateTime> addDrinkOnThe1st(WidgetTester tester) async {
      await _tapVisible(tester, find.widgetWithText(OutlinedButton, 'Add a past drink'));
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
      await _openDrinks(tester);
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
      await _openPurchase(tester);

      await _tapVisible(tester, find.byKey(const ValueKey('purchase-date')));
      // The 1st: the picker stops at today, so a later day may be greyed out.
      await tester.tap(inDatePicker('1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      final now = DateTime.now();
      final purchase = DateTime(now.year, now.month, 1);
      await _closeSlip(tester);
      await _tapSpot(tester, 'drinks');
      expect(find.textContaining('(purchase date)'), findsOneWidget);
      expect((await save(tester, repository)).drinkHistory, [purchase]);
    });

    testWidgets('an existing beer keeps its drinks when they are not touched', (tester) async {
      final repository = await _openSheet(tester, initial: _existing);
      await _openDrinks(tester);
      expect(find.text('1 drink'), findsOneWidget);
      expect(find.text('1 Oct 2026'), findsOneWidget);

      expect((await save(tester, repository)).drinkHistory, [DateTime(2026, 10, 1)]);
    });

    testWidgets('a past drink can be added, with only a day', (tester) async {
      final repository = await _openSheet(tester, initial: _existing.copyWith(drinkHistory: [DateTime(2025, 1, 5, 20, 15)]));
      await _openDrinks(tester);

      final added = await addDrinkOnThe1st(tester);

      expect(find.text('2 drinks'), findsOneWidget);
      expect((await save(tester, repository)).drinkHistory, [DateTime(2025, 1, 5, 20, 15), added]);
    });

    testWidgets('adding a drink to a new beer keeps its first drink', (tester) async {
      final repository = await _openSheet(tester);
      await _openDrinks(tester);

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
      await _openDrinks(tester);
      expect(find.text('3 drinks'), findsOneWidget);

      await _tapVisible(tester, removeButtons.first);

      expect(find.text('2 drinks'), findsOneWidget);
      expect((await save(tester, repository)).drinkHistory, [older, newer]);
    });

    testWidgets('removing the only drink of a new beer leaves none', (tester) async {
      final repository = await _openSheet(tester);
      await _openDrinks(tester);

      await _tapVisible(tester, removeButtons);

      expect(find.text('No drinks yet'), findsOneWidget);
      expect((await save(tester, repository)).drinkHistory, isEmpty);
    });

    testWidgets('long histories fold to the newest five', (tester) async {
      await _openSheet(tester, initial: _existing.copyWith(drinkHistory: [for (var d = 1; d <= 8; d++) DateTime(2025, 5, d)]));
      await _openDrinks(tester);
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
      if (find.widgetWithText(TextButton, 'Done').evaluate().isNotEmpty) await _closeSlip(tester);
      await _save(tester);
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

    expect(find.widgetWithText(TextButton, 'Delete beer'), findsNothing);
  });

  testWidgets('delete asks first, and cancel keeps the beer', (tester) async {
    final repository = await _openSheet(tester, initial: _existing);

    await _tapVisible(tester, find.widgetWithText(TextButton, 'Delete beer'));
    expect(find.text('DELETE BEER?'), findsOneWidget);
    expect(find.textContaining('Sunset Hazy IPA'), findsWidgets);

    await tester.tap(find.descendant(of: find.byType(BoardDialog), matching: find.text('Cancel')));
    await tester.pumpAndSettle();

    expect(repository.deletes, isEmpty);
    expect(find.byType(BeerEditorSheet), findsOneWidget);
  });

  testWidgets('confirming delete removes the beer and closes the sheet', (tester) async {
    final repository = await _openSheet(tester, initial: _existing);

    await _tapVisible(tester, find.widgetWithText(TextButton, 'Delete beer'));
    await tester.tap(find.widgetWithText(PaintStrip, 'Delete'));
    await tester.pumpAndSettle();

    expect(repository.deletes, ['beer-1']);
    expect(repository.saves, isEmpty);
    expect(find.byType(BeerEditorSheet), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final deleting in [true, false]) {
    final action = deleting ? 'delete' : 'save';

    testWidgets('nothing opens over the sheet while a $action is running', (tester) async {
      final repository = await _openSheet(tester, initial: _existing);
      repository.hold = Completer<void>();
      if (deleting) {
        await _tapVisible(tester, find.widgetWithText(TextButton, 'Delete beer'));
        await tester.tap(find.widgetWithText(PaintStrip, 'Delete'));
      } else {
        await tester.tap(_saveButton);
      }
      await tester.pumpAndSettle();

      await tester.tapAt(tester.getCenter(find.byKey(const ValueKey('edit-flavors'))));
      await tester.pumpAndSettle();
      expect(find.byType(FlavorPickerSheet), findsNothing);

      repository.hold!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(BeerEditorSheet), findsNothing);
      expect(find.text('open'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('going back while a $action is running closes only the sheet', (tester) async {
      final repository = await _openSheet(tester, initial: _existing);
      repository.hold = Completer<void>();
      if (deleting) {
        await _tapVisible(tester, find.widgetWithText(TextButton, 'Delete beer'));
        await tester.tap(find.widgetWithText(PaintStrip, 'Delete'));
        await tester.pumpAndSettle();
      } else {
        await tester.tap(_saveButton);
        await tester.pump();
      }

      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      // Finishes while the sheet is still sliding away.
      repository.hold!.complete();
      await tester.pumpAndSettle();

      expect(find.byType(BeerEditorSheet), findsNothing);
      expect(find.text('open'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a beer whose photo file is gone shows the empty photo', (tester) async {
    await _openSheet(tester, initial: _existing.copyWith(imagePath: '/gone/photo.jpg'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.descendant(of: find.byType(FramedPhoto), matching: find.byType(Image)), findsNWidgets(2));
  });

  testWidgets('flavor picker opens, picks a flavor, and feeds the draft', (tester) async {
    final repository = await _openSheet(tester);

    await _tapSpot(tester, 'flavors');
    expect(find.byType(FlavorPickerSheet), findsOneWidget);
    expect(tester.takeException(), isNull);
    _expectAllTextHasFont(tester, find.byType(FlavorPickerSheet));

    await _tapVisible(tester, find.byKey(const ValueKey('flavor-citrus')));
    await _tapVisible(tester, find.byKey(const ValueKey('flavors-done')));

    expect(find.byType(FlavorPickerSheet), findsNothing);
    await _save(tester);
    expect(repository.saves.single.draft.flavorProfiles, ['citrus']);
  });

  testWidgets('flavor picker cancel leaves the selection unchanged', (tester) async {
    final repository = await _openSheet(tester, initial: _existing);

    await _tapSpot(tester, 'flavors');
    await _tapVisible(tester, find.byKey(const ValueKey('flavor-apple')));
    await _tapVisible(tester, find.descendant(of: find.byType(FlavorPickerSheet), matching: find.text('Cancel')));

    await _save(tester);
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

      await _save(tester);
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

      await _save(tester);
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

      await _save(tester);
      expect(repository.saves.single.draft.imageScale, framedPhotoMaxScale);
    });

    for (final (platform, hint) in [(TargetPlatform.android, 'Photo: drag / pinch to frame'), (TargetPlatform.linux, 'Photo: drag / scroll to frame')]) {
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

  group('leaving a half-filled card', () {
    final sheet = find.byType(BeerEditorSheet);
    Future<void> back(WidgetTester tester) async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    for (final initial in [null, _existing]) {
      final kind = initial == null ? 'new' : 'saved';

      testWidgets('an untouched $kind beer closes at once', (tester) async {
        await _openSheet(tester, initial: initial);
        await back(tester);
        expect(sheet, findsNothing);
        expect(find.byType(BoardDialog), findsNothing);
      });

      testWidgets('a changed $kind beer asks first', (tester) async {
        final repository = await _openSheet(tester, initial: initial);
        await _fill(tester, 'title', 'Red Fox');

        await back(tester);
        expect(find.byType(BoardDialog), findsOneWidget);
        await tester.tap(find.text('Keep editing'));
        await tester.pumpAndSettle();
        expect(sheet, findsOneWidget);

        // Cancel and the space beside the sheet ask too.
        await _tapVisible(tester, find.text('Cancel').hitTestable());
        expect(find.byType(BoardDialog), findsOneWidget);
        await back(tester);
        expect(sheet, findsOneWidget, reason: 'back on the question keeps the card');

        await back(tester);
        await tester.tap(find.text(initial == null ? 'Throw away' : 'Undo'));
        await tester.pumpAndSettle();
        expect(sheet, findsNothing);
        expect(repository.saves, isEmpty);
      });
    }

    testWidgets('a change typed back again closes at once', (tester) async {
      await _openSheet(tester, initial: _existing);
      await _fill(tester, 'title', 'Other');
      await _fill(tester, 'title', _existing.title);
      await back(tester);
      expect(sheet, findsNothing);
    });

    testWidgets('saving never asks', (tester) async {
      final repository = await _openSheet(tester);
      await _fill(tester, 'title', 'Red Fox');
      await _save(tester);
      expect(sheet, findsNothing);
      expect(find.byType(BoardDialog), findsNothing);
      expect(repository.saves, hasLength(1));
    });
  });

  group('when Android ends the app', () {
    /// Sends the app to the background and back, and returns the draft kept.
    Map<String, dynamic>? hide(WidgetTester tester, _RecordingRepository repository) {
      for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      final kept = repository.draft;
      for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      return kept;
    }

    testWidgets('an untouched card leaves no draft', (tester) async {
      final repository = await _openSheet(tester);
      expect(hide(tester, repository), isNull);
    });

    testWidgets('everything filled in comes back and saves the same', (tester) async {
      final repository = await _openSheet(tester);
      await _tapVisible(tester, find.byKey(const ValueKey('type-stout')));
      await _fill(tester, 'title', 'Midnight');
      await _fill(tester, 'abv', '6,5');
      await _openPurchase(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Price per unit'), '4.50');
      await _closeSlip(tester);
      final draft = hide(tester, repository)!;
      await _save(tester);
      expect(repository.draft, isNull, reason: 'a saved beer needs no draft');
      final wanted = repository.saves.single.draft;

      await tester.pumpWidget(const SizedBox());
      final again = await _openSheet(tester, draft: draft);
      await _save(tester);
      final got = again.saves.single.draft;
      expect(
        [got.title, got.type, got.abv, got.pricePerUnit, got.overallRating, got.productFormat],
        [wanted.title, wanted.type, wanted.abv, wanted.pricePerUnit, wanted.overallRating, wanted.productFormat],
      );
      expect((got.title, got.type, got.abv, got.pricePerUnit), ('Midnight', BeerType.stout, 6.5, 4.5));
    });

    testWidgets('a restored card counts as changed', (tester) async {
      final first = await _openSheet(tester);
      await _fill(tester, 'title', 'Midnight');
      final draft = hide(tester, first)!;
      await tester.pumpWidget(const SizedBox());
      await _openSheet(tester, draft: draft);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(BoardDialog), findsOneWidget);
    });

    testWidgets('the draft says a photo is on its way only while the camera is open', (tester) async {
      const picker = MethodChannel('plugins.flutter.io/image_picker');
      final camera = Completer<String?>();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(picker, (call) => camera.future);
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(picker, null));
      final repository = await _openSheet(tester);
      await _tapVisible(tester, find.text('Add photo'));
      await tester.tap(find.text('Take photo'));
      await tester.pumpAndSettle();
      expect(repository.draft!['awaitingPhoto'], isTrue);

      camera.complete(null);
      await tester.pumpAndSettle();
      expect(hide(tester, repository)!['awaitingPhoto'], isFalse);
    });

    testWidgets('a new photo that is gone leaves the old photo framed as it was', (tester) async {
      final framed = _existing.copyWith(imageScale: 1.5, imageOffsetX: 0.2, imageOffsetY: 0.1);
      final repository = await _openSheet(tester, initial: framed, draft: {'photo': '/gone.jpg', 'photoFrame': [3.0, 0.9, 0.9], 'type': 'stout'});
      await _save(tester);
      final draft = repository.saves.single.draft;
      expect((draft.type, draft.image, draft.imageScale, draft.imageOffsetX, draft.imageOffsetY), (BeerType.stout, null, 1.5, 0.2, 0.1));
    });

    testWidgets('a broken draft still opens', (tester) async {
      await _openSheet(tester, draft: {'text': 5, 'type': 'cider', 'scores': ['a'], 'drinks': [1], 'photo': '/gone.jpg', 'photoFrame': [1], 'purchaseSelection': 'x', 'flavors': [3]});
      expect(tester.takeException(), isNull);
      expect(find.byType(BeerEditorSheet), findsOneWidget);
    });
  });

  group('a price that can mean two amounts', () {
    testWidgets('asks instead of guessing', (tester) async {
      final repository = await _openSheet(tester);
      await _openPurchase(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Price per unit'), '1,200');
      await _closeSlip(tester);
      await _save(tester);
      expect(find.textContaining('Write 1200, or 1.20'), findsOneWidget);
      expect(repository.saves, isEmpty);

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await _tapSpot(tester, 'purchase');
      await tester.enterText(find.widgetWithText(TextField, 'Price per unit'), '1200');
      await _closeSlip(tester);
      await _save(tester);
      expect(repository.saves.single.draft.pricePerUnit, 1200);
    });

    testWidgets('asks about the total cost too', (tester) async {
      final repository = await _openSheet(tester);
      await _openPurchase(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Total cost'), '12.500');
      await _closeSlip(tester);
      await _save(tester);
      expect(find.textContaining('Total cost: 12.500 can mean two amounts. Write 12500, or 12.50.'), findsOneWidget);
      expect(repository.saves, isEmpty);
    });

    testWidgets('a saved price like 4.333 does not get in the way', (tester) async {
      final repository = await _openSheet(tester, initial: _existing.copyWith(pricePerUnit: 4.333));
      await _fill(tester, 'title', 'Red Fox');
      await _save(tester);
      expect(repository.saves.single.draft.pricePerUnit, 4.333);
    });
  });
}
