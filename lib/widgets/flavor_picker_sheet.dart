import 'dart:math' as math;

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:flutter/material.dart';

const int _maxFlavors = 3;
const String _typewriter = 'Special Elite';
const Color _cream = Color(0xFFEBE3CF);
const Color _ink = Color(0xFF24150A);
const Color _picked = Color(0xFFFFC46B);

/// Picks a beer's flavors off pantry shelves. The picks sit in a tasting paddle
/// that stays on top. Pops the new list, or null when cancelled.
class FlavorPickerSheet extends StatefulWidget {
  const FlavorPickerSheet({super.key, required this.initial});

  final List<String> initial;

  @override
  State<FlavorPickerSheet> createState() => _FlavorPickerSheetState();
}

class _FlavorPickerSheetState extends State<FlavorPickerSheet> {
  late final List<String> _picks = [...widget.initial.take(_maxFlavors)];
  late final List<GlobalKey> _groupKeys = [for (final _ in flavorGroups) GlobalKey()];

  /// Set when a fourth flavor was tapped, until one is taken out.
  bool _showFull = false;

  void _toggle(String flavor) => setState(() {
        _showFull = false;
        if (_picks.remove(flavor)) return;
        if (_picks.length < _maxFlavors) {
          _picks.add(flavor);
        } else {
          _showFull = true;
        }
      });

  void _jumpTo(int group) {
    final still = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    Scrollable.ensureVisible(
      _groupKeys[group].currentContext!,
      duration: still ? Duration.zero : const Duration(milliseconds: 350),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            color: Color(0xFF140B07),
            image: DecorationImage(
              image: AssetImage('assets/flavor-picker/wall.jpg'),
              fit: BoxFit.fitHeight,
              repeat: ImageRepeat.repeatX,
              colorFilter: ColorFilter.mode(Color(0xC40A0605), BlendMode.srcOver),
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: LayoutBuilder(
              builder: (context, constraints) => Column(
                children: [
                  _buildHeader(context),
                  _Paddle(
                    picks: _picks,
                    // Smaller in a short window, so the shelves keep some room.
                    height: (constraints.maxHeight * 0.13).clamp(56.0, 110.0),
                    onRemove: _toggle,
                  ),
                  _buildTabs(),
                  Expanded(
                    child: Stack(
                      children: [
                        Positioned.fill(child: _buildShelves()),
                        Positioned(left: 0, right: 0, bottom: 0, child: _DoneBar(onDone: () => Navigator.of(context).pop(_picks))),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 8, 0),
        child: Row(
          children: [
            const Text('Flavors', maxLines: 1, style: TextStyle(fontFamily: _typewriter, fontSize: 24, color: _cream)),
            const SizedBox(width: 14),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _showFull ? 'Paddle is full. Tap a pick to take it out.' : '',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: _typewriter, fontSize: 12, color: _picked),
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(
                foregroundColor: _cream,
                textStyle: const TextStyle(fontFamily: _typewriter, fontSize: 14),
              ),
              child: const Text('Cancel'),
            ),
          ],
        ),
      );

  Widget _buildTabs() => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
          child: Row(
            children: [
              for (final (index, group) in flavorGroups.indexed)
                Semantics(
                  button: true,
                  label: 'Go to ${group.label}',
                  excludeSemantics: true,
                  onTap: () => _jumpTo(index),
                  child: InkWell(
                    key: ValueKey('tab-${group.label}'),
                    onTap: () => _jumpTo(index),
                    // Easier to hit than the paper is tall.
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
                      child: _Tab(group.label),
                    ),
                  ),
                ),
            ],
          ),
        );

  Widget _buildShelves() => LayoutBuilder(
        builder: (context, constraints) {
          final perShelf = (constraints.maxWidth / 88).floor().clamp(2, 6);
          return SingleChildScrollView(
            // Clear of the Done plate.
            padding: const EdgeInsets.only(bottom: 70),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, group) in flavorGroups.indexed) ...[
                  _GroupTag(key: _groupKeys[index], label: group.label),
                  for (var start = 0; start < group.flavors.length; start += perShelf)
                    _Shelf(
                      flavors: group.flavors.sublist(start, math.min(start + perShelf, group.flavors.length)),
                      places: perShelf,
                      picks: _picks,
                      shifted: (start ~/ perShelf).isOdd,
                      onTap: _toggle,
                    ),
                ],
              ],
            ),
          );
        },
      );
}

/// The tasting paddle with one hole per pick. Tapping a pick takes it out.
class _Paddle extends StatelessWidget {
  const _Paddle({required this.picks, required this.height, required this.onRemove});

  final List<String> picks;
  final double height;
  final ValueChanged<String> onRemove;

  // Measured on paddle.png.
  static const _artSize = Size(833, 240);
  /// The inside of each bowl, within its pale rim.
  static const _bowls = [Rect.fromLTRB(165, 45, 302, 161), Rect.fromLTRB(369, 28, 528, 163), Rect.fromLTRB(592, 28, 752, 166)];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: FittedBox(
        child: SizedBox.fromSize(
          size: _artSize,
          child: Stack(
            children: [
              const Positioned.fill(child: Image(image: AssetImage('assets/flavor-picker/paddle.png'), fit: BoxFit.fill)),
              for (final (index, flavor) in picks.indexed)
                Positioned.fromRect(
                  rect: _bowls[index],
                  child: Semantics(
                    button: true,
                    label: 'Remove ${flavorProfileLabel(flavor)}',
                    child: GestureDetector(
                      key: ValueKey('paddle-$flavor'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onRemove(flavor),
                      child: DecoratedBox(
                        // The shade the pick throws on the bottom of the bowl.
                        decoration: const BoxDecoration(
                          gradient: RadialGradient(
                            center: Alignment(0, 0.2),
                            radius: 0.56,
                            colors: [Color(0xD9000000), Color(0x99000000), Color(0x00000000)],
                            stops: [0, 0.65, 1],
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 11, 16, 9),
                          child: _FlavorIcon(flavor),
                        ),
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

/// A strip of tag paper as long as its word: the middle repeats, so the paper
/// and its torn edge never stretch.
class _Tab extends StatelessWidget {
  const _Tab(this.label);

  final String label;

  static const _end = Image(image: AssetImage('assets/flavor-picker/tab-end.png'), width: _endWidth, height: 32, fit: BoxFit.fill);
  static const _endWidth = 34 / 3;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 32,
      child: Stack(
        children: [
          // Reaches a little under both ends, so no gap shows at the joins.
          const Positioned.fill(
            left: _endWidth - 3,
            right: _endWidth - 3,
            child: DecoratedBox(
              decoration: BoxDecoration(
                image: DecorationImage(
                  image: AssetImage('assets/flavor-picker/tab-middle.png'),
                  fit: BoxFit.none,
                  scale: 3,
                  alignment: Alignment.centerLeft,
                  repeat: ImageRepeat.repeatX,
                ),
              ),
            ),
          ),
          Positioned(left: 0, child: Transform.flip(flipX: true, child: _end)),
          const Positioned(right: 0, child: _end),
          Padding(
            padding: const EdgeInsets.fromLTRB(_endWidth, 3, _endWidth, 0),
            child: Center(
              widthFactor: 1,
              child: Text(label, maxLines: 1, style: const TextStyle(fontFamily: _typewriter, fontSize: 14, color: _ink)),
            ),
          ),
        ],
      ),
    );
  }
}

/// A paper tag naming the shelves below it.
class _GroupTag extends StatelessWidget {
  const _GroupTag({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 9, 4, 3),
      child: Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          height: 36,
          child: AspectRatio(
            aspectRatio: 519 / 144,
            child: Stack(
              children: [
                const Positioned.fill(child: Image(image: AssetImage('assets/flavor-picker/tag.png'), fit: BoxFit.fill)),
                Positioned.fill(
                  left: 28,
                  right: 8,
                  top: 3,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Semantics(header: true, child: Text(label, style: const TextStyle(fontFamily: _typewriter, fontSize: 14, color: _ink))),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Shelf extends StatelessWidget {
  const _Shelf({required this.flavors, required this.places, required this.picks, required this.shifted, required this.onTap});

  final List<String> flavors;
  final int places;
  final bool shifted;
  final List<String> picks;
  final ValueChanged<String> onTap;

  static const _iconHeight = 74.0;
  static const _boardHeight = 34.0;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 117,
      child: Stack(
        clipBehavior: Clip.none, // a lid is a little taller than its shelf
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: _iconHeight - 5,
            height: _boardHeight,
            child: DecoratedBox(
              decoration: BoxDecoration(
                // Two boards end to end; every other shelf starts at another spot.
                image: DecorationImage(
                  image: const AssetImage('assets/flavor-picker/shelf.png'),
                  fit: BoxFit.none, // the default would shrink it to the shelf's width
                  scale: 2,
                  alignment: shifted ? Alignment.centerRight : Alignment.centerLeft,
                  repeat: ImageRepeat.repeatX,
                ),
              ),
            ),
          ),
          // The shade the board throws on the wall.
          const Positioned(
            left: 0,
            right: 0,
            top: _iconHeight - 5 + _boardHeight,
            height: 14,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xD9000000), Color(0x00000000)]),
              ),
            ),
          ),
          Positioned.fill(
            left: 10,
            right: 10,
            child: Row(
              children: [
                for (var place = 0; place < places; place++)
                  Expanded(child: place < flavors.length ? _buildFlavor(flavors[place]) : const SizedBox.shrink()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFlavor(String flavor) {
    final picked = picks.contains(flavor);
    final label = flavorProfileLabel(flavor);
    return Semantics(
      button: true,
      selected: picked,
      label: label,
      excludeSemantics: true,
      onTap: () => onTap(flavor),
      child: InkWell(
        key: ValueKey('flavor-$flavor'),
        onTap: () => onTap(flavor),
        borderRadius: BorderRadius.circular(12),
        child: Column(
          children: [
            SizedBox(
              height: _iconHeight,
              child: picked
                  ? OverflowBox(
                      maxHeight: 84,
                      child: Container(
                        width: 82,
                        height: 82,
                        padding: const EdgeInsets.all(14),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          image: DecorationImage(image: AssetImage('assets/flavor-picker/lid.png'), fit: BoxFit.cover),
                          boxShadow: [BoxShadow(color: Color(0xAAFFB84D), blurRadius: 16)],
                        ),
                        child: _FlavorIcon(flavor),
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(8, 7, 8, 0),
                      child: _FlavorIcon(flavor, alignment: Alignment.bottomCenter),
                    ),
            ),
            const SizedBox(height: 5),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, maxLines: 1, style: TextStyle(fontFamily: _typewriter, fontSize: 14, color: picked ? _picked : _cream)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FlavorIcon extends StatelessWidget {
  const _FlavorIcon(this.flavor, {this.alignment = Alignment.center});

  final String flavor;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/flavor-profiles/$flavor.png',
        fit: BoxFit.contain,
        alignment: alignment,
        filterQuality: FilterQuality.medium,
        cacheWidth: 250,
      );
}

/// A small dark plate over the end of the shelves.
class _DoneBar extends StatelessWidget {
  const _DoneBar({required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        const Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x000A0605), Color(0xFF0A0605)],
                  stops: [0, 0.7],
                ),
              ),
            ),
          ),
        ),
        Semantics(
          button: true,
          child: InkWell(
            key: const ValueKey('flavors-done'),
            onTap: onDone,
            // The touch area reaches past the plate.
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Container(
                width: 110,
                height: 36,
                padding: const EdgeInsets.only(top: 3),
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  image: DecorationImage(image: AssetImage('assets/flavor-picker/done.png'), fit: BoxFit.fill),
                ),
                child: const Text('Done', maxLines: 1, style: TextStyle(fontFamily: _typewriter, fontSize: 17, color: _cream)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
