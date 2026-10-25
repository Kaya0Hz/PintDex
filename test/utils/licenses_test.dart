import 'package:beer_tracker/utils/licenses.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('both bundled fonts are credited with their license text', () async {
    registerFontLicenses();
    final entries = await LicenseRegistry.licenses.toList();
    String textFor(String font) {
      final entry = entries.firstWhere((entry) => entry.packages.contains(font));
      return entry.paragraphs.map((paragraph) => paragraph.text).join('\n');
    }

    expect(textFor('Black Ops One'), contains('SIL OPEN FONT LICENSE'));
    expect(textFor('Special Elite'), contains('Apache License'));
  });
}
