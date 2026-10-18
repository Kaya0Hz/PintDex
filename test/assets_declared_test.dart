import 'dart:io';

import 'package:beer_tracker/widgets/grunge/grunge_assets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Asset entries listed under `flutter: assets:` in pubspec.yaml.
Set<String> _declaredAssets() {
  final lines = File('pubspec.yaml').readAsLinesSync();
  final declared = <String>{};
  var inAssets = false;
  for (final line in lines) {
    if (line.trim() == 'assets:') {
      inAssets = true;
      continue;
    }
    if (!inAssets) continue;
    final match = RegExp(r'^\s+-\s+(\S.*)$').firstMatch(line);
    if (match != null) {
      declared.add(match.group(1)!.trim());
    } else if (line.trim().isNotEmpty && !line.trimLeft().startsWith('#')) {
      inAssets = false;
    }
  }
  return declared;
}

bool _isDeclared(String path, Set<String> declared) {
  if (declared.contains(path)) return true;
  // A directory entry ("assets/foo/") covers the files directly inside it.
  final slash = path.lastIndexOf('/');
  return slash > 0 && declared.contains(path.substring(0, slash + 1));
}

void main() {
  final declared = _declaredAssets();

  test('pubspec declares some assets', () {
    expect(declared, contains('assets/beer-icon.png'));
  });

  test('every declared asset exists on disk', () {
    for (final path in declared) {
      final exists = path.endsWith('/') ? Directory(path).existsSync() : File(path).existsSync();
      expect(exists, isTrue, reason: path);
    }
  });

  test('every GrungeAssets path exists and is declared', () {
    expect(GrungeAssets.all, isNotEmpty);
    for (final path in GrungeAssets.all) {
      expect(File(path).existsSync(), isTrue, reason: '$path missing on disk');
      expect(_isDeclared(path, declared), isTrue, reason: '$path missing from pubspec.yaml');
    }
  });

  test('every icon glyph has a green and purple asset', () {
    for (final glyph in NeonGlyph.values) {
      for (final tone in NeonTone.values) {
        expect(File(GrungeAssets.icon(glyph, tone)).existsSync(), isTrue, reason: '${glyph.name}/${tone.name}');
      }
    }
  });

  test('every literal asset path in lib/ exists and is declared', () {
    final literal = RegExp(r'''['"](assets/[^'"$]+\.(?:png|jpg|jpeg|webp|ttf|otf))['"]''');
    final referenced = <String, String>{};
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      for (final match in literal.allMatches(entity.readAsStringSync())) {
        referenced[match.group(1)!] = entity.path;
      }
    }
    expect(referenced, isNotEmpty);
    for (final entry in referenced.entries) {
      expect(File(entry.key).existsSync(), isTrue, reason: '${entry.key} (used in ${entry.value}) missing on disk');
      final isFont = entry.key.endsWith('.ttf') || entry.key.endsWith('.otf');
      if (!isFont) {
        expect(_isDeclared(entry.key, declared), isTrue, reason: '${entry.key} (used in ${entry.value}) missing from pubspec.yaml');
      }
    }
  });

  test('flavor profile icons referenced by key are declared', () {
    // Flavor icons are built as 'assets/flavor-profiles/$key.png'.
    final flavorDir = Directory('assets/flavor-profiles');
    for (final file in flavorDir.listSync().whereType<File>().where((f) => f.path.endsWith('.png'))) {
      final path = 'assets/flavor-profiles/${file.uri.pathSegments.last}';
      expect(_isDeclared(path, declared), isTrue, reason: path);
    }
  });
}
