import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/widgets/beer_label_card.dart';
import 'package:flutter/material.dart';

// A swipe down this far, or flung this fast, puts the card back.
const _putDownDistance = 120.0;
const _putDownVelocity = 700.0;
const _pickUpDuration = Duration(milliseconds: 320);

/// Picks a shelf card up: it flies out of its slot (the [heroTag] Hero) into a
/// big, readable copy over the dimmed shelf. Tap the card to flip it; tap
/// outside, swipe it down or go back to put it down again.
Future<void> showPickedUpCard(
  BuildContext context, {
  required BeerRepository repository,
  required String beerId,
  required Object heroTag,
  required Future<void> Function() onDrink,
  required VoidCallback onEdit,
  required VoidCallback onToggleFavorite,
}) {
  final disableAnimations = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
  final duration = disableAnimations ? Duration.zero : _pickUpDuration;
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      transitionDuration: duration,
      reverseTransitionDuration: duration,
      pageBuilder: (context, animation, secondaryAnimation) => PickedUpCardPage(
        animation: animation,
        repository: repository,
        beerId: beerId,
        heroTag: heroTag,
        blur: !disableAnimations,
        onDrink: onDrink,
        onEdit: onEdit,
        onToggleFavorite: onToggleFavorite,
      ),
    ),
  );
}

class PickedUpCardPage extends StatefulWidget {
  const PickedUpCardPage({
    super.key,
    required this.animation,
    required this.repository,
    required this.beerId,
    required this.heroTag,
    required this.blur,
    required this.onDrink,
    required this.onEdit,
    required this.onToggleFavorite,
  });

  final Animation<double> animation;
  final BeerRepository repository;
  final String beerId;
  final Object heroTag;
  final bool blur;
  final Future<void> Function() onDrink;
  final VoidCallback onEdit;
  final VoidCallback onToggleFavorite;

  @override
  State<PickedUpCardPage> createState() => _PickedUpCardPageState();
}

class _PickedUpCardPageState extends State<PickedUpCardPage> with SingleTickerProviderStateMixin {
  late final AnimationController _settle;
  BeerEntry? _beer;
  double _drag = 0;
  double _settleFrom = 0;
  bool _puttingDown = false;

  @override
  void initState() {
    super.initState();
    _beer = _findBeer();
    _settle = AnimationController(vsync: this, duration: const Duration(milliseconds: 220))
      ..addListener(() => setState(() => _drag = _settleFrom * (1 - Curves.easeOutCubic.transform(_settle.value))));
  }

  @override
  void dispose() {
    _settle.dispose();
    super.dispose();
  }

  BeerEntry? _findBeer() {
    for (final beer in widget.repository.entries) {
      if (beer.id == widget.beerId) {
        return beer;
      }
    }
    return null;
  }

  void _putDown() {
    // Already on its way down (e.g. the back gesture): popping again would
    // close the page underneath instead.
    if (_puttingDown || !mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) {
      return;
    }
    _puttingDown = true;
    Navigator.of(context).pop();
  }

  // Put the card down first, so the editor (which can delete the beer) does
  // not open on top of the picked-up card.
  void _edit() {
    _putDown();
    widget.onEdit();
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (_puttingDown) {
      return;
    }
    _settle.stop();
    setState(() => _drag = math.max(0, _drag + details.delta.dy));
  }

  void _onDragEnd(DragEndDetails details) {
    if (_puttingDown) {
      return;
    }
    if (_drag > _putDownDistance || (details.primaryVelocity ?? 0) > _putDownVelocity) {
      _putDown();
      return;
    }
    _settleFrom = _drag;
    _settle.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _putDown,
          child: AnimatedBuilder(
            animation: widget.animation,
            builder: (context, _) {
              // Dragging the card down already lets the shelf show through.
              final t = widget.animation.value * (1 - 0.6 * (_drag / (_putDownDistance * 3)).clamp(0.0, 1.0));
              final shade = ColoredBox(color: Colors.black.withValues(alpha: 0.6 * t));
              if (!widget.blur) {
                return shade;
              }
              return BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 6 * t, sigmaY: 6 * t),
                child: shade,
              );
            },
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: AspectRatio(
                aspectRatio: 420 / 700,
                child: Transform.translate(
                  offset: Offset(0, _drag),
                  child: GestureDetector(
                    onVerticalDragUpdate: _onDragUpdate,
                    onVerticalDragEnd: _onDragEnd,
                    child: FadeTransition(
                      // Only seen without a shelf slot to fly back to (the
                      // beer is gone); otherwise the Hero flight covers it.
                      opacity: widget.animation,
                      child: Hero(
                        tag: widget.heroTag,
                        flightShuttleBuilder: _shelfCardShuttle,
                        child: ListenableBuilder(
                          listenable: widget.repository,
                          builder: (context, _) {
                            final beer = _findBeer();
                            if (beer == null) {
                              WidgetsBinding.instance.addPostFrameCallback((_) => _putDown());
                            } else {
                              _beer = beer;
                            }
                            final shown = _beer;
                            if (shown == null) {
                              return const SizedBox.shrink();
                            }
                            return BeerLabelCard(
                              beer: shown,
                              frontOnly: false,
                              onDrink: widget.onDrink,
                              onEdit: _edit,
                              onToggleFavorite: widget.onToggleFavorite,
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// Flies the shelf's own card both ways, so the card in the air always shows
// its front, even when it is put down flipped.
Widget _shelfCardShuttle(
  BuildContext flightContext,
  Animation<double> animation,
  HeroFlightDirection direction,
  BuildContext fromHeroContext,
  BuildContext toHeroContext,
) {
  final shelfHero = (direction == HeroFlightDirection.push ? fromHeroContext : toHeroContext).widget as Hero;
  return IgnorePointer(child: shelfHero.child);
}
