import 'dart:io';

import 'package:beer_tracker/services/android_file_saver.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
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
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 28),
              children: [
                _Section(
                  title: 'Taproom controls',
                  subtitle: 'Tune the shelf, backups, and profile details without touching your beer data.',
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
                  title: 'Shelf layout',
                  tone: NeonTone.purple,
                  subtitle: 'Choose how many beer cards show across when the screen is wide enough.',
                  child: _NeonSegments<int>(
                    options: const [(1, '1 card'), (2, '2 cards')],
                    selected: settings.homeShelfColumns,
                    onSelected: settings.setHomeShelfColumns,
                  ),
                ),
                _Section(
                  title: 'Profile sections',
                  subtitle: 'Hide the extra stuff when you want a cleaner profile.',
                  child: Column(
                    children: [
                      _NeonSwitchTile(
                        title: 'Show advanced beer info',
                        subtitle: 'Brewery, style, and ABV',
                        value: settings.showAdvancedBeerInfo,
                        onChanged: settings.setShowAdvancedBeerInfo,
                      ),
                      const NeonDivider(margin: EdgeInsets.symmetric(vertical: 4)),
                      _NeonSwitchTile(
                        title: 'Show purchase details',
                        subtitle: 'Total cost and purchase date',
                        value: settings.showPurchaseDetails,
                        onChanged: settings.setShowPurchaseDetails,
                      ),
                      const NeonDivider(margin: EdgeInsets.symmetric(vertical: 4)),
                      _NeonSwitchTile(
                        title: 'Show drink history',
                        subtitle: 'The full list of drink dates',
                        value: settings.showDrinkHistory,
                        onChanged: settings.setShowDrinkHistory,
                      ),
                    ],
                  ),
                ),
                _Section(
                  title: 'Behavior',
                  tone: NeonTone.purple,
                  subtitle: 'Small workflow touches.',
                  child: _NeonSwitchTile(
                    title: 'Confirm drink logging',
                    subtitle: 'Ask before adding a new drink entry',
                    value: settings.confirmDrinkAgain,
                    onChanged: settings.setConfirmDrinkAgain,
                  ),
                ),
                _Section(
                  title: 'Home tips',
                  subtitle: 'Show or hide the quick usage hints on the home screen.',
                  child: _NeonSwitchTile(
                    title: 'Show profile tips',
                    subtitle: 'Long-press, zoom, and backup hints',
                    value: settings.showHomeTips,
                    onChanged: settings.setShowHomeTips,
                  ),
                ),
                _Section(
                  title: 'Backup',
                  tone: NeonTone.purple,
                  subtitle: 'Export or import your local beer data.',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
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
                    ],
                  ),
                ),
                _Section(
                  title: 'Release notes',
                  subtitle: 'See what changed in this version.',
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
                    ],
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

  Future<void> _exportBackup(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final name = backupFileName(DateTime.now());
    try {
      final saved = defaultTargetPlatform == TargetPlatform.android ? await _exportOnAndroid(name) : await _exportWithSaveDialog(name);
      if (saved) {
        messenger.showSnackBar(const SnackBar(content: Text('Backup exported')));
      }
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('Could not export the backup: $error')));
    }
  }

  /// file_selector has no "Save as" on Android, so build the backup in the
  /// app's cache and let the system picker copy it wherever the user chooses.
  Future<bool> _exportOnAndroid(String name) async {
    final temp = File(p.join((await getTemporaryDirectory()).path, name));
    try {
      await repository.exportBackup(temp.path);
      return await saveFileAsOnAndroid(sourcePath: temp.path, suggestedName: name);
    } finally {
      if (await temp.exists()) {
        await temp.delete();
      }
    }
  }

  Future<bool> _exportWithSaveDialog(String name) async {
    final location = await getSaveLocation(
      suggestedName: name,
      confirmButtonText: 'Save backup',
      acceptedTypeGroups: [
        XTypeGroup(label: 'JSON', extensions: ['json']),
      ],
    );
    if (location == null) {
      return false;
    }
    await repository.exportBackup(location.path);
    return true;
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
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('Could not import that file: $error')));
    }
  }
}

/// Dated so backups don't overwrite each other, e.g. pintdex-backup-2026-10-24.json.
@visibleForTesting
String backupFileName(DateTime when) =>
    'pintdex-backup-${when.year}-${when.month.toString().padLeft(2, '0')}-${when.day.toString().padLeft(2, '0')}.json';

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
