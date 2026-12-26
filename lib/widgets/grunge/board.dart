import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'grunge_assets.dart';
import 'grunge_widgets.dart';

/// Cream ink for words on the dark boards, matching the home header.
const Color boardInk = Color(0xFFF4E2BF);
const Color boardInkMuted = Color(0xFFDCD0B8);

/// Purple that stays readable as text on a board.
const Color boardPurple = Color(0xFFB879FF);

TextStyle boardText({Color color = boardInkMuted, double size = 14}) =>
    TextStyle(fontFamily: 'Special Elite', fontSize: size, height: 1.35, color: color);

/// A picture a section is painted on, with its height for a width of 1.
class BoardArt {
  const BoardArt(this.asset, this.ratio);

  final String asset;
  final double ratio;

  /// The card boards. Splashes are faint in the middle, where the words go.
  static const List<BoardArt> boards = [
    BoardArt('assets/settings/board-1.webp', 1332 / 776),
    BoardArt('assets/settings/board-2.webp', 1311 / 776),
    BoardArt('assets/settings/board-3.webp', 1120 / 776),
    BoardArt('assets/settings/board-4.webp', 1117 / 776),
    BoardArt('assets/settings/board-5.webp', 1123 / 776),
  ];

  static const BoardArt chalkboard = BoardArt('assets/stats/chalkboard.webp', 1000 / 776);
}

/// The name of a page, in glowing green stencil letters.
class PageTitle extends StatelessWidget {
  const PageTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    final green = NeonTone.green.color;
    return Semantics(
      header: true,
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontFamily: stencilFontFamily,
          fontFamilyFallback: stencilFontFallback,
          fontSize: 30,
          letterSpacing: 2,
          color: green,
          shadows: [
            Shadow(color: green.withValues(alpha: 0.55), blurRadius: 14),
            const Shadow(color: Colors.black, blurRadius: 2, offset: Offset(0, 2)),
          ],
        ),
      ),
    );
  }
}

/// One group on a page: a board with its name stencilled on it.
class BoardSection extends StatelessWidget {
  const BoardSection({super.key, required this.board, required this.child, this.title, this.tone = NeonTone.green, this.subtitle, this.danger = false, this.padding = const EdgeInsets.fromLTRB(24, 24, 24, 26)});

  final BoardArt board;
  final NeonTone tone;
  final String? title;
  final String? subtitle;
  final Widget child;
  final bool danger;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Stack(
        key: title == null ? null : ValueKey('section-$title'),
        children: [
          Positioned.fill(child: BoardBackdrop(board)),
          Padding(
            padding: padding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (title != null) ...[
                  StencilTitle(title!, color: danger ? const Color(0xFFF0503F) : (tone == NeonTone.green ? tone.color : boardPurple)),
                  const SizedBox(height: 10),
                ],
                if (subtitle != null) ...[Text(subtitle!, style: boardText()), const SizedBox(height: 12)],
                child,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Board art at its own proportions, never stretched: the top of the picture
/// hangs from the top edge and fades into its bottom, which sits on the
/// bottom edge, so a section of any height keeps the whole frame.
class BoardBackdrop extends StatelessWidget {
  const BoardBackdrop(this.board, {super.key});

  final BoardArt board;

  @override
  Widget build(BuildContext context) {
    Widget art(Alignment alignment) => Image.asset(board.asset, fit: BoxFit.fitWidth, alignment: alignment, filterQuality: FilterQuality.medium, excludeFromSemantics: true);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF121211),
        borderRadius: BorderRadius.circular(5),
        boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 8, offset: Offset(0, 5))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final artHeight = constraints.maxWidth * board.ratio;
            // Stop above the bottom frame, which the other copy draws.
            final topHeight = math.min(constraints.maxHeight - 18, artHeight - 40);
            return Stack(
              children: [
                Positioned(left: 0, right: 0, bottom: 0, height: math.min(constraints.maxHeight, artHeight), child: art(Alignment.bottomCenter)),
                if (topHeight > 0)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: topHeight,
                    child: ShaderMask(
                      blendMode: BlendMode.dstIn,
                      shaderCallback: (rect) => LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: const [Colors.white, Colors.white, Colors.transparent],
                        stops: [0, math.max(0, 1 - 40 / topHeight), 1],
                      ).createShader(rect),
                      child: art(Alignment.topCenter),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// A section's name in stencil letters; it shrinks to stay on one line.
class StencilTitle extends StatelessWidget {
  const StencilTitle(this.title, {super.key, required this.color});

  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          title.toUpperCase(),
          maxLines: 1,
          style: TextStyle(
            fontFamily: stencilFontFamily,
            fontFamilyFallback: stencilFontFallback,
            fontSize: 22,
            letterSpacing: 1.5,
            color: color,
            shadows: const [Shadow(color: Colors.black, blurRadius: 2, offset: Offset(0, 2))],
          ),
        ),
      ),
    );
  }
}

/// Thin line between two rows.
class BoardLine extends StatelessWidget {
  const BoardLine({super.key});

  @override
  Widget build(BuildContext context) => const Divider(height: 9, thickness: 1, color: Color(0x1CF4E2BF));
}

/// A brushed bar of paint in any colour, lying down or [upright]. Its ragged
/// ends keep their shape; under [minLength] there is no room for them, and it
/// is a plain dab of colour.
class PaintBar extends StatelessWidget {
  const PaintBar({super.key, required this.color, this.thickness = 16, this.length, this.upright = false});

  final Color color;
  final double thickness;

  /// Null fills the width it is given.
  final double? length;
  final bool upright;

  static const double minLength = 12;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final room = upright ? constraints.maxHeight : constraints.maxWidth;
        if (math.min(length ?? room, room) < minLength) {
          return Container(width: upright ? thickness : length, height: upright ? length : thickness, color: color);
        }
        return _brushed();
      },
    );
  }

  Widget _brushed() {
    // The art is 400 x 91, painted in greys.
    final scale = 91 / thickness;
    final end = math.min(24 / scale, minLength / 2 - 0.2);
    final long = 400 / scale;
    final slice = upright ? Rect.fromLTRB(0, end, thickness, long - end) : Rect.fromLTRB(end, 0, long - end, thickness);
    return Container(
      width: upright ? thickness : length,
      height: upright ? length : thickness,
      decoration: BoxDecoration(
        image: DecorationImage(
          image: AssetImage(upright ? 'assets/stats/column.png' : 'assets/stats/bar.png'),
          scale: scale,
          fit: BoxFit.fill,
          centerSlice: slice,
          colorFilter: ColorFilter.mode(color, BlendMode.modulate),
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}

/// The paints a [PaintStrip] comes in, each with a text color that reads on it.
enum StripPaint {
  green('assets/settings/strip-green.png', Color(0xFF14120C)),
  purple('assets/settings/strip-purple.png', Color(0xFFF6ECD8)),
  red('assets/settings/strip-red.png', Color(0xFFF6ECD8)),
  off('assets/settings/strip-off.png', boardInkMuted);

  const StripPaint(this.asset, this.text);

  final String asset;
  final Color text;
}

/// A brushed strip of paint. Only its plain middle grows with the width; the
/// ragged ends keep their shape.
class PaintStrip extends StatelessWidget {
  const PaintStrip({super.key, required this.label, required this.paint, required this.onTap, this.selected});

  final String label;
  final StripPaint paint;
  /// Null switches it off: it then looks unpainted.
  final VoidCallback? onTap;

  /// Null for a plain button.
  final bool? selected;

  static const double _height = 44;
  static const double _scale = 141 / _height;

  @override
  Widget build(BuildContext context) {
    final paint = onTap == null ? StripPaint.off : this.paint;
    return Semantics(
      button: true,
      enabled: onTap != null,
      selected: selected,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: _height),
            padding: const EdgeInsets.fromLTRB(10, 9, 10, 6),
            decoration: BoxDecoration(
              image: DecorationImage(
                image: AssetImage(paint.asset),
                scale: _scale,
                fit: BoxFit.fill,
                centerSlice: const Rect.fromLTRB(40 / _scale, 40 / _scale, 580 / _scale, 100 / _scale),
                filterQuality: FilterQuality.medium,
              ),
            ),
            child: Center(
              heightFactor: 1,
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: boardText(color: onTap == null ? paint.text.withValues(alpha: 0.45) : paint.text, size: 15.5)),
            ),
          ),
        ),
      ),
    );
  }
}
