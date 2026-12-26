import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/services/shelf_stats.dart';
import 'package:beer_tracker/utils/formatting.dart';
import 'package:beer_tracker/utils/haptics.dart';
import 'package:beer_tracker/utils/layout.dart';
import 'package:beer_tracker/widgets/beer_editor_sheet.dart';
import 'package:beer_tracker/widgets/grunge/grunge.dart';
import 'package:beer_tracker/widgets/lightning_rule.dart';
import 'package:beer_tracker/widgets/picked_up_card.dart';
import 'package:flutter/material.dart';

const Color _cream = Color(0xFFFFF2D7);
const Color _mutedCream = Color(0xFFCFC6B4);
const List<Shadow> _inkShadow = [Shadow(color: Color(0x99000000), blurRadius: 3, offset: Offset(0, 1))];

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
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          iconTheme: IconThemeData(color: NeonTone.green.color),
          title: const SprayHeader('Stats', tone: NeonTone.green, height: 40),
        ),
        body: StatsContent(repository: repository, settings: settings, now: now),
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
        final beers = stats.beers;
        final mostDrunk = stats.mostDrunk;
        final lastDrink = stats.lastDrink;
        final topFavorite = stats.topFavorite;
        final gap = const SizedBox(height: 14);

        return ListView(
          // The bottom inset clears the dock on wide windows (0 on phones).
          padding: EdgeInsets.fromLTRB(readingPageInset(context, 12), 8, readingPageInset(context, 12), 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            GrungePanel(
              title: 'Cellar pulse',
              tone: NeonTone.purple,
              child: Text(
                beers.isEmpty ? 'No beers tracked yet. Stats wake up after your first label.' : _pulse(stats),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: _mutedCream),
              ),
            ),
            gap,
            _AtAGlanceCard(
              beers: beers,
              drinks: stats.totalDrinks,
              favorites: stats.favorites,
              avgRating: stats.averageRating,
              ratingBuckets: stats.ratingBuckets,
            ),
            gap,
            GrungePanel(
              title: 'Highlights',
              tone: NeonTone.purple,
              child: Column(
                children: [
                  _StatRow(
                    icon: const NeonIcon(NeonGlyph.drink, size: 26),
                    label: 'Most drunk',
                    value: mostDrunk == null
                        ? 'None'
                        : '${mostDrunk.beer.title} (${mostDrunk.beer.timesDrunk})${mostDrunk.othersTied > 0 ? ' +${mostDrunk.othersTied} tied' : ''}',
                    onTap: mostDrunk == null ? null : () => _openBeer(context, mostDrunk.beer),
                  ),
                  _StatRow(
                    icon: const NeonIcon(NeonGlyph.clock, tone: NeonTone.purple, size: 26),
                    label: 'Last drank',
                    value: lastDrink == null ? 'None yet' : '${lastDrink.beer.title}, ${formatDateTime(context, lastDrink.when)}',
                    onTap: lastDrink == null ? null : () => _openBeer(context, lastDrink.beer),
                  ),
                  _StatRow(
                    icon: const _AssetIcon('assets/hops-icon-v2.png'),
                    label: 'Unique breweries',
                    value: stats.breweryCount.toString(),
                  ),
                  _StatRow(
                    icon: const _AssetIcon('assets/green-heart.png'),
                    label: 'Top favorite',
                    value: topFavorite == null ? 'None yet' : '${topFavorite.title} (${topFavorite.overallRating}/10)',
                    onTap: topFavorite == null ? null : () => _openBeer(context, topFavorite),
                    last: true,
                  ),
                ],
              ),
            ),
            if (settings.statsDrinksOverTime) ...[gap, _DrinksOverTime(stats: stats)],
            if (settings.statsSpending) ...[gap, _Spending(stats: stats, onOpenBeer: (beer) => _openBeer(context, beer))],
            if (settings.statsTaste) ...[gap, _TasteProfile(stats: stats)],
            if (settings.statsTypesBreweries) ...[gap, _TypesAndBreweries(stats: stats)],
            if (settings.statsPlaces) ...[gap, _Places(stats: stats)],
            gap,
            _TopBeers(stats: stats, onOpenBeer: (beer) => _openBeer(context, beer)),
          ],
        );
      },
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

/// Low to great, purple into green like the home divider art. Opaque and
/// pairwise distinct so each bucket reads on its own; all clear 3:1 contrast
/// against the black panel.
const List<Color> _bucketColors = [
  Color(0xFF8E3BE0), // deep purple
  Color(0xFFD49CFF), // bright purple
  Color(0xFF7F9E14), // olive lime
  Color(0xFFBCF40E), // bright lime (NeonTone.green)
];

class _AtAGlanceCard extends StatelessWidget {
  const _AtAGlanceCard({
    required this.beers,
    required this.drinks,
    required this.favorites,
    required this.avgRating,
    required this.ratingBuckets,
  });

  final List<BeerEntry> beers;
  final int drinks;
  final int favorites;
  final double avgRating;
  final List<int> ratingBuckets;

  @override
  Widget build(BuildContext context) {
    final totalRatings = ratingBuckets.fold<int>(0, (sum, value) => sum + value);
    const bucketLabels = ['Low', 'Mid', 'Good', 'Great'];

    return GrungePanel(
      title: 'At a glance',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The tile art is tall and narrow: keep it that shape on wide windows.
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Row(
                children: [
                  Expanded(
                    child: _CounterTile(
                      backgroundAsset: 'assets/count-background-1-v1.png',
                      icon: const _AssetIcon('assets/tracked-green.png', size: 30),
                      label: 'Beers',
                      tone: NeonTone.purple,
                      value: beers.length.toString(),
                    ),
                  ),
                  Expanded(
                    child: _CounterTile(
                      backgroundAsset: 'assets/count-background-2-v1.png',
                      icon: const _AssetIcon('assets/star-purple.png', size: 30),
                      label: 'Drinks',
                      tone: NeonTone.green,
                      value: drinks.toString(),
                    ),
                  ),
                  Expanded(
                    child: _CounterTile(
                      backgroundAsset: 'assets/count-background-3-v1.png',
                      icon: const _AssetIcon('assets/green-heart.png', size: 30),
                      label: 'Favorites',
                      tone: NeonTone.purple,
                      value: favorites.toString(),
                    ),
                  ),
                  Expanded(
                    child: _CounterTile(
                      backgroundAsset: 'assets/count-background-2-v1.png',
                      icon: const NeonIcon(NeonGlyph.trophy, tone: NeonTone.purple, size: 30),
                      label: 'Avg /10',
                      tone: NeonTone.green,
                      value: beers.isEmpty ? '0.0' : avgRating.toStringAsFixed(1),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            key: const ValueKey('rating-bar'),
            height: 14,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: const Color(0xFF0B0B0B),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0x55FFFFFF)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Only groups with beers get a slice, sized by their share.
                  if (totalRatings == 0)
                    const Expanded(child: ColoredBox(color: Color(0xFF242424)))
                  else
                    for (var i = 0; i < ratingBuckets.length; i++)
                      if (ratingBuckets[i] > 0)
                        Expanded(flex: ratingBuckets[i], child: ColoredBox(color: _bucketColors[i])),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            key: const ValueKey('rating-legend'),
            spacing: 14,
            runSpacing: 8,
            children: [
              for (var i = 0; i < bucketLabels.length; i++)
                _LegendChip(
                  label: bucketLabels[i],
                  value: ratingBuckets[i].toString(),
                  color: _bucketColors[i],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Mini version of the home header counters: framed tile, icon, label,
/// lightning rule and the number.
class _CounterTile extends StatelessWidget {
  const _CounterTile({
    required this.backgroundAsset,
    required this.icon,
    required this.label,
    required this.tone,
    required this.value,
  });

  final String backgroundAsset;
  final Widget icon;
  final String label;
  final NeonTone tone;
  final String value;

  @override
  Widget build(BuildContext context) {
    final labelColor = tone == NeonTone.purple ? const Color(0xFFC77DFF) : const Color(0xFF96C11F);
    final lineAsset = tone == NeonTone.purple ? 'assets/lightning-purple.png' : 'assets/lightning-green.png';
    return SizedBox(
      height: 124,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Image.asset(backgroundAsset, fit: BoxFit.fill, filterQuality: FilterQuality.medium, cacheWidth: 200),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: 30, child: Center(child: icon)),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'Special Elite',
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: labelColor,
                      shadows: _inkShadow,
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                LightningRule(lineAsset, height: 6),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      value,
                      maxLines: 1,
                      style: const TextStyle(
                        fontFamily: 'Special Elite',
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: _cream,
                        shadows: _inkShadow,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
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
            boxShadow: [BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 6)],
          ),
        ),
        const SizedBox(width: 6),
        Text('$label $value', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: _cream)),
      ],
    );
  }
}

/// A raster icon from the existing art, sized like [NeonIcon].
class _AssetIcon extends StatelessWidget {
  const _AssetIcon(this.asset, {this.size = 26});

  final String asset;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(asset, width: size, height: size, fit: BoxFit.contain, filterQuality: FilterQuality.high, cacheWidth: 150);
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.icon, required this.label, required this.value, this.last = false, this.onTap});

  final Widget icon;
  final String label;
  final String value;
  final bool last;

  /// Opens the beer the row is about.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final row = Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 12),
      child: Row(
        children: [
          SizedBox(width: 28, height: 28, child: Center(child: icon)),
          const SizedBox(width: 10),
          Text(label, style: textTheme.bodyMedium?.copyWith(color: _mutedCream)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: NeonTone.green.color, shadows: _inkShadow),
            ),
          ),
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
    final textTheme = Theme.of(context).textTheme;
    final tone = rank.isOdd ? NeonTone.green : NeonTone.purple;
    final tile = Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            child: rank == 1
                ? const NeonIcon(NeonGlyph.trophy, size: 32, semanticLabel: 'Top beer')
                // Long ranks (#10 and up) shrink to fit the slot instead of wrapping.
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '#$rank',
                      maxLines: 1,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: stencilFontFamily,
                        fontFamilyFallback: stencilFontFallback,
                        fontSize: 22,
                        color: tone.color,
                        shadows: _inkShadow,
                      ),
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
                  style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: _cream),
                ),
                const SizedBox(height: 4),
                Text('${beer.overallRating}/10 · ${beer.type.label}', style: textTheme.bodySmall?.copyWith(color: _mutedCream)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${beer.timesDrunk} ${beer.timesDrunk == 1 ? 'drink' : 'drinks'}',
            style: textTheme.bodyMedium?.copyWith(color: tone == NeonTone.purple ? const Color(0xFFC77DFF) : NeonTone.green.color),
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

TextStyle? _muted(BuildContext context) => Theme.of(context).textTheme.bodyMedium?.copyWith(color: _mutedCream);

/// A small heading inside a stats panel.
class _PanelLabel extends StatelessWidget {
  const _PanelLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: _cream, fontWeight: FontWeight.w800)),
    );
  }
}

/// A label, a bar filled to [fraction] (0-1) and the value at the end.
class _MeterRow extends StatelessWidget {
  const _MeterRow({required this.label, required this.value, required this.fraction, this.tone = NeonTone.green});

  final String label;
  final String value;
  final double fraction;
  final NeonTone tone;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 104,
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: textTheme.bodyMedium?.copyWith(color: _cream)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              height: 10,
              decoration: BoxDecoration(color: const Color(0xFF0B0B0B), borderRadius: BorderRadius.circular(999), border: Border.all(color: const Color(0x55FFFFFF))),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: fraction.clamp(0.0, 1.0),
                  child: Container(decoration: BoxDecoration(color: tone.color, borderRadius: BorderRadius.circular(999))),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 64,
            child: Text(value, textAlign: TextAlign.end, maxLines: 1, style: textTheme.bodyMedium?.copyWith(color: tone.color, fontWeight: FontWeight.w800)),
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
    final textTheme = Theme.of(context).textTheme;
    return GrungePanel(
      title: 'Drinks over time',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('This month ${months.last.drinks} · Last month ${months[10].drinks}', style: textTheme.bodyMedium?.copyWith(color: _cream)),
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
                                    child: Text('${months[i].drinks}', style: textTheme.labelSmall?.copyWith(color: _cream)),
                                  ),
                          ),
                          SizedBox(
                            height: _barArea,
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: Container(
                                key: ValueKey('month-bar-$i'),
                                width: 14,
                                // Months with drinks always show a sliver, so a 1 next to a 40 still reads.
                                height: most == 0 || months[i].drinks == 0 ? 0 : (months[i].drinks / most * _barArea).clamp(4.0, _barArea),
                                decoration: BoxDecoration(
                                  color: i == months.length - 1 ? NeonTone.green.color : NeonTone.purple.color,
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(_monthInitials[months[i].month.month - 1], style: textTheme.labelSmall?.copyWith(color: _mutedCream)),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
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
    return GrungePanel(
      title: 'Spending',
      tone: NeonTone.purple,
      child: !stats.hasPrices
          ? Text('Add prices in Edit beer to see what your shelf cost.', style: _muted(context))
          : Column(
              children: [
                _StatRow(icon: const NeonIcon(NeonGlyph.trophy, size: 26), label: 'Total spent', value: formatMoney(context, stats.totalSpent)),
                _StatRow(
                  icon: const NeonIcon(NeonGlyph.drink, tone: NeonTone.purple, size: 26),
                  label: 'Per drink',
                  value: stats.averagePerDrink == null ? 'Not set' : formatMoney(context, stats.averagePerDrink),
                ),
                _StatRow(
                  icon: const _AssetIcon('assets/star-purple.png'),
                  label: 'Priciest',
                  value: priciest == null ? 'None yet' : '${priciest.title} (${formatMoney(context, priciest.pricePerUnit)})',
                  onTap: priciest == null ? null : () => onOpenBeer(priciest),
                  last: true,
                ),
              ],
            ),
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
    final mostPicked = flavors.isEmpty ? 1 : flavors.first.count;
    String outOfTen(double value) => '${value.toStringAsFixed(1)}/10';
    return GrungePanel(
      title: 'Your taste',
      child: stats.beers.isEmpty
          ? Text('Rate a few beers to see your taste.', style: _muted(context))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _MeterRow(label: 'Sweet', value: outOfTen(taste.sweetness), fraction: taste.sweetness / 10),
                _MeterRow(label: 'Bitter', value: outOfTen(taste.bitterness), fraction: taste.bitterness / 10, tone: NeonTone.purple),
                _MeterRow(label: 'Body', value: outOfTen(taste.body), fraction: taste.body / 10),
                _MeterRow(label: 'Acidity', value: outOfTen(taste.acidity), fraction: taste.acidity / 10, tone: NeonTone.purple),
                const NeonDivider(margin: EdgeInsets.symmetric(vertical: 10)),
                const _PanelLabel('Top flavors'),
                if (flavors.isEmpty)
                  Text('Pick flavors in Edit beer to see your favorites.', style: _muted(context))
                else
                  for (var i = 0; i < flavors.length; i++)
                    _MeterRow(
                      label: flavorProfileLabel(flavors[i].name),
                      value: '${flavors[i].count}',
                      fraction: flavors[i].count / mostPicked,
                      tone: i.isEven ? NeonTone.green : NeonTone.purple,
                    ),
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
    final textTheme = Theme.of(context).textTheme;
    return GrungePanel(
      title: 'Types & breweries',
      tone: NeonTone.purple,
      child: stats.beers.isEmpty
          ? Text('Add beers to see your types and breweries.', style: _muted(context))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < types.length; i++)
                  _MeterRow(
                    label: types[i].type.label,
                    value: '${types[i].count}',
                    fraction: types[i].count / types.first.count,
                    tone: i.isEven ? NeonTone.green : NeonTone.purple,
                  ),
                const NeonDivider(margin: EdgeInsets.symmetric(vertical: 10)),
                const _PanelLabel('Top breweries'),
                if (breweries.isEmpty)
                  Text('Add a brewery in Edit beer to see your top ones.', style: _muted(context))
                else
                  for (final brewery in breweries)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(brewery.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: textTheme.bodyMedium?.copyWith(color: _cream)),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${brewery.beers} ${brewery.beers == 1 ? 'beer' : 'beers'} · ${brewery.averageRating.toStringAsFixed(1)}/10',
                            style: textTheme.bodyMedium?.copyWith(color: NeonTone.green.color),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
    );
  }
}

class _Places extends StatelessWidget {
  const _Places({required this.stats});

  final ShelfStats stats;

  @override
  Widget build(BuildContext context) {
    final places = stats.topPlaces;
    return GrungePanel(
      title: 'Where you buy',
      child: places.isEmpty
          ? Text('Set "Bought at" in Edit beer to see where your beers come from.', style: _muted(context))
          : Column(
              children: [
                for (var i = 0; i < places.length; i++)
                  _MeterRow(
                    label: places[i].name,
                    value: '${places[i].count} ${places[i].count == 1 ? 'beer' : 'beers'}',
                    fraction: places[i].count / places.first.count,
                    tone: i.isEven ? NeonTone.green : NeonTone.purple,
                  ),
              ],
            ),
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
    return GrungePanel(
      title: 'Top beers',
      child: ranked.isEmpty
          ? Text('Add a few beers to see rankings.', style: _muted(context))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < shown.length; i++) ...[
                  if (i > 0) const NeonDivider(height: 6, margin: EdgeInsets.symmetric(vertical: 6)),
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
            ),
    );
  }
}
