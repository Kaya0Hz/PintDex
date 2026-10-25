import 'dart:io';

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/screens/beer_detail_page.dart';
import 'package:beer_tracker/screens/settings_page.dart';
import 'package:beer_tracker/screens/stats_page.dart';
import 'package:beer_tracker/services/backup_export.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/widgets/beer_label_card.dart';
import 'package:beer_tracker/widgets/beer_editor_sheet.dart';
import 'package:beer_tracker/widgets/feature_log_dialog.dart';
import 'package:beer_tracker/widgets/grunge/grunge.dart';
import 'package:beer_tracker/widgets/picked_up_card.dart';
import 'package:beer_tracker/utils/formatting.dart';
import 'package:beer_tracker/utils/haptics.dart';
import 'package:beer_tracker/utils/licenses.dart';
import 'package:beer_tracker/utils/slogans.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

// Phones pick a shelf card up to read it; the desktop flips it in place.
bool get _picksUpCards => defaultTargetPlatform == TargetPlatform.android;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicenses();
  final repository = BeerRepository();
  final settings = AppSettings();
  await repository.load();
  await settings.load();
  if (settings.sloganMode == SloganMode.rotate) {
    await settings.bumpHeroSloganIndex();
  }
  runApp(BeerTrackerApp(repository: repository, settings: settings));
}

class BeerTrackerApp extends StatelessWidget {
  BeerTrackerApp({
    super.key,
    required this.repository,
    AppSettings? settings,
  }) : settings = settings ?? AppSettings();

  final BeerRepository repository;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) {
        return AppSettingsScope(
          settings: settings,
          child: MaterialApp(
            title: 'PintDex',
            debugShowCheckedModeBanner: false,
            themeMode: ThemeMode.dark,
            // PintDex has one design; older saved presets no longer change it.
            theme: buildPintDexTheme(ThemePreset.rusticPub),
            // Reduce motion: the flip and pick-up already skip their
            // animations when the phone asks for that; Settings can too.
            builder: (context, child) {
              final media = MediaQuery.of(context);
              return MediaQuery(data: media.copyWith(disableAnimations: media.disableAnimations || settings.reduceMotion), child: child!);
            },
            home: BeerHomePage(
              repository: repository,
              settings: settings,
            ),
          ),
        );
      },
    );
  }
}

enum _HomeDestination { shelf, favorites, search, stats }

class BeerHomePage extends StatefulWidget {
  const BeerHomePage({
    super.key,
    required this.repository,
    required this.settings,
  });

  final BeerRepository repository;
  final AppSettings settings;

  @override
  State<BeerHomePage> createState() => _BeerHomePageState();
}

class _BeerHomePageState extends State<BeerHomePage> {
  late final TextEditingController _searchController;
  late Set<BeerType> _selectedTypes;
  late String _searchQuery;
  _HomeDestination _destination = _HomeDestination.shelf;
  String? _selectedBeerId;
  bool _featureLogChecked = false;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _selectedTypes = <BeerType>{};
    _searchQuery = '';
    WidgetsBinding.instance.addPostFrameCallback((_) => _showFeatureLogIfNeeded());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Read live from settings, so changing them in Settings updates the shelf.
  BeerSortMode get _sortMode => widget.settings.shelfSortMode;
  bool get _favoritesOnly => widget.settings.showFavoritesOnlyOnHome;

  @override
  Widget build(BuildContext context) {
    final isPhoneLayout = MediaQuery.sizeOf(context).width < 980;
    final currentSlogan = switch (widget.settings.sloganMode) {
      SloganMode.rotate => heroSlogans[widget.settings.heroSloganIndex % heroSlogans.length],
      SloganMode.fixed => heroSlogans[widget.settings.fixedSloganIndex.clamp(0, heroSlogans.length - 1)],
      SloganMode.off => null,
    };

    return AnimatedBuilder(
      animation: Listenable.merge([widget.repository, widget.settings]),
      builder: (context, _) {
        final beers = _sortedBeers(
          widget.repository.entries.where(_matchesFilters).toList(),
        );
        final hasAnyEntries = widget.repository.entries.isNotEmpty;
        final favorites = widget.repository.entries.where((beer) => beer.favorite).length;
        final drinks = beers.fold<int>(0, (sum, beer) => sum + beer.timesDrunk);
        BeerEntry? selectedBeer;
        for (final beer in beers) {
          if (beer.id == _selectedBeerId) {
            selectedBeer = beer;
            break;
          }
        }

        final favoriteBeers = _sortedBeers(widget.repository.entries.where((beer) => beer.favorite).toList());

        return Scaffold(
          body: Container(
            decoration: BoxDecoration(
              image: DecorationImage(
                image: ResizeImage(const AssetImage('assets/cement-grey-background-v1.png'), width: 1000),
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(5, 5, 5, 0),
                child: _buildDestinationBody(
                  context,
                  destination: _destination,
                  isPhoneLayout: isPhoneLayout,
                  currentSlogan: currentSlogan,
                  shelfBeers: beers,
                  favoriteBeers: favoriteBeers,
                  hasAnyEntries: hasAnyEntries,
                  favorites: favorites,
                  drinks: drinks,
                  selectedBeer: selectedBeer,
                ),
              ),
            ),
          ),
          bottomNavigationBar: DecoratedBox(
            decoration: BoxDecoration(
              image: DecorationImage(
                image: ResizeImage(const AssetImage('assets/cement-grey-background-v1.png'), width: 1000),
                fit: BoxFit.cover,
                alignment: Alignment.bottomCenter,
              ),
            ),
            child: _BottomBar(
              destination: _destination,
              onSelect: (destination) => setState(() => _destination = destination),
              onAddBeer: _openEditor,
            ),
          ),
        );
      },
    );
  }

  Widget _buildDestinationBody(
    BuildContext context, {
    required _HomeDestination destination,
    required bool isPhoneLayout,
    required String? currentSlogan,
    required List<BeerEntry> shelfBeers,
    required List<BeerEntry> favoriteBeers,
    required bool hasAnyEntries,
    required int favorites,
    required int drinks,
    required BeerEntry? selectedBeer,
  }) {
    switch (destination) {
      case _HomeDestination.shelf:
        return isPhoneLayout
            ? _buildPhoneLayout(
                context,
                currentSlogan: currentSlogan,
                beers: shelfBeers,
                hasAnyEntries: hasAnyEntries,
                favorites: favorites,
                drinks: drinks,
              )
            : _buildDesktopLayout(
                context,
                currentSlogan: currentSlogan,
                beers: shelfBeers,
                hasAnyEntries: hasAnyEntries,
                favorites: favorites,
                drinks: drinks,
                selectedBeer: selectedBeer,
              );
      case _HomeDestination.favorites:
        return _buildCollectionPage(
          context,
          title: 'Favorites',
          subtitle: favoriteBeers.isEmpty ? 'Mark beers with the favorite heart to keep them here.' : 'Sorted by your current shelf rating.',
          beers: favoriteBeers,
          emptyState: const _SimpleEmptyState(
            title: 'No favorites yet',
            subtitle: 'Tap the favorite heart on a label to pin it here.',
          ),
        );
      case _HomeDestination.search:
        return _buildSearchPage(context);
      case _HomeDestination.stats:
        return StatsContent(repository: widget.repository, settings: widget.settings);
    }
  }

  Widget _buildPhoneLayout(
    BuildContext context, {
    required String? currentSlogan,
    required List<BeerEntry> beers,
    required bool hasAnyEntries,
    required int favorites,
    required int drinks,
  }) {
    return CustomScrollView(
      slivers: [
        _buildHomeMasthead(
          context,
          currentSlogan: currentSlogan,
          beers: beers,
          hasAnyEntries: hasAnyEntries,
          favorites: favorites,
          drinks: drinks,
          showDeskHint: false,
        ),
        if (!hasAnyEntries)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: _EmptyState(onAdd: _openEditor),
            ),
          )
        else if (beers.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.all(20),
                child: _FilteredEmptyState(
                  onClear: _clearFilters,
                  query: _searchQuery,
                  selectedTypes: _selectedTypes,
                ),
              ),
            )
        else
          _buildShelfList(beers, dense: true, selectable: false),
      ],
    );
  }

  Widget _buildDesktopLayout(
    BuildContext context, {
    required String? currentSlogan,
    required List<BeerEntry> beers,
    required bool hasAnyEntries,
    required int favorites,
    required int drinks,
    required BeerEntry? selectedBeer,
  }) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(5, 5, 5, 20),
      child: Row(
        children: [
          Expanded(
            flex: 11,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(32),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: CustomScrollView(
                  slivers: [
                    _buildHomeMasthead(
                      context,
                      currentSlogan: currentSlogan,
                      beers: beers,
                      hasAnyEntries: hasAnyEntries,
                      favorites: favorites,
                      drinks: drinks,
                      showDeskHint: true,
                    ),
                    if (!hasAnyEntries)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: _EmptyState(onAdd: _openEditor),
                        ),
                      )
                    else if (beers.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: _FilteredEmptyState(
                            onClear: _clearFilters,
                            query: _searchQuery,
                            selectedTypes: _selectedTypes,
                          ),
                        ),
                      )
                    else
                      _buildShelfList(beers, dense: false, selectable: true),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            flex: 8,
            child: selectedBeer == null
                ? _DesktopShelfSummary(
                    beers: widget.repository.entries,
                    filteredCount: beers.length,
                    searchQuery: _searchQuery,
                    selectedTypes: _selectedTypes,
                    onOpenStats: _openStats,
                  )
                : _DesktopBeerPane(
                    beer: selectedBeer,
                    onClear: () => setState(() => _selectedBeerId = null),
                    onOpenDetails: () => _openDetails(selectedBeer),
                    onDrink: () => _drinkBeer(selectedBeer),
                    onEdit: () => _openEditor(existing: selectedBeer),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildCollectionPage(
    BuildContext context, {
    required String title,
    required String subtitle,
    required List<BeerEntry> beers,
    required Widget emptyState,
  }) {
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
                const SizedBox(height: 6),
                Text(subtitle, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
        ),
        if (beers.isEmpty)
          SliverFillRemaining(hasScrollBody: false, child: Padding(padding: const EdgeInsets.all(20), child: emptyState))
        else
          _buildShelfList(beers, dense: MediaQuery.sizeOf(context).width < 980, selectable: false),
      ],
    );
  }

  Widget _buildSearchPage(BuildContext context) {
    final searchBeers = _sortedBeers(widget.repository.entries.where((beer) {
      final matchesType = _selectedTypes.isEmpty || _selectedTypes.contains(beer.type);
      if (!matchesType) return false;
      final query = _searchQuery.trim().toLowerCase();
      if (query.isEmpty) return true;
      final haystack = [beer.title, beer.type.label, beer.brewery, beer.style, beer.notes, beer.purchaseLocation, beer.abv?.toStringAsFixed(1) ?? '', beer.pricePerUnit?.toStringAsFixed(2) ?? '', beer.totalCost?.toStringAsFixed(2) ?? '']
          .join(' ')
          .toLowerCase();
      return haystack.contains(query);
    }).toList());

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Search', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _searchQuery = value),
                  decoration: const InputDecoration(
                    hintText: 'Name, brewery, notes, location',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _openControlsSheet,
                        icon: const Icon(Icons.tune_rounded),
                        label: const Text('Filters'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _searchQuery.isEmpty && _selectedTypes.isEmpty ? null : _clearFilters,
                        icon: const Icon(Icons.clear_rounded),
                        label: const Text('Clear'),
                      ),
                    ),
                  ],
                ),
                if (_selectedTypes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [for (final type in _selectedTypes) Chip(label: Text(type.label))],
                  ),
                ],
              ],
            ),
          ),
        ),
        if (searchBeers.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: EdgeInsets.all(20),
              child: _SimpleEmptyState(title: 'No search results', subtitle: 'Try another keyword or loosen the filters.'),
            ),
          )
        else
          _buildShelfList(searchBeers, dense: MediaQuery.sizeOf(context).width < 980, selectable: false),
      ],
    );
  }

  Widget _buildShelfList(List<BeerEntry> beers, {required bool dense, required bool selectable}) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        // Single column below 360 wide (320 of shelf after the normal 20px sides).
        final crossAxisCount = constraints.crossAxisExtent - 40 < 320 ? 1 : widget.settings.homeShelfColumns;
        // Two cards on a phone: no extra sides (the page's 5px margin lines the
        // cards up with the masthead) and a tight gap, so the cards get the width.
        final compact = crossAxisCount == 2 && constraints.crossAxisExtent < 600;
        final side = compact ? 0.0 : 20.0;
        final gap = compact ? 8.0 : 18.0;
        final pickUp = _picksUpCards;
        return SliverPadding(
          padding: EdgeInsets.fromLTRB(side, 0, side, 28),
          sliver: SliverGrid(
            delegate: SliverChildBuilderDelegate(
              (context, index) => BeerCard(
                key: ValueKey(beers[index].id),
                beer: beers[index],
                dense: dense || crossAxisCount == 1,
                selected: selectable && beers[index].id == _selectedBeerId,
                onTap: selectable ? () => setState(() => _selectedBeerId = beers[index].id) : () => _openDetails(beers[index]),
                onDrink: () => _drinkBeer(beers[index]),
                onEdit: () => _openEditor(existing: beers[index]),
                onToggleFavorite: () => widget.repository.toggleFavorite(beers[index].id),
                onPickUp: pickUp ? () => _pickUpCard(beers[index]) : null,
              ),
              childCount: beers.length,
            ),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              mainAxisSpacing: gap,
              crossAxisSpacing: gap,
              childAspectRatio: 420 / 700,
            ),
          ),
        );
      },
    );
  }

  SliverToBoxAdapter _buildHomeMasthead(
    BuildContext context, {
    required String? currentSlogan,
    required List<BeerEntry> beers,
    required bool hasAnyEntries,
    required int favorites,
    required int drinks,
    required bool showDeskHint,
  }) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 0, 0, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _TitleBackgroundHeader(
              slogan: currentSlogan,
              total: beers.length,
              drinks: drinks,
              favorites: favorites,
              favoritesOnly: _favoritesOnly,
              onOpenSettings: _openSettings,
              onFavoritesTap: favorites == 0
                  ? null
                  : () => widget.settings.setShowFavoritesOnlyOnHome(!_favoritesOnly),
            ),
            const SizedBox(height: 0),
            if (showDeskHint && hasAnyEntries && beers.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF21160F),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF6F5331)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.view_week_rounded, color: Color(0xFFD1A14A)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Desktop shelf mode: pick a beer on the left to load its details on the right.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: const Color(0xFFE7D2AD)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            if (_searchQuery.isNotEmpty) ...[
              const SizedBox(height: 12),
              _FilterTag(
                label: 'Search: $_searchQuery',
                onDeleted: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
              ),
            ],
            if (_favoritesOnly) ...[
              const SizedBox(height: 10),
              _FilterTag(
                label: 'Favorites only',
                onDeleted: () => widget.settings.setShowFavoritesOnlyOnHome(false),
              ),
            ],
            if (shouldRemindToBackUp(beers: widget.repository.entries, settings: widget.settings, now: DateTime.now())) ...[
              const SizedBox(height: 14),
              _BackupReminder(
                lastBackup: lastBackupText(widget.settings.lastBackupAt, DateTime.now()),
                onBackUp: () => runExportWithMessages(
                  context,
                  () => exportBackupFile(widget.repository, widget.settings),
                  done: 'Backup exported',
                  failed: 'Could not export the backup',
                ),
                onLater: () => widget.settings.snoozeBackupReminder(DateTime.now().add(const Duration(days: 7))),
              ),
            ],
            if (widget.settings.showHomeTips) ...[
              const SizedBox(height: 14),
              const _TipsStrip(),
            ],
          ],
        ),
      ),
    );
  }

  List<BeerEntry> _sortedBeers(List<BeerEntry> beers) {
    final sorted = [...beers];
    switch (_sortMode) {
      case BeerSortMode.title:
        sorted.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
        break;
      case BeerSortMode.best:
        sorted.sort((a, b) => b.overallRating.compareTo(a.overallRating));
        break;
      case BeerSortMode.oldest:
        sorted.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        break;
    }
    return sorted;
  }

  bool _matchesFilters(BeerEntry beer) {
    if (_favoritesOnly && !beer.favorite) {
      return false;
    }

    final matchesType = _selectedTypes.isEmpty || _selectedTypes.contains(beer.type);
    if (!matchesType) {
      return false;
    }

    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) {
      return true;
    }

    final haystack = [
      beer.title,
      beer.type.label,
      beer.brewery,
      beer.style,
      beer.notes,
      beer.purchaseLocation,
      beer.abv?.toStringAsFixed(1) ?? '',
      beer.pricePerUnit?.toStringAsFixed(2) ?? '',
      beer.totalCost?.toStringAsFixed(2) ?? '',
    ].join(' ').toLowerCase();

    return haystack.contains(query);
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _searchQuery = '';
      _selectedTypes = <BeerType>{};
    });
  }

  Future<void> _openEditor({BeerEntry? existing}) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => BeerEditorSheet(repository: widget.repository, settings: widget.settings, initial: existing),
    );
  }

  Future<void> _openDetails(BeerEntry beer) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => BeerDetailPage(repository: widget.repository, settings: widget.settings, beerId: beer.id)),
    );
  }

  Future<void> _openStats() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => StatsPage(repository: widget.repository, settings: widget.settings)),
    );
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => SettingsPage(repository: widget.repository, settings: widget.settings)),
    );
  }

  Future<void> _showFeatureLogIfNeeded() async {
    if (_featureLogChecked || !mounted) {
      return;
    }
    _featureLogChecked = true;
    if (widget.settings.lastSeenAppVersion == appVersion) {
      return;
    }

    await showFeatureLogDialog(context, version: appVersion);
    if (mounted) {
      await widget.settings.markFeatureLogSeen(appVersion);
    }
  }

  Future<void> _drinkBeer(BeerEntry beer) async {
    await widget.repository.recordDrink(beer.id);
  }

  Future<void> _pickUpCard(BeerEntry beer) {
    lightHaptic(context);
    return showPickedUpCard(
      context,
      repository: widget.repository,
      beerId: beer.id,
      heroTag: BeerCard.heroTagFor(beer.id),
      onDrink: () => widget.repository.recordDrink(beer.id),
      onEdit: () {
        final latest = widget.repository.entries.where((item) => item.id == beer.id).firstOrNull;
        if (latest != null) {
          _openEditor(existing: latest);
        }
      },
      onToggleFavorite: () => widget.repository.toggleFavorite(beer.id),
    );
  }

  Future<void> _openControlsSheet() async {
    final result = await showModalBottomSheet<_HomeControlsResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (context) => _HomeControlsSheet(
        initialSortMode: _sortMode,
        initialSelectedTypes: _selectedTypes,
      ),
    );

    if (result != null) {
      setState(() => _selectedTypes = result.selectedTypes);
      await widget.settings.setShelfSortMode(result.sortMode);
    }
  }
}

class BeerCard extends StatefulWidget {
  const BeerCard({super.key, required this.beer, required this.dense, required this.selected, required this.onTap, required this.onDrink, required this.onEdit, this.onToggleFavorite, this.onPickUp});

  /// Only one shelf (home, favorites or search) is built at a time, so the
  /// beer id alone keeps the tag unique.
  static Object heroTagFor(String beerId) => 'beer-card-$beerId';

  final BeerEntry beer;
  final bool dense;
  final bool selected;
  final VoidCallback onTap;
  final Future<void> Function() onDrink;
  final VoidCallback onEdit;
  final VoidCallback? onToggleFavorite;
  /// When set, a tap picks the card up instead of flipping it.
  final VoidCallback? onPickUp;

  @override
  State<BeerCard> createState() => _BeerCardState();
}

class _BeerCardState extends State<BeerCard> with SingleTickerProviderStateMixin {
  @override
  Widget build(BuildContext context) {
    final card = BeerLabelCard(
      beer: widget.beer,
      frontOnly: false,
      compact: widget.dense,
      selected: widget.selected,
      onTap: widget.onTap,
      onPickUp: widget.onPickUp,
      onEdit: widget.onEdit,
      onDrink: widget.onDrink,
      onToggleFavorite: widget.onToggleFavorite,
    );
    if (widget.onPickUp == null) {
      return card;
    }
    return Hero(tag: BeerCard.heroTagFor(widget.beer.id), child: card);
  }
}

class _TipsStrip extends StatelessWidget {
  const _TipsStrip();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        _TipChip(icon: Icons.touch_app_rounded, text: _picksUpCards ? 'Tap a card to pick it up' : 'Tap a card to flip it', color: scheme.tertiary),
        _TipChip(icon: Icons.zoom_out_map_rounded, text: 'Tap photos to zoom', color: scheme.primary),
        _TipChip(icon: Icons.download_rounded, text: 'Back up from Settings', color: scheme.secondary),
      ],
    );
  }
}

/// "Time for a backup" on the home screen (see [shouldRemindToBackUp]).
class _BackupReminder extends StatelessWidget {
  const _BackupReminder({required this.lastBackup, required this.onBackUp, required this.onLater});

  final String lastBackup;
  final VoidCallback onBackUp;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    return GrungePanel(
      title: 'Time for a backup',
      tone: NeonTone.purple,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '$lastBackup. A backup keeps your beers and photos safe if this phone is lost or reset.',
            style: const TextStyle(fontFamily: 'Special Elite', color: Color(0xFFF4E2BF), fontSize: 14, height: 1.35),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: NeonButton(label: 'Back up now', glyph: NeonGlyph.download, filled: true, expand: true, onPressed: onBackUp)),
              const SizedBox(width: 10),
              TextButton(onPressed: onLater, child: const Text('Later')),
            ],
          ),
        ],
      ),
    );
  }
}

class _TipChip extends StatelessWidget {
  const _TipChip({required this.icon, required this.text, required this.color});

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Flexible(child: Text(text)),
        ],
      ),
    );
  }
}

class _TitleBackgroundHeader extends StatelessWidget {
  const _TitleBackgroundHeader({
    required this.slogan,
    required this.total,
    required this.drinks,
    required this.favorites,
    required this.favoritesOnly,
    required this.onOpenSettings,
    required this.onFavoritesTap,
  });

  final String? slogan;
  final int total;
  final int drinks;
  final int favorites;
  final bool favoritesOnly;
  final VoidCallback onOpenSettings;
  final VoidCallback? onFavoritesTap;

  static const _purple = Color(0xFFC77DFF);
  static const _green = Color(0xFF96C11F);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final idealCardHeight = width.clamp(320.0, 900.0) * 0.155;
        final height = (idealCardHeight / 0.62).clamp(125.0, 460.0);
        final cardHeight = height * 0.88;
        return SizedBox(
          height: height,
          child: Stack(
            children: [
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Transform.scale(
                    scale: 1.05,
                    child: Image.asset(
                      'assets/top-title-background-v1.png',
                      fit: BoxFit.fill,
                      filterQuality: FilterQuality.medium,
                      cacheWidth: 1000,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 6,
                right: 6,
                child: IconButton(
                  onPressed: onOpenSettings,
                  tooltip: 'Settings',
                  icon: const Icon(Icons.settings_rounded),
                  color: const Color(0xFFF4E2BF),
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0x66000000),
                    foregroundColor: const Color(0xFFF4E2BF),
                  ),
                ),
              ),
 Positioned(
          left: width * 0.02,
          right: width * 0.02,
          top: height * 0.03,
          bottom: height * 0.03,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: width * 0.36,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(
                      height: cardHeight * 0.60,
                      child: Image.asset(
                        'assets/pint-dex-title-logo-v1.png',
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                        cacheWidth: 500,
                      ),
                    ),
                    if (slogan != null) ...[
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.center,
                        child: Text(
                          slogan!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: const Color(0xFFF4E2BF),
                            fontWeight: FontWeight.w900,
                            fontFamily: 'Special Elite',
                            shadows: const [
                              Shadow(color: Color(0x88000000), blurRadius: 4, offset: Offset(0, 1)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.start,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _HeaderStatFrame(
                      width: width * 0.15,
                      height: cardHeight,
                      backgroundAsset: 'assets/count-background-1-v1.png',
                      iconAsset: 'assets/tracked-green.png',
                      label: 'Beers',
                      labelColor: _purple,
                      lineAsset: 'assets/lightning-purple.png',
                      value: '$total',
                    ),
                    const SizedBox(width: 4),
                    _HeaderStatFrame(
                      width: width * 0.15,
                      height: cardHeight,
                      backgroundAsset: 'assets/count-background-2-v1.png',
                      iconAsset: 'assets/star-purple.png',
                      label: 'Drinks',
                      labelColor: _green,
                      lineAsset: 'assets/lightning-green.png',
                      value: '$drinks',
                    ),
                    const SizedBox(width: 4),
                    _HeaderStatFrame(
                      width: width * 0.15,
                      height: cardHeight,
                      backgroundAsset: 'assets/count-background-3-v1.png',
                      iconAsset: 'assets/green-heart.png',
                      label: 'Favorites',
                      labelColor: _purple,
                      lineAsset: 'assets/lightning-purple.png',
                      value: '$favorites',
                      iconScale: 0.72,
                      highlighted: favoritesOnly,
                      onTap: onFavoritesTap,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
            ],
          ),
        );
      },
    );
  }
}

class _HeaderStatFrame extends StatelessWidget {
  const _HeaderStatFrame({
    required this.width,
    required this.height,
    required this.backgroundAsset,
    required this.iconAsset,
    required this.label,
    required this.labelColor,
    required this.lineAsset,
    required this.value,
    this.highlighted = false,
    this.onTap,
    this.iconScale = 1.0,
  });

  final double width;
  final double height;
  final String backgroundAsset;
  final String iconAsset;
  final String label;
  final Color labelColor;
  final String lineAsset;
  final String value;
  final bool highlighted;
  final VoidCallback? onTap;
  final double iconScale;

  @override
  Widget build(BuildContext context) {
    final iconSize = (height * 0.26).clamp(24.0, 46.0);
    final titleSize = (height * 0.088).clamp(10.0, 15.0);
    final lineHeight = (height * 0.05).clamp(5.0, 10.0);
    final numberSize = (height * 0.27).clamp(12.0, 40.0);
    final backgroundWidth = width * 0.9;
    final backgroundHeight = (height - 20).clamp(0.0, double.infinity);
    return SizedBox(
      width: width,
      height: height,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: SizedBox(
                width: backgroundWidth,
                height: backgroundHeight,
                child: Image.asset(backgroundAsset, fit: BoxFit.fill, filterQuality: FilterQuality.medium, cacheWidth: 200),
              ),
            ),
            if (highlighted)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0x33F4D38C),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 26, 12, 18),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: iconSize,
                    child: Transform.scale(
                      scale: iconScale,
                      child: Image.asset(iconAsset, fit: BoxFit.contain, filterQuality: FilterQuality.high, cacheWidth: 150),
                    ),
                  ),
                  const SizedBox(height: 3),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: labelColor,
                      fontWeight: FontWeight.w900,
                      fontFamily: 'Special Elite',
                      fontSize: titleSize,
                      letterSpacing: 0.3,
                      shadows: const [
                        Shadow(color: Color(0x99000000), blurRadius: 3, offset: Offset(0, 1)),
                      ],
                    ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Align(
                    alignment: Alignment.center,
                    child: FractionallySizedBox(
                      widthFactor: 0.92,
                      child: SizedBox(
                        height: lineHeight,
                        child: Image.asset(lineAsset, fit: BoxFit.fill, filterQuality: FilterQuality.medium, cacheWidth: 300),
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.center,
                        child: Text(
                          value,
                          maxLines: 1,
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: const Color(0xFFFFF2D7),
                            fontWeight: FontWeight.w900,
                            fontFamily: 'Special Elite',
                            fontSize: numberSize,
                            shadows: const [
                              Shadow(color: Color(0x99000000), blurRadius: 3, offset: Offset(0, 1)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.destination, required this.onSelect, required this.onAddBeer});

  final _HomeDestination destination;
  final ValueChanged<_HomeDestination> onSelect;
  final VoidCallback onAddBeer;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(1, 0, 1, 1),
        child: SizedBox(
          height: 88,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Image.asset('assets/bottom-section-background-v1.png', fit: BoxFit.fill, filterQuality: FilterQuality.medium, cacheWidth: 1000),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: _BottomBarButton(
                      label: 'Shelf',
                      assetIcon: 'assets/main-page-icon-v2.png',
                      selected: destination == _HomeDestination.shelf,
                      onTap: () => onSelect(_HomeDestination.shelf),
                    ),
                  ),
                  Expanded(
                    child: _BottomBarButton(
                      label: 'Favorites',
                      assetIcon: 'assets/purple-heart-icon-v1.png',
                      selected: destination == _HomeDestination.favorites,
                      onTap: () => onSelect(_HomeDestination.favorites),
                    ),
                  ),
                  Expanded(child: const SizedBox.shrink()),
                  Expanded(
                    child: _BottomBarButton(
                      label: 'Search',
                      assetIcon: 'assets/search-beer-icon-v2.png',
                      selected: destination == _HomeDestination.search,
                      onTap: () => onSelect(_HomeDestination.search),
                    ),
                  ),
                  Expanded(
                    child: _BottomBarButton(
                      label: 'Stats',
                      assetIcon: 'assets/stats-button-icon-v1.png',
                      selected: destination == _HomeDestination.stats,
                      onTap: () => onSelect(_HomeDestination.stats),
                    ),
                  ),
                ],
              ),
              Positioned(
                left: 0,
                right: 0,
                top: -2,
                child: Center(
                  child: InkWell(
                    onTap: onAddBeer,
                    borderRadius: BorderRadius.circular(999),
                    child: SizedBox(
                      width: 92,
                      height: 92,
                      child: Image.asset('assets/add-beer-button-v2.png', fit: BoxFit.contain, filterQuality: FilterQuality.high, cacheWidth: 300),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomBarButton extends StatelessWidget {
  const _BottomBarButton({required this.label, required this.assetIcon, required this.selected, required this.onTap});

  final String label;
  final String assetIcon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Center(
          child: SizedBox(
            width: 36,
            height: 36,
            child: Opacity(
              opacity: selected ? 1 : 0.76,
              child: Image.asset(assetIcon, fit: BoxFit.contain, filterQuality: FilterQuality.high, cacheWidth: 120),
            ),
          ),
        ),
      ),
    );
  }
}

class _SimpleEmptyState extends StatelessWidget {
  const _SimpleEmptyState({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(subtitle, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class _FilterTag extends StatelessWidget {
  const _FilterTag({required this.label, required this.onDeleted});

  final String label;
  final VoidCallback onDeleted;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF271A12),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0xFF81603A)),
        ),
        child: Padding(
          padding: const EdgeInsets.only(left: 12, top: 4, bottom: 4, right: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: const Color(0xFFF0D8AF), fontWeight: FontWeight.w700)),
              const SizedBox(width: 8),
              InkWell(
                onTap: onDeleted,
                borderRadius: BorderRadius.circular(999),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.close_rounded, size: 16, color: Color(0xFFD1A14A)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DesktopShelfSummary extends StatelessWidget {
  const _DesktopShelfSummary({
    required this.beers,
    required this.filteredCount,
    required this.searchQuery,
    required this.selectedTypes,
    required this.onOpenStats,
  });

  final List<BeerEntry> beers;
  final int filteredCount;
  final String searchQuery;
  final Set<BeerType> selectedTypes;
  final Future<void> Function() onOpenStats;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final favorites = beers.where((beer) => beer.favorite).length;
    final mostDrunk = [...beers]..sort((a, b) => b.timesDrunk.compareTo(a.timesDrunk));
    final topRated = [...beers]..sort((a, b) => b.overallRating.compareTo(a.overallRating));
    DateTime? latestDrink;
    for (final drink in beers.expand((beer) => beer.drinkHistory)) {
      if (latestDrink == null || drink.isAfter(latestDrink)) {
        latestDrink = drink;
      }
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.56),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Shelf summary', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            Text(
              'The right pane stays on stats until you select a beer from the shelf.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _DesktopMetricPill(label: 'Tracked', value: beers.length.toString()),
                _DesktopMetricPill(label: 'Showing', value: filteredCount.toString()),
                _DesktopMetricPill(label: 'Favorites', value: favorites.toString()),
              ],
            ),
            const SizedBox(height: 18),
            _DesktopPanelCard(
              title: 'Now pouring',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _DesktopSummaryRow(label: 'Top rated', value: topRated.isEmpty ? 'None yet' : '${topRated.first.title} (${topRated.first.overallRating}/10)'),
                  _DesktopSummaryRow(label: 'Most drunk', value: mostDrunk.isEmpty ? 'None yet' : '${mostDrunk.first.title} (${mostDrunk.first.timesDrunk})'),
                  _DesktopSummaryRow(label: 'Last drink', value: formatDateTime(context, latestDrink)),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _DesktopPanelCard(
              title: 'Current filters',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (searchQuery.isNotEmpty) _DeskChip(label: 'Search: $searchQuery'),
                  if (selectedTypes.isEmpty && searchQuery.isEmpty) const _DeskChip(label: 'No filters'),
                  for (final type in selectedTypes) _DeskChip(label: type.label),
                ],
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.tonalIcon(
              onPressed: onOpenStats,
              icon: const Icon(Icons.insights_rounded),
              label: const Text('Open full stats page'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DesktopBeerPane extends StatelessWidget {
  const _DesktopBeerPane({
    required this.beer,
    required this.onClear,
    required this.onOpenDetails,
    required this.onDrink,
    required this.onEdit,
  });

  final BeerEntry beer;
  final VoidCallback onClear;
  final Future<void> Function() onOpenDetails;
  final Future<void> Function() onDrink;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final imageFile = beer.imagePath.isEmpty ? null : File(beer.imagePath);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.56),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(beer.title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
                ),
                IconButton(
                  tooltip: 'Back to summary',
                  onPressed: onClear,
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _DeskChip(label: beer.type.label),
                _DeskChip(label: 'Overall ${beer.overallRating}/10'),
                if (beer.favorite) const _DeskChip(label: 'Favorite'),
                _DeskChip(label: '${beer.timesDrunk} drinks'),
              ],
            ),
            const SizedBox(height: 18),
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: AspectRatio(
                aspectRatio: 1.45,
                child: imageFile == null
                    ? DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [scheme.primaryContainer, scheme.secondaryContainer]),
                        ),
                        child: const Center(child: Icon(Icons.sports_bar_rounded, size: 84)),
                      )
                    : Image.file(imageFile, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(height: 18),
            _DesktopPanelCard(
              title: 'Tasting board',
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _DesktopMetricPill(label: 'Sweet', value: beer.sweetnessRating.toString()),
                  _DesktopMetricPill(label: 'Bitter', value: beer.bitternessRating.toString()),
                  _DesktopMetricPill(label: 'Body', value: beer.bodyRating.toString()),
                  _DesktopMetricPill(label: 'Acid', value: beer.acidityRating.toString()),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _DesktopPanelCard(
              title: 'Cellar notes',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _DesktopSummaryRow(label: 'Brewery', value: fallbackText(beer.brewery)),
                  _DesktopSummaryRow(label: 'Style', value: fallbackText(beer.style)),
                  _DesktopSummaryRow(label: 'Purchase', value: fallbackText(beer.purchaseLocation)),
                  _DesktopSummaryRow(label: 'Notes', value: fallbackText(beer.notes)),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_rounded),
                  label: const Text('Edit'),
                ),
                FilledButton.tonalIcon(
                  onPressed: onDrink,
                  icon: const Icon(Icons.local_drink_rounded),
                  label: const Text('Drink again'),
                ),
                OutlinedButton.icon(
                  onPressed: onOpenDetails,
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: const Text('Open full page'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DesktopPanelCard extends StatelessWidget {
  const _DesktopPanelCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.36),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _DesktopMetricPill extends StatelessWidget {
  const _DesktopMetricPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 2),
          Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class _DesktopSummaryRow extends StatelessWidget {
  const _DesktopSummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 88,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(value, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
        ],
      ),
    );
  }
}

class _DeskChip extends StatelessWidget {
  const _DeskChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.tertiary.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(label),
    );
  }
}

class _HomeControlsResult {
  const _HomeControlsResult({required this.sortMode, required this.selectedTypes});

  final BeerSortMode sortMode;
  final Set<BeerType> selectedTypes;
}

class _HomeControlsSheet extends StatefulWidget {
  const _HomeControlsSheet({required this.initialSortMode, required this.initialSelectedTypes});

  final BeerSortMode initialSortMode;
  final Set<BeerType> initialSelectedTypes;

  @override
  State<_HomeControlsSheet> createState() => _HomeControlsSheetState();
}

class _HomeControlsSheetState extends State<_HomeControlsSheet> {
  late BeerSortMode _sortMode;
  late Set<BeerType> _selectedTypes;

  @override
  void initState() {
    super.initState();
    _sortMode = widget.initialSortMode;
    _selectedTypes = {...widget.initialSelectedTypes};
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final allTypes = BeerType.values.where((type) => type != BeerType.all).toList();

    return SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Filter beers', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Text('Choose how the list looks and which beers show up.', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
              const SizedBox(height: 18),
              Text('Sort', style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _ModeChip<BeerSortMode>(
                    label: BeerSortMode.title.label,
                    value: BeerSortMode.title,
                    groupValue: _sortMode,
                    onSelected: (value) => setState(() => _sortMode = value),
                  ),
                  _ModeChip<BeerSortMode>(
                    label: BeerSortMode.best.label,
                    value: BeerSortMode.best,
                    groupValue: _sortMode,
                    onSelected: (value) => setState(() => _sortMode = value),
                  ),
                  _ModeChip<BeerSortMode>(
                    label: BeerSortMode.oldest.label,
                    value: BeerSortMode.oldest,
                    groupValue: _sortMode,
                    onSelected: (value) => setState(() => _sortMode = value),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Types', style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800)),
                  TextButton(
                    onPressed: () => setState(() => _selectedTypes = <BeerType>{}),
                    child: const Text('Any'),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _selectedTypes = {...allTypes}),
                    child: const Text('All'),
                  ),
                  TextButton(
                    onPressed: _selectedTypes.isEmpty ? null : () => setState(() => _selectedTypes.clear()),
                    child: const Text('Clear'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final type in allTypes)
                    FilterChip(
                      label: Text(type.label),
                      selected: _selectedTypes.contains(type),
                      onSelected: (value) => setState(() {
                        if (value) {
                          _selectedTypes.add(type);
                        } else {
                          _selectedTypes.remove(type);
                        }
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(
                  _HomeControlsResult(sortMode: _sortMode, selectedTypes: _selectedTypes),
                ),
                child: const Text('Apply'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeChip<T> extends StatelessWidget {
  const _ModeChip({required this.label, required this.value, required this.groupValue, required this.onSelected});

  final String label;
  final T value;
  final T groupValue;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final selected = value == groupValue;
    final scheme = Theme.of(context).colorScheme;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(value),
      selectedColor: scheme.tertiary.withValues(alpha: 0.22),
      backgroundColor: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
      labelStyle: TextStyle(color: selected ? scheme.onSurface : scheme.onSurfaceVariant),
      side: BorderSide(color: selected ? scheme.tertiary : scheme.outlineVariant),
    );
  }
}

class _FilteredEmptyState extends StatelessWidget {
  const _FilteredEmptyState({required this.onClear, required this.query, required this.selectedTypes});

  final VoidCallback onClear;
  final String query;
  final Set<BeerType> selectedTypes;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.search_off_rounded, size: 72),
          const SizedBox(height: 16),
          Text('No beers match your filters', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(
            query.isEmpty && selectedTypes.isEmpty
                ? 'Try adjusting the list view.'
                : 'Clear search or type filters to show more beers.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 18),
          FilledButton.icon(onPressed: onClear, icon: const Icon(Icons.clear_rounded), label: const Text('Clear filters')),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [Theme.of(context).colorScheme.primaryContainer, Theme.of(context).colorScheme.secondaryContainer]),
            ),
            child: const Center(child: PintDexMark(size: 58)),
          ),
          const SizedBox(height: 18),
          Text('Your shelf is empty', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text('Add a bottle, snap the label, and start rating.', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 18),
          FilledButton.icon(onPressed: onAdd, icon: const Icon(Icons.add_photo_alternate_rounded), label: const Text('Add first beer')),
        ],
      ),
    );
  }
}

class PintDexMark extends StatelessWidget {
  const PintDexMark({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Image.asset(
        'assets/beer-icon.png',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        cacheWidth: 150,
      ),
    );
  }
}
