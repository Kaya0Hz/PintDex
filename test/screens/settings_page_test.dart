import 'dart:convert';
import 'dart:io';

import 'package:beer_tracker/screens/settings_page.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/widgets/grunge/grunge.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const MethodChannel _pathProvider = MethodChannel('plugins.flutter.io/path_provider');

late Directory _supportDir;

Future<AppSettings> _pumpSettings(
  WidgetTester tester, {
  AppSettings? settings,
  ThemePreset preset = ThemePreset.rusticPub,
  double height = 915,
}) async {
  tester.view.physicalSize = Size(412, height) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final appSettings = settings ?? (AppSettings()..themePreset = preset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildPintDexTheme(appSettings.themePreset),
      home: SettingsPage(repository: BeerRepository(), settings: appSettings),
    ),
  );
  await tester.pump();
  return appSettings;
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 120, scrollable: find.byType(Scrollable).first);
  // Centre it so the tap never lands on the viewport edge.
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pump();
}

bool? _selected(WidgetTester tester, String label) {
  final semantics = find.ancestor(
    of: find.text(label),
    matching: find.byWidgetPredicate((widget) => widget is Semantics && widget.properties.selected != null),
  );
  return tester.widget<Semantics>(semantics.first).properties.selected;
}

void main() {
  setUp(() {
    _supportDir = Directory.systemTemp.createTempSync('pintdex_settings_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _pathProvider,
      (call) async => _supportDir.path,
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_pathProvider, null);
    _supportDir.deleteSync(recursive: true);
  });

  for (final preset in ThemePreset.values) {
    testWidgets('renders every section on a phone with the ${preset.name} theme', (tester) async {
      await _pumpSettings(tester, preset: preset);
      const titles = [
        'Taproom controls',
        'Themes',
        'Shelf layout',
        'Profile sections',
        'Behavior',
        'Home tips',
        'Backup',
        'Release notes',
      ];
      for (final title in titles) {
        // Spray headers draw their title in capitals.
        await tester.scrollUntilVisible(find.text(title.toUpperCase()), 200, scrollable: find.byType(Scrollable).first);
        expect(find.widgetWithText(SprayHeader, title.toUpperCase()), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'while showing $title');
      }
    });
  }

  testWidgets('uses the grunge kit instead of plain Material chrome', (tester) async {
    await _pumpSettings(tester, height: 3000);
    expect(find.byType(GrungeBackground), findsOneWidget);
    expect(find.byType(GrungePanel), findsNWidgets(8));
    expect(find.byType(NeonButton), findsNWidgets(3));
    expect(find.byWidgetPredicate((w) => w is NeonIcon && w.glyph == NeonGlyph.tune), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is NeonIcon && w.glyph == NeonGlyph.download), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is NeonIcon && w.glyph == NeonGlyph.upload), findsOneWidget);
    expect(find.byType(SegmentedButton<int>), findsNothing);
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.byIcon(Icons.download_rounded), findsNothing);
    expect(find.byIcon(Icons.upload_rounded), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every label uses an app font', (tester) async {
    await _pumpSettings(tester, height: 3000);
    final settingsTexts = find.descendant(of: find.byType(SettingsPage), matching: find.byType(RichText));
    expect(settingsTexts, findsWidgets);
    for (final element in settingsTexts.evaluate()) {
      final text = element.widget as RichText;
      // Icon glyphs are drawn as text in the icon font.
      if (text.text.style?.fontFamily == 'MaterialIcons') continue;
      expect(
        text.text.style?.fontFamily,
        anyOf('Special Elite', stencilFontFamily),
        reason: '"${text.text.toPlainText()}" would fall back to the platform font',
      );
    }
  });

  testWidgets('switches flip their settings and persist them', (tester) async {
    final settings = await _pumpSettings(tester);
    final toggles = <String, bool Function()>{
      'Show advanced beer info': () => settings.showAdvancedBeerInfo,
      'Show purchase details': () => settings.showPurchaseDetails,
      'Show drink history': () => settings.showDrinkHistory,
      'Confirm drink logging': () => settings.confirmDrinkAgain,
      'Show profile tips': () => settings.showHomeTips,
    };
    for (final entry in toggles.entries) {
      final before = entry.value();
      await _tapVisible(tester, find.text(entry.key));
      expect(entry.value(), !before, reason: entry.key);
      expect(tester.takeException(), isNull);
    }

    // Saves run on real IO from the fake-async zone: alternate real waits with
    // pumps so both sides make progress, then read back the file.
    final file = File('${_supportDir.path}/app_settings.json');
    Map<String, dynamic>? saved;
    for (var i = 0; i < 100 && saved == null; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
      if (file.existsSync()) {
        final raw = file.readAsStringSync();
        if (raw.isNotEmpty) {
          final json = jsonDecode(raw) as Map<String, dynamic>;
          if (json['showHomeTips'] == settings.showHomeTips && json['confirmDrinkAgain'] == settings.confirmDrinkAgain) {
            saved = json;
          }
        }
      }
    }
    expect(saved, isNotNull, reason: 'settings were not written to disk');
    expect(saved!['showAdvancedBeerInfo'], settings.showAdvancedBeerInfo);
    expect(saved['showPurchaseDetails'], settings.showPurchaseDetails);
    expect(saved['showDrinkHistory'], settings.showDrinkHistory);
  });

  testWidgets('shelf layout toggles between one and two cards', (tester) async {
    final settings = await _pumpSettings(tester);
    expect(settings.homeShelfColumns, 2);
    await _tapVisible(tester, find.text('1 card'));
    expect(settings.homeShelfColumns, 1);
    await _tapVisible(tester, find.text('2 cards'));
    expect(settings.homeShelfColumns, 2);
  });

  testWidgets('theme chips switch the preset and mark the selection', (tester) async {
    final settings = await _pumpSettings(tester);
    expect(_selected(tester, 'Rustic Pub'), isTrue);

    await _tapVisible(tester, find.text('Neon Graffiti'));
    expect(settings.themePreset, ThemePreset.neonGraffiti);
    expect(_selected(tester, 'Neon Graffiti'), isTrue);
    expect(_selected(tester, 'Rustic Pub'), isFalse);
  });

  testWidgets('release notes open the feature log and mark it seen', (tester) async {
    final settings = await _pumpSettings(tester);
    await tester.scrollUntilVisible(find.text('VIEW RELEASE NOTES'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('There are new release notes waiting for you.'), findsOneWidget);

    await _tapVisible(tester, find.text('VIEW RELEASE NOTES'));
    await tester.pumpAndSettle();
    expect(find.text('What\'s New in v$appVersion'), findsOneWidget);

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(settings.lastSeenAppVersion, appVersion);
    expect(find.text('You are up to date on this device.'), findsOneWidget);
  });
}
