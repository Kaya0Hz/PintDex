import 'package:flutter/services.dart';

/// Talks to MainActivity.kt: file_selector has no "Save as" on Android, so the
/// app opens the system document picker itself.
const MethodChannel androidFilesChannel = MethodChannel('dev.pintdex.app/files');

/// Opens Android's "Save as" screen with [suggestedName] and copies the file at
/// [sourcePath] to wherever the user chooses.
///
/// Returns true once saved, false if the user cancelled. Throws a
/// [PlatformException] if the copy fails.
Future<bool> saveFileAsOnAndroid({
  required String sourcePath,
  required String suggestedName,
  String mimeType = 'application/json',
}) async {
  final saved = await androidFilesChannel.invokeMethod<bool>('saveAs', {
    'sourcePath': sourcePath,
    'suggestedName': suggestedName,
    'mimeType': mimeType,
  });
  return saved ?? false;
}
