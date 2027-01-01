import 'dart:io';
import 'dart:math' as math;

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/shelf_stats.dart';
import 'package:beer_tracker/utils/formatting.dart';
import 'package:beer_tracker/utils/haptics.dart';
import 'package:beer_tracker/utils/card_flip.dart';
import 'package:beer_tracker/widgets/beer_card_colors.dart';
import 'package:beer_tracker/widgets/framed_photo.dart';
import 'package:beer_tracker/widgets/grunge/grunge_widgets.dart';
import 'package:flutter/material.dart';

// The card is laid out at this design size and scaled uniformly to fit, so
// text, art and spacing keep their proportions on any shelf width.
const _designWidth = 420.0;
const _designHeight = 700.0;
const _cardAspectRatio = _designWidth / _designHeight;

class _LabelLayout {
  static const banner = _CardRect(left: -8, top: 10, width: 435, height: 108);
  static const bannerAngle = -0.05;

  static const photoFrame = _CardRect(left: 20, top: 124, width: photoFrameWidth, height: photoFrameHeight);
  static const photoAngle = 0.0;
  static const photoInset = _CardInsets(left: photoFrameInset, top: photoFrameInset, right: photoFrameInset, bottom: photoFrameInset);
  static const statsColumn = _CardRect(left: 198, top: 124, width: 168, height: 304);
  static const statRowGap = 1.0;
  static const flavorRow = _CardRect(left: 34, top: 436, width: 334, height: 100);
  static const flavorSlotOne = _CardRect(left: 0, top: 10, width: 104, height: 90);
  static const flavorSlotTwo = _CardRect(left: 124, top: 20, width: 104, height: 90);
  static const flavorSlotThree = _CardRect(left: 240, top: 0, width: 104, height: 90);

  static const backHeaderBanner = _CardRect(left: 30, top: 12, width: 360, height: 80);
  static const backScoreArea = _CardRect(left: 30, top: 90, width: 350, height: 154);
  static const backPurchasePanel = _CardRect(left: 20, top: 240, width: 190, height: 192);
  static const backPurchaseBanner = _CardRect(left: 35, top: 241, width: 160, height: 45);
  static const backNotesPanel = _CardRect(left: 200, top: 240, width: 195, height: 192);
  static const backNotesBanner = _CardRect(left: 230, top: 242, width: 138, height: 40);
  static const backHistoryBackground = _CardRect(left: 25, top: 435, width: 370, height: 190);
  static const backHistoryPanel = _CardRect(left: 60, top: 480, width: 300, height: 150);
  static const backHistoryTitle = _CardRect(left: 82, top: 448, width: 258, height: 28);
  static _CardRect get backCenterHop => _CardRect(left: 180, top: 615, width: 62, height: 62);
  // Speed-line streaks either side of the hop badge, in 3-lines-v1.png's 2.67:1 ratio.
  static _CardRect get backCenterLinesLeft => _CardRect(left: 142, top: 639.25, width: 36, height: 13.5);
  static _CardRect get backCenterLinesRight => _CardRect(left: 244, top: 639.25, width: 36, height: 13.5);
  static _CardRect get backDrinkLineTop => _CardRect(left: -16, top: -10, width: 195, height: 5);
  static _CardRect get backDrinkLineBottom => _CardRect(left: -16, top: 30, width: 205, height: 5);
  static _CardRect get backEditLineTop => _CardRect(left: -65, top: -10, width: 195, height: 5);
  static _CardRect get backEditLineBottom => _CardRect(left: -70, top: 30, width: 205, height: 5);

  static const ratingStrip = _CardRect(left: 18, top: 520, width: 384, height: 120);
  static const drinkLineTop = _CardRect(left: -35, top: -10, width: 195, height: 5);
  static const drinkLineBottom = _CardRect(left: -35, top: 30, width: 205, height: 5);
  static const editLineTop = _CardRect(left: -85, top: -10, width: 200, height: 5);
  static const editLineBottom = _CardRect(left: -90, top: 30, width: 205, height: 5);
  static const centerHop = _CardRect(left: 155, top: 90, width: 74, height: 74);
  static const centerLinesLeft = _CardRect(left: 109, top: 118.5, width: 44, height: 16.5);
  static const centerLinesRight = _CardRect(left: 231, top: 118.5, width: 44, height: 16.5);
  // Clear of the mug printed on the left of the stub and the notch on its right
  // (relative to ratingStrip, like the other strip rects).
  static const drinkTicketText = _CardRect(left: 51, top: 42, width: 86, height: 56);
  // Clear of the star printed on the right half of the stub.
  static const ratingTicketText = _CardRect(left: 248, top: 45, width: 66, height: 54);
  static const drinkTicket = _CardRect(left: -8, top: 35, width: 162, height: 70);
  static const ratingTicket = _CardRect(left: 230, top: 35, width: 162, height: 70);

  static const beerTitle = _CardRect(left: 50, top: 50, width: 300, height: 50);
  static const beerTitleAngle = -0.05;
  static const favorite = _CardPoint(left: 30, top: 20);
  static const drinkButton = _CardRect(left: 22, top: 638, width: 120, height: 34);
  static const editButton = _CardRect(left: 285, top: 638, width: 120, height: 34);
  static const ticketTextAngle = -0.10;
  static const ratingTicketAngle = 0.15;
}

class _CardRect {
  const _CardRect({required this.left, required this.top, required this.width, required this.height});

  final double left;
  final double top;
  final double width;
  final double height;
}

class _CardInsets {
  const _CardInsets({required this.left, required this.top, required this.right, required this.bottom});

  final double left;
  final double top;
  final double right;
  final double bottom;
}

class _CardPoint {
  const _CardPoint({required this.left, required this.top});

  final double left;
  final double top;
}

/// The five scores on the back of the card.
enum BeerScore { sweet, bitter, body, acidity, overall }

/// Turns a [BeerLabelCard] into the form for its own beer: empty spots are
/// outlined, and tapping one calls back so the editor can ask for the value.
class BeerCardEdits {
  const BeerCardEdits({
    required this.photo,
    required this.onTitle,
    required this.onAbv,
    required this.onIbu,
    required this.onBrewery,
    required this.onStyle,
    required this.onFlavors,
    required this.onScore,
    required this.onPurchase,
    required this.onNotes,
    required this.onDrinks,
    required this.onSave,
    required this.onSideChanged,
    this.saving = false,
  });

  /// Drawn where the card has its framed photo.
  final Widget photo;
  final VoidCallback onTitle;
  final VoidCallback onAbv;
  final VoidCallback onIbu;
  final VoidCallback onBrewery;
  final VoidCallback onStyle;
  final VoidCallback onFlavors;
  final void Function(BeerScore score, int value) onScore;
  final VoidCallback onPurchase;
  final VoidCallback onNotes;
  final VoidCallback onDrinks;
  final VoidCallback onSave;
  final ValueChanged<bool> onSideChanged;
  final bool saving;
}

class BeerLabelCard extends StatefulWidget {
  const BeerLabelCard({
    super.key,
    required this.beer,
    this.onPickUp,
    this.onToggleFavorite,
    this.onEdit,
    this.onDrink,
    this.compact = false,
    this.turn,
    this.edits,
  });

  final BeerEntry beer;

  /// Set in the editor, where the card is filled in instead of flipped by a tap.
  final BeerCardEdits? edits;

  /// Replaces the flip on tap (the shelf picks the card up instead).
  final VoidCallback? onPickUp;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onEdit;
  final Future<void> Function()? onDrink;
  final bool compact;

  /// Set for a card hanging on a wall. It drops a shadow and reports how far
  /// it has turned, 0 (front) to 1 (back), so what holds it can turn along.
  final ValueNotifier<double>? turn;

  @override
  State<BeerLabelCard> createState() => _BeerLabelCardState();
}

class _BeerLabelCardState extends State<BeerLabelCard> with TickerProviderStateMixin {
  late final AnimationController _flipController;
  late final AnimationController _drinkFxController;

  BeerCardColors get _colors => BeerCardColors.of(context, widget.beer.type);

  bool get _showBack => _flipController.value >= 0.5;

  /// How far the card has turned; starts and stops gently.
  double get _turn => Curves.easeInOut.transform(_flipController.value);

  @override
  void initState() {
    super.initState();
    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    )..addListener(() => widget.turn?.value = _turn);
    _drinkFxController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void dispose() {
    _flipController.dispose();
    _drinkFxController.dispose();
    super.dispose();
  }

  void _toggleFlip() {
    widget.edits?.onSideChanged(!_showBack);
    final disableAnimations = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (disableAnimations) {
      _flipController.value = _showBack ? 0 : 1;
      return;
    }
    if (_showBack) {
      _flipController.reverse();
    } else {
      _flipController.forward();
    }
  }

  Future<void> _handleDrinkTap() async {
    if (widget.onDrink == null) {
      return;
    }
    lightHaptic(context);
    _drinkFxController.forward(from: 0);
    await widget.onDrink!();
  }

@override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '${widget.beer.title} beer label card',
      // The card is a picture with set places for its words, so they grow with
      // the card and not with the phone's text size.
      child: MediaQuery.withNoTextScaling(
        child: _CardColorsScope(
        colors: _colors,
        child: AspectRatio(
        aspectRatio: _cardAspectRatio,
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            width: _designWidth,
            height: _designHeight,
            child: Material(
              color: Colors.transparent,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final x = _scaleX(constraints.maxWidth);
                  final y = _scaleY(constraints.maxHeight);
                  return AnimatedBuilder(
                    animation: _flipController,
                    builder: (context, _) {
                      final turn = _turn;
                      final flipping = turn > 0 && turn < 1;
                      final flip = cardFlipTransform(turn);
                      return Stack(
                        fit: StackFit.expand,
                        clipBehavior: Clip.none,
                        children: [
                          // Always a child, so the front keeps its place and state.
                          flipping ? _BoardEdge(turn: turn) : const SizedBox.shrink(),
                          IgnorePointer(
                            ignoring: _showBack,
                            child: Opacity(
                              opacity: turn > 0.5 ? 0 : 1,
                              child: Transform(
                                alignment: Alignment.center,
                                transform: flip,
                                child: _buildFaceShell(
                                  context,
                                  x,
                                  y,
                                  frontFace: true,
                                  child: _buildFrontFace(context, x, y),
                                  overlay: _buildFrontButtons(x, y),
                                ),
                              ),
                            ),
                          ),
                          // The back is only built once the card turns: a shelf
                          // full of hidden backs (50 score mugs each) made
                          // scrolling slow.
                          if (_flipController.value > 0 || _flipController.isAnimating)
                            IgnorePointer(
                              ignoring: !_showBack,
                              child: Opacity(
                                opacity: turn <= 0.5 ? 0 : 1,
                                child: Transform(
                                  alignment: Alignment.center,
                                  transform: flip,
                                  child: _buildFaceShell(
                                    context,
                                    x,
                                    y,
                                    frontFace: false,
                                    child: _buildBackFace(context, x, y),
                                    overlay: _buildBackButtons(x, y),
                                  ),
                                ),
                              ),
                            ),
                          if (flipping) _FlipShade(turn: turn),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ),
      ),
      ),
      ),
    );
  }

  Widget _buildFaceShell(BuildContext context, _ScaleXFn x, _ScaleYFn y, {required bool frontFace, required Widget child, List<Widget>? overlay}) {
    final face = _buildFace(context, x, y, frontFace: frontFace, overlay: overlay, child: child);
    if (widget.turn == null) {
      return face;
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        boxShadow: const [BoxShadow(color: Color(0xAA000000), blurRadius: 22, offset: Offset(0, 11))],
      ),
      child: face,
    );
  }

  Widget _buildFace(BuildContext context, _ScaleXFn x, _ScaleYFn y, {required bool frontFace, required Widget child, List<Widget>? overlay}) {
    final body = Semantics(
      button: widget.edits == null,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        hoverColor: Colors.transparent,
        highlightColor: Colors.transparent,
        splashColor: Colors.transparent,
        focusColor: Colors.transparent,
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        onTap: widget.edits != null ? null : widget.onPickUp ?? _toggleFlip,
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            _BackgroundLayer(
              frontFace: frontFace,
              child: _DecorativeAssetLayer(frontFace ? 'assets/cards/shared/base-board-v12.png' : 'assets/cards/shared/base-board-v15.png', tint: _Tint.none),
            ),
            if (frontFace) ...[
              Positioned(
                left: x(_LabelLayout.banner.left),
                top: y(_LabelLayout.banner.top),
                width: x(_LabelLayout.banner.width),
                height: y(_LabelLayout.banner.height),
                child: Transform.rotate(
                  angle: _LabelLayout.bannerAngle,
                  child: const _DecorativeAssetLayer('assets/cards/sour/style-banner.png', tint: _Tint.banner),
                ),
              ),
              Positioned(
                left: x(_LabelLayout.photoFrame.left),
                top: y(_LabelLayout.photoFrame.top),
                width: x(_LabelLayout.photoFrame.width),
                height: y(_LabelLayout.photoFrame.height),
                child: Transform.rotate(
                  angle: _LabelLayout.photoAngle,
                  child: widget.edits?.photo ?? Stack(
                    fit: StackFit.expand,
                    children: [
                      Positioned(
                        left: x(_LabelLayout.photoInset.left),
                        top: y(_LabelLayout.photoInset.top),
                        right: x(_LabelLayout.photoInset.right),
                        bottom: y(_LabelLayout.photoInset.bottom),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: _PhotoContent(beer: widget.beer),
                        ),
                      ),
                      const IgnorePointer(child: _DecorativeAssetLayer(photoFrameAsset, cacheWidth: 400, tint: _Tint.none)),
                    ],
                  ),
                ),
              ),
            ],
            child,
          ],
        ),
      ),
    );
    if (overlay == null || overlay.isEmpty) {
      return body;
    }
    return Stack(
      clipBehavior: Clip.none,
      children: [body, ...overlay],
    );
  }

  Widget _buildFrontFace(BuildContext context, _ScaleXFn x, _ScaleYFn y) {
    final theme = Theme.of(context).textTheme;
    final pulse = 1 + (0.08 * math.sin(_drinkFxController.value * math.pi));
    final statValueStyle = theme.titleMedium?.copyWith(
      fontFamily: 'Special Elite',
      color: _colors.value,
      fontWeight: FontWeight.w700,
      height: 1.05,
      fontSize: 16,
    );
    final statLabelStyle = theme.labelMedium?.copyWith(
      fontFamily: 'Special Elite',
      color: _colors.label,
      fontWeight: FontWeight.w900,
      letterSpacing: 1.0,
      fontSize: 20,
    );

    final edits = widget.edits;
    final unnamed = edits != null && widget.beer.title.trim().isEmpty;

    return Stack(
      children: [
        if (edits == null) Positioned(
          left: x(_LabelLayout.favorite.left),
          top: y(_LabelLayout.favorite.top),
          child: InkWell(
            onTap: widget.onToggleFavorite,
            borderRadius: BorderRadius.circular(999),
             child: SizedBox(
               width: x(50),
               height: y(50),
               child: Center(
                 child: SizedBox(
                   width: x(38),
                   height: y(38),
                   child: Image.asset(
                     widget.beer.favorite ? 'assets/favorites-yes-v1.png' : 'assets/favorites-not-v1.png',
                     fit: BoxFit.contain,
                     filterQuality: FilterQuality.high,
                     cacheWidth: 150,
                   ),
                 ),
               ),
             ),
          ),
        ),
        Positioned(
          left: x(_LabelLayout.beerTitle.left),
           top: y(44),
           width: x(_LabelLayout.beerTitle.width),
           height: y(_LabelLayout.beerTitle.height),
          child: Transform.rotate(
            angle: _LabelLayout.beerTitleAngle,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.center,
              child: Text(
                unnamed ? 'NAME YOUR BEER' : widget.beer.title.toUpperCase(),
                maxLines: 1,
                textAlign: TextAlign.center,
                style: theme.titleMedium?.copyWith(
                  fontFamily: 'Special Elite',
                  color: unnamed ? _colors.title.withValues(alpha: 0.65) : _colors.title,
                  fontWeight: FontWeight.w900,
                  fontSize: 70,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: x(_LabelLayout.statsColumn.left),
          top: y(_LabelLayout.statsColumn.top),
          width: x(edits == null ? _LabelLayout.statsColumn.width : 194),
          height: y(_LabelLayout.statsColumn.height),
          child: edits == null
              ? _buildStatsColumn(context, x, y, statLabelStyle, statValueStyle)
              : _buildEditColumn(edits, statLabelStyle, statValueStyle),
        ),
        Positioned(
          left: x(_LabelLayout.flavorRow.left),
          top: y(_LabelLayout.flavorRow.top),
          width: x(_LabelLayout.flavorRow.width),
          height: y(_LabelLayout.flavorRow.height),
          child: _buildFlavorProfilesRow(context, x, y),
        ),
        Positioned(
          left: x(_LabelLayout.ratingStrip.left),
          right: x(420 - (_LabelLayout.ratingStrip.left + _LabelLayout.ratingStrip.width)),
          top: y(_LabelLayout.ratingStrip.top),
          height: y(_LabelLayout.ratingStrip.height),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: x(_LabelLayout.centerLinesLeft.left),
                top: y(_LabelLayout.centerLinesLeft.top),
                width: x(_LabelLayout.centerLinesLeft.width),
                height: y(_LabelLayout.centerLinesLeft.height),
                child: const _DecorativeAssetLayer('assets/3-lines-v1.png', cacheWidth: 200, fit: BoxFit.contain),
              ),
              Positioned(
                left: x(_LabelLayout.centerLinesRight.left),
                top: y(_LabelLayout.centerLinesRight.top),
                width: x(_LabelLayout.centerLinesRight.width),
                height: y(_LabelLayout.centerLinesRight.height),
                child: const _MirroredX(child: _DecorativeAssetLayer('assets/3-lines-v1.png', cacheWidth: 200, fit: BoxFit.contain)),
              ),
              Positioned(
                left: x(_LabelLayout.centerHop.left),
                top: y(_LabelLayout.centerHop.top),
                width: x(_LabelLayout.centerHop.width),
                height: y(_LabelLayout.centerHop.height),
                child: Transform.scale(scale: 0.82, child: const _DecorativeAssetLayer('assets/hops-icon-v2.png', cacheWidth: 200)),
              ),
              Positioned(
                left: x(_LabelLayout.drinkTicket.left),
                top: y(_LabelLayout.drinkTicket.top),
                width: x(_LabelLayout.drinkTicket.width),
                height: y(_LabelLayout.drinkTicket.height),
                child: Transform.scale(
                  scale: pulse,
                  child: const _DecorativeAssetLayer('assets/ticket-stub-beer-v1.png', cacheWidth: 400),
                ),
              ),
              Positioned(
                left: x(_LabelLayout.ratingTicket.left),
                top: y(_LabelLayout.ratingTicket.top),
                width: x(_LabelLayout.ratingTicket.width),
                height: y(_LabelLayout.ratingTicket.height),
                child: Transform.rotate(
                  angle: _LabelLayout.ratingTicketAngle,
                  child: Stack(
                    clipBehavior: Clip.none,
                    fit: StackFit.expand,
                    children: [
                      const _DecorativeAssetLayer('assets/beer-rating-stub-v1.png', cacheWidth: 400),
                      Positioned(
                        left: x(_LabelLayout.ratingTicketText.left - _LabelLayout.ratingTicket.left),
                        top: y(_LabelLayout.ratingTicketText.top - _LabelLayout.ratingTicket.top),
                        width: x(_LabelLayout.ratingTicketText.width),
                        height: y(_LabelLayout.ratingTicketText.height),
                        child: Transform.rotate(
                          angle: -_LabelLayout.ratingTicketAngle,
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '${widget.beer.overallRating}/10',
                                style: theme.labelLarge?.copyWith(
                                  fontFamily: stencilFontFamily,
                                  fontFamilyFallback: stencilFontFallback,
                                  color: const Color(0xFF1E130D),
                                  fontWeight: FontWeight.w900,
                                  fontSize: 50,
                                  letterSpacing: 2,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: x(_LabelLayout.drinkTicketText.left),
                top: y(_LabelLayout.drinkTicketText.top),
                width: x(_LabelLayout.drinkTicketText.width),
                height: y(_LabelLayout.drinkTicketText.height),
                child: AnimatedBuilder(
                  animation: _drinkFxController,
                  builder: (context, _) {
                    final progress = _drinkFxController.value;
                    final bounceScale = 1.0 + 0.25 * math.sin(progress * math.pi);
                    final wobble = 0.04 * math.sin(progress * 2 * math.pi);
                    return Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.diagonal3Values(bounceScale, bounceScale, 1)
                        ..rotateZ(wobble),
                      child: Transform.rotate(
                        angle: _LabelLayout.ticketTextAngle,
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${widget.beer.timesDrunk}X',
                              style: theme.labelLarge?.copyWith(
                                fontFamily: stencilFontFamily,
                                fontFamilyFallback: stencilFontFallback,
                                color: const Color(0xFF1E130D),
                                fontWeight: FontWeight.w900,
                                fontSize: 59,
                                letterSpacing: 2,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Positioned(
                left: x(_LabelLayout.drinkButton.left + _LabelLayout.drinkLineTop.left),
                top: y(_LabelLayout.drinkButton.top + _LabelLayout.drinkLineTop.top - _LabelLayout.ratingStrip.top),
                width: x(_LabelLayout.drinkLineTop.width),
                height: y(_LabelLayout.drinkLineTop.height),
                child: Transform.scale(scale: 0.82, child: const _DecorativeAssetLayer('assets/lines-purple-green-v3.png', cacheWidth: 400)),
              ),
              Positioned(
                left: x(_LabelLayout.drinkButton.left + _LabelLayout.drinkLineBottom.left),
                top: y(_LabelLayout.drinkButton.top + _LabelLayout.drinkLineBottom.top - _LabelLayout.ratingStrip.top),
                width: x(_LabelLayout.drinkLineBottom.width),
                height: y(_LabelLayout.drinkLineBottom.height),
                child: Transform.scale(scale: 0.82, child: const _DecorativeAssetLayer('assets/lines-purple-green-v3.png', cacheWidth: 400)),
              ),
              Positioned(
                left: x(_LabelLayout.editButton.left + _LabelLayout.editLineTop.left),
                top: y(_LabelLayout.editButton.top + _LabelLayout.editLineTop.top - _LabelLayout.ratingStrip.top),
                width: x(_LabelLayout.editLineTop.width),
                height: y(_LabelLayout.editLineTop.height),
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.diagonal3Values(-1, 1, 1),
                  child: Transform.scale(scale: 0.82, child: const _DecorativeAssetLayer('assets/lines-purple-green-v3.png', cacheWidth: 400)),
                ),
              ),
              Positioned(
                left: x(_LabelLayout.editButton.left + _LabelLayout.editLineBottom.left),
                top: y(_LabelLayout.editButton.top + _LabelLayout.editLineBottom.top - _LabelLayout.ratingStrip.top),
                width: x(_LabelLayout.editLineBottom.width),
                height: y(_LabelLayout.editLineBottom.height),
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.diagonal3Values(-1, 1, 1),
                  child: Transform.scale(scale: 0.82, child: const _DecorativeAssetLayer('assets/lines-purple-green-v3.png', cacheWidth: 400)),
                ),
              ),
            ],
          ),
        ),
        if (edits != null) ...[
          _zone(const _CardRect(left: 40, top: 26, width: 340, height: 76), 'title', 'Beer name', edits.onTitle),
          _zone(const _CardRect(left: 34, top: 436, width: 344, height: 104), 'flavors', 'Flavors', edits.onFlavors),
          _zone(const _CardRect(left: 10, top: 552, width: 142, height: 72), 'drink-count', 'Drinks', edits.onDrinks),
          _zone(const _CardRect(left: 262, top: 552, width: 148, height: 72), 'rating', 'Scores, on the back', _toggleFlip),
        ],
      ],
    );
  }

  /// A see-through button over a part of the card, for the editor.
  Widget _zone(_CardRect rect, String name, String label, VoidCallback onTap) => Positioned(
        left: rect.left,
        top: rect.top,
        width: rect.width,
        height: rect.height,
        child: _EditSpot(name: name, label: label, onTap: onTap),
      );

  /// The front's facts as spots to fill in. The card has no line for the style,
  /// so it takes the place of "Last had", which the drinks decide.
  Widget _buildEditColumn(BeerCardEdits edits, TextStyle? labelStyle, TextStyle? valueStyle) {
    final beer = widget.beer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _FrontStatTile(label: 'Type', value: beer.type.label, labelStyle: labelStyle, valueStyle: valueStyle),
        const SizedBox(height: 4),
        _EditLine(name: 'abv', label: 'ABV', value: beer.abv == null ? '' : _displayStatAbv(beer), labelStyle: labelStyle, valueStyle: valueStyle, onTap: edits.onAbv),
        _EditLine(name: 'ibu', label: 'IBU', value: beer.ibu == null ? '' : _displayStatIbu(beer), labelStyle: labelStyle, valueStyle: valueStyle, onTap: edits.onIbu),
        const SizedBox(height: 4),
        const SizedBox(height: 5, child: _TintedAsset('assets/lines-purple-green-v3.png', cacheWidth: 400)),
        const SizedBox(height: 6),
        _EditLine(name: 'brewery', label: 'Brewery', value: beer.brewery.trim(), labelStyle: labelStyle, valueStyle: valueStyle, onTap: edits.onBrewery, below: true),
        const SizedBox(height: 4),
        _EditLine(name: 'style', label: 'Style', value: beer.style.trim(), labelStyle: labelStyle, valueStyle: valueStyle, onTap: edits.onStyle, below: true),
      ],
    );
  }

  List<Widget> _buildEditButtons() {
    final edits = widget.edits!;
    Widget at(_CardRect rect, Widget child) => Positioned(left: rect.left, top: rect.top, width: rect.width, height: rect.height, child: child);
    return [
      at(_LabelLayout.drinkButton, _DetailsButton(label: 'FLIP', onPressed: _toggleFlip)),
      at(_LabelLayout.editButton, _DetailsButton(label: edits.saving ? 'SAVING...' : 'SAVE', onPressed: edits.saving ? null : edits.onSave)),
    ];
  }

  List<Widget> _buildFrontButtons(_ScaleXFn x, _ScaleYFn y) {
    if (widget.edits != null) return _buildEditButtons();
    return [
      if (widget.onDrink != null)
        Positioned(
          left: x(_LabelLayout.drinkButton.left),
          top: y(_LabelLayout.drinkButton.top),
          width: x(_LabelLayout.drinkButton.width),
          height: y(_LabelLayout.drinkButton.height),
          child: _DetailsButton(label: 'DRINK', onPressed: _handleDrinkTap),
        ),
      if (widget.onEdit != null)
        Positioned(
          left: x(_LabelLayout.editButton.left),
          top: y(_LabelLayout.editButton.top),
          width: x(_LabelLayout.editButton.width),
          height: y(_LabelLayout.editButton.height),
          child: _DetailsButton(label: 'EDIT', onPressed: widget.onEdit),
        ),
    ];
  }

  List<Widget> _buildBackButtons(_ScaleXFn x, _ScaleYFn y) {
    return [
      Positioned(
        left: x(_LabelLayout.ratingStrip.left),
        top: y(_LabelLayout.ratingStrip.top),
        width: x(_LabelLayout.ratingStrip.width),
        height: y(_LabelLayout.ratingStrip.height),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: x(_LabelLayout.backCenterLinesLeft.left - _LabelLayout.ratingStrip.left),
              top: y(_LabelLayout.backCenterLinesLeft.top - _LabelLayout.ratingStrip.top),
              width: x(_LabelLayout.backCenterLinesLeft.width),
              height: y(_LabelLayout.backCenterLinesLeft.height),
              child: const _DecorativeAssetLayer('assets/3-lines-v1.png', cacheWidth: 200, fit: BoxFit.contain),
            ),
            Positioned(
              left: x(_LabelLayout.backCenterLinesRight.left - _LabelLayout.ratingStrip.left),
              top: y(_LabelLayout.backCenterLinesRight.top - _LabelLayout.ratingStrip.top),
              width: x(_LabelLayout.backCenterLinesRight.width),
              height: y(_LabelLayout.backCenterLinesRight.height),
              child: const _MirroredX(child: _DecorativeAssetLayer('assets/3-lines-v1.png', cacheWidth: 200, fit: BoxFit.contain)),
            ),
            Positioned(
              left: x(_LabelLayout.backCenterHop.left - _LabelLayout.ratingStrip.left),
              top: y(_LabelLayout.backCenterHop.top - _LabelLayout.ratingStrip.top),
              width: x(_LabelLayout.backCenterHop.width),
              height: y(_LabelLayout.backCenterHop.height),
              child: const _DecorativeAssetLayer('assets/hops-icon-v2.png', cacheWidth: 200),
            ),
            Positioned(
              left: x(_LabelLayout.drinkButton.left + _LabelLayout.backDrinkLineTop.left - _LabelLayout.ratingStrip.left),
              top: y(_LabelLayout.drinkButton.top + _LabelLayout.backDrinkLineTop.top - _LabelLayout.ratingStrip.top),
              width: x(_LabelLayout.backDrinkLineTop.width),
              height: y(_LabelLayout.backDrinkLineTop.height),
              child: Transform.scale(scale: 0.82, child: const _DecorativeAssetLayer('assets/lines-purple-green-v3.png', cacheWidth: 400)),
            ),
            Positioned(
              left: x(_LabelLayout.drinkButton.left + _LabelLayout.backDrinkLineBottom.left - _LabelLayout.ratingStrip.left),
              top: y(_LabelLayout.drinkButton.top + _LabelLayout.backDrinkLineBottom.top - _LabelLayout.ratingStrip.top),
              width: x(_LabelLayout.backDrinkLineBottom.width),
              height: y(_LabelLayout.backDrinkLineBottom.height),
              child: Transform.scale(scale: 0.82, child: const _DecorativeAssetLayer('assets/lines-purple-green-v3.png', cacheWidth: 400)),
            ),
            Positioned(
              left: x(_LabelLayout.editButton.left + _LabelLayout.backEditLineTop.left - _LabelLayout.ratingStrip.left),
              top: y(_LabelLayout.editButton.top + _LabelLayout.backEditLineTop.top - _LabelLayout.ratingStrip.top),
              width: x(_LabelLayout.backEditLineTop.width),
              height: y(_LabelLayout.backEditLineTop.height),
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.diagonal3Values(-1, 1, 1),
                child: Transform.scale(scale: 0.82, child: const _DecorativeAssetLayer('assets/lines-purple-green-v3.png', cacheWidth: 400)),
              ),
            ),
            Positioned(
              left: x(_LabelLayout.editButton.left + _LabelLayout.backEditLineBottom.left - _LabelLayout.ratingStrip.left),
              top: y(_LabelLayout.editButton.top + _LabelLayout.backEditLineBottom.top - _LabelLayout.ratingStrip.top),
              width: x(_LabelLayout.backEditLineBottom.width),
              height: y(_LabelLayout.backEditLineBottom.height),
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.diagonal3Values(-1, 1, 1),
                child: Transform.scale(scale: 0.82, child: const _DecorativeAssetLayer('assets/lines-purple-green-v3.png', cacheWidth: 400)),
              ),
            ),
          ],
        ),
      ),
      if (widget.edits != null) ..._buildEditButtons() else ...[
      Positioned(
        left: x(_LabelLayout.drinkButton.left),
        top: y(_LabelLayout.drinkButton.top),
        width: x(_LabelLayout.drinkButton.width),
        height: y(_LabelLayout.drinkButton.height),
        child: _DetailsButton(label: 'FRONT', leadingIcon: Icons.arrow_back_rounded, onPressed: _toggleFlip),
      ),
      Positioned(
        left: x(_LabelLayout.editButton.left),
        top: y(_LabelLayout.editButton.top),
        width: x(_LabelLayout.editButton.width),
        height: y(_LabelLayout.editButton.height),
        child: _DetailsButton(label: 'EDIT', onPressed: widget.onEdit),
      ),
      ],
    ];
  }

  Widget _buildStatsColumn(BuildContext context, _ScaleXFn x, _ScaleYFn y, TextStyle? statLabelStyle, TextStyle? statValueStyle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _FrontStatTile(label: 'Type', value: widget.beer.type.label, labelStyle: statLabelStyle, valueStyle: statValueStyle),
        SizedBox(height: y(_LabelLayout.statRowGap)),
        _FrontStatTile(label: 'ABV', value: _displayStatAbv(widget.beer), labelStyle: statLabelStyle, valueStyle: statValueStyle),
        SizedBox(height: y(_LabelLayout.statRowGap)),
_FrontStatTile(label: 'IBU', value: _displayStatIbu(widget.beer), labelStyle: statLabelStyle, valueStyle: statValueStyle),
        SizedBox(height: y(0)),
        SizedBox(
          width: double.infinity,
          height: y(5),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: -x(20),
                right: -x(15),
                top: 0,
                bottom: 0,
                child: Transform.scale(
                  scale: 0.82,
                  child: const _TintedAsset('assets/lines-purple-green-v3.png', cacheWidth: 400),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: y(2)),
        _FrontInfoBlock(label: 'Brewery', value: _displayStatBrewery(widget.beer), labelStyle: statLabelStyle, valueStyle: statValueStyle, gap: y(2)),
        SizedBox(height: y(8)),
        _FrontInfoBlock(label: 'Last had', value: _displayLastHad(context, widget.beer.lastDrank), labelStyle: statLabelStyle, valueStyle: statValueStyle, gap: y(2)),
      ],
    );
  }

  Widget _buildFlavorProfilesRow(BuildContext context, _ScaleXFn x, _ScaleYFn y) {
    final flavorKeys = _frontFlavorKeys(widget.beer);
    final slots = [_LabelLayout.flavorSlotOne, _LabelLayout.flavorSlotTwo, _LabelLayout.flavorSlotThree];
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (widget.edits != null) ...[
          for (var index = flavorKeys.length; index < slots.length; index++)
            Positioned(
              left: slots[index].left + 17,
              top: slots[index].top,
              width: 70,
              height: 70,
              child: CustomPaint(
                painter: _DashedOutline(_colors.value.withValues(alpha: 0.7), radius: 35),
                child: Center(child: Text('+', style: TextStyle(fontFamily: 'Special Elite', fontSize: 34, height: 1, color: _colors.value))),
              ),
            ),
          if (flavorKeys.isEmpty)
            Positioned(
              left: 0,
              right: 0,
              top: 92,
              child: Text('Pick up to 3 flavors', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Special Elite', fontSize: 14, color: _colors.value)),
            ),
        ],
        for (var index = 0; index < flavorKeys.length; index++)
          Positioned(
            left: x(slots[index].left),
            top: y(slots[index].top),
            width: x(slots[index].width),
            height: y(slots[index].height),
            child: Transform.rotate(
              angle: _flavorRotation(index),
              child: _FlavorSlot(
                assetPath: _flavorAssetFor(flavorKeys[index]),
                label: _flavorSlotLabel(flavorKeys[index]),
                glow: true,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildBackFace(BuildContext context, _ScaleXFn x, _ScaleYFn y) {
    final edits = widget.edits;
    final green = _colors.backText;
    final purple = const Color(0xFF6B2E86);
    final cream = const Color(0xFFE9DECC);
    final textTheme = Theme.of(context).textTheme;
    final scoreRows = [
      ('Sweet', widget.beer.sweetnessRating, BeerScore.sweet),
      ('Bitter', widget.beer.bitternessRating, BeerScore.bitter),
      ('Body', widget.beer.bodyRating, BeerScore.body),
      ('Acidity', widget.beer.acidityRating, BeerScore.acidity),
      ('Overall', widget.beer.overallRating, BeerScore.overall),
    ];
    // The editor needs the last line for "Add a past drink".
    final recentDrinks = widget.beer.drinkHistory.reversed.take(edits == null ? 5 : 4).toList();

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: x(_LabelLayout.backHeaderBanner.left),
          top: y(_LabelLayout.backHeaderBanner.top),
          width: x(_LabelLayout.backHeaderBanner.width),
          height: y(_LabelLayout.backHeaderBanner.height),
          child: _BackBanner(assetPath: 'assets/back-card/purple-banner-wood-v1.png', title: 'BEER SCORECARD', titleColor: _colors.title, titleFontSize: 22, titleFontWeight: FontWeight.w600),
        ),
        Positioned(
          left: x(_LabelLayout.backScoreArea.left),
          top: y(_LabelLayout.backScoreArea.top),
          width: x(_LabelLayout.backScoreArea.width),
          height: y(_LabelLayout.backScoreArea.height),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final rowGap = (constraints.maxHeight * 0.008).clamp(0.0, 1.5);
              return Column(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  for (var i = 0; i < scoreRows.length; i++) ...[
                    Expanded(child: _BackScoreRow(label: scoreRows[i].$1, value: scoreRows[i].$2, labelColor: green, valueColor: green, onChanged: edits == null ? null : (value) => edits.onScore(scoreRows[i].$3, value))),
                    if (i != scoreRows.length - 1) SizedBox(height: rowGap),
                  ],
                ],
              );
            },
          ),
        ),
        Positioned(
          left: x(_LabelLayout.backPurchasePanel.left),
          top: y(_LabelLayout.backPurchasePanel.top),
          width: x(_LabelLayout.backPurchasePanel.width),
          height: y(_LabelLayout.backPurchasePanel.height),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxHeight < 145;
              // Banner (top 241, height 45) overlaps the panel (top 240):
              // content must start below banner bottom (46 design px) + margin.
              final panelPaddingTop = (constraints.maxHeight * (50.0 / 192.0)).clamp(14.0, 60.0);
              final panelPaddingBottom = compact
                  ? (constraints.maxHeight * 0.02).clamp(2.0, 5.0)
                  : (constraints.maxHeight * 0.03).clamp(4.0, 6.0);
              final separatorPadding = compact
                  ? (constraints.maxHeight * 0.008).clamp(0.0, 2.0)
                  : (constraints.maxHeight * 0.012).clamp(1.0, 3.0);
              final separatorHeight = compact
                  ? (constraints.maxHeight * 0.010).clamp(1.0, 2.0)
                  : (constraints.maxHeight * 0.015).clamp(2.0, 3.0);
              final rowGap = compact ? 0.0 : 0.0;
              return _BackPaperPanel(
                backgroundAsset: 'assets/back-card/paper-background1.png',
                padding: EdgeInsets.fromLTRB(14, panelPaddingTop, 14, panelPaddingBottom),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    Expanded(flex: 2, child: _BackPurchaseLineRow(label: 'BOUGHT AT', value: _displayPurchaseSource(widget.beer), labelColor: purple, compact: compact)),
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: separatorPadding),
                      child: SizedBox(
                        height: separatorHeight,
                        child: Center(
                          child: SizedBox(
                            width: 112,
                            child: _DottedLine(color: purple),
                          ),
                        ),
                      ),
                    ),
                    if (rowGap > 0) SizedBox(height: rowGap),
                    Expanded(
                      flex: 1,
                      child: _BackPurchaseSplitRow(
                        leftLabel: 'SINGLE',
                        leftValue: formatMoney(context, widget.beer.pricePerUnit),
                        rightLabel: 'TOTAL',
                        rightValue: _displayDrinkTotal(context, widget.beer),
                        labelColor: purple,
                        compact: compact,
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: separatorPadding),
                      child: SizedBox(
                        height: separatorHeight,
                        child: Center(
                          child: SizedBox(
                            width: 112,
                            child: _DottedLine(color: purple),
                          ),
                        ),
                      ),
                    ),
                    if (rowGap > 0) SizedBox(height: rowGap),
                    Expanded(flex: 1, child: _BackPurchaseLineRow(label: 'SIZE', value: formatServingSize(context, widget.beer.productFormat), labelColor: purple, compact: compact, valueMaxLines: 1)),
                  ],
                ),
              );
            },
          ),
        ),
        Positioned(
          left: x(_LabelLayout.backNotesPanel.left),
          top: y(_LabelLayout.backNotesPanel.top),
          width: x(_LabelLayout.backNotesPanel.width),
          height: y(_LabelLayout.backNotesPanel.height),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Write on the paper's rules. The image (stretched to fill) has
              // them 129.6px apart in its 1024px height; the first one below
              // the NOTES banner is at 349.5px.
              // The red margin line is 14% across the paper.
              final leftInset = constraints.maxWidth * 0.165;
              const rightInset = 12.0;
              final ruleGap = constraints.maxHeight * (129.6 / 1024);
              final firstRule = constraints.maxHeight * (349.5 / 1024);
              // Special Elite's baseline sits 70% down its line box; lift the
              // letters 1.5px so they rest on the rule rather than through it.
              final notesPaddingTop = firstRule - ruleGap * 0.703 - 1.5;
              final notes = edits != null && widget.beer.notes.trim().isEmpty ? 'Tap to write a note' : _displayBackNotes(widget.beer.notes);
              TextStyle? notesStyle(double size) => textTheme.bodyMedium?.copyWith(fontFamily: 'Special Elite', color: const Color(0xFF1E120A), fontSize: size, height: ruleGap / size);
              StrutStyle notesStrut(double size) => StrutStyle(fontFamily: 'Special Elite', fontSize: size, height: ruleGap / size, forceStrutHeight: true);
              final fontSize = _fitNotesFontSize(notes, constraints.maxWidth - leftInset - rightInset, notesStyle, notesStrut);
              return _BackPaperPanel(
                backgroundAsset: 'assets/back-card/paper-background-lined1.png',
                hasSplash: true,
                // Just right of the paper's red margin line, and wrapping
                // before the paper's torn right edge.
                padding: EdgeInsets.fromLTRB(leftInset, notesPaddingTop, rightInset, 0),
                child: Text(
                  notes,
                  maxLines: _notesMaxLines,
                  overflow: TextOverflow.ellipsis,
                  // The lines must match the paper's rules at any phone text size.
                  textScaler: TextScaler.noScaling,
                  strutStyle: notesStrut(fontSize),
                  style: notesStyle(fontSize),
                ),
              );
            },
          ),
        ),
        Positioned(
          left: x(_LabelLayout.backHistoryBackground.left),
          top: y(_LabelLayout.backHistoryBackground.top),
          width: x(_LabelLayout.backHistoryBackground.width),
          height: y(_LabelLayout.backHistoryBackground.height),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const _DecorativeAssetLayer('assets/back-card/last-drank-background.png', cacheWidth: 700, tint: _Tint.none),
              // The strip, splashes and frame again, in the type's colours.
              if (_colors.backBannerFilter != null) const _DecorativeAssetLayer('assets/back-card/last-drank-paint.png', cacheWidth: 700, tint: _Tint.backBanner),
            ],
          ),
        ),
        Positioned(
          left: x(_LabelLayout.backHistoryPanel.left),
          top: y(_LabelLayout.backHistoryPanel.top),
          width: x(_LabelLayout.backHistoryPanel.width),
          height: y(_LabelLayout.backHistoryPanel.height),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 16, 8),
            child: recentDrinks.isEmpty && edits == null
                ? Center(child: Text('No drinks logged yet.', style: textTheme.bodyMedium?.copyWith(fontFamily: 'Special Elite', color: cream)))
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final rowGap = (constraints.maxHeight * 0.006).clamp(0.0, 1.0);
                      return Column(
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          for (var i = 0; i < recentDrinks.length; i++) ...[
                            Expanded(child: _BackHistoryRow(when: recentDrinks[i], dateColor: green, timeColor: cream)),
                            if (i != recentDrinks.length - 1) Padding(
                              padding: EdgeInsets.symmetric(vertical: rowGap),
                              child: _DottedLine(color: green),
                            ),
                          ],
                          if (edits != null)
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text('+ Add a past drink', style: TextStyle(fontFamily: 'Special Elite', fontSize: 14, color: green)),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
          ),
        ),
        Positioned(
          left: x(_LabelLayout.backPurchaseBanner.left),
          top: y(_LabelLayout.backPurchaseBanner.top),
          width: x(_LabelLayout.backPurchaseBanner.width),
          height: y(_LabelLayout.backPurchaseBanner.height),
          child: _BackBanner(assetPath: 'assets/back-card/title-banner-green1.png', title: 'PURCHASE INFO', titleColor: const Color(0xFF20130F), tint: _Tint.none, titleOffsetY: 2, titleFontSize: 14),
        ),
        Positioned(
          left: x(_LabelLayout.backNotesBanner.left),
          top: y(_LabelLayout.backNotesBanner.top),
          width: x(_LabelLayout.backNotesBanner.width),
          height: y(_LabelLayout.backNotesBanner.height),
          child: _BackBanner(assetPath: 'assets/back-card/title-banner-green1.png', title: 'NOTES', titleColor: const Color(0xFF20130F), tint: _Tint.none, titleOffsetY: 3, titleFontSize: 14),
        ),
        Positioned(
          left: x(_LabelLayout.backHistoryTitle.left),
          top: y(_LabelLayout.backHistoryTitle.top),
          width: x(_LabelLayout.backHistoryTitle.width),
          height: y(_LabelLayout.backHistoryTitle.height),
          child: Center(
            child: Text(
              edits == null ? 'DRINK HISTORY (LAST 5)' : 'DRINKS',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleMedium?.copyWith(
                fontFamily: 'Special Elite',
                color: _colors.historyTitle,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.0,
              ),
            ),
          ),
        ),
        if (edits != null) ...[
          _zone(_LabelLayout.backPurchasePanel, 'purchase', 'Purchase info', edits.onPurchase),
          _zone(_LabelLayout.backNotesPanel, 'notes', 'Notes', edits.onNotes),
          _zone(const _CardRect(left: 28, top: 440, width: 364, height: 172), 'drinks', 'Drinks', edits.onDrinks),
        ],
      ],
    );
  }

}

class _PhotoContent extends StatelessWidget {
  const _PhotoContent({required this.beer});

  final BeerEntry beer;

  @override
  Widget build(BuildContext context) {
    if (beer.imagePath.isNotEmpty) {
      // Same framing as the editor: imageOffsetX/Y are the photo's alignment.
      return FramedPhoto(
        image: ResizeImage(FileImage(File(beer.imagePath)), width: 400),
        scale: beer.imageScale,
        alignX: beer.imageOffsetX,
        alignY: beer.imageOffsetY,
        errorBuilder: (context, error, stackTrace) => Image.asset('assets/cards/shared/default-photo-v1.png', fit: BoxFit.cover, cacheWidth: 400),
      );
    }
    return Image.asset('assets/cards/shared/default-photo-v1.png', fit: BoxFit.cover, cacheWidth: 400);
  }
}


class _DetailsButton extends StatelessWidget {
  const _DetailsButton({required this.label, this.onPressed, this.leadingIcon});

  final String label;
  final VoidCallback? onPressed;
  final IconData? leadingIcon;

  @override
  Widget build(BuildContext context) {
    final color = _CardColorsScope.of(context).value;
    final buttonStyle = TextStyle(
      fontFamily: 'Special Elite',
      fontWeight: FontWeight.w900,
      color: color,
      letterSpacing: 1.2,
      shadows: const [
        Shadow(color: Color(0x99000000), blurRadius: 3, offset: Offset(0, 1)),
      ],
    );
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leadingIcon != null) ...[
                Icon(leadingIcon, size: 20, color: color),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                maxLines: 1,
                style: buttonStyle,
              ),
            ],
          ),
          ),
        ),
      ),
    );
  }
}

class _FrontStatTile extends StatelessWidget {
  const _FrontStatTile({required this.label, required this.value, this.labelStyle, this.valueStyle});

  final String label;
  final String value;
  final TextStyle? labelStyle;
  final TextStyle? valueStyle;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: RichText(
          maxLines: 1,
          text: TextSpan(
            style: labelStyle,
            children: [
              TextSpan(text: '$label: ', style: labelStyle),
              TextSpan(text: value, style: valueStyle),
            ],
          ),
        ),
      ),
    );
  }
}

/// A see-through button on the card, for the editor.
class _EditSpot extends StatelessWidget {
  const _EditSpot({required this.name, required this.label, required this.onTap, this.value, this.child});

  final String name;
  final String label;
  final String? value;
  final VoidCallback onTap;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      value: value,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        key: ValueKey('edit-$name'),
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: child ?? const SizedBox.expand(),
      ),
    );
  }
}

/// One fact on the front in the editor: its value, or a dashed box to fill in.
class _EditLine extends StatelessWidget {
  const _EditLine({required this.name, required this.label, required this.value, required this.labelStyle, required this.valueStyle, required this.onTap, this.below = false});

  final String name;
  final String label;
  final String value;
  final TextStyle? labelStyle;
  final TextStyle? valueStyle;
  final VoidCallback onTap;

  /// Puts the value under the label instead of beside it.
  final bool below;

  @override
  Widget build(BuildContext context) {
    final heading = Text('$label:', maxLines: 1, style: labelStyle);
    final field = SizedBox(
      height: 28,
      child: value.isEmpty
          ? CustomPaint(painter: _DashedOutline(_CardColorsScope.of(context).value.withValues(alpha: 0.6)), child: const SizedBox.expand())
          : Align(alignment: Alignment.centerLeft, child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: valueStyle)),
    );
    return _EditSpot(
      name: name,
      label: label,
      value: value,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: below
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [heading, const SizedBox(height: 3), field])
            : Row(children: [heading, const SizedBox(width: 8), Expanded(child: field)]),
      ),
    );
  }
}

class _DashedOutline extends CustomPainter {
  const _DashedOutline(this.color, {this.radius = 8});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final outline = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(1), Radius.circular(radius)));
    for (final line in outline.computeMetrics()) {
      for (var at = 0.0; at < line.length; at += 9) {
        canvas.drawPath(line.extractPath(at, math.min(at + 5, line.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedOutline oldDelegate) => color != oldDelegate.color || radius != oldDelegate.radius;
}

class _FrontInfoBlock extends StatelessWidget {
  const _FrontInfoBlock({required this.label, required this.value, this.labelStyle, this.valueStyle, this.gap = 2});

  final String label;
  final String value;
  final TextStyle? labelStyle;
  final TextStyle? valueStyle;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('$label:', maxLines: 1, softWrap: false, overflow: TextOverflow.fade, style: labelStyle),
        SizedBox(height: gap),
        SizedBox(
          width: double.infinity,
          child: Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: valueStyle,
          ),
        ),
      ],
    );
  }
}

class _FlavorSlot extends StatelessWidget {
  const _FlavorSlot({required this.assetPath, required this.label, this.glow = false});

  final String assetPath;
  final String label;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final labelStyle = Theme.of(context).textTheme.labelSmall?.copyWith(
          fontFamily: 'Special Elite',
          color: _CardColorsScope.of(context).value,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.4,
          fontSize: 13,
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(
            child: Transform.scale(
              scale: _flavorIconScale(assetPath),
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  // Pre-baked glow (tool/art/generate_flavor_glows.py): a live blur
                  // here flickered on Android. It shares the icon's aspect ratio, so
                  // the same contain box plus its padding lines it up with the icon.
                  if (glow)
                    Transform.scale(
                      scale: 1.04 * (1 + 2 * flavorGlowPad),
                      child: _TintedAsset(flavorGlowAssetFor(assetPath), fit: BoxFit.contain),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 0, 0, 1),
                    child: Image.asset(assetPath, fit: BoxFit.contain, filterQuality: FilterQuality.high, cacheWidth: 250),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 1),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: labelStyle, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _BackBanner extends StatelessWidget {
  const _BackBanner({required this.assetPath, required this.title, required this.titleColor, this.tint = _Tint.backBanner, this.titleOffsetY = 0, this.titleFontSize, this.titleFontWeight = FontWeight.w900});

  final String assetPath;
  final String title;
  final Color titleColor;
  final _Tint tint;
  final double titleOffsetY;
  final double? titleFontSize;
  final FontWeight titleFontWeight;

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(context).textTheme.titleMedium?.copyWith(
          fontFamily: 'Special Elite',
          color: titleColor,
          fontWeight: titleFontWeight,
          letterSpacing: 1.0,
        );
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: _TintedAsset(assetPath, cacheWidth: 500, tint: tint),
        ),
        Transform.translate(
          offset: Offset(0, titleOffsetY),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(child: Center(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: titleStyle?.copyWith(fontSize: titleFontSize)))),
            ],
          ),
        ),
      ],
    );
  }
}

class _BackPaperPanel extends StatelessWidget {
  const _BackPaperPanel({required this.backgroundAsset, required this.child, this.hasSplash = false, this.padding = const EdgeInsets.all(14)});

  final String backgroundAsset;

  /// Whether the paper has the paint splash, which follows the beer's type.
  final bool hasSplash;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        _TintedAsset(backgroundAsset, cacheWidth: 400, tint: _Tint.none),
        // The splash is painted into the paper, so other colours first cover it.
        if (hasSplash && _CardColorsScope.of(context).splashFilter != null) ...const [
          _TintedAsset('assets/back-card/notes-splash-cover.png', cacheWidth: 400, tint: _Tint.none),
          _TintedAsset('assets/back-card/notes-splash.png', cacheWidth: 400, tint: _Tint.splash),
        ],
        Padding(padding: padding, child: child),
      ],
    );
  }
}

/// Size of one mug icon in a back-card score row.
///
/// Never throws for narrow or short rows: bounds collapse to the space
/// available instead of producing an inverted `clamp` range.
@visibleForTesting
Size backScoreIconSize({required double availableWidth, required double availableHeight, double spacing = 1}) {
  final rawWidth = (availableWidth - (spacing * (beerRatingMax - 1))) / beerRatingMax;
  final width = rawWidth.isNaN ? 0.0 : rawWidth.clamp(0.0, 24.0).toDouble();
  final maxHeight = math.max(0.0, availableHeight - 2);
  final minHeight = math.min(12.0, maxHeight);
  final height = width.clamp(minHeight, maxHeight).toDouble();
  return Size(width, height);
}

class _BackScoreRow extends StatelessWidget {
  const _BackScoreRow({required this.label, required this.value, required this.labelColor, required this.valueColor, this.onChanged});

  final String label;
  final int value;
  final Color labelColor;
  final Color valueColor;

  /// Makes the mugs tappable, and scores while a finger slides over them.
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final labelStyle = Theme.of(context).textTheme.titleMedium?.copyWith(
              fontFamily: 'Special Elite',
              color: labelColor,
              fontWeight: FontWeight.w900,
              fontSize: (constraints.maxHeight * 0.65).clamp(13.0, 20.0),
            );
        final valueStyle = Theme.of(context).textTheme.titleMedium?.copyWith(
              fontFamily: 'Special Elite',
              color: valueColor,
              fontWeight: FontWeight.w900,
              fontSize: (constraints.maxHeight * 0.55).clamp(11.0, 18.0),
            );
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 74,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(label.toUpperCase(), style: labelStyle, maxLines: 1),
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  const spacing = 1.0;
                  final iconSize = backScoreIconSize(
                    availableWidth: constraints.maxWidth,
                    availableHeight: constraints.maxHeight,
                    spacing: spacing,
                  );
                  final iconWidth = iconSize.width;
                  final iconHeight = iconSize.height;
                  final mugs = Row(
                    children: [
                      for (var i = 0; i < beerRatingMax; i++) ...[
                        Transform.translate(
                          offset: const Offset(0, -0.5),
                          child: SizedBox(
                            width: iconWidth,
                            height: iconHeight,
                            child: _TintedAsset(
                              i < value ? 'assets/back-card/beer-mug-purple-filled.png' : 'assets/back-card/beer-mug-grey-empty.png',
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.high,
                              cacheWidth: 100,
                              tint: i < value ? _Tint.mug : _Tint.none,
                            ),
                          ),
                        ),
                        if (i != beerRatingMax - 1) const SizedBox(width: spacing),
                      ],
                    ],
                  );
                  final onChanged = this.onChanged;
                  if (onChanged == null) return mugs;
                  void scoreAt(Offset position) {
                    final score = (position.dx / (iconWidth + spacing)).floor() + 1;
                    final next = score.clamp(1, beerRatingMax);
                    if (next != value) onChanged(next);
                  }

                  return Semantics(
                    slider: true,
                    label: label,
                    value: '$value',
                    increasedValue: '${math.min(value + 1, beerRatingMax)}',
                    decreasedValue: '${math.max(value - 1, 1)}',
                    onIncrease: () => onChanged(math.min(value + 1, beerRatingMax)),
                    onDecrease: () => onChanged(math.max(value - 1, 1)),
                    child: GestureDetector(
                      key: ValueKey('score-${label.toLowerCase()}'),
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (details) => scoreAt(details.localPosition),
                      onHorizontalDragUpdate: (details) => scoreAt(details.localPosition),
                      child: SizedBox.expand(child: mugs),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 1),
            SizedBox(
              width: 40,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text('$value/10', textAlign: TextAlign.right, style: valueStyle, maxLines: 1),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _BackPurchaseLineRow extends StatelessWidget {
  const _BackPurchaseLineRow({required this.label, required this.value, required this.labelColor, this.compact = false, this.valueMaxLines = 2});

  final String label;
  final String value;
  final Color labelColor;
  final bool compact;
  final int valueMaxLines;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final labelStyle = Theme.of(context).textTheme.labelMedium?.copyWith(
              fontFamily: 'Special Elite',
              color: labelColor,
              fontWeight: FontWeight.w900,
              letterSpacing: compact ? 0.6 : 0.8,
              height: 1.0,
              fontSize: compact ? (constraints.maxHeight * 0.22).clamp(10.0, 13.0) : 15.0,
            );
        final valueStyle = Theme.of(context).textTheme.titleMedium?.copyWith(
              fontFamily: 'Special Elite',
              color: const Color(0xFF20130F),
              fontWeight: FontWeight.w900,
              height: compact ? 1.12 : 1.18,
              fontSize: compact ? (constraints.maxHeight * 0.30).clamp(12.0, 14.0) : 18.0,
            );
        final fitFontSize = _fitPurchaseValueFontSize(value, valueStyle, constraints.maxWidth, maxLines: valueMaxLines.toDouble(), floor: 9.0);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$label:', maxLines: 1, overflow: TextOverflow.ellipsis, style: labelStyle),
            Text(
              value,
              maxLines: valueMaxLines,
              overflow: TextOverflow.ellipsis,
              style: fitFontSize == null ? valueStyle : valueStyle?.copyWith(fontSize: fitFontSize, height: compact ? 1.12 : 1.18),
            ),
          ],
        );
      },
    );
  }
}

class _BackPurchaseSplitRow extends StatelessWidget {
  const _BackPurchaseSplitRow({
    required this.leftLabel,
    required this.leftValue,
    required this.rightLabel,
    required this.rightValue,
    required this.labelColor,
    this.compact = false,
  });

  final String leftLabel;
  final String leftValue;
  final String rightLabel;
  final String rightValue;
  final Color labelColor;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final labelStyle = Theme.of(context).textTheme.labelMedium?.copyWith(
              fontFamily: 'Special Elite',
              color: labelColor,
              fontWeight: FontWeight.w900,
              letterSpacing: compact ? 0.55 : 0.75,
              height: 1.0,
              fontSize: compact ? (constraints.maxHeight * 0.18).clamp(9.0, 11.0) : 13.0,
            );
        final valueStyle = Theme.of(context).textTheme.titleMedium?.copyWith(
              fontFamily: 'Special Elite',
              color: const Color(0xFF20130F),
              fontWeight: FontWeight.w900,
              height: compact ? 1.08 : 1.14,
              fontSize: compact ? (constraints.maxHeight * 0.24).clamp(10.0, 12.5) : 15.0,
            );
        return Row(
          children: [
            Expanded(child: _BackMiniValueBlock(label: leftLabel, value: leftValue, labelStyle: labelStyle, valueStyle: valueStyle)),
            const SizedBox(width: 10),
            Expanded(child: _BackMiniValueBlock(label: rightLabel, value: rightValue, labelStyle: labelStyle, valueStyle: valueStyle)),
          ],
        );
      },
    );
  }
}

class _BackMiniValueBlock extends StatelessWidget {
  const _BackMiniValueBlock({required this.label, required this.value, required this.labelStyle, required this.valueStyle});

  final String label;
  final String value;
  final TextStyle? labelStyle;
  final TextStyle? valueStyle;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fitFontSize = _fitPurchaseValueFontSize(value, valueStyle, constraints.maxWidth, maxLines: 1, floor: 9.0);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: labelStyle, textAlign: TextAlign.center),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: fitFontSize == null ? valueStyle : valueStyle?.copyWith(fontSize: fitFontSize),
            ),
          ],
        );
      },
    );
  }
}

class _BackHistoryRow extends StatelessWidget {
  const _BackHistoryRow({required this.when, required this.dateColor, required this.timeColor});

  final DateTime when;
  final Color dateColor;
  final Color timeColor;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fontSize = (constraints.maxHeight * 0.48).clamp(10.0, 14.0);
        final iconHeight = (constraints.maxHeight * 0.72).clamp(12.0, 18.0);
        final dateStyle = Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontFamily: 'Special Elite',
              color: dateColor,
              fontWeight: FontWeight.w900,
              fontSize: fontSize,
            );
        final timeStyle = Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontFamily: 'Special Elite',
              color: timeColor,
              fontWeight: FontWeight.w700,
              fontSize: fontSize,
            );
        return Row(
          children: [
            SizedBox(width: iconHeight * 0.8, height: iconHeight, child: const _TintedAsset('assets/back-card/beer-mug-purple-filled.png', fit: BoxFit.contain, filterQuality: FilterQuality.high, cacheWidth: 100, tint: _Tint.mug)),
            const SizedBox(width: 5),
            Expanded(child: Text(formatDay(context, when, padDay: true).toUpperCase(), style: dateStyle, maxLines: 1, overflow: TextOverflow.ellipsis)),
            // A drink added with only a day has no time to show.
            if (hasTimeOfDay(when)) ...[
              Text(formatTime(context, when), style: timeStyle, maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(width: 4),
              SizedBox.square(dimension: iconHeight * 0.72, child: const _TintedAsset('assets/back-card/green-clock.png', fit: BoxFit.contain, filterQuality: FilterQuality.high, cacheWidth: 100)),
            ],
          ],
        );
      },
    );
  }
}

class _DottedLine extends StatelessWidget {
  const _DottedLine({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final dotCount = (constraints.maxWidth / 8).floor().clamp(1, 200);
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(dotCount, (_) => SizedBox(width: 3, height: 3, child: DecoratedBox(decoration: BoxDecoration(color: color, shape: BoxShape.circle)))),
        );
      },
    );
  }
}

/// The wooden side of the board, seen while the card turns.
class _BoardEdge extends StatelessWidget {
  const _BoardEdge({required this.turn});

  final double turn;

  @override
  Widget build(BuildContext context) => Center(
        child: Transform(
          alignment: Alignment.center,
          transform: cardEdgeTransform(turn),
          child: Container(
            width: cardHalfDepth * 2,
            // Ends where the board's round corners begin.
            height: _designHeight - 12,
            foregroundDecoration: BoxDecoration(color: const Color(0xFFC9AE7C).withValues(alpha: 0.16 * math.sin(turn * math.pi))),
            decoration: const BoxDecoration(
              color: Color(0xFF14110E),
              image: DecorationImage(
                image: AssetImage('assets/cards/shared/base-board-v12.png'),
                // Only the frame's left edge fits.
                fit: BoxFit.fitHeight,
                alignment: Alignment.centerLeft,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ),
        ),
      );
}

/// Light falling off a turning card, darkest on the side that swings away.
class _FlipShade extends StatelessWidget {
  const _FlipShade({required this.turn});

  final double turn;

  @override
  Widget build(BuildContext context) {
    final strength = math.sin(turn * math.pi);
    // The right side comes forward first; on the back, the left side leads.
    final far = turn > 0.5 ? Alignment.centerRight : Alignment.centerLeft;
    return IgnorePointer(
      child: Transform(
        alignment: Alignment.center,
        transform: cardFlipTransform(turn),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            gradient: LinearGradient(
              begin: far,
              end: -far,
              colors: [Colors.black.withValues(alpha: 0.72 * strength), Colors.black.withValues(alpha: 0.12 * strength)],
            ),
          ),
        ),
      ),
    );
  }
}

class _BackgroundLayer extends StatelessWidget {
  const _BackgroundLayer({required this.frontFace, required this.child});

  final bool frontFace;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (frontFace) {
      return child;
    }

    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.diagonal3Values(-1, 1, 1),
      child: child,
    );
  }
}

class _DecorativeAssetLayer extends StatelessWidget {
  const _DecorativeAssetLayer(this.assetPath, {this.cacheWidth = 800, this.fit = BoxFit.fill, this.tint = _Tint.paint});

  final String assetPath;
  final int cacheWidth;
  final BoxFit fit;
  final _Tint tint;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: IgnorePointer(
        child: _TintedAsset(assetPath, fit: fit, cacheWidth: cacheWidth, tint: tint),
      ),
    );
  }
}

/// Hands the card's colours to the widgets inside it.
class _CardColorsScope extends InheritedWidget {
  const _CardColorsScope({required this.colors, required super.child});

  final BeerCardColors colors;

  static BeerCardColors of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_CardColorsScope>()?.colors ?? BeerCardColors.original;

  @override
  bool updateShouldNotify(_CardColorsScope oldWidget) => colors != oldWidget.colors;
}

/// Which of the card's colour filters a piece of art takes.
enum _Tint { none, banner, backBanner, paint, mug, splash }

/// Card art in the colours of the beer's type, filling its box.
class _TintedAsset extends StatelessWidget {
  const _TintedAsset(this.assetPath, {this.cacheWidth, this.fit = BoxFit.fill, this.filterQuality = FilterQuality.medium, this.tint = _Tint.paint});

  final String assetPath;
  final int? cacheWidth;
  final BoxFit fit;
  final FilterQuality filterQuality;
  final _Tint tint;

  @override
  Widget build(BuildContext context) {
    final colors = _CardColorsScope.of(context);
    final filter = switch (tint) {
      _Tint.none => null,
      _Tint.banner => colors.bannerFilter,
      _Tint.paint => colors.paintFilter,
      _Tint.mug => colors.mugFilter,
      _Tint.backBanner => colors.backBannerFilter,
      _Tint.splash => colors.splashFilter,
    };
    if (filter == null) {
      return Image.asset(assetPath, fit: fit, filterQuality: filterQuality, cacheWidth: cacheWidth);
    }
    // A DecorationImage filters while it paints. The ColorFiltered widget would
    // need an offscreen layer for each piece of art, on every card on the shelf.
    return DecoratedBox(
      decoration: BoxDecoration(
        image: DecorationImage(
          image: ResizeImage.resizeIfNeeded(cacheWidth, null, AssetImage(assetPath)),
          fit: fit,
          filterQuality: filterQuality,
          colorFilter: filter,
        ),
      ),
      child: const SizedBox.expand(),
    );
  }
}

/// Flips [child] left-to-right, for art that mirrors across the card.
class _MirroredX extends StatelessWidget {
  const _MirroredX({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Transform(alignment: Alignment.center, transform: Matrix4.diagonal3Values(-1, 1, 1), child: child);
  }
}

typedef _ScaleXFn = double Function(double x);
typedef _ScaleYFn = double Function(double y);
_ScaleXFn _scaleX(double width) => (x) => width * (x / 420);
_ScaleYFn _scaleY(double height) => (y) => height * (y / 700);

String _displayStatBrewery(BeerEntry beer) => beer.brewery.trim().isEmpty ? '?' : beer.brewery.trim();

String _displayStatAbv(BeerEntry beer) => beer.abv == null ? '?' : '${beer.abv!.toStringAsFixed(1)}%';

String _displayStatIbu(BeerEntry beer) => beer.ibu == null ? '?' : beer.ibu!.toStringAsFixed(0);

double? _fitPurchaseValueFontSize(String text, TextStyle? style, double maxWidth, {double maxLines = 2, double floor = 7.0}) {
  if (text.isEmpty || style == null) return null;
  final base = style.fontSize ?? 14.0;
  var low = floor;
  var high = base;
  for (var i = 0; i < 14; i++) {
    final mid = (low + high) / 2;
    final painter = TextPainter(
      text: TextSpan(text: text, style: style.copyWith(fontSize: mid)),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth);
    if (painter.height <= mid * (style.height ?? 1.0) * maxLines) {
      low = mid;
    } else {
      high = mid;
    }
  }
  return low < base ? low : null;
}

String _displayPurchaseSource(BeerEntry beer) {
  final location = beer.purchaseLocation.trim();
  if (location.isNotEmpty) {
    return location.toUpperCase();
  }
  if (beer.purchaseLocationType == PurchaseLocationType.other) {
    return 'Not set';
  }
  return beer.purchaseLocationType.label.toUpperCase();
}

String _displayDrinkTotal(BuildContext context, BeerEntry beer) => formatMoney(context, ShelfStats.spentOn(beer));

/// The notes paper has four printed lines to write on.
const _notesMaxLines = 4;

/// The largest size that fits [notes] on the paper's lines, so long notes
/// shrink a little instead of running past the last line.
double _fitNotesFontSize(String notes, double maxWidth, TextStyle? Function(double) style, StrutStyle Function(double) strut) {
  const sizes = [16.0, 15.0, 14.0, 13.0];
  for (final size in sizes) {
    final painter = TextPainter(
      text: TextSpan(text: notes, style: style(size)),
      strutStyle: strut(size),
      textDirection: TextDirection.ltr,
      textScaler: TextScaler.noScaling,
    )..layout(maxWidth: maxWidth);
    final lines = painter.computeLineMetrics().length;
    painter.dispose();
    if (lines <= _notesMaxLines) {
      return size;
    }
  }
  return sizes.last;
}

String _displayBackNotes(String notes) {
  final trimmed = notes.trim();
  if (trimmed.isEmpty) {
    return 'No tasting notes yet.';
  }
  // Imported or hand-edited backups can hold longer notes; shorten those.
  if (trimmed.length <= beerNotesMaxLength) {
    return trimmed;
  }
  return '${trimmed.substring(0, beerNotesMaxLength - 3).trimRight()}...';
}

String _displayLastHad(BuildContext context, DateTime? value) {
  if (value == null) {
    return '?';
  }
  final day = formatDay(context, value);
  return hasTimeOfDay(value) ? '$day ${formatCompactTime(context, value)}' : day;
}

List<String> _frontFlavorKeys(BeerEntry beer) {
  final ordered = <String>[];
  for (final key in beer.flavorProfiles) {
    if (availableFlavorProfiles.contains(key) && !ordered.contains(key)) {
      ordered.add(key);
    }
  }
  return ordered.take(3).toList(growable: false);
}

String _flavorAssetFor(String key) => 'assets/flavor-profiles/$key.png';

/// Padding baked around each flavor glow, as a fraction of the icon's size.
/// Must match GLOW_PAD in tool/art/generate_flavor_glows.py.
@visibleForTesting
const double flavorGlowPad = 0.3;

/// The pre-baked glow image for a flavor icon asset.
@visibleForTesting
String flavorGlowAssetFor(String iconAsset) => iconAsset.replaceFirst('assets/flavor-profiles/', 'assets/flavor-profiles/glow/');

double _flavorIconScale(String assetPath) => 1.0;

double _flavorRotation(int index) => switch (index) {
      0 => -0.05,
      1 => 0.035,
      _ => -0.03,
    };

String _flavorSlotLabel(String key) => flavorProfileLabel(key);
