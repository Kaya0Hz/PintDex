import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/widgets/beer_bottle_rating.dart';
import 'package:beer_tracker/widgets/beer_editor_sheet.dart';
import 'package:beer_tracker/widgets/grunge/grunge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records the draft instead of writing to the app support directory,
/// which needs path_provider and is unavailable in widget tests.
class _RecordingRepository extends BeerRepository {
  _RecordingRepository() : super(seedEntries: const []);

  final List<({BeerEntry? existing, BeerDraft draft})> saves = [];

  @override
  Future<void> upsertBeer({BeerEntry? existing, required BeerDraft draft}) async {
    saves.add((existing: existing, draft: draft));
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

/// Characters the Army Rust stencil font actually contains
/// (`fc-query --format='%{charset}' 'assets/fonts/ARMY RUST.ttf'`).
/// Anything else falls back to Roboto on device.
bool _armyRustHasGlyph(int code) =>
    code == 0x20 ||
    code == 0x21 ||
    code == 0x23 ||
    code == 0x24 ||
    code == 0x26 ||
    code == 0x2C ||
    code == 0x2E ||
    (code >= 0x30 && code <= 0x39) ||
    code == 0x3F ||
    (code >= 0x41 && code <= 0x5A) ||
    (code >= 0x61 && code <= 0x7A) ||
    code == 0xA0;

void _expectStencilTextHasGlyphs(WidgetTester tester, Finder root) {
  final texts = tester.widgetList<RichText>(find.descendant(of: root, matching: find.byType(RichText)));
  for (final text in texts) {
    if (text.text.style?.fontFamily != 'Army Rust') continue;
    final plain = text.text.toPlainText();
    final missing = plain.runes.where((code) => !_armyRustHasGlyph(code)).map(String.fromCharCode).toSet();
    expect(missing, isEmpty, reason: 'Army Rust cannot draw $missing in "$plain"');
  }
}

void main() {
  // A tap that misses its target must fail the test, not just warn.
  setUp(() => WidgetController.hitTestWarningShouldBeFatal = true);
  tearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);

  testWidgets('new beer renders the grunge sheet without errors', (tester) async {
    await _openSheet(tester);

    expect(tester.takeException(), isNull);
    expect(find.widgetWithText(SprayHeader, 'Add beer'), findsOneWidget);
    for (final title in ['Beer', 'Label & specs', 'Ratings', 'Flavors', 'Purchase details']) {
      expect(find.widgetWithText(GrungePanel, title), findsOneWidget, reason: title);
    }
    expect(find.byType(GrungeBackground), findsOneWidget);
    expect(find.byType(NeonButton), findsWidgets);
  });

  testWidgets('existing beer renders its values without errors', (tester) async {
    await _openSheet(tester, initial: _existing);

    expect(tester.takeException(), isNull);
    expect(find.widgetWithText(SprayHeader, 'Edit beer'), findsOneWidget);
    expect(find.text('Sunset Hazy IPA'), findsOneWidget);
    expect(find.text('Hopline Brewing'), findsOneWidget);
    expect(find.text('Citrus'), findsOneWidget);
  });

  testWidgets('quick guide expands without ListTile assertions', (tester) async {
    await _openSheet(tester);

    await _tapVisible(tester, find.text('Quick guide'));
    expect(tester.takeException(), isNull);
    expect(find.text('Body: how thick, heavy, or full it feels.'), findsOneWidget);
  });

  testWidgets('every label in the sheet uses an app font', (tester) async {
    await _openSheet(tester, initial: _existing);
    await _tapVisible(tester, find.text('Quick guide'));

    _expectAllTextHasFont(tester, find.byType(BeerEditorSheet));
    _expectStencilTextHasGlyphs(tester, find.byType(BeerEditorSheet));
    expect(find.widgetWithText(NeonButton, 'Bought Thu, Oct 1'), findsOneWidget);
  });

  testWidgets('saving sends the edited draft and closes the sheet', (tester) async {
    final repository = await _openSheet(tester);

    await tester.enterText(find.widgetWithText(TextField, 'Beer title'), 'Forest Sour');
    await _tapVisible(tester, find.widgetWithText(ChoiceChip, 'Sour'));
    // First bottle of the overall row (the last rating on the sheet).
    final overall = find.byType(BeerBottleRating).last;
    await _tapVisible(tester, find.descendant(of: overall, matching: find.byType(InkWell)).first);
    await tester.enterText(find.widgetWithText(TextField, 'Brewery'), 'Moss Works');

    await _tapVisible(tester, find.widgetWithText(NeonButton, 'Save beer'));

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

    await _tapVisible(tester, find.widgetWithText(NeonButton, 'Save beer'));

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

  testWidgets('flavor picker opens, picks a flavor, and feeds the draft', (tester) async {
    final repository = await _openSheet(tester);

    await _tapVisible(tester, find.widgetWithText(NeonButton, 'Choose'));
    expect(find.widgetWithText(SprayHeader, 'Flavor profiles'), findsOneWidget);
    expect(tester.takeException(), isNull);
    final picker = find.ancestor(of: find.text('Pick up to 3 flavors for the front card.'), matching: find.byType(SafeArea)).first;
    _expectAllTextHasFont(tester, picker);

    await _tapVisible(tester, find.text(flavorProfileLabel('citrus')));
    expect(find.widgetWithText(NeonButton, 'Done 1 of 3'), findsOneWidget);
    _expectStencilTextHasGlyphs(tester, picker);
    await _tapVisible(tester, find.widgetWithText(NeonButton, 'Done 1 of 3'));

    expect(find.widgetWithText(SprayHeader, 'Flavor profiles'), findsNothing);
    await _tapVisible(tester, find.widgetWithText(NeonButton, 'Save beer'));
    expect(repository.saves.single.draft.flavorProfiles, ['citrus']);
  });

  testWidgets('flavor picker cancel leaves the selection unchanged', (tester) async {
    final repository = await _openSheet(tester, initial: _existing);

    await _tapVisible(tester, find.widgetWithText(NeonButton, 'Choose'));
    await _tapVisible(tester, find.widgetWithText(NeonButton, 'Cancel'));

    await _tapVisible(tester, find.widgetWithText(NeonButton, 'Save beer'));
    expect(repository.saves.single.draft.flavorProfiles, ['citrus', 'hop']);
  });
}
