import 'package:beer_tracker/main.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('renders the beer tracker shell', (tester) async {
    await tester.pumpWidget(BeerTrackerApp(repository: BeerRepository()));

    expect(find.byType(BeerHomePage), findsOneWidget);
  });

  testWidgets('always uses the one PintDex design, even with an old saved preset', (tester) async {
    final settings = AppSettings()..themePreset = ThemePreset.neonGraffiti;
    await tester.pumpWidget(BeerTrackerApp(repository: BeerRepository(), settings: settings));

    final theme = tester.widget<MaterialApp>(find.byType(MaterialApp)).theme!;
    expect(theme.colorScheme, buildPintDexTheme(ThemePreset.rusticPub).colorScheme);
  });
}
