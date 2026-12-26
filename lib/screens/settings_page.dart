import 'dart:math' as math;

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/backup_export.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/utils/layout.dart';
import 'package:beer_tracker/utils/slogans.dart';
import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/widgets/feature_log_dialog.dart';
import 'package:beer_tracker/widgets/grunge/grunge.dart';

/// Cream ink used for body copy on the dark boards, matching the home header.
const Color _ink = Color(0xFFF4E2BF);
const Color _inkMuted = Color(0xFFDCD0B8);

TextStyle _bodyStyle({Color color = _inkMuted, double size = 14}) =>
    TextStyle(fontFamily: 'Special Elite', fontSize: size, height: 1.35, color: color);

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.repository, required this.settings});

  final BeerRepository repository;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) {
        return GrungeBackground(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              foregroundColor: NeonTone.green.color,
              iconTheme: IconThemeData(color: NeonTone.green.color),
              title: Text(
                'SETTINGS',
                style: TextStyle(
                  fontFamily: stencilFontFamily,
                  fontFamilyFallback: stencilFontFallback,
                  fontSize: 30,
                  letterSpacing: 2,
                  color: NeonTone.green.color,
                  shadows: [
                    Shadow(color: NeonTone.green.color.withValues(alpha: 0.55), blurRadius: 14),
                    const Shadow(color: Colors.black, blurRadius: 2, offset: Offset(0, 2)),
                  ],
                ),
              ),
            ),
            body: ListView(
              padding: EdgeInsets.fromLTRB(readingPageInset(context, 14), 4, readingPageInset(context, 14), 28),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 24),
                  child: Text('Everything here saves on this phone.', style: _bodyStyle(color: const Color(0xFFD5CBB6))),
                ),
                _Section(
                  board: 0,
                  tone: NeonTone.green,
                  title: 'Shelf',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Wide windows fit as many cards as look good instead.
                      if (MediaQuery.sizeOf(context).width < wideLayoutWidth) ...[
                        const _SubLabel('Cards across'),
                        _StripChoice<int>(
                          options: const [(1, '1 card'), (2, '2 cards')],
                          selected: settings.homeShelfColumns,
                          onSelected: settings.setHomeShelfColumns,
                        ),
                        const SizedBox(height: 16),
                      ],
                      const _SubLabel('Sort'),
                      // Two rows of two: four in one row are cut off on a 360dp phone.
                      for (final row in [
                        [BeerSortMode.newest, BeerSortMode.best],
                        [BeerSortMode.title, BeerSortMode.oldest],
                      ]) ...[
                        if (row.first != BeerSortMode.newest) const SizedBox(height: 10),
                        _StripChoice<BeerSortMode>(
                          options: [for (final mode in row) (mode, mode.label)],
                          selected: settings.shelfSortMode,
                          onSelected: settings.setShelfSortMode,
                        ),
                      ],
                      const SizedBox(height: 8),
                      _SwitchTile(
                        title: 'Open on Favorites',
                        subtitle: 'Show only favorites on the shelf',
                        value: settings.showFavoritesOnlyOnHome,
                        onChanged: settings.setShowFavoritesOnlyOnHome,
                      ),
                    ],
                  ),
                ),
                _Section(
                  board: 1,
                  tone: NeonTone.purple,
                  title: 'Cards & dates',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SwitchTile(
                        title: 'Card colors by type',
                        subtitle: 'Green for IPA, blue for lager and so on',
                        value: settings.cardColorsByType,
                        onChanged: settings.setCardColorsByType,
                      ),
                      const SizedBox(height: 12),
                      const _SubLabel('Date style'),
                      _StripChoice<DateStyle>(
                        options: const [(DateStyle.dayFirst, '1 Oct 2026'), (DateStyle.monthFirst, 'Oct 1, 2026')],
                        selected: settings.dateStyle,
                        onSelected: settings.setDateStyle,
                      ),
                      const SizedBox(height: 16),
                      const _SubLabel('Currency'),
                      _StripChoice<String>(
                        options: [for (final symbol in currencySymbols) (symbol, symbol)],
                        selected: settings.currencySymbol,
                        onSelected: settings.setCurrencySymbol,
                      ),
                      const SizedBox(height: 16),
                      const _SubLabel('Serving sizes'),
                      _StripChoice<VolumeUnit>(
                        options: const [(VolumeUnit.ml, 'ml'), (VolumeUnit.usFlOz, 'US fl oz')],
                        selected: settings.volumeUnit,
                        onSelected: settings.setVolumeUnit,
                      ),
                    ],
                  ),
                ),
                _Section(
                  board: 2,
                  tone: NeonTone.green,
                  title: 'Feel',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SwitchTile(
                        title: 'Haptic buzz',
                        subtitle: 'A light buzz when you $tapWord DRINK or pick up a card',
                        value: settings.haptics,
                        onChanged: settings.setHaptics,
                      ),
                      const _Line(),
                      _SwitchTile(
                        title: 'Reduce motion',
                        subtitle: 'Pick up and flip cards instantly, without animation',
                        value: settings.reduceMotion,
                        onChanged: settings.setReduceMotion,
                      ),
                      const _Line(),
                      _SwitchTile(
                        title: 'Show home tips',
                        subtitle: 'Card, drink, and backup hints on the home screen',
                        value: settings.showHomeTips,
                        onChanged: settings.setShowHomeTips,
                      ),
                      const SizedBox(height: 12),
                      const _SubLabel('Home slogan: a new one each launch, one you keep, or none'),
                      _StripChoice<SloganMode>(
                        // Short: three of them share one row on a 360dp phone.
                        options: const [(SloganMode.rotate, 'New'), (SloganMode.fixed, 'Keep'), (SloganMode.off, 'Off')],
                        selected: settings.sloganMode,
                        onSelected: settings.setSloganMode,
                      ),
                      if (settings.sloganMode == SloganMode.fixed) ...[
                        const SizedBox(height: 10),
                        _SloganPickerRow(settings: settings),
                      ],
                    ],
                  ),
                ),
                _Section(
                  board: 3,
                  tone: NeonTone.purple,
                  title: 'Stats',
                  subtitle: 'Extra sections on the Stats page. The rest always show.',
                  child: Column(
                    children: [
                      _SwitchTile(title: 'Drinks over time', subtitle: 'Drinks per month for the last year', value: settings.statsDrinksOverTime, onChanged: settings.setStatsDrinksOverTime),
                      const _Line(),
                      _SwitchTile(title: 'Spending', subtitle: 'Total spent, per drink, and the priciest beer', value: settings.statsSpending, onChanged: settings.setStatsSpending),
                      const _Line(),
                      _SwitchTile(title: 'Your taste', subtitle: 'Average sweet, bitter, body, acidity, and top flavors', value: settings.statsTaste, onChanged: settings.setStatsTaste),
                      const _Line(),
                      _SwitchTile(title: 'Types & breweries', subtitle: 'How many of each type, and your top breweries', value: settings.statsTypesBreweries, onChanged: settings.setStatsTypesBreweries),
                      const _Line(),
                      _SwitchTile(title: 'Where you buy', subtitle: 'The places you buy from most', value: settings.statsPlaces, onChanged: settings.setStatsPlaces),
                    ],
                  ),
                ),
                _Section(
                  board: 4,
                  tone: NeonTone.green,
                  title: 'New beer defaults',
                  subtitle: 'What Add beer starts with, so you type less. Editing a beer is not affected.',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Dropdown<ProductFormat>(
                        label: 'Serving size',
                        value: settings.defaultProductFormat,
                        items: [for (final format in ProductFormat.values) (format, format.label)],
                        onChanged: settings.setDefaultProductFormat,
                      ),
                      const SizedBox(height: 14),
                      _Dropdown<String?>(
                        label: 'Bought at',
                        value: settings.defaultPurchaseSelection,
                        items: [
                          (null, 'Custom (type it each time)'),
                          for (final type in purchasePlaceTypes) (purchaseSelectionForType(type), type.label),
                          for (final place in settings.customPurchaseLocations) (purchaseSelectionForSaved(place), place),
                        ],
                        onChanged: settings.setDefaultPurchaseSelection,
                      ),
                    ],
                  ),
                ),
                _Section(
                  board: 0,
                  tone: NeonTone.purple,
                  title: 'Saved places',
                  subtitle: 'Places you saved under "Bought at". Renaming one also renames it on your beers; deleting only takes it off this list.',
                  child: _SavedPlaces(repository: repository, settings: settings),
                ),
                _Section(
                  board: 1,
                  tone: NeonTone.green,
                  title: 'Backup',
                  subtitle: 'A backup holds every beer with its photos and drinks, so a new phone gets it all back.',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(lastBackupText(settings.lastBackupAt, DateTime.now()), style: _bodyStyle(color: _ink, size: 15)),
                      const SizedBox(height: 12),
                      _PaintButton(
                        label: 'Export backup',
                        onPressed: () => _exportBackup(context),
                      ),
                      const SizedBox(height: 12),
                      _PaintButton(
                        label: 'Import backup',
                        onPressed: () => _importBackup(context),
                      ),
                      const SizedBox(height: 4),
                      _SwitchTile(
                        title: 'Backup reminder',
                        subtitle: 'A note on the home screen when it is time to back up again',
                        value: settings.backupReminder,
                        onChanged: settings.setBackupReminder,
                      ),
                      const _Line(),
                      const _SubLabel('Spreadsheet'),
                      Text('A table of your beers, ratings and drinks for Excel or Google Sheets. It is not a backup: no photos, and it cannot be imported.', style: _bodyStyle()),
                      const SizedBox(height: 12),
                      _PaintButton(
                        label: 'Export CSV',
                        onPressed: () => runExportWithMessages(context, () => exportCsvFile(repository), done: 'Spreadsheet exported', failed: 'Could not export the spreadsheet'),
                      ),
                    ],
                  ),
                ),
                _Section(
                  board: 2,
                  tone: NeonTone.purple,
                  title: 'About',
                  subtitle: 'PintDex v$appVersion. No account, no ads, no tracking: your beers and photos stay on this device.',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        settings.lastSeenAppVersion == appVersion
                            ? 'You are up to date on this device.'
                            : 'There are new release notes waiting for you.',
                        style: _bodyStyle(color: _ink),
                      ),
                      const SizedBox(height: 12),
                      _PaintButton(
                        label: 'View release notes',
                        onPressed: () async {
                          await showFeatureLogDialog(context, version: appVersion);
                          if (context.mounted) {
                            await settings.markFeatureLogSeen(appVersion);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      _PaintButton(
                        label: 'Licenses',
                        onPressed: () => showLicensePage(
                          context: context,
                          applicationName: 'PintDex',
                          applicationVersion: appVersion,
                          applicationIcon: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Image.asset('assets/beer-icon.png', width: 64, height: 64, cacheWidth: 200),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                _Section(
                  board: 3,
                  tone: NeonTone.green,
                  title: 'Danger zone',
                  danger: true,
                  subtitle: 'Erase every beer, photo, drink and saved place from this phone. Your settings stay.',
                  child: _PaintButton(
                    label: 'Erase all data',
                    paint: _Paint.red,
                    onPressed: () => _eraseAll(context),
                  ),
                ),
                const SizedBox(height: 4),
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xB3000000),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'v$appVersion',
                      style: _bodyStyle(size: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<bool> _exportBackup(BuildContext context) =>
      runExportWithMessages(context, () => exportBackupFile(repository, settings), done: 'Backup exported', failed: 'Could not export the backup');

  /// Offers a backup first (a cancelled or failed one stops here), then asks
  /// for ERASE to be typed before erasing.
  Future<void> _eraseAll(BuildContext context) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Export a backup first?'),
        content: const Text('Erasing removes every beer, photo, drink and saved place from this phone. A backup lets you bring them back.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(context).pop('skip'), child: const Text('Skip')),
          FilledButton(onPressed: () => Navigator.of(context).pop('export'), child: const Text('Export backup')),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice == 'export' && !await _exportBackup(context)) return;
    if (!context.mounted) return;

    final confirmed = await showDialog<bool>(context: context, builder: (context) => const _EraseConfirmDialog());
    if (confirmed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await Future.wait([repository.eraseAll(), settings.clearAfterErase()]);
      messenger.showSnackBar(const SnackBar(content: Text('All beers erased')));
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('Could not erase everything: $error')));
    }
  }

  Future<void> _importBackup(BuildContext context) async {
    final file = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(label: 'JSON', extensions: ['json']),
      ],
    );
    if (file == null) {
      return;
    }

    if (!context.mounted) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Import backup?'),
        content: const Text('This will replace the current beer list with the backup file contents.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Import')),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) {
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    try {
      final count = await repository.importBackup(file.path);
      messenger.showSnackBar(SnackBar(content: Text('Imported $count beers')));
    } on BackupFormatException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('Could not import that file: $error')));
    }
  }
}

/// The card boards sections are painted on, with their height for a width of 1.
const List<(String, double)> _boards = [
  ('assets/settings/board-1.webp', 1332 / 776),
  ('assets/settings/board-2.webp', 1311 / 776),
  ('assets/settings/board-3.webp', 1120 / 776),
  ('assets/settings/board-4.webp', 1117 / 776),
  ('assets/settings/board-5.webp', 1123 / 776),
];

/// One group of settings: a card board with its name stencilled on it.
class _Section extends StatelessWidget {
  const _Section({required this.board, required this.tone, required this.title, required this.child, this.subtitle, this.danger = false});

  final int board;
  final NeonTone tone;
  final String title;
  final String? subtitle;
  final Widget child;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Stack(
        key: ValueKey('section-$title'),
        children: [
          Positioned.fill(child: _Board(board: board)),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _StencilTitle(title, color: danger ? const Color(0xFFF0503F) : (tone == NeonTone.green ? tone.color : const Color(0xFFB879FF))),
                const SizedBox(height: 10),
                if (subtitle != null) ...[Text(subtitle!, style: _bodyStyle()), const SizedBox(height: 12)],
                child,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Board art at its own proportions, never stretched: the top of the picture
/// hangs from the top edge and fades into its bottom, which sits on the
/// bottom edge, so a section of any height keeps the whole frame.
class _Board extends StatelessWidget {
  const _Board({required this.board});

  final int board;

  @override
  Widget build(BuildContext context) {
    final (asset, ratio) = _boards[board];
    Widget art(Alignment alignment) => Image.asset(asset, fit: BoxFit.fitWidth, alignment: alignment, filterQuality: FilterQuality.medium, excludeFromSemantics: true);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF121211),
        borderRadius: BorderRadius.circular(5),
        boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 8, offset: Offset(0, 5))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final artHeight = constraints.maxWidth * ratio;
            // Stop above the bottom frame, which the other copy draws.
            final topHeight = math.min(constraints.maxHeight - 18, artHeight - 40);
            return Stack(
              children: [
                Positioned(left: 0, right: 0, bottom: 0, height: math.min(constraints.maxHeight, artHeight), child: art(Alignment.bottomCenter)),
                if (topHeight > 0)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: topHeight,
                    child: ShaderMask(
                      blendMode: BlendMode.dstIn,
                      shaderCallback: (rect) => LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: const [Colors.white, Colors.white, Colors.transparent],
                        stops: [0, math.max(0, 1 - 40 / topHeight), 1],
                      ).createShader(rect),
                      child: art(Alignment.topCenter),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _StencilTitle extends StatelessWidget {
  const _StencilTitle(this.title, {required this.color});

  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          title.toUpperCase(),
          maxLines: 1,
          style: TextStyle(
            fontFamily: stencilFontFamily,
            fontFamilyFallback: stencilFontFallback,
            fontSize: 22,
            letterSpacing: 1.5,
            color: color,
            shadows: const [Shadow(color: Colors.black, blurRadius: 2, offset: Offset(0, 2))],
          ),
        ),
      ),
    );
  }
}

/// Thin line between two rows.
class _Line extends StatelessWidget {
  const _Line();

  @override
  Widget build(BuildContext context) => const Divider(height: 9, thickness: 1, color: Color(0x1CF4E2BF));
}

/// A labelled dropdown in the settings look.
class _Dropdown<T> extends StatelessWidget {
  const _Dropdown({required this.label, required this.value, required this.items, required this.onChanged});

  final String label;
  final T value;
  final List<(T, String)> items;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    // A dropdown throws on a value it does not list (say, a default place
    // that was since deleted), so show the first option instead.
    final shown = items.any((item) => item.$1 == value) ? value : items.first.$1;
    return DropdownButtonFormField<T>(
      key: ValueKey(shown),
      // ignore: deprecated_member_use
      value: shown,
      isExpanded: true,
      style: _bodyStyle(color: _ink, size: 16),
      dropdownColor: const Color(0xFF151515),
      decoration: InputDecoration(labelText: label, labelStyle: _bodyStyle(color: NeonTone.green.color)),
      items: [
        for (final (itemValue, text) in items)
          DropdownMenuItem<T>(value: itemValue, child: Text(text, overflow: TextOverflow.ellipsis)),
      ],
      onChanged: (picked) {
        if (picked != null || null is T) {
          onChanged(picked as T);
        }
      },
    );
  }
}

/// The saved "Bought at" places, each with rename and delete.
class _SavedPlaces extends StatelessWidget {
  const _SavedPlaces({required this.repository, required this.settings});

  final BeerRepository repository;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final places = settings.customPurchaseLocations;
    if (places.isEmpty) {
      return Text('None yet. In Add beer, pick Bought at: Custom, type the place and $tapWord Save.', style: _bodyStyle(color: _ink));
    }
    return Column(
      children: [
        for (final place in places)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Expanded(child: Text(place, style: _bodyStyle(color: _ink, size: 16))),
                NeonIconButton(glyph: NeonGlyph.edit, size: 22, tooltip: 'Rename $place', onPressed: () => _rename(context, place)),
                const SizedBox(width: 6),
                NeonIconButton(glyph: NeonGlyph.close, tone: NeonTone.purple, size: 22, tooltip: 'Delete $place', onPressed: () => _delete(context, place)),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _rename(BuildContext context, String place) async {
    final renamed = await showDialog<String>(
      context: context,
      builder: (context) => _RenamePlaceDialog(place: place, settings: settings),
    );
    if (renamed == null || renamed == place || !settings.canRenameCustomPurchaseLocation(place, renamed)) return;
    await Future.wait([
      settings.renameCustomPurchaseLocation(place, renamed),
      repository.renamePurchaseLocation(place, renamed),
    ]);
  }

  Future<void> _delete(BuildContext context, String place) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete saved place?'),
        content: Text('Take "$place" off your saved places? Beers bought there keep it.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed == true) {
      await settings.removeCustomPurchaseLocation(place);
    }
  }
}

/// Pops true once ERASE is typed and Erase tapped.
class _EraseConfirmDialog extends StatefulWidget {
  const _EraseConfirmDialog();

  @override
  State<_EraseConfirmDialog> createState() => _EraseConfirmDialogState();
}

class _EraseConfirmDialogState extends State<_EraseConfirmDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final typed = _controller.text.trim().toUpperCase() == 'ERASE';
    return AlertDialog(
      title: const Text('Erase all data?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("This can't be undone. Type ERASE to confirm."),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Type ERASE'),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
        FilledButton(onPressed: typed ? () => Navigator.of(context).pop(true) : null, child: const Text('Erase')),
      ],
    );
  }
}

/// Pops the new name; Save is off while it is empty or already saved.
class _RenamePlaceDialog extends StatefulWidget {
  const _RenamePlaceDialog({required this.place, required this.settings});

  final String place;
  final AppSettings settings;

  @override
  State<_RenamePlaceDialog> createState() => _RenamePlaceDialogState();
}

class _RenamePlaceDialogState extends State<_RenamePlaceDialog> {
  late final TextEditingController _controller = TextEditingController(text: widget.place);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String? get _problem {
    if (_controller.text.trim().isEmpty) return 'Type a name';
    return widget.settings.canRenameCustomPurchaseLocation(widget.place, _controller.text) ? null : 'Already saved';
  }

  @override
  Widget build(BuildContext context) {
    final problem = _problem;
    return AlertDialog(
      title: const Text('Rename place'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: 'Name', errorText: problem),
        onChanged: (_) => setState(() {}),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(
          onPressed: problem == null ? () => Navigator.of(context).pop(_controller.text.trim()) : null,
          child: const Text('Save'),
        ),
      ],
    );
  }
}

/// The kept slogan; tap to choose another from the list.
class _SloganPickerRow extends StatelessWidget {
  const _SloganPickerRow({required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final index = settings.fixedSloganIndex.clamp(0, heroSlogans.length - 1);
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        title: Text('"${heroSlogans[index]}"', style: _bodyStyle(color: _ink, size: 15)),
        subtitle: Text('$tapWordCapitalized to choose another', style: _bodyStyle(size: 13)),
        trailing: Icon(Icons.chevron_right_rounded, color: NeonTone.green.color),
        onTap: () async {
          final picked = await showDialog<int>(
            context: context,
            builder: (context) => SimpleDialog(
              title: const Text('Keep which slogan?'),
              children: [
                for (var i = 0; i < heroSlogans.length; i++)
                  SimpleDialogOption(
                    onPressed: () => Navigator.of(context).pop(i),
                    child: Text(heroSlogans[i], style: TextStyle(fontWeight: i == index ? FontWeight.w900 : FontWeight.w400)),
                  ),
              ],
            ),
          );
          if (picked != null) {
            await settings.setFixedSloganIndex(picked);
          }
        },
      ),
    );
  }
}

/// A small heading for one control inside a section.
class _SubLabel extends StatelessWidget {
  const _SubLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: _bodyStyle(color: _ink, size: 15)),
    );
  }
}

/// A row with a light switch: up and green is on, down and grey is off.
class _SwitchTile extends StatelessWidget {
  const _SwitchTile({required this.title, required this.subtitle, required this.value, required this.onChanged});

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        toggled: value,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => onChanged(!value),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: _bodyStyle(color: _ink, size: 16)),
                        Text(subtitle, style: _bodyStyle(size: 13)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Image.asset(
                    value ? 'assets/settings/switch-on.png' : 'assets/settings/switch-off.png',
                    width: 48,
                    height: 48,
                    filterQuality: FilterQuality.medium,
                    gaplessPlayback: true,
                    excludeFromSemantics: true,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Options side by side on paint strips, the chosen one green.
class _StripChoice<T> extends StatelessWidget {
  const _StripChoice({required this.options, required this.selected, required this.onSelected});

  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final (i, (value, label)) in options.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: _PaintStrip(label: label, selected: value == selected, paint: value == selected ? _Paint.green : _Paint.off, onTap: () => onSelected(value))),
        ],
      ],
    );
  }
}

/// A full-width button on a paint strip.
class _PaintButton extends StatelessWidget {
  const _PaintButton({required this.label, required this.onPressed, this.paint = _Paint.purple});

  final String label;
  final VoidCallback onPressed;
  final _Paint paint;

  @override
  Widget build(BuildContext context) => _PaintStrip(label: label, paint: paint, onTap: onPressed);
}

enum _Paint {
  green('assets/settings/strip-green.png', Color(0xFF14120C)),
  purple('assets/settings/strip-purple.png', Color(0xFFF6ECD8)),
  red('assets/settings/strip-red.png', Color(0xFFF6ECD8)),
  off('assets/settings/strip-off.png', _inkMuted);

  const _Paint(this.asset, this.text);

  final String asset;
  final Color text;
}

/// A brushed strip of paint. Only its plain middle grows with the width; the
/// ragged ends keep their shape.
class _PaintStrip extends StatelessWidget {
  const _PaintStrip({required this.label, required this.paint, required this.onTap, this.selected});

  final String label;
  final _Paint paint;
  final VoidCallback onTap;

  /// Null for a plain button.
  final bool? selected;

  static const double _height = 44;
  static const double _scale = 141 / _height;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: _height),
            padding: const EdgeInsets.fromLTRB(10, 9, 10, 6),
            decoration: BoxDecoration(
              image: DecorationImage(
                image: AssetImage(paint.asset),
                scale: _scale,
                fit: BoxFit.fill,
                centerSlice: const Rect.fromLTRB(40 / _scale, 40 / _scale, 580 / _scale, 100 / _scale),
                filterQuality: FilterQuality.medium,
              ),
            ),
            child: Center(
              heightFactor: 1,
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: _bodyStyle(color: paint.text, size: 15.5)),
            ),
          ),
        ),
      ),
    );
  }
}
