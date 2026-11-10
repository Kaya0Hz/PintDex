import 'dart:convert';
import 'dart:io';

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

const String appVersion = '1.0.0';

/// From this window width the app lays out for a desktop: a wall of cards.
const double wideLayoutWidth = 980;

/// Shelf order. [newest] (most recently added first) is the default.
enum BeerSortMode { newest, best, title, oldest }

/// "1 Oct 2026" or "Oct 1, 2026". Times follow the phone's 24-hour setting.
enum DateStyle { dayFirst, monthFirst }

enum VolumeUnit { ml, usFlOz }

/// "Bought at" choices are stored as `type:<PurchaseLocationType name>` for
/// the kinds of place, or `saved:<name>` for a saved place.
const List<PurchaseLocationType> purchasePlaceTypes = [PurchaseLocationType.bottleShop, PurchaseLocationType.pub, PurchaseLocationType.brewery];

String purchaseSelectionForType(PurchaseLocationType type) => 'type:${type.name}';

const String savedPurchaseSelectionPrefix = 'saved:';

String purchaseSelectionForSaved(String place) => '$savedPurchaseSelectionPrefix$place';

/// The home header slogan: a new one each launch, one chosen, or none.
enum SloganMode { rotate, fixed, off }

/// Shown before the amount, except "kr" which goes after ("4.50 kr"). Only
/// symbols the card fonts can draw (Special Elite has no ₹ or ₩).
const List<String> currencySymbols = ['\$', '€', '£', '¥', 'kr'];

extension BeerSortModeLabel on BeerSortMode {
  // The same words as the home screen's sort chips.
  String get label => switch (this) {
        BeerSortMode.newest => 'Newest',
        BeerSortMode.title => 'A-Z',
        BeerSortMode.best => '10 to 1',
        BeerSortMode.oldest => 'Oldest',
      };
}

enum ThemePreset {
  rusticPub,
  neonGraffiti,
}

extension ThemePresetLabel on ThemePreset {
  String get label => switch (this) {
        ThemePreset.rusticPub => 'Rustic Pub',
        ThemePreset.neonGraffiti => 'Neon Graffiti',
      };

  Color get accent => switch (this) {
        ThemePreset.rusticPub => const Color(0xFFD39A43),
        ThemePreset.neonGraffiti => const Color(0xFF53FFD8),
      };

  String get storageKey => name;
}

ThemePreset themePresetFromStorage(Object? value) {
  if (value is String) {
    for (final preset in ThemePreset.values) {
      if (preset.name == value) {
        return preset;
      }
    }
    switch (value) {
      case 'neon':
        return ThemePreset.neonGraffiti;
      case 'defaultTheme':
      case 'pink':
      case 'rainbow':
      case 'gothic':
      case 'darkMode':
        return ThemePreset.rusticPub;
    }
  }
  return ThemePreset.rusticPub;
}

class AppSettings extends ChangeNotifier {
  static const _fileName = 'app_settings.json';

  ThemePreset themePreset = ThemePreset.rusticPub;
  bool showFavoritesOnlyOnHome = false;
  bool showHomeTips = true;
  int homeShelfColumns = 2;
  BeerSortMode shelfSortMode = BeerSortMode.newest;
  DateStyle dateStyle = DateStyle.dayFirst;
  String currencySymbol = currencySymbols.first;
  VolumeUnit volumeUnit = VolumeUnit.ml;
  bool haptics = true;
  bool reduceMotion = false;
  SloganMode sloganMode = SloganMode.rotate;
  int fixedSloganIndex = 0;
  ProductFormat defaultProductFormat = ProductFormat.other;
  /// What Add beer starts "Bought at" on (see [purchaseSelectionForType]);
  /// null leaves it on Custom, empty.
  String? defaultPurchaseSelection;
  /// When a full backup was last exported (not the CSV spreadsheet).
  DateTime? lastBackupAt;
  bool backupReminder = true;
  DateTime? backupReminderSnoozedUntil;
  /// Which optional Stats sections show (Settings > Stats).
  bool statsDrinksOverTime = true;
  bool statsSpending = true;
  bool statsTaste = true;
  bool statsTypesBreweries = true;
  bool statsPlaces = true;
  int heroSloganIndex = 0;
  String? lastSeenAppVersion;
  List<String> customPurchaseLocations = [];

  Directory? _baseDirectory;

  Future<void> load() async {
    _baseDirectory ??= await _resolveBaseDirectory();
    final file = File(p.join(_baseDirectory!.path, _fileName));
    if (!await file.exists()) {
      return;
    }

    final raw = await file.readAsString();
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    themePreset = themePresetFromStorage(decoded['themePreset']);
    showFavoritesOnlyOnHome = decoded['showFavoritesOnlyOnHome'] as bool? ?? false;
    showHomeTips = decoded['showHomeTips'] as bool? ?? true;
    homeShelfColumns = (decoded['homeShelfColumns'] as int? ?? 2).clamp(1, 2);
    shelfSortMode = _enumFromStorage(BeerSortMode.values, decoded['shelfSortMode'], BeerSortMode.newest);
    dateStyle = _enumFromStorage(DateStyle.values, decoded['dateStyle'], DateStyle.dayFirst);
    final storedCurrency = decoded['currencySymbol'];
    currencySymbol = currencySymbols.contains(storedCurrency) ? storedCurrency as String : currencySymbols.first;
    volumeUnit = _enumFromStorage(VolumeUnit.values, decoded['volumeUnit'], VolumeUnit.ml);
    haptics = decoded['haptics'] as bool? ?? true;
    reduceMotion = decoded['reduceMotion'] as bool? ?? false;
    sloganMode = _enumFromStorage(SloganMode.values, decoded['sloganMode'], SloganMode.rotate);
    fixedSloganIndex = decoded['fixedSloganIndex'] as int? ?? 0;
    defaultProductFormat = _enumFromStorage(ProductFormat.values, decoded['defaultProductFormat'], ProductFormat.other);
    final storedPlace = decoded['defaultPurchaseSelection'];
    defaultPurchaseSelection = storedPlace is String && (storedPlace.startsWith('type:') || storedPlace.startsWith(savedPurchaseSelectionPrefix)) ? storedPlace : null;
    lastBackupAt = _dateFromStorage(decoded['lastBackupAt']);
    backupReminder = decoded['backupReminder'] as bool? ?? true;
    backupReminderSnoozedUntil = _dateFromStorage(decoded['backupReminderSnoozedUntil']);
    statsDrinksOverTime = decoded['statsDrinksOverTime'] as bool? ?? true;
    statsSpending = decoded['statsSpending'] as bool? ?? true;
    statsTaste = decoded['statsTaste'] as bool? ?? true;
    statsTypesBreweries = decoded['statsTypesBreweries'] as bool? ?? true;
    statsPlaces = decoded['statsPlaces'] as bool? ?? true;
    heroSloganIndex = decoded['heroSloganIndex'] as int? ?? 0;
    lastSeenAppVersion = decoded['lastSeenAppVersion'] as String?;
    customPurchaseLocations = ((decoded['customPurchaseLocations'] as List<dynamic>?) ?? const [])
        .whereType<String>()
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();
    notifyListeners();
  }

  Future<void> setThemePreset(ThemePreset value) async {
    if (themePreset == value) return;
    themePreset = value;
    notifyListeners();
    await _persist();
  }

  Future<void> setShowFavoritesOnlyOnHome(bool value) async {
    if (showFavoritesOnlyOnHome == value) return;
    showFavoritesOnlyOnHome = value;
    notifyListeners();
    await _persist();
  }

  Future<void> setShowHomeTips(bool value) async {
    if (showHomeTips == value) return;
    showHomeTips = value;
    notifyListeners();
    await _persist();
  }

  Future<void> setHomeShelfColumns(int value) async {
    final clamped = value.clamp(1, 2);
    if (homeShelfColumns == clamped) return;
    homeShelfColumns = clamped;
    notifyListeners();
    await _persist();
  }

  Future<void> setShelfSortMode(BeerSortMode value) async {
    if (shelfSortMode == value) return;
    shelfSortMode = value;
    notifyListeners();
    await _persist();
  }

  Future<void> setDateStyle(DateStyle value) async {
    if (dateStyle == value) return;
    dateStyle = value;
    notifyListeners();
    await _persist();
  }

  Future<void> setCurrencySymbol(String value) async {
    if (currencySymbol == value || !currencySymbols.contains(value)) return;
    currencySymbol = value;
    notifyListeners();
    await _persist();
  }

  Future<void> setVolumeUnit(VolumeUnit value) async {
    if (volumeUnit == value) return;
    volumeUnit = value;
    notifyListeners();
    await _persist();
  }

  Future<void> setHaptics(bool value) async {
    if (haptics == value) return;
    haptics = value;
    notifyListeners();
    await _persist();
  }

  Future<void> setReduceMotion(bool value) async {
    if (reduceMotion == value) return;
    reduceMotion = value;
    notifyListeners();
    await _persist();
  }

  Future<void> setSloganMode(SloganMode value) async {
    if (sloganMode == value) return;
    sloganMode = value;
    notifyListeners();
    await _persist();
  }

  Future<void> setFixedSloganIndex(int value) async {
    if (fixedSloganIndex == value) return;
    fixedSloganIndex = value;
    notifyListeners();
    await _persist();
  }

  Future<void> setDefaultProductFormat(ProductFormat value) async {
    if (defaultProductFormat == value) return;
    defaultProductFormat = value;
    notifyListeners();
    await _persist();
  }

  Future<void> setDefaultPurchaseSelection(String? value) async {
    if (defaultPurchaseSelection == value) return;
    defaultPurchaseSelection = value;
    notifyListeners();
    await _persist();
  }

  bool _isSavedPlace(String place, {String? except}) =>
      customPurchaseLocations.any((item) => item != except && item.toLowerCase() == place.toLowerCase());

  /// Whether saved place [from] can be renamed to [to]: not empty, and not
  /// the name of another saved place (letter case aside).
  bool canRenameCustomPurchaseLocation(String from, String to) {
    final trimmed = to.trim();
    return customPurchaseLocations.contains(from) && trimmed.isNotEmpty && !_isSavedPlace(trimmed, except: from);
  }

  /// Renames a saved place (and the Add beer default if it points there).
  /// Returns false when [canRenameCustomPurchaseLocation] says no.
  Future<bool> renameCustomPurchaseLocation(String from, String to) async {
    if (!canRenameCustomPurchaseLocation(from, to)) return false;
    final trimmed = to.trim();
    final index = customPurchaseLocations.indexOf(from);
    if (trimmed == from) return true;
    customPurchaseLocations = [...customPurchaseLocations]..[index] = trimmed;
    if (defaultPurchaseSelection == purchaseSelectionForSaved(from)) {
      defaultPurchaseSelection = purchaseSelectionForSaved(trimmed);
    }
    notifyListeners();
    await _persist();
    return true;
  }

  /// Removes a saved place from the list; beers bought there keep the name.
  Future<void> removeCustomPurchaseLocation(String place) async {
    if (!customPurchaseLocations.contains(place)) return;
    customPurchaseLocations = customPurchaseLocations.where((item) => item != place).toList();
    if (defaultPurchaseSelection == purchaseSelectionForSaved(place)) {
      defaultPurchaseSelection = null;
    }
    notifyListeners();
    await _persist();
  }

  Future<void> markBackedUp(DateTime when) async {
    lastBackupAt = when;
    backupReminderSnoozedUntil = null;
    notifyListeners();
    await _persist();
  }

  Future<void> setBackupReminder(bool value) async {
    if (backupReminder == value) return;
    backupReminder = value;
    notifyListeners();
    await _persist();
  }

  /// "Later" on the home reminder: quiet until [until].
  Future<void> snoozeBackupReminder(DateTime until) async {
    backupReminderSnoozedUntil = until;
    notifyListeners();
    await _persist();
  }

  /// After Erase all data: forget the saved places and the backup history;
  /// every other choice stays.
  Future<void> clearAfterErase() async {
    customPurchaseLocations = [];
    if (defaultPurchaseSelection?.startsWith(savedPurchaseSelectionPrefix) ?? false) {
      defaultPurchaseSelection = null;
    }
    lastBackupAt = null;
    backupReminderSnoozedUntil = null;
    notifyListeners();
    await _persist();
  }

  Future<void> setStatsDrinksOverTime(bool value) async {
    if (statsDrinksOverTime == value) return;
    statsDrinksOverTime = value;
    notifyListeners();
    await _persist();
  }

  Future<void> setStatsSpending(bool value) async {
    if (statsSpending == value) return;
    statsSpending = value;
    notifyListeners();
    await _persist();
  }

  Future<void> setStatsTaste(bool value) async {
    if (statsTaste == value) return;
    statsTaste = value;
    notifyListeners();
    await _persist();
  }

  Future<void> setStatsTypesBreweries(bool value) async {
    if (statsTypesBreweries == value) return;
    statsTypesBreweries = value;
    notifyListeners();
    await _persist();
  }

  Future<void> setStatsPlaces(bool value) async {
    if (statsPlaces == value) return;
    statsPlaces = value;
    notifyListeners();
    await _persist();
  }

  Future<void> bumpHeroSloganIndex() async {
    heroSloganIndex += 1;
    notifyListeners();
    await _persist();
  }

  Future<void> markFeatureLogSeen(String version) async {
    if (lastSeenAppVersion == version) return;
    lastSeenAppVersion = version;
    notifyListeners();
    await _persist();
  }

  Future<void> addCustomPurchaseLocation(String value) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    if (_isSavedPlace(trimmed)) return;
    customPurchaseLocations = [...customPurchaseLocations, trimmed];
    notifyListeners();
    await _persist();
  }

  Map<String, Object?> toJson() => {
        'themePreset': themePreset.storageKey,
        'showFavoritesOnlyOnHome': showFavoritesOnlyOnHome,
        'showHomeTips': showHomeTips,
        'homeShelfColumns': homeShelfColumns,
        'shelfSortMode': shelfSortMode.name,
        'dateStyle': dateStyle.name,
        'currencySymbol': currencySymbol,
        'volumeUnit': volumeUnit.name,
        'haptics': haptics,
        'reduceMotion': reduceMotion,
        'sloganMode': sloganMode.name,
        'fixedSloganIndex': fixedSloganIndex,
        'defaultProductFormat': defaultProductFormat.name,
        'defaultPurchaseSelection': defaultPurchaseSelection,
        'lastBackupAt': lastBackupAt?.toIso8601String(),
        'backupReminder': backupReminder,
        'backupReminderSnoozedUntil': backupReminderSnoozedUntil?.toIso8601String(),
        'statsDrinksOverTime': statsDrinksOverTime,
        'statsSpending': statsSpending,
        'statsTaste': statsTaste,
        'statsTypesBreweries': statsTypesBreweries,
        'statsPlaces': statsPlaces,
        'heroSloganIndex': heroSloganIndex,
        'lastSeenAppVersion': lastSeenAppVersion,
        'customPurchaseLocations': customPurchaseLocations,
      };

  Future<void> _persist() async {
    _baseDirectory ??= await _resolveBaseDirectory();
    final file = File(p.join(_baseDirectory!.path, _fileName));
    if (!await _baseDirectory!.exists()) {
      await _baseDirectory!.create(recursive: true);
    }
    await file.writeAsString(jsonEncode(toJson()));
  }

  Future<Directory> _resolveBaseDirectory() async {
    final base = await getApplicationSupportDirectory();
    if (!await base.exists()) {
      await base.create(recursive: true);
    }
    return base;
  }
}

/// Makes the app's settings reachable from any widget below it, for display
/// choices such as the date style. Without one (e.g. in a widget test) the
/// display falls back to the defaults.
class AppSettingsScope extends InheritedNotifier<AppSettings> {
  const AppSettingsScope({super.key, required AppSettings settings, required super.child}) : super(notifier: settings);

  static AppSettings? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppSettingsScope>()?.notifier;

  /// For event handlers: reads without rebuilding on changes.
  static AppSettings? read(BuildContext context) => context.getInheritedWidgetOfExactType<AppSettingsScope>()?.notifier;
}

DateTime? _dateFromStorage(Object? stored) => stored is String ? DateTime.tryParse(stored) : null;

/// The stored enum by name, or [fallback] for a missing or unknown value.
T _enumFromStorage<T extends Enum>(List<T> values, Object? stored, T fallback) {
  for (final value in values) {
    if (value.name == stored) {
      return value;
    }
  }
  return fallback;
}

ThemeData buildPintDexTheme(ThemePreset preset) {
  final palette = _paletteFor(preset);
  final scheme = ColorScheme.fromSeed(
    seedColor: palette.seed,
    brightness: Brightness.dark,
  ).copyWith(
    surface: palette.surface,
    primaryContainer: palette.primaryContainer,
    secondaryContainer: palette.secondaryContainer,
    tertiary: palette.tertiary,
    outline: palette.tertiary.withValues(alpha: 0.35),
    outlineVariant: palette.tertiary.withValues(alpha: 0.18),
  );

  final baseTextTheme = ThemeData.dark().textTheme.apply(
        fontFamily: 'Special Elite',
        bodyColor: scheme.onSurface,
        displayColor: scheme.onSurface,
      );

  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Special Elite',
    colorScheme: scheme,
    scaffoldBackgroundColor: palette.background,
    textTheme: baseTextTheme.copyWith(
      headlineLarge: baseTextTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w900, letterSpacing: -1.1),
      headlineMedium: baseTextTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900, letterSpacing: -0.9),
      headlineSmall: baseTextTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900, letterSpacing: -0.6),
      titleLarge: baseTextTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.25),
      titleMedium: baseTextTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: scheme.onSurface,
      centerTitle: false,
      toolbarHeight: 64,
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.82),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30), side: BorderSide(color: scheme.outlineVariant)),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.72),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide(color: scheme.outlineVariant)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide(color: scheme.outlineVariant)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide(color: scheme.tertiary, width: 1.4)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? scheme.tertiary : scheme.outline),
      trackColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? scheme.tertiary.withValues(alpha: 0.35) : scheme.surfaceContainerHighest),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      side: BorderSide(color: scheme.outlineVariant),
      // Chip ignores ThemeData.fontFamily when labelStyle is set, so name it here.
      labelStyle: TextStyle(fontFamily: 'Special Elite', color: scheme.onSurface, fontWeight: FontWeight.w700),
      secondaryLabelStyle: TextStyle(fontFamily: 'Special Elite', color: scheme.onSurface, fontWeight: FontWeight.w700),
      backgroundColor: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
      selectedColor: scheme.tertiary.withValues(alpha: 0.18),
      secondarySelectedColor: scheme.tertiary.withValues(alpha: 0.18),
      showCheckmark: false,
    ),
  );
}

_ThemePalette _paletteFor(ThemePreset preset) => switch (preset) {
      ThemePreset.rusticPub => _ThemePalette(
          seed: const Color(0xFFD39A43),
          background: const Color(0xFF0B0705),
          surface: const Color(0xFF15100C),
          primaryContainer: const Color(0xFF2B1C14),
          secondaryContainer: const Color(0xFF1D241D),
          tertiary: const Color(0xFFD39A43),
        ),
      ThemePreset.neonGraffiti => _ThemePalette(
          seed: const Color(0xFF53FFD8),
          background: const Color(0xFF06070B),
          surface: const Color(0xFF10141B),
          primaryContainer: const Color(0xFF151D2C),
          secondaryContainer: const Color(0xFF12262E),
          tertiary: const Color(0xFF53FFD8),
        ),
    };

class _ThemePalette {
  const _ThemePalette({
    required this.seed,
    required this.background,
    required this.surface,
    required this.primaryContainer,
    required this.secondaryContainer,
    required this.tertiary,
  });

  final Color seed;
  final Color background;
  final Color surface;
  final Color primaryContainer;
  final Color secondaryContainer;
  final Color tertiary;
}
