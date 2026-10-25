import 'dart:io';
import 'dart:ui' as ui;

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/widgets/beer_bottle_rating.dart';
import 'package:beer_tracker/widgets/beer_editor_sheet.dart';
import 'package:beer_tracker/widgets/framed_photo.dart';
import 'package:beer_tracker/widgets/grunge/grunge.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records the draft instead of writing to the app support directory,
/// which needs path_provider and is unavailable in widget tests.
class _RecordingRepository extends BeerRepository {
  _RecordingRepository() : super(seedEntries: const []);

  final List<({BeerEntry? existing, BeerDraft draft})> saves = [];
  final List<String> deletes = [];

  @override
  Future<void> upsertBeer({BeerEntry? existing, required BeerDraft draft}) async {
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
Future<_RecordingRepository> _openSheet(WidgetTester tester, {BeerEntry? initial}) async {
  tester.view.physicalSize = const Size(412, 915) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  final repository = _RecordingRepository();
  final settings = AppSettings();
  await tester.pumpWidget(
    MaterialApp(
      theme: buildPintDexTheme(settings.themePreset),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (context) => BeerEditorSheet(repository: repository, settings: settings, initial: initial),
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
    expect(find.widgetWithText(NeonButton, 'BOUGHT OCT 1'), findsOneWidget);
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
    final purchaseButton = find.byWidgetPredicate((widget) => widget is NeonButton && widget.label.startsWith('Bought'));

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

      expect(tester.widget<NeonButton>(purchaseButton).label, 'Bought Oct 15');
      expect(find.widgetWithText(TextButton, 'Add time'), findsOneWidget);
      expect((await save(tester, repository)).purchaseDate, DateTime(2026, 10, 15));
    });

    testWidgets('a picked time is saved and shown on the button', (tester) async {
      final repository = await _openSheet(tester, initial: _existing.copyWith(purchaseDate: DateTime(2026, 10, 1, 18, 30)));
      expect(tester.widget<NeonButton>(purchaseButton).label, 'Bought Oct 1');
      expect(find.widgetWithText(TextButton, 'At 6:30 PM'), findsOneWidget);

      await pickThe15th(tester);
      // The time picker starts at the beer's time; accept it.
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(tester.widget<NeonButton>(purchaseButton).label, 'Bought Oct 15');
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
