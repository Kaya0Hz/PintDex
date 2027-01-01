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

  test('changelog exists for the current versionCode of each processor type', () {
    // F-Droid ships one APK per type: code * 10 + 1, 2 and 3 (build.gradle.kts).
    final code = _pubspecVersion().code;
    final texts = <String>{};
    for (final abi in [1, 2, 3]) {
      final file = File('$_metadataDir/changelogs/${code * 10 + abi}.txt');
      expect(file.existsSync(), isTrue, reason: 'Add ${file.path} when bumping the versionCode');
      final bytes = file.readAsBytesSync().length;
      expect(bytes, greaterThan(0));
      expect(bytes, lessThanOrEqualTo(500));
      texts.add(file.readAsStringSync());
    }
    expect(texts, hasLength(1), reason: 'the same text for every type');
  });

  group('Android manifest', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();

    test('keeps beers and photos out of Google backups', () {
      expect(manifest, contains('android:allowBackup="false"'));
    });

    test('has no comment right before <application>', () {
      // Gradle moves it by a line in some of the split APKs, and F-Droid's
      // rebuild then no longer matches.
      expect(manifest, isNot(matches(RegExp(r'-->\s*<application'))));
    });
  });

  test('F-Droid can read the Flutter version from the workflow', () {
    final workflow = File('.github/workflows/android-apk.yml').readAsStringSync();
    expect(RegExp(r"flutter-version: '(\d+\.\d+\.\d+)'").allMatches(workflow), hasLength(1));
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
