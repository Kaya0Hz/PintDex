import 'dart:convert';
import 'dart:io';

import 'package:cross_file/cross_file.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/safe_file_writer.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// The chosen file is not a usable PintDex backup; nothing was changed.
class BackupFormatException implements Exception {
  const BackupFormatException();

  String get message => 'That file has no PintDex beers in it, so nothing was changed.';

  @override
  String toString() => message;
}

class BeerRepository extends ChangeNotifier {
  final List<BeerEntry> _entries = [];
  final SafeFileWriter _writer = SafeFileWriter();
  Directory? _baseDirectory;
  bool _damagedFileNoticePending = false;

  BeerRepository({Iterable<BeerEntry>? seedEntries}) {
    if (seedEntries != null) {
      _entries.addAll(seedEntries);
    }
  }

  List<BeerEntry> get entries => List.unmodifiable(_entries);

  Future<void> load() async {
    _baseDirectory ??= await _resolveBaseDirectory();
    final file = File(p.join(_baseDirectory!.path, 'beers.json'));

    if (!await file.exists()) {
      _entries.clear();
      return;
    }

    final List<BeerEntry> loaded;
    try {
      final decoded = jsonDecode(utf8.decode(await file.readAsBytes())) as List<dynamic>;
      loaded = [for (final item in decoded) BeerEntry.fromJson(item as Map<String, dynamic>)];
    } on FormatException {
      await _setAsideDamagedFile(file);
      return;
    } on TypeError {
      await _setAsideDamagedFile(file);
      return;
    }
    _entries
      ..clear()
      ..addAll(loaded);
    notifyListeners();
  }

  /// Keeps an unreadable beers file under another name, so the app can still
  /// open and later saves never overwrite it.
  Future<void> _setAsideDamagedFile(File file) async {
    await file.rename(p.join(file.parent.path, 'beers.damaged-${_createId()}.json'));
    _entries.clear();
    _damagedFileNoticePending = true;
    notifyListeners();
  }

  /// True once after [load] found the beers file damaged, so the home screen
  /// can say why the shelf is empty.
  bool takeDamagedFileNotice() {
    final pending = _damagedFileNoticePending;
    _damagedFileNoticePending = false;
    return pending;
  }

  Future<void> upsertBeer({BeerEntry? existing, required BeerDraft draft}) async {
    _baseDirectory ??= await _resolveBaseDirectory();
    final imagePath = draft.image == null
        ? existing?.imagePath
        : await _importImage(draft.image!);

    final entry = BeerEntry(
      id: existing?.id ?? _createId(),
      title: draft.title.trim().isEmpty ? 'Untitled beer' : draft.title.trim(),
      imagePath: imagePath ?? existing?.imagePath ?? '',
      imageScale: draft.imageScale,
      imageOffsetX: draft.imageOffsetX,
      imageOffsetY: draft.imageOffsetY,
      type: draft.type,
      sweetnessRating: draft.sweetnessRating,
      bitternessRating: draft.bitternessRating,
      bodyRating: draft.bodyRating,
      acidityRating: draft.acidityRating,
      overallRating: draft.overallRating,
      brewery: draft.brewery.trim(),
      style: draft.style.trim(),
      abv: draft.abv,
      ibu: draft.ibu,
      notes: draft.notes.trim(),
      flavorProfiles: draft.flavorProfiles,
      purchaseLocationType: draft.purchaseLocationType,
      purchaseLocation: draft.purchaseLocation.trim(),
      purchaseDate: draft.purchaseDate,
      productFormat: draft.productFormat,
      pricePerUnit: draft.pricePerUnit,
      totalCost: draft.totalCost,
      favorite: existing?.favorite ?? false,
      drinkHistory: draft.drinkHistory != null ? ([...draft.drinkHistory!]..sort()) : existing?.drinkHistory ?? <DateTime>[DateTime.now()],
      createdAt: existing?.createdAt ?? DateTime.now(),
    );

    final previous = [..._entries];
    if (existing != null) {
      _entries.removeWhere((item) => item.id == existing.id);
    }

    _entries.add(entry);
    _entries.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    try {
      await _persist();
    } catch (_) {
      _entries
        ..clear()
        ..addAll(previous);
      if (draft.image != null) {
        await _deleteOwnedPhoto(entry.imagePath);
      }
      rethrow;
    }
    notifyListeners();
    if (existing != null && existing.imagePath != entry.imagePath) {
      await _deleteOwnedPhoto(existing.imagePath);
    }
  }

  /// Removes a beer and its drinks. Its photo goes too when the app owns the
  /// file (a copy in the images folder that no other beer uses).
  Future<void> deleteBeer(String id) async {
    final index = _entries.indexWhere((item) => item.id == id);
    if (index == -1) {
      return;
    }
    final removed = _entries.removeAt(index);
    await _persist();
    notifyListeners();
    await _deleteOwnedPhoto(removed.imagePath);
  }

  Future<void> _deleteOwnedPhoto(String path) async {
    if (path.isEmpty || _entries.any((beer) => beer.imagePath == path)) {
      return;
    }
    final base = _baseDirectory ??= await _resolveBaseDirectory();
    if (!p.isWithin(p.join(base.path, 'images'), path)) {
      return;
    }
    try {
      await File(path).delete();
    } on FileSystemException {
      // Already gone; nothing to clean up.
    }
  }

  /// Settings > Erase all data: every beer and drink, saved, and the app's
  /// photo copies (photos elsewhere, e.g. the gallery, are not touched).
  Future<void> eraseAll() async {
    _entries.clear();
    await _persist();
    notifyListeners();
    final base = _baseDirectory ??= await _resolveBaseDirectory();
    final images = Directory(p.join(base.path, 'images'));
    if (await images.exists()) {
      await images.delete(recursive: true);
    }
    // Damaged beer files kept aside by [load] hold beers too.
    await for (final item in base.list()) {
      final name = p.basename(item.path);
      if (item is File && name.startsWith('beers.damaged-') && name.endsWith('.json')) {
        await item.delete();
      }
    }
    await clearEditorDraft();
    await _emptyCache();
  }

  /// Removes the copies Android's photo and file pickers leave in the app's
  /// cache, once a photo is saved with its beer or a backup is imported.
  Future<void> clearPickedCopies() async {
    try {
      await _emptyCache();
    } on FileSystemException {
      // Only leftovers: Android clears the cache itself when space runs low.
    } on MissingPluginException {
      // No app folders (widget tests).
    }
  }

  Future<void> _emptyCache() async {
    // Only Android gives the app a cache of its own; on Linux this is /tmp.
    if (defaultTargetPlatform != TargetPlatform.android) return;
    final cache = await getTemporaryDirectory();
    final base = _baseDirectory ??= await _resolveBaseDirectory();
    if (p.equals(cache.path, base.path) || p.isWithin(cache.path, base.path) || !await cache.exists()) return;
    await for (final item in cache.list(followLinks: false)) {
      await item.delete(recursive: true);
    }
  }

  static const _draftFileName = 'editor-draft.json';

  /// Keeps a half-filled beer on disk while the app is in the background, as
  /// Android may end it there (say, while the camera is open).
  Future<void> saveEditorDraft(Map<String, dynamic> draft) async {
    final contents = jsonEncode(draft);
    try {
      await _writer.enqueue(() async {
        final base = _baseDirectory ??= await _resolveBaseDirectory();
        await SafeFileWriter.replace(File(p.join(base.path, _draftFileName)), contents);
      });
    } on FileSystemException {
      // The editor still holds everything; only the safety copy is missing.
    } on MissingPluginException {
      // No app folders (widget tests).
    }
  }

  /// The beer that was open when the app was ended, or null.
  Future<Map<String, dynamic>?> readEditorDraft() async {
    try {
      final base = _baseDirectory ??= await _resolveBaseDirectory();
      final file = File(p.join(base.path, _draftFileName));
      if (!await file.exists()) return null;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      // Unreadable: dropped below.
    } on FileSystemException {
      return null;
    } on MissingPluginException {
      return null;
    }
    await clearEditorDraft();
    return null;
  }

  Future<void> clearEditorDraft() async {
    try {
      await _writer.enqueue(() async {
        final base = _baseDirectory ??= await _resolveBaseDirectory();
        // The .tmp is there if the phone died while the draft was being saved.
        for (final name in [_draftFileName, '$_draftFileName.tmp']) {
          final file = File(p.join(base.path, name));
          if (await file.exists()) {
            await file.delete();
          }
        }
      });
    } on MissingPluginException {
      // No app folders (widget tests).
    }
  }

  /// Gives every beer bought at [from] (any letter case, as Add beer matches
  /// saved places) the place's new name [to].
  Future<void> renamePurchaseLocation(String from, String to) async {
    final match = from.trim().toLowerCase();
    var changed = false;
    for (var i = 0; i < _entries.length; i++) {
      if (_entries[i].purchaseLocation.trim().toLowerCase() == match) {
        _entries[i] = _entries[i].copyWith(purchaseLocation: to);
        changed = true;
      }
    }
    if (!changed) {
      return;
    }
    await _persist();
    notifyListeners();
  }

  Future<void> toggleFavorite(String id) async {
    final index = _entries.indexWhere((item) => item.id == id);
    if (index == -1) {
      return;
    }
    final updated = _entries[index].copyWith(favorite: !_entries[index].favorite);
    _entries[index] = updated;
    // Show it right away: a tap shouldn't wait for the disk.
    notifyListeners();
    await _persist();
  }

  Future<void> recordDrink(String id, {DateTime? when}) async {
    final index = _entries.indexWhere((item) => item.id == id);
    if (index == -1) {
      return;
    }
    final updated = _entries[index].copyWith(
      drinkHistory: [..._entries[index].drinkHistory, when ?? DateTime.now()]..sort(),
    );
    _entries[index] = updated;
    // Show it right away: a tap shouldn't wait for the disk.
    notifyListeners();
    await _persist();
  }

  /// Writes a backup: every beer plus its photo, so a reinstall loses nothing.
  ///
  /// Format 2 adds `photos`: beer id -> {extension, data (base64)}. Format 1
  /// (no photos) and the bare beer list still import.
  Future<void> exportBackup(String path) async {
    final photos = <String, Map<String, String>>{};
    for (final beer in _entries) {
      if (beer.imagePath.isEmpty) continue;
      final file = File(beer.imagePath);
      if (!await file.exists()) continue;
      photos[beer.id] = {
        'extension': _photoExtension(beer.imagePath),
        'data': base64Encode(await file.readAsBytes()),
      };
    }
    final backup = {
      'version': 2,
      'exportedAt': DateTime.now().toIso8601String(),
      'beers': _entries.map((item) => item.toJson()).toList(),
      'photos': photos,
    };
    await File(path).writeAsString(jsonEncode(backup));
  }

  Future<int> importBackup(String path) async {
    final backup = _parseBackup(await File(path).readAsBytes());
    final previous = [..._entries];
    final restoredPaths = <String>[];
    final imported = <BeerEntry>[];
    try {
      for (var beer in backup.beers) {
        final restored = await _restorePhoto(backup.photos[beer.id]);
        if (restored != null) {
          restoredPaths.add(restored);
          beer = beer.copyWith(imagePath: restored);
        }
        imported.add(beer);
      }
      imported.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      _entries
        ..clear()
        ..addAll(imported);
      await _persist();
    } catch (_) {
      _entries
        ..clear()
        ..addAll(previous);
      for (final restored in restoredPaths) {
        await _deleteOwnedPhoto(restored);
      }
      rethrow;
    }
    notifyListeners();
    for (final beer in previous) {
      await _deleteOwnedPhoto(beer.imagePath);
    }
    return imported.length;
  }

  /// Reads a backup without touching the shelf. Throws
  /// [BackupFormatException] for anything that holds no valid beers.
  static ({List<BeerEntry> beers, Map<String, dynamic> photos}) _parseBackup(List<int> bytes) {
    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      final list = decoded is Map<String, dynamic> ? decoded['beers'] : decoded;
      if (list is! List<dynamic> || list.isEmpty) {
        throw const BackupFormatException();
      }
      final beers = [for (final item in list) BeerEntry.fromJson(item as Map<String, dynamic>)];
      // A value JSON cannot hold (a hand-edited 1e999) would break every save.
      jsonEncode(beers.map((beer) => beer.toJson()).toList());
      final photos = decoded is Map<String, dynamic> && decoded['photos'] is Map<String, dynamic>
          ? decoded['photos'] as Map<String, dynamic>
          : const <String, dynamic>{};
      return (beers: beers, photos: photos);
    } on FormatException {
      throw const BackupFormatException();
    } on TypeError {
      throw const BackupFormatException();
    } on JsonUnsupportedObjectError {
      throw const BackupFormatException();
    }
  }

  Future<String?> _importImage(XFile file) async {
    final destination = await _newImagePath(_photoExtension(file.path));
    final copied = await File(file.path).copy(destination);
    return copied.path;
  }

  /// Writes a backed-up photo into the app's images folder. Returns null (the
  /// beer keeps its old path) when the backup has no usable photo for it.
  Future<String?> _restorePhoto(Object? photo) async {
    if (photo is! Map<String, dynamic> || photo['data'] is! String) return null;
    final List<int> bytes;
    try {
      bytes = base64Decode(photo['data'] as String);
    } on FormatException {
      return null;
    }
    if (bytes.isEmpty) return null;
    final destination = await _newImagePath(_photoExtension('photo${photo['extension'] ?? ''}'));
    await File(destination).writeAsBytes(bytes, flush: true);
    return destination;
  }

  /// A fresh path in the images folder that no existing photo uses.
  Future<String> _newImagePath(String extension) async {
    final base = _baseDirectory ??= await _resolveBaseDirectory();
    final imageDir = Directory(p.join(base.path, 'images'));
    if (!await imageDir.exists()) {
      await imageDir.create(recursive: true);
    }
    var destination = p.join(imageDir.path, '${_createId()}$extension');
    for (var n = 1; await File(destination).exists(); n++) {
      destination = p.join(imageDir.path, '${_createId()}-$n$extension');
    }
    return destination;
  }

  static const _photoExtensions = {'.jpg', '.jpeg', '.png', '.webp', '.heic', '.gif'};

  /// The file's extension if it is a known photo type, else ".jpg". Backups
  /// are untrusted input, so nothing else from them reaches a file name.
  /// (Images are decoded by content, so the name never breaks display.)
  static String _photoExtension(String path) {
    final extension = p.extension(path).toLowerCase();
    return _photoExtensions.contains(extension) ? extension : '.jpg';
  }

  Future<void> _persist() async {
    // Encoded now, in call order, so a slower earlier save can't win.
    final contents = jsonEncode(_entries.map((item) => item.toJson()).toList());
    await _writer.enqueue(() async {
      final base = _baseDirectory ??= await _resolveBaseDirectory();
      if (!await base.exists()) {
        await base.create(recursive: true);
      }
      await SafeFileWriter.replace(File(p.join(base.path, 'beers.json')), contents);
    });
  }

  Future<Directory> _resolveBaseDirectory() async {
    final base = await getApplicationSupportDirectory();
    if (!await base.exists()) {
      await base.create(recursive: true);
    }
    return base;
  }

  String _createId() => DateTime.now().microsecondsSinceEpoch.toString();
}

class BeerDraft {
  const BeerDraft({
    required this.title,
    required this.type,
    required this.imageScale,
    required this.imageOffsetX,
    required this.imageOffsetY,
    required this.sweetnessRating,
    required this.bitternessRating,
    required this.bodyRating,
    required this.acidityRating,
    required this.overallRating,
    required this.brewery,
    required this.style,
    required this.abv,
    required this.ibu,
    required this.notes,
    required this.flavorProfiles,
    required this.purchaseLocationType,
    required this.purchaseLocation,
    required this.purchaseDate,
    required this.productFormat,
    required this.pricePerUnit,
    required this.totalCost,
    this.image,
    this.drinkHistory,
  });

  final String title;
  final BeerType type;
  final double imageScale;
  final double imageOffsetX;
  final double imageOffsetY;
  final int sweetnessRating;
  final int bitternessRating;
  final int bodyRating;
  final int acidityRating;
  final int overallRating;
  final String brewery;
  final String style;
  final double? abv;
  final double? ibu;
  final String notes;
  final List<String> flavorProfiles;
  final PurchaseLocationType purchaseLocationType;
  final String purchaseLocation;
  final DateTime? purchaseDate;
  final ProductFormat productFormat;
  final double? pricePerUnit;
  final double? totalCost;
  final XFile? image;

  /// Replaces the beer's drinks when set; otherwise an existing beer keeps
  /// its drinks and a new one starts with a drink now.
  final List<DateTime>? drinkHistory;
}
