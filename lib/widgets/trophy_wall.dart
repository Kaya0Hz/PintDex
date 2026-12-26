import 'dart:math' as math;

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/utils/layout.dart';
import 'package:beer_tracker/widgets/grunge/grunge.dart';
import 'package:flutter/material.dart';

/// The Favorites page: the best beer hangs on chains under a sprayed crown,
/// the rest on string below it.
class TrophyWall extends StatelessWidget {
  const TrophyWall({super.key, required this.beers, required this.columns, required this.cardBuilder});

  /// The favorites, best first.
  final List<BeerEntry> beers;

  /// Cards side by side on a phone, 1 or 2, from Settings.
  final int columns;

  final Widget Function(BeerEntry beer) cardBuilder;

  /// A card's width for a height of 1.
  static const double _cardAspect = 420 / 700;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, 14 + MediaQuery.paddingOf(context).top, 12, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PageTitle('Favorites'),
                const SizedBox(height: 4),
                Text(
                  switch (beers.length) {
                    0 => 'Your best beers hang here.',
                    1 => '1 beer made the wall.',
                    final count => '$count beers made the wall, best rated first.',
                  },
                  style: boardText(color: boardInk, size: 15),
                ),
              ],
            ),
          ),
        ),
        SliverLayoutBuilder(
          builder: (context, constraints) {
            final room = constraints.crossAxisExtent;
            final wide = MediaQuery.sizeOf(context).width >= wideLayoutWidth;
            final across = wide
                ? ((room - 40) ~/ 300).clamp(3, 5)
                : room < 360
                    ? 1
                    : columns;
            final topWidth = wide || room >= 600 ? 330.0 : (across == 1 ? room - 72 : room * 0.62);
            if (beers.isEmpty) {
              return SliverToBoxAdapter(child: _TopSpot(room: room, width: math.min(room * 0.62, 330)));
            }
            const gap = 8.0;
            // One column hangs as wide as the top card, centered.
            final side = across == 1 ? (room - topWidth) / 2 : (wide ? 20.0 : 6.0);
            final width = (room - side * 2 - gap * (across - 1)) / across;
            return SliverMainAxisGroup(
              slivers: [
                SliverToBoxAdapter(
                  child: _TopSpot(room: room, width: topWidth, cardAspect: _cardAspect, card: cardBuilder(beers.first)),
                ),
                SliverPadding(
                  // The bottom inset clears the dock on wide windows (0 on phones).
                  padding: EdgeInsets.fromLTRB(side, 0, side, 28 + MediaQuery.paddingOf(context).bottom),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: across,
                      crossAxisSpacing: gap,
                      mainAxisSpacing: 16,
                      mainAxisExtent: _HungCard.stringHeight + width / _cardAspect,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _HungCard(rank: index + 2, child: cardBuilder(beers[index + 1])),
                      childCount: beers.length - 1,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// The crown and laurel sprayed on the wall, with the best beer in front of
/// them, or a hint while there is none.
class _TopSpot extends StatelessWidget {
  const _TopSpot({required this.room, required this.width, this.card, this.cardAspect = 1});

  final double room;
  final double width;
  final Widget? card;
  final double cardAspect;

  @override
  Widget build(BuildContext context) {
    // Measured for a card 248 wide.
    final k = width / 248;
    final left = (room - width) / 2;
    final empty = card == null;
    const laurelRatio = 450 / 800;
    final laurelHeight = 350 * k;
    final laurelWidth = laurelHeight * laurelRatio;
    // Closed into a wreath when empty; otherwise as far out as there is room.
    final laurelLeft = empty ? room / 2 - laurelWidth + 1 : math.max(4.0, left - 78 * k);
    final cardTop = 106 * k;
    Widget chain(double center) => Positioned(
          left: center - 13 * k,
          top: 0,
          width: 26 * k,
          height: 124 * k,
          child: Stack(
            children: [
              Positioned(top: 12 * k, left: 0, width: 26 * k, height: 100 * k, child: const _Art('chain')),
              Positioned(top: 0, left: 0, width: 26 * k, height: 26 * k, child: const _Pin()),
              Positioned(top: 104 * k, left: 4 * k, width: 18 * k, height: 18 * k, child: const _Pin()),
            ],
          ),
        );
    return SizedBox(
      height: empty ? 480 * k : cardTop + width / cardAspect + 22,
      child: Stack(
        children: [
          Positioned(left: laurelLeft, top: 112 * k, width: laurelWidth, height: laurelHeight, child: const _Art('laurel-left')),
          Positioned(right: laurelLeft, top: 112 * k, width: laurelWidth, height: laurelHeight, child: const _Art('laurel-right')),
          Positioned(
            left: room / 2 - 74 * k,
            top: empty ? 0 : 6 * k,
            width: 148 * k,
            height: 108 * k,
            child: _Art('crown', label: empty ? null : 'Top favorite'),
          ),
          if (card != null) ...[
            Positioned(left: left, top: cardTop, width: width, height: width / cardAspect, child: _Shadowed(child: card!)),
            // Only art: taps go to the card under it.
            Positioned.fill(child: IgnorePointer(child: Stack(children: [chain(left + 15 * k), chain(left + width - 15 * k)]))),
          ] else
            Positioned(
              left: room / 2 - 78 * k,
              top: 208 * k,
              width: 156 * k,
              height: 130 * k,
              // Shrinks to stay inside the wreath with large text.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  children: [
                    const Text(
                      'THIS SPOT\nIS OPEN',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontFamily: stencilFontFamily, fontFamilyFallback: stencilFontFallback, fontSize: 20, height: 1.25, color: boardPurple),
                    ),
                    const SizedBox(height: 4),
                    Text('$tapWordCapitalized the heart\non a beer to\nhang it here.', textAlign: TextAlign.center, style: boardText(color: boardInk, size: 15)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A card on a string over a pin, a little crooked, with its rank.
class _HungCard extends StatelessWidget {
  const _HungCard({required this.rank, required this.child});

  final int rank;
  final Widget child;

  static const double stringHeight = 48;
  static const List<double> _tilts = [-0.8, 0.7, 0.6, -0.7];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: stringHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Reaches behind the card, so no tilt opens a gap.
              const Positioned(left: 0, right: 0, top: 0, bottom: -5, child: CustomPaint(painter: _StringPainter())),
              const Align(alignment: Alignment.topCenter, child: Padding(padding: EdgeInsets.only(top: 2), child: SizedBox(width: 23, height: 23, child: _Pin()))),
              Positioned(
                left: 8,
                top: 4,
                width: 48,
                height: 28,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '#$rank',
                    style: TextStyle(
                      fontFamily: stencilFontFamily,
                      fontFamilyFallback: stencilFontFallback,
                      fontSize: 22,
                      color: rank.isEven ? boardPurple : NeonTone.green.color,
                      shadows: const [Shadow(color: Colors.black, blurRadius: 2, offset: Offset(0, 1))],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(child: Transform.rotate(angle: _tilts[rank % _tilts.length] * math.pi / 180, child: _Shadowed(child: child))),
      ],
    );
  }
}

class _StringPainter extends CustomPainter {
  const _StringPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.11, size.height)
      ..lineTo(size.width / 2, 13)
      ..lineTo(size.width * 0.89, size.height);
    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..strokeWidth = width
      ..style = PaintingStyle.stroke;
    canvas.drawPath(path.shift(const Offset(1, 3)), stroke(const Color(0x8C0A0908), 3.4));
    canvas.drawPath(path, stroke(const Color(0xFF8D7650), 2.4));
    // The twist of the yarn.
    final twist = stroke(const Color(0xFFC9AE7C), 0.9);
    for (final metric in path.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 6) {
        canvas.drawPath(metric.extractPath(at, at + 3), twist);
      }
    }
  }

  @override
  bool shouldRepaint(_StringPainter oldDelegate) => false;
}

class _Shadowed extends StatelessWidget {
  const _Shadowed({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
          boxShadow: const [BoxShadow(color: Color(0xAA000000), blurRadius: 12, offset: Offset(0, 6))],
        ),
        child: child,
      );
}

class _Pin extends StatelessWidget {
  const _Pin();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x99000000), blurRadius: 3, offset: Offset(0, 2))]),
        child: _Art('pin'),
      );
}

class _Art extends StatelessWidget {
  const _Art(this.name, {this.label});

  final String name;
  final String? label;

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/favorites/$name.webp',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        semanticLabel: label,
        excludeFromSemantics: label == null,
      );
}
