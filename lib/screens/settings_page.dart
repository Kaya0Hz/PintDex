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
const Color _inkMuted = Color(0xFFBFB29A);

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
                _Section(
                  title: 'Taproom controls',
                  subtitle: 'Tune the shelf, cards, and backups without touching your beer data.',
                  child: Row(
                    children: [
                      const NeonIcon(NeonGlyph.tune, tone: NeonTone.purple, size: 30),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text('Everything here saves locally on this device.', style: _bodyStyle(color: _ink)),
                      ),
                    ],
                  ),
                ),
                _Section(
                  title: 'Shelf',
                  tone: NeonTone.purple,
                  subtitle: 'How the home shelf looks when you open the app.',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Wide windows fit as many cards as look good instead.
                      if (MediaQuery.sizeOf(context).width < wideLayoutWidth) ...[
                        const _SubLabel('Cards across, when the screen is wide enough'),
                        _NeonSegments<int>(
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
                        _NeonSegments<BeerSortMode>(
                          options: [for (final mode in row) (mode, mode.label)],
                          selected: settings.shelfSortMode,
                          onSelected: settings.setShelfSortMode,
                        ),
                      ],
                      const SizedBox(height: 8),
                      _NeonSwitchTile(
                        title: 'Open on Favorites',
                        subtitle: 'Show only favorites on the shelf (same as the heart on the home screen)',
                        value: settings.showFavoritesOnlyOnHome,
                        onChanged: settings.setShowFavoritesOnlyOnHome,
                      ),
                    ],
                  ),
                ),
                _Section(
                  title: 'Cards & dates',
                  subtitle: "Card colors, and how dates, prices and serving sizes read. Times follow your phone's 24-hour setting.",
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _NeonSwitchTile(
                        title: 'Card colors by type',
                        subtitle: 'Green for IPA, blue for lager and so on. Off makes every card purple and green',
                        value: settings.cardColorsByType,
                        onChanged: settings.setCardColorsByType,
                      ),
                      const SizedBox(height: 12),
                      const _SubLabel('Date style'),
                      _NeonSegments<DateStyle>(
                        options: const [(DateStyle.dayFirst, '1 Oct 2026'), (DateStyle.monthFirst, 'Oct 1, 2026')],
                        selected: settings.dateStyle,
                        onSelected: settings.setDateStyle,
                      ),
                      const SizedBox(height: 16),
                      const _SubLabel('Currency'),
                      _NeonChoiceWrap<String>(
                        options: [for (final symbol in currencySymbols) (symbol, symbol)],
                        selected: settings.currencySymbol,
                        onSelected: settings.setCurrencySymbol,
                      ),
                      const SizedBox(height: 16),
                      const _SubLabel('Serving sizes'),
                      _NeonSegments<VolumeUnit>(
                        options: const [(VolumeUnit.ml, 'ml'), (VolumeUnit.usFlOz, 'US fl oz')],
                        selected: settings.volumeUnit,
                        onSelected: settings.setVolumeUnit,
                      ),
                    ],
                  ),
                ),
                _Section(
                  title: 'Feel',
                  tone: NeonTone.purple,
                  subtitle: 'Buzz, motion, and what the home screen shows.',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _NeonSwitchTile(
                        title: 'Haptic buzz',
                        subtitle: 'A light buzz when you $tapWord DRINK or pick up a card',
                        value: settings.haptics,
                        onChanged: settings.setHaptics,
                      ),
                      const NeonDivider(margin: EdgeInsets.symmetric(vertical: 4)),
                      _NeonSwitchTile(
                        title: 'Reduce motion',
                        subtitle: 'Pick up and flip cards instantly, without animation',
                        value: settings.reduceMotion,
                        onChanged: settings.setReduceMotion,
                      ),
                      const NeonDivider(margin: EdgeInsets.symmetric(vertical: 4)),
                      _NeonSwitchTile(
                        title: 'Show home tips',
                        subtitle: 'Card, drink, and backup hints on the home screen',
                        value: settings.showHomeTips,
                        onChanged: settings.setShowHomeTips,
                      ),
                      const SizedBox(height: 12),
                      const _SubLabel('Home slogan: a new one each launch, one you keep, or none'),
                      _NeonSegments<SloganMode>(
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
                  title: 'Stats',
                  tone: NeonTone.purple,
                  subtitle: 'Which extra sections the Stats page shows. At a glance, Highlights and Top beers always show.',
                  child: Column(
                    children: [
                      _NeonSwitchTile(title: 'Drinks over time', subtitle: 'Drinks per month for the last year', value: settings.statsDrinksOverTime, onChanged: settings.setStatsDrinksOverTime),
                      _NeonSwitchTile(title: 'Spending', subtitle: 'Total spent, per drink, and the priciest beer', value: settings.statsSpending, onChanged: settings.setStatsSpending),
                      _NeonSwitchTile(title: 'Your taste', subtitle: 'Average sweet, bitter, body, acidity, and top flavors', value: settings.statsTaste, onChanged: settings.setStatsTaste),
                      _NeonSwitchTile(title: 'Types & breweries', subtitle: 'How many of each type, and your top breweries', value: settings.statsTypesBreweries, onChanged: settings.setStatsTypesBreweries),
                      _NeonSwitchTile(title: 'Where you buy', subtitle: 'The places you buy from most', value: settings.statsPlaces, onChanged: settings.setStatsPlaces),
                    ],
                  ),
                ),
                _Section(
                  title: 'New beer defaults',
                  subtitle: 'What Add beer starts with, so you type less. Editing a beer is not affected.',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _NeonDropdown<ProductFormat>(
                        label: 'Serving size',
                        value: settings.defaultProductFormat,
                        items: [for (final format in ProductFormat.values) (format, format.label)],
                        onChanged: settings.setDefaultProductFormat,
                      ),
                      const SizedBox(height: 14),
                      _NeonDropdown<String?>(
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
                  title: 'Saved places',
                  tone: NeonTone.purple,
                  subtitle: 'Places you saved under "Bought at". Renaming one also renames it on your beers; deleting only takes it off this list.',
                  child: _SavedPlaces(repository: repository, settings: settings),
                ),
                _Section(
                  title: 'Backup',
                  tone: NeonTone.purple,
                  subtitle: 'A backup holds every beer with its photos and drinks, so a new phone gets it all back.',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(lastBackupText(settings.lastBackupAt, DateTime.now()), style: _bodyStyle(color: _ink, size: 15)),
                      const SizedBox(height: 12),
                      NeonButton(
                        label: 'Export backup',
                        glyph: NeonGlyph.download,
                        filled: true,
                        expand: true,
                        onPressed: () => _exportBackup(context),
                      ),
                      const SizedBox(height: 12),
                      NeonButton(
                        label: 'Import backup',
                        glyph: NeonGlyph.upload,
                        tone: NeonTone.purple,
                        expand: true,
                        onPressed: () => _importBackup(context),
                      ),
                      const SizedBox(height: 4),
                      _NeonSwitchTile(
                        title: 'Backup reminder',
                        subtitle: 'A note on the home screen when it is time to back up again',
                        value: settings.backupReminder,
                        onChanged: settings.setBackupReminder,
                      ),
                      const NeonDivider(margin: EdgeInsets.symmetric(vertical: 8)),
                      const _SubLabel('Spreadsheet'),
                      Text('A table of your beers, ratings and drinks for Excel or Google Sheets. It is not a backup: no photos, and it cannot be imported.', style: _bodyStyle()),
                      const SizedBox(height: 12),
                      NeonButton(
                        label: 'Export CSV',
                        glyph: NeonGlyph.download,
                        tone: NeonTone.purple,
                        expand: true,
                        onPressed: () => runExportWithMessages(context, () => exportCsvFile(repository), done: 'Spreadsheet exported', failed: 'Could not export the spreadsheet'),
                      ),
                    ],
                  ),
                ),
                _Section(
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
                      NeonButton(
                        label: 'View release notes',
                        tone: NeonTone.purple,
                        filled: true,
                        expand: true,
                        onPressed: () async {
                          await showFeatureLogDialog(context, version: appVersion);
                          if (context.mounted) {
                            await settings.markFeatureLogSeen(appVersion);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      NeonButton(
                        label: 'Licenses',
                        tone: NeonTone.purple,
                        expand: true,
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
                  title: 'Danger zone',
                  tone: NeonTone.purple,
                  subtitle: 'Erase every beer, photo, drink and saved place from this phone. Your settings stay.',
                  child: NeonButton(
                    label: 'Erase all data',
                    glyph: NeonGlyph.close,
                    tone: NeonTone.purple,
                    expand: true,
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
                      'v$appVersion · Changes save locally on this device.',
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

/// A framed board with a sprayed title, a short explainer and its controls.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.subtitle, required this.child, this.tone = NeonTone.green});

  final String title;
  final String subtitle;
  final Widget child;
  final NeonTone tone;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GrungePanel(
        title: title,
        tone: tone,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(subtitle, style: _bodyStyle()),
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }
}

/// A labelled dropdown in the settings look.
class _NeonDropdown<T> extends StatelessWidget {
  const _NeonDropdown({required this.label, required this.value, required this.items, required this.onChanged});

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

/// Neon switch row. The transparent [Material] gives the ink splash a surface
/// above the panel's painted fill.
class _NeonSwitchTile extends StatelessWidget {
  const _NeonSwitchTile({required this.title, required this.subtitle, required this.value, required this.onChanged});

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final green = NeonTone.green.color;
    return Theme(
      data: Theme.of(context).copyWith(
        switchTheme: SwitchThemeData(
          thumbColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? NeonTone.green.onColor : const Color(0xFF8C8273),
          ),
          trackColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? green : const Color(0xFF1C1A17),
          ),
          trackOutlineColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? green : const Color(0xFF5A5247),
          ),
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          title: Text(title, style: _bodyStyle(color: _ink, size: 16)),
          subtitle: Text(subtitle, style: _bodyStyle(size: 13)),
          value: value,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

/// Stencil segmented control: dark slots, the chosen one sprayed green.
class _NeonSegments<T> extends StatelessWidget {
  const _NeonSegments({required this.options, required this.selected, required this.onSelected});

  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: _NeonToggle(
              label: options[i].$2,
              selected: options[i].$1 == selected,
              tone: NeonTone.green,
              onTap: () => onSelected(options[i].$1),
            ),
          ),
        ],
      ],
    );
  }
}

/// Dark stencil pill with a neon outline and glow when [selected].
/// Like [_NeonSegments], for many short options: they wrap onto more rows.
class _NeonChoiceWrap<T> extends StatelessWidget {
  const _NeonChoiceWrap({required this.options, required this.selected, required this.onSelected});

  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final (value, label) in options)
          SizedBox(
            width: 64,
            child: _NeonToggle(
              label: label,
              selected: value == selected,
              tone: NeonTone.green,
              onTap: () => onSelected(value),
            ),
          ),
      ],
    );
  }
}

class _NeonToggle extends StatelessWidget {
  const _NeonToggle({required this.label, required this.selected, required this.tone, required this.onTap});

  final String label;
  final bool selected;
  final NeonTone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final paint = tone.color;
    final radius = BorderRadius.circular(12);
    return Semantics(
      button: true,
      selected: selected,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: selected ? [BoxShadow(color: paint.withValues(alpha: 0.4), blurRadius: 12)] : const [],
        ),
        child: Material(
          color: selected ? paint.withValues(alpha: 0.22) : const Color(0xFF141414),
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: selected ? paint : const Color(0xFF4A443B), width: 2),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            splashColor: paint.withValues(alpha: 0.25),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _bodyStyle(color: selected ? _ink : _inkMuted, size: 15),
                    ),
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
