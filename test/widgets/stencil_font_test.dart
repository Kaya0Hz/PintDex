import 'dart:io';
import 'dart:typed_data';

import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/widgets/grunge/grunge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const String _stencilFont = 'assets/fonts/Black_Ops_One/BlackOpsOne-Regular.ttf';
const String _specialElite = 'assets/fonts/Special_Elite/SpecialElite-Regular.ttf';

/// Code points with a real glyph in a TrueType font's Unicode BMP cmap (format 4).
Set<int> _coveredCodePoints(String path) {
  final data = ByteData.sublistView(File(path).readAsBytesSync());
  final numTables = data.getUint16(4);
  int? cmap;
  for (var i = 0; i < numTables; i++) {
    final record = 12 + i * 16;
    final tag = String.fromCharCodes(data.buffer.asUint8List(data.offsetInBytes + record, 4));
    if (tag == 'cmap') cmap = data.getUint32(record + 8);
  }
  if (cmap == null) throw StateError('$path has no cmap table');

  int? subtable;
  for (var i = 0; i < data.getUint16(cmap + 2); i++) {
    final record = cmap + 4 + i * 8;
    final platform = data.getUint16(record);
    final encoding = data.getUint16(record + 2);
    final offset = cmap + data.getUint32(record + 4);
    if (data.getUint16(offset) == 4 && ((platform == 3 && encoding == 1) || platform == 0)) {
      subtable = offset;
      break;
    }
  }
  if (subtable == null) throw StateError('$path has no format 4 Unicode cmap');

  final segCount = data.getUint16(subtable + 6) ~/ 2;
  final endCodes = subtable + 14;
  final startCodes = endCodes + segCount * 2 + 2;
  final idDeltas = startCodes + segCount * 2;
  final idRangeOffsets = idDeltas + segCount * 2;

  final covered = <int>{};
  for (var i = 0; i < segCount; i++) {
    final start = data.getUint16(startCodes + i * 2);
    final end = data.getUint16(endCodes + i * 2);
    final delta = data.getUint16(idDeltas + i * 2);
    final rangeOffsetPos = idRangeOffsets + i * 2;
    final rangeOffset = data.getUint16(rangeOffsetPos);
    for (var c = start; c <= end && c != 0xFFFF; c++) {
      int glyph;
      if (rangeOffset == 0) {
        glyph = (c + delta) & 0xFFFF;
      } else {
        glyph = data.getUint16(rangeOffsetPos + rangeOffset + 2 * (c - start));
        if (glyph != 0) glyph = (glyph + delta) & 0xFFFF;
      }
      if (glyph != 0) covered.add(c);
    }
  }
  return covered;
}

Set<int> _range(int from, int to) => {for (var c = from; c <= to; c++) c};

TextStyle _styleOf(WidgetTester tester, String text) => tester.widget<Text>(find.text(text)).style!;

void main() {
  final printableAscii = _range(0x20, 0x7E);

  // Accented names and smart punctuation, e.g. "Bière de Garde" or “Founder’s”.
  final commonAccents = 'éèêëàâäöüçñßåøæ’‘“”–—'.runes.toSet();

  test('stencil font alone covers all printable ASCII and common accents', () {
    final covered = _coveredCodePoints(_stencilFont);
    expect(printableAscii.difference(covered).map(String.fromCharCode), isEmpty);
    expect(commonAccents.difference(covered).map(String.fromCharCode), isEmpty);
  });

  test('stencil font plus fallback covers all printable ASCII and common accents', () {
    final covered = {..._coveredCodePoints(_stencilFont), for (final family in stencilFontFallback) ..._coveredFor(family)};
    final missing = printableAscii.difference(covered);
    expect(missing.map(String.fromCharCode), isEmpty);
    expect(covered, containsAll(commonAccents));
  });

  for (final tone in NeonTone.values) {
    testWidgets('SprayHeader (${tone.name}) falls back to Special Elite', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: buildPintDexTheme(ThemePreset.rusticPub),
        home: Scaffold(body: Center(child: SprayHeader("Founder's Hop-Head", tone: tone))),
      ));
      final style = _styleOf(tester, "FOUNDER'S HOP-HEAD");
      expect(style.fontFamily, stencilFontFamily);
      expect(style.fontFamilyFallback, stencilFontFallback);
    });
  }

  test('the card font draws every currency symbol Settings offers', () {
    final covered = _coveredCodePoints(_specialElite);
    for (final symbol in currencySymbols) {
      for (final rune in symbol.runes) {
        expect(covered, contains(rune), reason: '"$symbol" would print in a fallback font on the card');
      }
    }
  });

  testWidgets('NeonButton falls back to Special Elite', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildPintDexTheme(ThemePreset.rusticPub),
      home: Scaffold(body: Center(child: NeonButton(label: 'Done (1/3)', onPressed: () {}))),
    ));
    final style = _styleOf(tester, 'DONE (1/3)');
    expect(style.fontFamily, stencilFontFamily);
    expect(style.fontFamilyFallback, stencilFontFallback);
  });
}

Set<int> _coveredFor(String family) => switch (family) {
      'Special Elite' => _coveredCodePoints(_specialElite),
      _ => throw ArgumentError('No font file mapped for fallback family $family'),
    };
