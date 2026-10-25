import 'dart:io';

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/widgets/beer_bottle_rating.dart';
import 'package:beer_tracker/widgets/beer_editor_sheet.dart';
import 'package:beer_tracker/widgets/beer_label_card.dart';
import 'package:beer_tracker/widgets/grunge/grunge.dart';
import 'package:beer_tracker/widgets/image_preview_dialog.dart';
import 'package:beer_tracker/utils/formatting.dart';
import 'package:flutter/material.dart';

class BeerDetailPage extends StatelessWidget {
  const BeerDetailPage({super.key, required this.repository, required this.settings, required this.beerId});

  final BeerRepository repository;
  final AppSettings settings;
  final String beerId;

  @override
  Widget build(BuildContext context) {
    final isPhoneLayout = MediaQuery.sizeOf(context).width < 700;
    return AnimatedBuilder(
      animation: Listenable.merge([repository, settings]),
      builder: (context, _) {
        final matches = repository.entries.where((item) => item.id == beerId).toList();
        final beer = matches.isEmpty ? null : matches.first;
        if (beer == null) {
          return const Scaffold(
            body: Center(child: Text('Beer not found')),
          );
        }

        final image = beer.imagePath.isEmpty ? null : File(beer.imagePath);
        final recentDrinks = beer.drinkHistory.reversed.take(5).toList();
        final olderDrinks = beer.drinkHistory.reversed.skip(5).toList();
        final gap = SizedBox(height: isPhoneLayout ? 14 : 18);
        final actionCount = image == null ? 2 : 3;

        Future<void> openEditor() async {
          final deleted = await showModalBottomSheet<bool>(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (context) => BeerEditorSheet(repository: repository, settings: settings, initial: beer),
          );
          // The beer is gone, so its page has nothing left to show.
          if (deleted == true && context.mounted) {
            Navigator.of(context).pop();
          }
        }

        return Scaffold(
          backgroundColor: const Color(0xFF1C1C1C),
          floatingActionButton: NeonButton(
            label: 'Drink again',
            glyph: NeonGlyph.drink,
            filled: true,
            onPressed: () => _recordDrink(context, beer),
          ),
          body: GrungeBackground(
            dim: 0.35,
            // ListTiles (in the expansion tiles) need a Material above the cement wall.
            child: Material(
              type: MaterialType.transparency,
              child: CustomScrollView(
                slivers: [
                  SliverAppBar(
                    expandedHeight: isPhoneLayout ? 250 : 340,
                    pinned: true,
                    stretch: true,
                    backgroundColor: const Color(0xFF121212),
                    iconTheme: IconThemeData(color: NeonTone.green.color),
                    actions: [
                      if (image != null)
                        NeonIconButton(
                          glyph: NeonGlyph.gallery,
                          tooltip: 'View photo',
                          onPressed: () => showImagePreview(context, image.path, title: beer.title),
                        ),
                      IconButton(
                        tooltip: beer.favorite ? 'Unfavorite' : 'Favorite',
                        onPressed: () => repository.toggleFavorite(beer.id),
                        icon: Image.asset(
                          beer.favorite ? 'assets/favorites-yes-v1.png' : 'assets/favorites-not-v1.png',
                          width: 30,
                          height: 30,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                          cacheWidth: 120,
                        ),
                      ),
                      NeonIconButton(glyph: NeonGlyph.edit, tooltip: 'Edit beer', onPressed: openEditor),
                      const SizedBox(width: 4),
                    ],
                    flexibleSpace: FlexibleSpaceBar(
                      // End padding keeps the collapsed title clear of the actions.
                      titlePadding: EdgeInsetsDirectional.only(start: 56, end: actionCount * 48.0 + 8, bottom: 10),
                      title: SprayHeader(beer.title, tone: NeonTone.purple, height: 34),
                      background: image == null
                          ? Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.asset(
                                  'assets/top-title-background-v1.png',
                                  fit: BoxFit.cover,
                                  filterQuality: FilterQuality.medium,
                                  cacheWidth: 1000,
                                ),
                                const _HeaderShade(),
                                Align(
                                  alignment: const Alignment(0, -0.15),
                                  child: Image.asset(
                                    'assets/hops-icon-v2.png',
                                    width: isPhoneLayout ? 124 : 160,
                                    fit: BoxFit.contain,
                                    filterQuality: FilterQuality.high,
                                    cacheWidth: 480,
                                  ),
                                ),
                              ],
                            )
                          : GestureDetector(
                              onTap: () => showImagePreview(context, image.path, title: beer.title),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Hero(tag: image.path, child: Image.file(image, fit: BoxFit.cover)),
                                  const _HeaderShade(),
                                ],
                              ),
                            ),
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(isPhoneLayout ? 14 : 20, isPhoneLayout ? 14 : 20, isPhoneLayout ? 14 : 20, 110),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate(
                        [
                          BeerLabelCard(
                            beer: beer,
                            frontOnly: false,
                            onToggleFavorite: () => repository.toggleFavorite(beer.id),
                            onEdit: openEditor,
                            onDrink: () => _recordDrink(context, beer),
                          ),
                          gap,
                          GrungePanel(
                            title: 'Ratings',
                            child: _RatingTable([
                              ('Sweetness', beer.sweetnessRating),
                              ('Bitterness', beer.bitternessRating),
                              ('Body', beer.bodyRating),
                              ('Acidity', beer.acidityRating),
                              ('Overall', beer.overallRating),
                            ]),
                          ),
                          gap,
                          GrungePanel(
                            title: 'Notes',
                            tone: NeonTone.purple,
                            child: _InfoList(
                              [
                                ('Notes', beer.notes),
                                ('Brewery', beer.brewery),
                                ('Purchase location', beer.purchaseLocation),
                                ('Purchase type', beer.purchaseLocationType.label),
                                ('Price per unit', formatMoney(beer.pricePerUnit)),
                              ],
                              tone: NeonTone.purple,
                            ),
                          ),
                          if (settings.showAdvancedBeerInfo) ...[
                            gap,
                            GrungePanel(
                              title: 'Beer details',
                              child: _InfoList([
                                ('Style', beer.style),
                                ('ABV', beer.abv == null ? '' : '${beer.abv!.toStringAsFixed(1)}%'),
                                ('IBU', beer.ibu == null ? '' : beer.ibu!.toStringAsFixed(0)),
                              ]),
                            ),
                          ],
                          if (settings.showPurchaseDetails) ...[
                            gap,
                            GrungePanel(
                              title: 'Purchase details',
                              tone: NeonTone.purple,
                              child: _NeonExpansion(
                                title: 'More purchase details',
                                subtitle: beer.purchaseDate == null ? 'No purchase date saved' : formatPurchaseDate(context, beer.purchaseDate),
                                tone: NeonTone.purple,
                                children: [
                                  _InfoList(
                                    [
                                      ('Total cost', formatMoney(beer.totalCost)),
                                      ('Purchase date', formatPurchaseDate(context, beer.purchaseDate)),
                                    ],
                                    tone: NeonTone.purple,
                                  ),
                                ],
                              ),
                            ),
                          ],
                          gap,
                          GrungePanel(
                            title: settings.showDrinkHistory ? 'Drink history' : null,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _InfoList([
                                  ('Times drunk', beer.timesDrunk.toString()),
                                  ('Last drank', beer.lastDrank == null ? 'Not set' : formatDateTime(context, beer.lastDrank!)),
                                ]),
                                if (settings.showDrinkHistory) ...[
                                  const NeonDivider(),
                                  if (beer.drinkHistory.isEmpty)
                                    const Padding(
                                      padding: EdgeInsets.symmetric(vertical: 6),
                                      child: Text('No drink history yet.', style: TextStyle(color: _valueColor)),
                                    )
                                  else ...[
                                    for (final drink in recentDrinks)
                                      _DrinkHistoryTile(
                                        when: drink,
                                        onDelete: () => repository.removeDrink(beer.id, drink),
                                      ),
                                    if (olderDrinks.isNotEmpty)
                                      _NeonExpansion(
                                        title: 'Older drinks (${olderDrinks.length})',
                                        children: [
                                          for (final drink in olderDrinks)
                                            _DrinkHistoryTile(
                                              when: drink,
                                              onDelete: () => repository.removeDrink(beer.id, drink),
                                            ),
                                        ],
                                      ),
                                  ],
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _recordDrink(BuildContext context, BeerEntry beer) async {
    if (!settings.confirmDrinkAgain) {
      await repository.recordDrink(beer.id);
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add drink entry?'),
        content: Text('Log another drink for ${beer.title}?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Log it')),
        ],
      ),
    );

    if (confirmed == true) {
      await repository.recordDrink(beer.id);
    }
  }
}

const Color _valueColor = Color(0xFFE5D7BC);

/// Darkens the bottom of the header so the sprayed title stays readable.
class _HeaderShade extends StatelessWidget {
  const _HeaderShade();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.45, 1],
          colors: [Colors.transparent, Colors.black.withValues(alpha: 0.78)],
        ),
      ),
    );
  }
}

/// Rating rows sharing one label column, so every row's bottles line up and
/// scale down by the same amount on narrow screens.
class _RatingTable extends StatelessWidget {
  const _RatingTable(this.ratings);

  final List<(String, int)> ratings;

  @override
  Widget build(BuildContext context) {
    final labelStyle = Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 15, color: _valueColor);
    return Table(
      columnWidths: const {0: IntrinsicColumnWidth(), 1: FlexColumnWidth()},
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        for (var i = 0; i < ratings.length; i++)
          TableRow(
            children: [
              Padding(
                padding: EdgeInsets.only(right: 12, bottom: i == ratings.length - 1 ? 0 : 12),
                child: Text(ratings[i].$1, maxLines: 1, style: labelStyle),
              ),
              Padding(
                padding: EdgeInsets.only(bottom: i == ratings.length - 1 ? 0 : 12),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: BeerBottleRating(value: ratings[i].$2, onChanged: (_) {}, size: 22, spacing: 4),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// Label/value pairs split by sprayed dividers; empty values read "Not set".
class _InfoList extends StatelessWidget {
  const _InfoList(this.items, {this.tone = NeonTone.green});

  final List<(String, String)> items;
  final NeonTone tone;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const NeonDivider(height: 6, margin: EdgeInsets.symmetric(vertical: 8)),
          Text(
            items[i].$1.toUpperCase(),
            semanticsLabel: items[i].$1,
            style: textTheme.labelLarge?.copyWith(
              fontFamily: stencilFontFamily,
              fontFamilyFallback: stencilFontFallback,
              letterSpacing: 1.1,
              color: tone.color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            items[i].$2.isEmpty ? 'Not set' : items[i].$2,
            style: textTheme.bodyMedium?.copyWith(color: _valueColor, height: 1.25),
          ),
        ],
      ],
    );
  }
}

/// [ExpansionTile] restyled for the dark panels.
class _NeonExpansion extends StatelessWidget {
  const _NeonExpansion({required this.title, this.subtitle, this.tone = NeonTone.green, required this.children});

  final String title;
  final String? subtitle;
  final NeonTone tone;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 4),
        iconColor: tone.color,
        collapsedIconColor: tone.color,
        title: Text(title, style: TextStyle(color: tone.color)),
        subtitle: subtitle == null ? null : Text(subtitle!, style: const TextStyle(color: _valueColor)),
        children: children,
      ),
    );
  }
}

class _DrinkHistoryTile extends StatelessWidget {
  const _DrinkHistoryTile({required this.when, required this.onDelete});

  final DateTime when;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const NeonIcon(NeonGlyph.clock, size: 22),
        const SizedBox(width: 12),
        Expanded(child: Text(formatDateTime(context, when), style: const TextStyle(color: _valueColor))),
        NeonIconButton(glyph: NeonGlyph.close, tone: NeonTone.purple, size: 22, tooltip: 'Delete drink', onPressed: onDelete),
      ],
    );
  }
}
