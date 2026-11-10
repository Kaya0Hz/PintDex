import 'package:beer_tracker/utils/layout.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// The release notes: what PintDex does, shown once per version and from
/// Settings > About.
Future<void> showFeatureLogDialog(BuildContext context, {required String version}) {
  return showDialog<void>(
    context: context,
    builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      // Phones pick a card up; the desktop flips it in place (as on the shelf).
      final cardTap = defaultTargetPlatform == TargetPlatform.android
          ? 'Tap a card to pick it up and read it; tap it again to flip it.'
          : 'Click a card to flip it.';
      return AlertDialog(
        title: Text('Welcome to PintDex $version'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'The first official release. Here is what you can do.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              _LogLine(color: scheme.tertiary, text: 'Build a shelf of beer cards: photo, ratings and flavors on the front; scores, purchase info and drink history on the back.'),
              _LogLine(color: scheme.tertiary, text: cardTap),
              _LogLine(color: scheme.tertiary, text: '$tapWordCapitalized DRINK to log a drink. In Edit beer, add past drinks, set the purchase date and time, or delete a beer.'),
              _LogLine(color: scheme.tertiary, text: 'Favorites, search, type filters and stats.'),
              _LogLine(color: scheme.tertiary, text: 'Back up and restore with photos, or export a spreadsheet (CSV).'),
              _LogLine(color: scheme.tertiary, text: 'Settings: sort, date style, currency, ml or oz, haptics, reduce motion, new beer defaults and saved places.'),
              _LogLine(color: scheme.tertiary, text: 'No account, no ads, no tracking: everything stays on your device.'),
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
