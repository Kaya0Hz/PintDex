import 'package:beer_tracker/utils/layout.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// The first thing a new user sees: what PintDex does.
Future<void> showWelcomeDialog(BuildContext context) {
  // Phones pick a card up; the desktop flips it in place (as on the shelf).
  final cardTap = defaultTargetPlatform == TargetPlatform.android
      ? 'Tap a card to pick it up and read it; tap it again to flip it.'
      : 'Click a card to flip it.';
  return _showLog(
    context,
    title: 'Welcome to PintDex',
    intro: 'Your own beer journal. Here is what you can do.',
    lines: [
      'Build a shelf of beer cards: photo, ratings and flavors on the front; scores, purchase info and drink history on the back.',
      cardTap,
      'Add a beer right on its card: $tapWord a spot to fill it in, pick up to three of 57 flavors, and flip it to score with the mugs.',
      '$tapWordCapitalized DRINK to log a drink. In Edit beer, add past drinks or delete a beer.',
      'Each beer type has its own card colors. You can turn that off in Settings.',
      'Heart your favorites to hang them on the trophy wall, and see your drinks add up in Stats.',
      'Back up and restore with photos, or export a spreadsheet (CSV).',
      'No account, no ads, no tracking: everything stays on your device.',
    ],
  );
}

/// What is new in this version: shown once after an update, and from
/// Settings > About. Rewrite the lines for each release.
Future<void> showFeatureLogDialog(BuildContext context, {required String version}) {
  return _showLog(
    context,
    title: 'New in PintDex $version',
    intro: 'A new look for every page, and more flavors to pick from.',
    lines: [
      'Card colors by type: green for IPA, blue for lager, dark brown for stout and so on. Prefer purple and green? Turn it off in Settings > Cards & dates.',
      '33 new flavors, on the shelves of a new pantry.',
      'Add and edit a beer right on its card: $tapWord a spot to fill it in, and flip it to score with the mugs.',
      'Favorites is a trophy wall, with your best rated beer on top.',
      'Stats opens with a pub chalkboard that keeps the tally.',
      'Settings has new boards and sliders, and cards flip like solid wood.',
      'Fixes for large text, small phones, and saving or deleting a beer.',
      'Your beers, photos and settings stay as they were.',
    ],
  );
}

Future<void> _showLog(BuildContext context, {required String title, required String intro, required List<String> lines}) {
  return showDialog<void>(
    context: context,
    builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      return AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(intro, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
              const SizedBox(height: 14),
              for (final line in lines) _LogLine(color: scheme.tertiary, text: line),
            ],
          ),
        ),
        actions: [
          FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Got it')),
        ],
      );
    },
  );
}

class _LogLine extends StatelessWidget {
  const _LogLine({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Icon(Icons.circle, size: 8, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
