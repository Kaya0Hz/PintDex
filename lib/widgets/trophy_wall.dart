import 'dart:math' as math;

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/utils/card_flip.dart';
import 'package:beer_tracker/utils/layout.dart';
import 'package:beer_tracker/widgets/grunge/grunge.dart';
import 'package:beer_tracker/widgets/turning_chain.dart';
import 'package:flutter/material.dart';

/// The Favorites page: the best beer hangs on chains under a sprayed crown,
/// the rest on string below it.
class TrophyWall extends StatelessWidget {
  const TrophyWall({super.key, required this.beers, required this.columns, required this.cardBuilder});

  /// The favorites, best first.
  final List<BeerEntry> beers;

  /// Cards side by side on a phone, 1 or 2, from Settings.
  final int columns;

  /// Builds a card that brings its own shadow and reports its flip to `turn`,
  /// see BeerLabelCard.turn.
  final Widget Function(BeerEntry beer, ValueNotifier<double> turn) cardBuilder;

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
                  child: _Hanging(
                    key: ValueKey('hanging-${beers.first.id}'),
                    builder: (turn) => _TopSpot(room: room, width: topWidth, cardAspect: _cardAspect, turn: turn, card: cardBuilder(beers.first, turn)),
                  ),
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
                      (context, index) => _Hanging(
                        key: ValueKey('hanging-${beers[index + 1].id}'),
                        builder: (turn) => _HungCard(rank: index + 2, width: width, height: width / _cardAspect, turn: turn, child: cardBuilder(beers[index + 1], turn)),
                      ),
                      childCount: beers.length - 1,
                      // A card keeps its side and its flight when the ranks change.
                      findChildIndexCallback: (key) {
                        final index = beers.indexWhere((beer) => ValueKey('hanging-${beer.id}') == key);
                        return index < 1 ? null : index - 1;
                      },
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
  const _TopSpot({required this.room, required this.width, this.card, this.turn, this.cardAspect = 1});

  final double room;
  final double width;
  final Widget? card;

  /// The [card]'s flip; set together with it.
  final ValueNotifier<double>? turn;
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
    final cardTop = 178 * k;
    final laurelTop = empty ? 112 * k : cardTop + 6 * k;
    // One pin under the crown, on the line the card turns around, so the
    // chains can turn with the card while the pin stays put.
    final pin = Offset(room / 2, 124 * k);
    final cardCenter = Offset(room / 2, cardTop + width / cardAspect / 2);
    final corner = Offset(width / 2 - 15 * k, cardTop + 8 * k - pin.dy);
    Widget cornerPin(double side) => Positioned(
          left: pin.dx + side * corner.dx - 9 * k,
          top: pin.dy + corner.dy - 9 * k,
          width: 18 * k,
          height: 18 * k,
          child: const _Pin(),
        );
    return SizedBox(
      height: empty ? 480 * k : cardTop + width / cardAspect + 22,
      child: Stack(
        children: [
          Positioned(left: laurelLeft, top: laurelTop, width: laurelWidth, height: laurelHeight, child: const _Art('laurel-left')),
          Positioned(right: laurelLeft, top: laurelTop, width: laurelWidth, height: laurelHeight, child: const _Art('laurel-right')),
          Positioned(
            left: room / 2 - 74 * k,
            top: empty ? 0 : 6 * k,
            width: 148 * k,
            height: 108 * k,
            child: _Art('crown', label: empty ? null : 'Top favorite'),
          ),
          if (card != null) ...[
            Positioned(left: left, top: cardTop, width: width, height: width / cardAspect, child: card!),
            // Only art: taps go to the card under it.
            Positioned.fill(
              child: IgnorePointer(
                child: Stack(
                  clipBehavior: Clip.none,
                  fit: StackFit.expand,
                  children: [
                    ValueListenableBuilder(
                      valueListenable: turn!,
                      builder: (context, turn, _) => Stack(
                        clipBehavior: Clip.none,
                        fit: StackFit.expand,
                        children: [
                          for (final side in const [-1.0, 1.0])
                            TurningChain(
                              pin: pin,
                              corner: pin + Offset(side * corner.dx, corner.dy),
                              center: cardCenter,
                              flip: cardFlipTransform(turn, cardWidth: width),
                              turn: turn,
                            ),
                        ],
                      ),
                    ),
                    _TurnsWithCard(
                      turn: turn!,
                      cardWidth: width,
                      cardCenter: cardCenter,
                      child: Stack(clipBehavior: Clip.none, children: [cornerPin(-1), cornerPin(1)]),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(left: pin.dx - 13 * k, top: pin.dy - 13 * k, width: 26 * k, height: 26 * k, child: const IgnorePointer(child: _Pin())),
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
  const _HungCard({required this.rank, required this.width, required this.height, required this.turn, required this.child});

  final int rank;

  /// The card's size.
  final double width;
  final double height;
  final ValueNotifier<double> turn;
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
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                bottom: -5,
                child: _TurnsWithCard(
                  turn: turn,
                  cardWidth: width,
                  cardCenter: Offset(width / 2, stringHeight + height / 2),
                  child: const CustomPaint(painter: _StringPainter(), child: SizedBox.expand()),
                ),
              ),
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
        Expanded(child: Transform.rotate(angle: _tilts[rank % _tilts.length] * math.pi / 180, child: child)),
      ],
    );
  }
}

/// Keeps one card's flip for the card and for what it hangs on.
class _Hanging extends StatefulWidget {
  const _Hanging({super.key, required this.builder});

  final Widget Function(ValueNotifier<double> turn) builder;

  @override
  State<_Hanging> createState() => _HangingState();
}

class _HangingState extends State<_Hanging> {
  final ValueNotifier<double> _turn = ValueNotifier(0);

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_turn);
}

/// Turns [child] around the middle of the card, exactly as the card flips.
class _TurnsWithCard extends StatelessWidget {
  const _TurnsWithCard({required this.turn, required this.cardWidth, required this.cardCenter, required this.child});

  final ValueNotifier<double> turn;
  final double cardWidth;

  /// Measured from the top left of [child].
  final Offset cardCenter;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: turn,
        child: child,
        builder: (context, value, child) => Transform(
          origin: cardCenter,
          transform: cardFlipTransform(value, cardWidth: cardWidth),
          child: child,
        ),
      );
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
