import 'package:beer_tracker/utils/layout.dart';
import 'package:flutter/material.dart';

/// The release notes: what is new in this version, shown once per version and from
/// Settings > About.
Future<void> showFeatureLogDialog(BuildContext context, {required String version}) {
  return showDialog<void>(
    context: context,
    builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      return AlertDialog(
        title: Text('New in PintDex $version'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'A new look for every page, and more flavors to pick from.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              for (final line in [
                'Card colors by type: green for IPA, blue for lager, dark brown for stout and so on. Prefer purple and green? Turn it off in Settings > Cards & dates.',
                '33 new flavors, on the shelves of a new pantry.',
                'Add and edit a beer right on its card: $tapWord a spot to fill it in, and flip it to score with the mugs.',
                'Favorites is a trophy wall, with your best rated beer on top.',
                'Stats opens with a pub chalkboard that keeps the tally.',
                'Settings has new boards and sliders, and cards flip like solid wood.',
                'Fixes for large text, small phones, and saving or deleting a beer.',
                'Your beers, photos and settings stay as they were.',
              ])
                _LogLine(color: scheme.tertiary, text: line),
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
