import 'dart:io';
import 'dart:typed_data';

import 'package:beer_tracker/services/app_settings.dart';
import 'package:flutter_test/flutter_test.dart';

const String _metadataDir = 'fastlane/metadata/android/en-US';

String _readText(String name) => File('$_metadataDir/$name').readAsStringSync().trim();

({String name, int code}) _pubspecVersion() {
  final line = File('pubspec.yaml').readAsLinesSync().firstWhere((line) => line.startsWith('version:'));
  final parts = line.substring('version:'.length).trim().split('+');
  return (name: parts[0], code: int.parse(parts[1]));
}

void main() {
  // Limits from https://f-droid.org/docs/All_About_Descriptions_Graphics_and_Screenshots/
  test('title fits F-Droid limit', () {
    final title = _readText('title.txt');
    expect(title, isNotEmpty);
    expect(title.length, lessThanOrEqualTo(50));
  });

  test('short description fits F-Droid limit', () {
    final summary = _readText('short_description.txt');
    expect(summary, isNotEmpty);
    expect(summary.length, lessThan(80));
    // F-Droid: "under 80 characters, no trailing dot".
    expect(summary.endsWith('.'), isFalse);
  });

  test('full description fits F-Droid limit', () {
    final description = _readText('full_description.txt');
    expect(description, isNotEmpty);
    expect(description.length, lessThanOrEqualTo(4000));
  });

  test('changelog exists for the current versionCode', () {
    final version = _pubspecVersion();
    final file = File('$_metadataDir/changelogs/${version.code}.txt');
    expect(file.existsSync(), isTrue, reason: 'Add ${file.path} when bumping the versionCode');
    final bytes = file.readAsBytesSync().length;
    expect(bytes, greaterThan(0));
    expect(bytes, lessThanOrEqualTo(500));
  });

  test('in-app version matches pubspec version', () {
    expect(appVersion, _pubspecVersion().name);
  });

  test('store icon is a 512x512 PNG', () {
    final bytes = File('$_metadataDir/images/icon.png').readAsBytesSync();
    expect(bytes.sublist(1, 4), 'PNG'.codeUnits);
    final header = ByteData.sublistView(bytes, 16, 24);
    expect(header.getUint32(0), 512);
    expect(header.getUint32(4), 512);
  });
}
