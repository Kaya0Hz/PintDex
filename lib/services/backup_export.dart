import 'dart:convert';
import 'dart:io';

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/android_file_saver.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/services/csv_export.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

String _datedName(String stem, DateTime when, String extension) =>
    '$stem-${when.year}-${when.month.toString().padLeft(2, '0')}-${when.day.toString().padLeft(2, '0')}.$extension';

/// Dated so backups don't overwrite each other, e.g. pintdex-backup-2026-10-24.json.
String backupFileName(DateTime when) => _datedName('pintdex-backup', when, 'json');

/// e.g. pintdex-beers-2026-10-24.csv.
String csvFileName(DateTime when) => _datedName('pintdex-beers', when, 'csv');

/// Lets the user pick where [name] goes and has [write] fill it in. Returns
/// false if they cancelled.
///
/// file_selector has no "Save as" on Android, so there the file is built in
/// the app's cache and the system picker copies it wherever the user chooses.
Future<bool> _saveAs({
  required String name,
  required String mimeType,
  required XTypeGroup typeGroup,
  required String confirmText,
  required Future<void> Function(String path) write,
}) async {
  if (defaultTargetPlatform == TargetPlatform.android) {
    final temp = File(p.join((await getTemporaryDirectory()).path, name));
    try {
      await write(temp.path);
      return await saveFileAsOnAndroid(sourcePath: temp.path, suggestedName: name, mimeType: mimeType);
    } finally {
      if (await temp.exists()) {
        await temp.delete();
      }
    }
  }
  final location = await getSaveLocation(suggestedName: name, confirmButtonText: confirmText, acceptedTypeGroups: [typeGroup]);
  if (location == null) {
    return false;
  }
  await write(location.path);
  return true;
}

/// Exports the full backup (beers and photos) and notes when it happened.
Future<bool> exportBackupFile(BeerRepository repository, AppSettings settings) async {
  final saved = await _saveAs(
    name: backupFileName(DateTime.now()),
    mimeType: 'application/json',
    typeGroup: const XTypeGroup(label: 'JSON', extensions: ['json']),
    confirmText: 'Save backup',
    write: repository.exportBackup,
  );
  if (saved) {
    await settings.markBackedUp(DateTime.now());
  }
  return saved;
}

/// Exports a spreadsheet of the beers. It is not a backup (no photos, cannot
/// be imported), so it does not count as one.
Future<bool> exportCsvFile(BeerRepository repository) {
  return _saveAs(
    name: csvFileName(DateTime.now()),
    mimeType: 'text/csv',
    typeGroup: const XTypeGroup(label: 'CSV', extensions: ['csv']),
    confirmText: 'Save spreadsheet',
    write: (path) => File(path).writeAsString(beersToCsv(repository.entries), encoding: utf8, flush: true),
  );
}

/// Runs [export] and says how it went: [done] once saved, nothing if the user
/// cancelled, the error if it failed. Returns whether it was saved.
Future<bool> runExportWithMessages(BuildContext context, Future<bool> Function() export, {required String done, required String failed}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final saved = await export();
    if (saved) {
      messenger.showSnackBar(SnackBar(content: Text(done)));
    }
    return saved;
  } catch (error) {
    messenger.showSnackBar(SnackBar(content: Text('$failed: $error')));
    return false;
  }
}

/// The home screen reminder: at least 5 beers, the reminder on and not
/// snoozed, and either no backup yet, 5 beers added since the last one, or
/// the last one is over 30 days old.
bool shouldRemindToBackUp({required List<BeerEntry> beers, required AppSettings settings, required DateTime now}) {
  if (!settings.backupReminder || beers.length < 5) {
    return false;
  }
  final snoozedUntil = settings.backupReminderSnoozedUntil;
  if (snoozedUntil != null && now.isBefore(snoozedUntil)) {
    return false;
  }
  final last = settings.lastBackupAt;
  if (last == null) {
    return true;
  }
  final addedSince = beers.where((beer) => beer.createdAt.isAfter(last)).length;
  return addedSince >= 5 || now.difference(last) > const Duration(days: 30);
}

/// "Last backup: today", "yesterday", "12 days ago" or "never", counted in
/// calendar days.
String lastBackupText(DateTime? last, DateTime now) {
  if (last == null) {
    return 'Last backup: never';
  }
  // In UTC: a local day can be 23 hours long when the clocks change.
  final days = DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(last.year, last.month, last.day)).inDays;
  return switch (days) {
    <= 0 => 'Last backup: today',
    1 => 'Last backup: yesterday',
    _ => 'Last backup: $days days ago',
  };
}
