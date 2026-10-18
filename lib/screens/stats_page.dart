import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/utils/formatting.dart';
import 'package:beer_tracker/widgets/grunge/grunge.dart';
import 'package:flutter/material.dart';

const Color _cream = Color(0xFFFFF2D7);
const Color _mutedCream = Color(0xFFCFC6B4);
const List<Shadow> _inkShadow = [Shadow(color: Color(0x99000000), blurRadius: 3, offset: Offset(0, 1))];

class StatsPage extends StatelessWidget {
  const StatsPage({super.key, required this.repository});

  final BeerRepository repository;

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
        body: StatsContent(repository: repository),
      ),
    );
  }
}

class StatsContent extends StatelessWidget {
  const StatsContent({super.key, required this.repository});

  final BeerRepository repository;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: repository,
      builder: (context, _) {
        final beers = repository.entries;
        final totalDrinks = beers.fold<int>(0, (sum, beer) => sum + beer.timesDrunk);
        final favorites = beers.where((beer) => beer.favorite).length;
        final avgRating = beers.isEmpty ? 0.0 : beers.map((beer) => beer.overallRating).reduce((a, b) => a + b) / beers.length;
        final ratingBuckets = _ratingBuckets(beers);
        final mostDrunk = [...beers]..sort((a, b) => b.timesDrunk.compareTo(a.timesDrunk));
        final latestDrink = _latestDrink(beers);
        final breweryCount = beers.where((beer) => beer.brewery.trim().isNotEmpty).map((beer) => beer.brewery.trim()).toSet().length;
        final favoriteBeer = beers.where((beer) => beer.favorite).toList();
        final topBeers = [...beers]..sort((a, b) => b.overallRating.compareTo(a.overallRating));

        return ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
          children: [
            GrungePanel(
              title: 'Cellar pulse',
              tone: NeonTone.purple,
              child: Text(
                beers.isEmpty
                    ? 'No beers tracked yet. Stats wake up after your first label.'
                    : 'A quick read on how the shelf is drinking right now.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: _mutedCream),
              ),
            ),
            const SizedBox(height: 14),
            _AtAGlanceCard(
              beers: beers,
              drinks: totalDrinks,
              favorites: favorites,
              avgRating: avgRating,
              ratingBuckets: ratingBuckets,
            ),
            const SizedBox(height: 14),
            GrungePanel(
              title: 'Highlights',
              tone: NeonTone.purple,
              child: Column(
                children: [
                  _StatRow(
                    icon: const NeonIcon(NeonGlyph.drink, size: 26),
                    label: 'Most drunk',
                    value: mostDrunk.isEmpty ? 'None' : '${mostDrunk.first.title} (${mostDrunk.first.timesDrunk})',
                  ),
                  _StatRow(
                    icon: const NeonIcon(NeonGlyph.clock, tone: NeonTone.purple, size: 26),
                    label: 'Last drank',
                    value: latestDrink == null ? 'None yet' : formatDateTime(context, latestDrink),
                  ),
                  _StatRow(
                    icon: const _AssetIcon('assets/hops-icon-v2.png'),
                    label: 'Unique breweries',
                    value: breweryCount.toString(),
                  ),
                  _StatRow(
                    icon: const _AssetIcon('assets/green-heart.png'),
                    label: 'Favorite beer',
                    value: favoriteBeer.isEmpty ? 'None yet' : favoriteBeer.first.title,
                    last: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GrungePanel(
              title: 'Top beers',
              child: beers.isEmpty
                  ? Text('Add a few beers to see rankings.', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: _mutedCream))
                  : Column(
                      children: [
                        for (var i = 0; i < topBeers.length; i++) ...[
                          if (i > 0) const NeonDivider(height: 6, margin: EdgeInsets.symmetric(vertical: 6)),
                          _BeerStatTile(rank: i + 1, beer: topBeers[i]),
                        ],
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}

DateTime? _latestDrink(List<BeerEntry> beers) {
  final drinks = beers.expand((beer) => beer.drinkHistory).toList()..sort();
  return drinks.isEmpty ? null : drinks.last;
}

List<int> _ratingBuckets(List<BeerEntry> beers) {
  final buckets = List<int>.filled(4, 0);
  for (final beer in beers) {
    final value = beer.overallRating;
    if (value <= 3) {
      buckets[0] += 1;
    } else if (value <= 6) {
      buckets[1] += 1;
    } else if (value <= 8) {
      buckets[2] += 1;
    } else {
      buckets[3] += 1;
    }
  }
  return buckets;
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
          Row(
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
                  label: 'Avg',
                  tone: NeonTone.green,
                  value: beers.isEmpty ? '0.0' : avgRating.toStringAsFixed(1),
                ),
              ),
            ],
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
                  for (var i = 0; i < ratingBuckets.length; i++)
                    Expanded(
                      flex: ratingBuckets[i] == 0 ? 1 : ratingBuckets[i],
                      child: ColoredBox(color: totalRatings == 0 ? const Color(0xFF242424) : _bucketColors[i]),
                    ),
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
                SizedBox(height: 6, child: Image.asset(lineAsset, fit: BoxFit.fill, filterQuality: FilterQuality.medium, cacheWidth: 300)),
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
  const _StatRow({required this.icon, required this.label, required this.value, this.last = false});

  final Widget icon;
  final String label;
  final String value;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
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
  }
}

class _BeerStatTile extends StatelessWidget {
  const _BeerStatTile({required this.rank, required this.beer});

  final int rank;
  final BeerEntry beer;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final tone = rank.isOdd ? NeonTone.green : NeonTone.purple;
    return Padding(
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
  }
}
