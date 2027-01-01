import 'package:beer_tracker/main.dart';
import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/widgets/beer_editor_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final BeerEntry _saved = BeerEntry(
  id: 'saved',
  title: 'Red Fox',
  imagePath: '',
  imageScale: 1,
  imageOffsetX: 0,
  imageOffsetY: 0,
  type: BeerType.sour,
  sweetnessRating: 3,
  bitternessRating: 3,
  bodyRating: 3,
  acidityRating: 3,
  overallRating: 8,
  brewery: '',
  style: '',
  abv: null,
  ibu: null,
  notes: '',
  flavorProfiles: const [],
  purchaseLocationType: PurchaseLocationType.values.first,
  purchaseLocation: '',
  purchaseDate: null,
  productFormat: ProductFormat.values.first,
  pricePerUnit: null,
  totalCost: null,
  favorite: false,
  drinkHistory: [DateTime(2026, 10, 1)],
  createdAt: DateTime(2026, 10, 1),
);

class _Repository extends BeerRepository {
  _Repository(this.draft) : super(seedEntries: [_saved]);

  final Map<String, dynamic>? draft;

  @override
  Future<Map<String, dynamic>?> readEditorDraft() async => draft;
}

/// [photo] is the one the camera took while the app was gone. Android has it
/// ready only after the app has asked [early] times. Returns the questions asked.
Future<List<String>> _start(WidgetTester tester, Map<String, dynamic>? draft, {String? photo, int early = 0, bool errors = false}) async {
  const picker = MethodChannel('plugins.flutter.io/image_picker');
  final messenger = tester.binding.defaultBinaryMessenger;
  final asked = <String>[];
  messenger.setMockMethodCallHandler(picker, (call) async {
    asked.add(call.method);
    if (errors && asked.length <= early) throw PlatformException(code: 'not ready');
    return photo != null && asked.length > early ? {'type': 'image', 'path': photo, 'pathList': [photo]} : null;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(picker, null));
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final settings = AppSettings()..lastSeenAppVersion = appVersion;
  await tester.pumpWidget(AppSettingsScope(
    settings: settings,
    child: MaterialApp(theme: buildPintDexTheme(), home: BeerHomePage(repository: _Repository(draft), settings: settings)),
  ));
  await tester.pumpAndSettle();
  return asked;
}

void main() {
  BeerEditorSheet editor(WidgetTester tester) => tester.widget<BeerEditorSheet>(find.byType(BeerEditorSheet));

  testWidgets('a normal start opens no card', (tester) async {
    await _start(tester, null);
    expect(find.byType(BeerEditorSheet), findsNothing);
  });

  testWidgets('a half-filled new beer opens again after a restart', (tester) async {
    await _start(tester, {'beerId': null, 'type': 'stout'});
    expect(editor(tester).initial, isNull);
    expect(editor(tester).draft!['type'], 'stout');
  });

  testWidgets('changes to a saved beer open on that beer, not as a new one', (tester) async {
    await _start(tester, {'beerId': 'saved', 'type': 'stout'});
    expect(editor(tester).initial?.id, 'saved');
  });

  group('a photo taken while the app was gone', () {
    final android = TargetPlatformVariant.only(TargetPlatform.android);
    const waiting = {'beerId': null, 'type': 'stout', 'photo': null, 'awaitingPhoto': true};
    Finder photoHint() => find.textContaining('Photo: drag');

    for (final early in [0, 1, 8, 40]) {
      testWidgets('comes back when Android has it after $early questions', variant: android, (tester) async {
        await _start(tester, waiting, photo: '/cache/new.jpg', early: early);
        expect(find.byType(BeerEditorSheet), findsOneWidget, reason: 'the card does not wait for the photo');
        await tester.pump(const Duration(seconds: 1));
        for (var i = 0; i < 60; i++) {
          await tester.pump(const Duration(milliseconds: 250));
        }
        expect(photoHint(), findsOneWidget);
      });
    }

    testWidgets('comes back even if the first questions fail', variant: android, (tester) async {
      await _start(tester, waiting, photo: '/cache/new.jpg', early: 5, errors: true);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      expect(photoHint(), findsOneWidget);
    });

    testWidgets('a cancelled camera leaves the card as it was and stops asking', variant: android, (tester) async {
      final asked = await _start(tester, waiting);
      for (var i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      final count = asked.length;
      expect(count, 60);
      await tester.pump(const Duration(seconds: 5));
      expect(asked, hasLength(count));
      expect(photoHint(), findsNothing);
    });

    testWidgets('an old photo never lands on a card that did not ask for one', variant: android, (tester) async {
      final asked = await _start(tester, {'beerId': 'saved', 'awaitingPhoto': false}, photo: '/cache/old.jpg');
      await tester.pump(const Duration(seconds: 2));
      expect(asked, isEmpty);
      expect(photoHint(), findsNothing);
    });

    testWidgets('closing the card early stops asking', variant: android, (tester) async {
      final asked = await _start(tester, waiting);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Throw away'));
      await tester.pumpAndSettle();
      final count = asked.length;
      await tester.pump(const Duration(seconds: 3));
      expect(asked, hasLength(count));
    });
  });
}
