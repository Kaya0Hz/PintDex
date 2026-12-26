import 'dart:math' as math;

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/services/shelf_stats.dart';
import 'package:beer_tracker/utils/formatting.dart';
import 'package:beer_tracker/utils/haptics.dart';
import 'package:beer_tracker/utils/layout.dart';
import 'package:beer_tracker/widgets/beer_editor_sheet.dart';
import 'package:beer_tracker/widgets/grunge/grunge.dart';
import 'package:beer_tracker/widgets/beer_card_colors.dart';
import 'package:beer_tracker/widgets/picked_up_card.dart';
import 'package:flutter/material.dart';

/// Chalk on the scoreboard.
const Color _chalk = Color(0xFFE9E4D5);
const Color _barGreen = Color(0xFF96C428);
const Color _barPurple = Color(0xFF9658D6);

class StatsPage extends StatelessWidget {
  const StatsPage({super.key, required this.repository, required this.settings, this.now});

  final BeerRepository repository;
  final AppSettings settings;

  /// See [StatsContent.now].
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    return GrungeBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(child: StatsContent(repository: repository, settings: settings, now: now)),
      ),
    );
  }
}

class StatsContent extends StatelessWidget {
  const StatsContent({super.key, required this.repository, required this.settings, this.now});

  final BeerRepository repository;
  final AppSettings settings;

  /// For tests; otherwise the current time (the month chart ends this month).
  final DateTime? now;

  /// Opens [beer] picked up, as on the shelf: flip it, DRINK, EDIT or favorite.
  void _openBeer(BuildContext context, BeerEntry beer) {
    lightHaptic(context);
    showPickedUpCard(
      context,
      repository: repository,
      beerId: beer.id,
      heroTag: 'stats-${beer.id}',
      onDrink: () => repository.recordDrink(beer.id),
      onEdit: () {
        final latest = repository.entries.where((item) => item.id == beer.id).firstOrNull;
        if (latest == null) return;
        showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          // A swipe down must not throw away a half-filled card.
          enableDrag: false,
          backgroundColor: Colors.transparent,
          builder: (context) => BeerEditorSheet(repository: repository, settings: settings, initial: latest),
        );
      },
      onToggleFavorite: () => repository.toggleFavorite(beer.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([repository, settings]),
      builder: (context, _) {
        final stats = ShelfStats(repository.entries, now: now ?? DateTime.now());
        final sections = _sections(context, stats);

        return ListView(
          // The insets clear the status bar, and the dock on wide windows.
          padding: EdgeInsets.fromLTRB(readingPageInset(context, 12), 8 + MediaQuery.paddingOf(context).top, readingPageInset(context, 12), 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            const Padding(padding: EdgeInsets.fromLTRB(4, 6, 4, 12), child: PageTitle('Stats')),
            _Scoreboard(stats: stats),
            // Hidden sections leave no gap in the order of boards and colours.
            for (final (i, (title, child)) in sections.indexed)
              BoardSection(
                board: BoardArt.boards[(i * 2) % BoardArt.boards.length],
                tone: i.isEven ? NeonTone.purple : NeonTone.green,
                title: title,
                child: child,
              ),
          ],
        );
      },
    );
  }

  List<(String, Widget)> _sections(BuildContext context, ShelfStats stats) {
    void open(BeerEntry beer) => _openBeer(context, beer);
    return [
      ('Highlights', _Highlights(stats: stats, onOpenBeer: open)),
      if (settings.statsDrinksOverTime) ('Drinks over time', _DrinksOverTime(stats: stats)),
      if (settings.statsSpending) ('Spending', _Spending(stats: stats, onOpenBeer: open)),
      if (settings.statsTaste) ('Your taste', _TasteProfile(stats: stats)),
      if (settings.statsTypesBreweries) ('Types & breweries', _TypesAndBreweries(stats: stats)),
      if (settings.statsPlaces) ('Where you buy', _Places(stats: stats)),
      ('Top beers', _TopBeers(stats: stats, onOpenBeer: open)),
    ];
  }
}

class _Highlights extends StatelessWidget {
  const _Highlights({required this.stats, required this.onOpenBeer});

  final ShelfStats stats;
  final ValueChanged<BeerEntry> onOpenBeer;

  @override
  Widget build(BuildContext context) {
    final mostDrunk = stats.mostDrunk;
    final lastDrink = stats.lastDrink;
    final topFavorite = stats.topFavorite;
    return Column(
      children: [
        _StatRow(
          icon: const NeonIcon(NeonGlyph.drink, size: 26),
          label: 'Most drunk',
          value: mostDrunk == null
              ? 'None'
              : '${mostDrunk.beer.title} (${mostDrunk.beer.timesDrunk})${mostDrunk.othersTied > 0 ? ' +${mostDrunk.othersTied} tied' : ''}',
          onTap: mostDrunk == null ? null : () => onOpenBeer(mostDrunk.beer),
        ),
        const BoardLine(),
        _StatRow(
          icon: const NeonIcon(NeonGlyph.clock, tone: NeonTone.purple, size: 26),
          label: 'Last drank',
          value: lastDrink == null ? 'None yet' : '${lastDrink.beer.title}, ${formatDateTime(context, lastDrink.when)}',
          onTap: lastDrink == null ? null : () => onOpenBeer(lastDrink.beer),
        ),
        const BoardLine(),
        _StatRow(icon: const _AssetIcon('assets/hops-icon-v2.png'), label: 'Unique breweries', value: stats.breweryCount.toString()),
        const BoardLine(),
        _StatRow(
          icon: const _AssetIcon('assets/green-heart.png'),
          label: 'Top favorite',
          value: topFavorite == null ? 'None yet' : '${topFavorite.title} (${topFavorite.overallRating}/10)',
          onTap: topFavorite == null ? null : () => onOpenBeer(topFavorite),
        ),
      ],
    );
  }
}

/// "8 drinks of 4 beers from 2 breweries, 3 of them this month."
String _pulse(ShelfStats stats) {
  String count(int n, String one, String many) => '$n ${n == 1 ? one : many}';
  final thisMonth = stats.drinksByMonth.last.drinks;
  final breweries = stats.breweryCount;
  return [
    '${count(stats.totalDrinks, 'drink', 'drinks')} of ${count(stats.beers.length, 'beer', 'beers')}',
    if (breweries > 0) ' from ${count(breweries, 'brewery', 'breweries')}',
    ', ${thisMonth == 0 ? 'none' : thisMonth} this month.',
  ].join();
}

/// The unpainted part of a bar.
const Color _track = Color(0xFF34323A);

/// Low to great, purple into green like the home divider art. Opaque and
/// pairwise distinct so each bucket reads on its own; all clear 3:1 contrast
/// against the black panel.
const List<Color> _bucketColors = [
  Color(0xFF8E3BE0), // deep purple
  Color(0xFFD49CFF), // bright purple
  Color(0xFF7F9E14), // olive lime
  Color(0xFFBCF40E), // bright lime (NeonTone.green)
];

/// The pub scoreboard: counts in chalk tally marks, and the scores you gave.
class _Scoreboard extends StatelessWidget {
  const _Scoreboard({required this.stats});

  final ShelfStats stats;

  @override
  Widget build(BuildContext context) {
    final buckets = stats.ratingBuckets;
    const bucketLabels = ['Low', 'Mid', 'Good', 'Great'];
    final empty = stats.beers.isEmpty;
    return BoardSection(
      key: const ValueKey('scoreboard'),
      board: BoardArt.chalkboard,
      padding: const EdgeInsets.fromLTRB(32, 32, 32, 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(empty ? 'No beers tracked yet. Stats wake up after your first label.' : _pulse(stats), style: boardText(color: _chalk, size: 15)),
          const SizedBox(height: 4),
          _ChalkRow(label: 'Drinks', value: '${stats.totalDrinks}', tally: stats.totalDrinks),
          _ChalkRow(label: 'Beers', value: '${stats.beers.length}', tally: stats.beers.length),
          _ChalkRow(label: 'Favorites', value: '${stats.favorites}', tally: stats.favorites),
          _ChalkRow(label: 'Average /10', value: empty ? '0.0' : stats.averageRating.toStringAsFixed(1)),
          const SizedBox(height: 12),
          Text('Your scores', style: boardText(color: _chalk, size: 16)),
          const SizedBox(height: 6),
          Row(
            key: const ValueKey('rating-bar'),
            children: [
              // Only groups with beers get a slice, sized by their share.
              if (buckets.every((count) => count == 0))
                const Expanded(child: PaintBar(color: _track))
              else
                for (var i = 0; i < buckets.length; i++)
                  if (buckets[i] > 0) Expanded(flex: buckets[i], child: PaintBar(color: _bucketColors[i])),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            key: const ValueKey('rating-legend'),
            spacing: 14,
            runSpacing: 6,
            children: [
              for (var i = 0; i < bucketLabels.length; i++) _LegendChip(label: bucketLabels[i], value: '${buckets[i]}', color: _bucketColors[i]),
            ],
          ),
        ],
      ),
    );
  }
}

/// A line on the scoreboard. [tally] adds chalk marks under the label.
class _ChalkRow extends StatelessWidget {
  const _ChalkRow({required this.label, required this.value, this.tally = 0});

  final String label;
  final String value;
  final int tally;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0x33E9E4D5), width: 1.5))),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: boardText(color: _chalk, size: 17)),
                  if (tally > 0) ...[
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: CustomPaint(size: _TallyPainter.sizeFor(tally), painter: _TallyPainter(tally)),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              value,
              key: ValueKey('count-$label'),
              style: const TextStyle(fontFamily: stencilFontFamily, fontFamilyFallback: stencilFontFallback, fontSize: 27, color: Color(0xFFF3EFE2)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chalk marks in bundles of five. Stops at [_most]: the number beside it
/// always has the full count.
class _TallyPainter extends CustomPainter {
  const _TallyPainter(this.count);

  final int count;

  static const int _most = 25;
  static const double _bundle = 37;

  static Size sizeFor(int count) => Size((math.min(count, _most) / 5).ceil() * _bundle, 26);

  @override
  void paint(Canvas canvas, Size size) {
    // Seeded, so the marks never jump around between frames.
    final random = math.Random(count);
    double wobble(double by) => (random.nextDouble() - 0.5) * 2 * by;
    void mark(Offset from, Offset to) {
      // Two thin passes with broken edges read as chalk.
      for (final (width, alpha) in const [(2.6, 0.55), (1.3, 0.9)]) {
        final paint = Paint()
          ..color = _chalk.withValues(alpha: alpha)
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;
        final path = Path()..moveTo(from.dx + wobble(0.5), from.dy);
        for (var step = 1; step <= 6; step++) {
          final point = Offset.lerp(from, to, step / 6)!;
          path.lineTo(point.dx + wobble(0.8), point.dy + wobble(0.5));
        }
        canvas.drawPath(path, paint);
      }
    }

    final shown = math.min(count, _most);
    for (var i = 0; i < shown; i++) {
      final left = (i ~/ 5) * _bundle + 5;
      if (i % 5 == 4) {
        mark(Offset(left - 4, 19 + wobble(1)), Offset(left + 25, 6 + wobble(1)));
      } else {
        final x = left + (i % 5) * 7;
        mark(Offset(x + wobble(1), 3 + wobble(1)), Offset(x + wobble(1.5), 23 + wobble(1)));
      }
    }
  }

  @override
  bool shouldRepaint(_TallyPainter oldDelegate) => oldDelegate.count != count;
}

class _LegendChip extends StatelessWidget {
  const _LegendChip({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text('$label $value', style: boardText(color: _chalk, size: 13)),
      ],
    );
  }
}

/// A raster icon from the existing art, sized like [NeonIcon].
class _AssetIcon extends StatelessWidget {
  const _AssetIcon(this.asset);

  final String asset;

  @override
  Widget build(BuildContext context) {
    return Image.asset(asset, width: 26, height: 26, fit: BoxFit.contain, filterQuality: FilterQuality.high, cacheWidth: 150);
  }
}

/// With large text, or slightly larger text on a small phone, a label and its
/// value no longer fit side by side.
bool _isCramped(BuildContext context) {
  final textSize = MediaQuery.textScalerOf(context).scale(16);
  return textSize > 21 || MediaQuery.sizeOf(context).width < textSize * 18.75;
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.icon, required this.label, required this.value, this.onTap});

  final Widget icon;
  final String label;
  final String value;

  /// Opens the beer the row is about.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final stacked = _isCramped(context);
    final name = Text(label, style: boardText(size: 16));
    final result = Text(
      value,
      textAlign: stacked ? TextAlign.start : TextAlign.end,
      maxLines: stacked ? 3 : 2,
      overflow: TextOverflow.ellipsis,
      style: boardText(color: boardInk, size: 16),
    );
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(width: 28, height: 28, child: Center(child: icon)),
          const SizedBox(width: 10),
          if (stacked)
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [name, result]))
          else ...[
            name,
            const SizedBox(width: 12),
            Expanded(child: result),
          ],
        ],
      ),
    );
    if (onTap == null) {
      return row;
    }
    return Material(
      type: MaterialType.transparency,
      child: InkWell(borderRadius: BorderRadius.circular(8), onTap: onTap, child: row),
    );
  }
}

class _BeerStatTile extends StatelessWidget {
  const _BeerStatTile({required this.rank, required this.beer, required this.onTap});

  final int rank;
  final BeerEntry beer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tile = Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            // Long ranks (#10 and up) shrink to fit the slot instead of wrapping.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                '#$rank',
                semanticsLabel: rank == 1 ? 'Top beer' : null,
                maxLines: 1,
                style: TextStyle(fontFamily: stencilFontFamily, fontFamilyFallback: stencilFontFallback, fontSize: 24, color: rank.isOdd ? NeonTone.green.color : boardPurple),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  beer.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: boardText(color: boardInk, size: 16),
                ),
                Text('${beer.overallRating}/10 · ${beer.type.label}', style: boardText(size: 13)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${beer.timesDrunk} ${beer.timesDrunk == 1 ? 'drink' : 'drinks'}',
            style: boardText(color: boardInk, size: 15),
          ),
        ],
      ),
    );
    return Material(
      type: MaterialType.transparency,
      child: InkWell(borderRadius: BorderRadius.circular(8), onTap: onTap, child: tile),
    );
  }
}

const List<String> _monthInitials = ['J', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'];
const List<String> _monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// A small heading inside a section.
class _SubTitle extends StatelessWidget {
  const _SubTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(top: 14, bottom: 6), child: Text(text, style: boardText(color: boardInk, size: 16)));
}

/// A label, a bar of paint filled to [fraction] (0-1) and the value at the end.
class _MeterRow extends StatelessWidget {
  const _MeterRow({required this.label, required this.value, required this.fraction, this.color = _barGreen});

  final String label;
  final String value;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(flex: 5, child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: boardText(color: boardInk, size: 15.5))),
          const SizedBox(width: 8),
          Expanded(
            flex: 6,
            child: LayoutBuilder(
              builder: (context, constraints) => Stack(
                children: [
                  const Opacity(opacity: 0.7, child: PaintBar(color: _track)),
                  if (fraction > 0)
                    PaintBar(color: color, length: (constraints.maxWidth * fraction).clamp(PaintBar.minLength, constraints.maxWidth)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(value, maxLines: 1, style: boardText(color: boardInk, size: 15.5)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Drinks per month for the last 12 months, this month in green.
class _DrinksOverTime extends StatelessWidget {
  const _DrinksOverTime({required this.stats});

  final ShelfStats stats;

  static const double _barArea = 80;

  @override
  Widget build(BuildContext context) {
    final months = stats.drinksByMonth;
    final most = months.fold<int>(0, (top, month) => month.drinks > top ? month.drinks : top);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('This month ${months.last.drinks} · Last month ${months[10].drinks}', style: boardText(size: 15)),
        const SizedBox(height: 12),
        Row(
          key: const ValueKey('month-bars'),
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < months.length; i++)
              Expanded(
                child: Semantics(
                  // Its own node, so a screen reader reads each month.
                  container: true,
                  label: '${_monthNames[months[i].month.month - 1]} ${months[i].month.year}: ${months[i].drinks} drinks',
                  child: ExcludeSemantics(
                    child: Column(
                      children: [
                        SizedBox(
                          height: 16,
                          child: months[i].drinks == 0
                              ? null
                              : FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text('${months[i].drinks}', style: boardText(color: boardInk, size: 13)),
                                ),
                        ),
                        SizedBox(
                          height: _barArea,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: SizedBox(
                              key: ValueKey('month-bar-$i'),
                              width: 20,
                              // Months with drinks always show a sliver, so a 1 next to a 40 still reads.
                              height: most == 0 || months[i].drinks == 0 ? 0 : (months[i].drinks / most * _barArea).clamp(PaintBar.minLength, _barArea),
                              child: months[i].drinks == 0 ? null : PaintBar(upright: true, thickness: 20, color: i == months.length - 1 ? _barGreen : _barPurple),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(_monthInitials[months[i].month.month - 1], style: boardText(size: 12.5)),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Spending extends StatelessWidget {
  const _Spending({required this.stats, required this.onOpenBeer});

  final ShelfStats stats;
  final ValueChanged<BeerEntry> onOpenBeer;

  @override
  Widget build(BuildContext context) {
    final priciest = stats.priciest;
    return !stats.hasPrices
        ? Text('Add prices in Edit beer to see what your shelf cost.', style: boardText(size: 15))
        : Column(
            children: [
              _StatRow(icon: const NeonIcon(NeonGlyph.trophy, size: 26), label: 'Total spent', value: formatMoney(context, stats.totalSpent)),
              const BoardLine(),
              _StatRow(
                icon: const NeonIcon(NeonGlyph.drink, tone: NeonTone.purple, size: 26),
                label: 'Per drink',
                value: stats.averagePerDrink == null ? 'Not set' : formatMoney(context, stats.averagePerDrink),
              ),
              const BoardLine(),
              _StatRow(
                icon: const _AssetIcon('assets/star-purple.png'),
                label: 'Priciest',
                value: priciest == null ? 'None yet' : '${priciest.title} (${formatMoney(context, priciest.pricePerUnit)})',
                onTap: priciest == null ? null : () => onOpenBeer(priciest),
              ),
            ],
          );
  }
}

class _TasteProfile extends StatelessWidget {
  const _TasteProfile({required this.stats});

  final ShelfStats stats;

  @override
  Widget build(BuildContext context) {
    final taste = stats.taste;
    final flavors = stats.topFlavors;
    String outOfTen(double value) => '${value.toStringAsFixed(1)}/10';
    return stats.beers.isEmpty
        ? Text('Rate a few beers to see your taste.', style: boardText(size: 15))
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _MeterRow(label: 'Sweet', value: outOfTen(taste.sweetness), fraction: taste.sweetness / 10),
              _MeterRow(label: 'Bitter', value: outOfTen(taste.bitterness), fraction: taste.bitterness / 10),
              _MeterRow(label: 'Body', value: outOfTen(taste.body), fraction: taste.body / 10),
              _MeterRow(label: 'Acidity', value: outOfTen(taste.acidity), fraction: taste.acidity / 10),
              const _SubTitle('Top flavors'),
              if (flavors.isEmpty)
                Text('Pick flavors in Edit beer to see your favorites.', style: boardText(size: 15))
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [for (final flavor in flavors) Expanded(child: _FlavorCount(flavor.name, flavor.count))],
                ),
            ],
          );
  }
}

/// A flavor's icon, name and how many beers have it.
class _FlavorCount extends StatelessWidget {
  const _FlavorCount(this.name, this.count);

  final String name;
  final int count;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Column(
        children: [
          SizedBox(
            height: 46,
            child: Image.asset(
              'assets/flavor-profiles/$name.png',
              fit: BoxFit.contain,
              cacheWidth: 150,
              filterQuality: FilterQuality.medium,
              excludeFromSemantics: true,
              // A flavor from an old backup may have no icon.
              errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
            ),
          ),
          const SizedBox(height: 5),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(flavorProfileLabel(name), maxLines: 1, style: boardText(size: 13))),
          ),
          Text('$count', style: const TextStyle(fontFamily: stencilFontFamily, fontFamilyFallback: stencilFontFallback, fontSize: 17, color: boardInk)),
        ],
      ),
    );
  }
}

class _TypesAndBreweries extends StatelessWidget {
  const _TypesAndBreweries({required this.stats});

  final ShelfStats stats;

  @override
  Widget build(BuildContext context) {
    final types = stats.types;
    final breweries = stats.topBreweries;
    return stats.beers.isEmpty
        ? Text('Add beers to see your types and breweries.', style: boardText(size: 15))
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < types.length; i++)
                _MeterRow(
                  label: types[i].type.label,
                  value: '${types[i].count}',
                  fraction: types[i].count / types.first.count,
                  color: BeerCardColors.of(context, types[i].type).paint,
                ),
              const _SubTitle('Top breweries'),
              if (breweries.isEmpty)
                Text('Add a brewery in Edit beer to see your top ones.', style: boardText(size: 15))
              else
                for (final brewery in breweries) _BreweryRow(name: brewery.name, beers: brewery.beers, averageRating: brewery.averageRating),
            ],
          );
  }
}

class _BreweryRow extends StatelessWidget {
  const _BreweryRow({required this.name, required this.beers, required this.averageRating});

  final String name;
  final int beers;
  final double averageRating;

  @override
  Widget build(BuildContext context) {
    final title = Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: boardText(color: boardInk, size: 15.5));
    final summary = Text('$beers ${beers == 1 ? 'beer' : 'beers'} · ${averageRating.toStringAsFixed(1)}/10', style: boardText(size: 15));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: _isCramped(context)
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [title, summary])
          : Row(children: [Expanded(child: title), const SizedBox(width: 8), summary]),
    );
  }
}

class _Places extends StatelessWidget {
  const _Places({required this.stats});

  final ShelfStats stats;

  @override
  Widget build(BuildContext context) {
    final places = stats.topPlaces;
    return places.isEmpty
        ? Text('Set "Bought at" in Edit beer to see where your beers come from.', style: boardText(size: 15))
        : Column(
            children: [
              for (var i = 0; i < places.length; i++)
                _MeterRow(
                  label: places[i].name,
                  value: '${places[i].count} ${places[i].count == 1 ? 'beer' : 'beers'}',
                  fraction: places[i].count / places.first.count,
                ),
            ],
          );
  }
}

/// The best rated beers: five, then "Show all".
class _TopBeers extends StatefulWidget {
  const _TopBeers({required this.stats, required this.onOpenBeer});

  final ShelfStats stats;
  final ValueChanged<BeerEntry> onOpenBeer;

  @override
  State<_TopBeers> createState() => _TopBeersState();
}

class _TopBeersState extends State<_TopBeers> {
  static const _folded = 5;
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final ranked = widget.stats.ranked;
    final shown = _showAll ? ranked : ranked.take(_folded).toList();
    return ranked.isEmpty
        ? Text('Add a few beers to see rankings.', style: boardText(size: 15))
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < shown.length; i++) ...[
                if (i > 0) const BoardLine(),
                _BeerStatTile(rank: i + 1, beer: shown[i], onTap: () => widget.onOpenBeer(shown[i])),
              ],
              if (ranked.length > _folded)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => setState(() => _showAll = !_showAll),
                    child: Text(_showAll ? 'Show top $_folded' : 'Show all ${ranked.length}'),
                  ),
                ),
            ],
          );
  }
}
