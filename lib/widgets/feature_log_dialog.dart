import 'package:beer_tracker/utils/layout.dart';
import 'package:beer_tracker/widgets/grunge/board.dart';
import 'package:beer_tracker/widgets/grunge/grunge_assets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// The first thing a new user sees: what PintDex does.
Future<void> showWelcomeDialog(BuildContext context) {
  // Phones pick a card up; the desktop flips it in place (as on the shelf).
  final cardTap = defaultTargetPlatform == TargetPlatform.android
      ? 'Tap a card to pick it up, tap it again to flip it.'
      : 'Click a card to flip it.';
  return _showLog(
    context,
    heading: Semantics(
      header: true,
      label: 'Welcome to PintDex',
      excludeSemantics: true,
      child: Column(
        children: [
          Text('Welcome to', style: boardText(color: boardInk, size: 18)),
          const SizedBox(height: 4),
          Image.asset('assets/pint-dex-title-logo-v1.png', width: 190, filterQuality: FilterQuality.medium),
        ],
      ),
    ),
    board: BoardArt.boards[2],
    lines: [
      _LogLine(GrungeAssets.icon(NeonGlyph.gallery, NeonTone.green), 'Your shelf', 'Every beer gets its own card. $cardTap'),
      _LogLine(GrungeAssets.icon(NeonGlyph.edit, NeonTone.purple), 'Add a beer', '$tapWordCapitalized a spot on the card to fill it in, then flip it to score.'),
      _LogLine(GrungeAssets.icon(NeonGlyph.drink, NeonTone.green), 'Log a drink', '$tapWordCapitalized DRINK on a card each time you have one.'),
      _LogLine(GrungeAssets.icon(NeonGlyph.trophy, NeonTone.purple), 'Favorites', 'Heart a beer to hang it on the trophy wall.'),
      _LogLine(GrungeAssets.icon(NeonGlyph.download, NeonTone.green), 'Backups', 'Save your beers and photos to a file in Settings.'),
      _LogLine(GrungeAssets.icon(NeonGlyph.save, NeonTone.purple), 'Only yours', 'No account, no ads, no tracking. It all stays on this device.'),
    ],
  );
}

/// What is new in this version: shown once after an update, and from
/// Settings > About. Rewrite the lines for each release.
Future<void> showFeatureLogDialog(BuildContext context, {required String version}) {
  return _showLog(
    context,
    heading: StencilTitle('New in $version', color: NeonTone.green.color),
    board: BoardArt.boards[4],
    lines: [
      _LogLine(GrungeAssets.icon(NeonGlyph.edit, NeonTone.green), 'No more lost beers', 'Going back asks first, and a half-filled card is still there if your phone closes the app.'),
      _LogLine(GrungeAssets.icon(NeonGlyph.save, NeonTone.purple), 'Safer backups', 'A backup is saved even if the app closes meanwhile. Android no longer copies your beers to its own backup, so export one before you change phones.'),
      const _LogDivider('Also new since 1.0'),
      _LogLine(GrungeAssets.icon(NeonGlyph.gallery, NeonTone.purple), 'Card colors', 'Green for IPA, blue for lager and so on. You can turn it off in Settings.'),
      _LogLine(GrungeAssets.icon(NeonGlyph.add, NeonTone.green), '33 new flavors', 'From apple to watermelon, 57 in all.'),
      _LogLine(GrungeAssets.icon(NeonGlyph.edit, NeonTone.purple), 'Edit on the card', '$tapWordCapitalized a spot to fill it in, then flip it to score.'),
      _LogLine(GrungeAssets.icon(NeonGlyph.trophy, NeonTone.green), 'Trophy wall', 'Your favorites, with the best rated on top.'),
      _LogLine(GrungeAssets.icon(NeonGlyph.drink, NeonTone.purple), 'Pub chalkboard', 'Stats keeps the tally in chalk.'),
      _LogLine(GrungeAssets.icon(NeonGlyph.tune, NeonTone.green), 'New look and fixes', 'New Settings boards, cards that flip like wood, and better large text.'),
    ],
  );
}

/// A dark board, like the ones in Settings. When the screen is too small
/// it scrolls, and the button stays in view.
Future<void> _showLog(BuildContext context, {required Widget heading, required BoardArt board, required List<Widget> lines}) {
  return showDialog<void>(
    context: context,
    barrierColor: const Color(0xB3000000),
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Stack(
          children: [
            Positioned.fill(child: BoardBackdrop(board)),
            Padding(
              padding: const EdgeInsets.fromLTRB(26, 28, 26, 26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [heading, const SizedBox(height: 18), ...lines],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  PaintStrip(label: 'Got it', paint: StripPaint.green, onTap: () => Navigator.of(context).pop()),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Parts the news of this version from older news below it.
class _LogDivider extends StatelessWidget {
  const _LogDivider(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const BoardLine(),
            const SizedBox(height: 8),
            Text(label, style: boardText(color: boardPurple)),
          ],
        ),
      );
}

class _LogLine extends StatelessWidget {
  const _LogLine(this.icon, this.name, this.text);

  final String icon;
  final String name;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Image.asset(icon, width: 32, height: 32, filterQuality: FilterQuality.medium, excludeFromSemantics: true),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: boardText(color: boardInk, size: 17)),
                const SizedBox(height: 2),
                Text(text, style: boardText()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
