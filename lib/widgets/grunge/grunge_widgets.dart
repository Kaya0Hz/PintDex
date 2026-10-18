import 'dart:math' as math;

import 'package:beer_tracker/widgets/grunge/grunge_assets.dart';
import 'package:flutter/material.dart';

/// Cement wall behind a page, matching the home shelf.
/// Stencil face for headers and buttons.
const String stencilFontFamily = 'Black Ops One';

/// Black Ops One covers printable ASCII, Latin accents and smart punctuation;
/// anything rarer comes from Special Elite instead of the platform font.
/// Stencil text is drawn in capitals; screen readers get the original text.
const List<String> stencilFontFallback = ['Special Elite'];

class GrungeBackground extends StatelessWidget {
  const GrungeBackground({super.key, required this.child, this.dim = 0});

  final Widget child;

  /// 0..1 black wash over the cement, for denser screens that need contrast.
  final double dim;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A2A),
        image: DecorationImage(
          image: ResizeImage(const AssetImage(GrungeAssets.cementBackground), width: 1000),
          fit: BoxFit.cover,
          colorFilter: dim > 0 ? ColorFilter.mode(Colors.black.withValues(alpha: dim.clamp(0.0, 1.0)), BlendMode.srcOver) : null,
        ),
      ),
      child: child,
    );
  }
}

/// Paints [asset] as a nine-slice over its whole box, with the fixed slices
/// shrunk by [scale].
///
/// Draws at [scale]x size and fits it back down instead of using
/// `DecorationImage.scale`, which older Flutter versions ignore for
/// `centerSlice` images.
class _NineSlice extends StatelessWidget {
  const _NineSlice({required this.asset, required this.sourceSize, required this.slice, required this.scale});

  final String asset;
  final Size sourceSize;
  final Rect slice;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (!constraints.hasBoundedWidth || !constraints.hasBoundedHeight) {
            return const SizedBox.shrink();
          }
          // Never smaller than the fixed corners, or paintImage asserts; the
          // FittedBox squeezes it back into tiny boxes instead.
          final minWidth = slice.left + (sourceSize.width - slice.right) + 1;
          final minHeight = slice.top + (sourceSize.height - slice.bottom) + 1;
          return FittedBox(
            fit: BoxFit.fill,
            child: SizedBox(
              width: math.max(minWidth, constraints.maxWidth * scale),
              height: math.max(minHeight, constraints.maxHeight * scale),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  image: DecorationImage(
                    image: AssetImage(asset),
                    centerSlice: slice,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Black cracked board with a spray-painted neon frame and optional title.
class GrungePanel extends StatelessWidget {
  const GrungePanel({
    super.key,
    required this.child,
    this.title,
    this.trailing,
    this.tone = NeonTone.green,
    this.padding = defaultPadding,
  });

  final Widget child;

  /// Shown as a [SprayHeader] above [child].
  final String? title;

  /// Sits at the end of the title row, e.g. a [NeonIconButton].
  final Widget? trailing;

  final NeonTone tone;

  /// Space between the panel edge and the content; includes the frame.
  final EdgeInsetsGeometry padding;

  /// Inset of the cracked fill from the outer edge, so it sits inside the paint.
  static const EdgeInsets fillInset = EdgeInsets.fromLTRB(9, 9, 9, 14);

  /// Where the sprayed frame paint ends, measured from the drawn frame assets
  /// (inner paint edge divided by [GrungeAssets.panelFrameScale]).
  static const EdgeInsets frameInset = EdgeInsets.fromLTRB(17, 16, 17, 22);

  /// [frameInset] plus breathing room so content never touches the paint.
  static const EdgeInsets defaultPadding = EdgeInsets.fromLTRB(29, 27, 29, 32);

  @override
  Widget build(BuildContext context) {
    final minSide = GrungeAssets.panelFrameSize / GrungeAssets.panelFrameScale / 2;
    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: minSide, minHeight: minSide),
      child: Stack(
        children: [
          Positioned.fill(
            child: Padding(
              padding: fillInset,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFF101010),
                  borderRadius: BorderRadius.circular(9),
                  image: const DecorationImage(
                    image: AssetImage(GrungeAssets.panelFill),
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: padding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (title != null) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Loose fit: the header keeps its natural width and only
                      // shrinks when the title would collide with [trailing].
                      Flexible(child: SprayHeader(title!, tone: tone == NeonTone.green ? NeonTone.purple : NeonTone.green)),
                      if (trailing != null) ...[const SizedBox(width: 12), trailing!],
                    ],
                  ),
                  const SizedBox(height: 14),
                ],
                child,
              ],
            ),
          ),
          Positioned.fill(
            child: _NineSlice(
              asset: GrungeAssets.panelFrame(tone),
              sourceSize: const Size.square(GrungeAssets.panelFrameSize),
              slice: GrungeAssets.panelSlice,
              scale: GrungeAssets.panelFrameScale,
            ),
          ),
        ],
      ),
    );
  }
}

/// A torn spray-paint stroke with a stencil title on it.
class SprayHeader extends StatelessWidget {
  const SprayHeader(this.text, {super.key, this.tone = NeonTone.purple, this.height = 38});

  final String text;
  final NeonTone tone;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scale = GrungeAssets.bannerSize.height / height;
    final endWidth = GrungeAssets.bannerSlice.left / scale;
    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: endWidth * 2 + 8, minHeight: height, maxHeight: height),
      child: Stack(
        children: [
          Positioned.fill(
            child: _NineSlice(
              asset: GrungeAssets.banner(tone),
              sourceSize: GrungeAssets.bannerSize,
              slice: GrungeAssets.bannerSlice,
              scale: scale,
            ),
          ),
          Padding(
            // Text sits on the painted band, above the drips.
            padding: EdgeInsets.fromLTRB(endWidth * 0.55, height * 0.12, endWidth * 0.55, height * 0.26),
            child: Center(
              widthFactor: 1,
              // LayoutBuilder has no intrinsic size, so keep SprayHeader out of
              // IntrinsicWidth/IntrinsicHeight and dialog titles.
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final label = text.toUpperCase();
                  final style = TextStyle(
                    fontFamily: stencilFontFamily,
                    fontFamilyFallback: stencilFontFallback,
                    fontSize: height * 0.48,
                    height: 1,
                    letterSpacing: 1.2,
                    color: tone.onColor,
                  );
                  final fit = _fitScale(context, label, style, constraints.maxWidth);
                  return Text(
                    label,
                    semanticsLabel: text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style.copyWith(fontSize: style.fontSize! * fit, letterSpacing: style.letterSpacing! * fit),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Smallest scale a title shrinks to before it is ellipsized instead.
  static const double minTextScale = 0.7;

  /// Scale that fits [label] into [maxWidth], so a title that only just
  /// overflows still shows in full; longer titles stop at [minTextScale].
  static double _fitScale(BuildContext context, String label, TextStyle style, double maxWidth) {
    if (!maxWidth.isFinite) return 1;
    final painter = TextPainter(
      text: TextSpan(text: label, style: DefaultTextStyle.of(context).style.merge(style)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    if (width <= maxWidth) return 1;
    // Glyph widths scale linearly with font size; the 2% margin absorbs rounding.
    return math.max(minTextScale, maxWidth / width * 0.98);
  }
}

/// A spray-painted icon from the kit.
class NeonIcon extends StatelessWidget {
  const NeonIcon(this.glyph, {super.key, this.tone = NeonTone.green, this.size = 28, this.semanticLabel});

  final NeonGlyph glyph;
  final NeonTone tone;
  final double size;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 3;
    return Image.asset(
      GrungeAssets.icon(glyph, tone),
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      cacheWidth: math.min(240, (size * dpr).ceil()),
      semanticLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
    );
  }
}

/// [IconButton] showing a [NeonIcon].
class NeonIconButton extends StatelessWidget {
  const NeonIconButton({
    super.key,
    required this.glyph,
    required this.onPressed,
    this.tone = NeonTone.green,
    this.size = 28,
    this.tooltip,
  });

  final NeonGlyph glyph;
  final VoidCallback? onPressed;
  final NeonTone tone;
  final double size;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Opacity(opacity: onPressed == null ? 0.4 : 1, child: NeonIcon(glyph, tone: tone, size: size)),
    );
  }
}

/// Dark stencil button with a neon outline.
class NeonButton extends StatelessWidget {
  const NeonButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.glyph,
    this.tone = NeonTone.green,
    this.filled = false,
    this.expand = false,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final NeonGlyph? glyph;
  final NeonTone tone;

  /// Solid paint background for the primary action on a screen.
  final bool filled;

  /// Stretch to the available width.
  final bool expand;

  /// Shows a spinner instead of the icon and ignores taps.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final paint = tone.color;
    final foreground = filled ? tone.onColor : paint;
    final iconTone = filled ? (tone == NeonTone.green ? NeonTone.purple : NeonTone.green) : tone;
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (busy)
          SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: foreground))
        else if (glyph != null)
          NeonIcon(glyph!, tone: iconTone, size: 24),
        if (busy || glyph != null) const SizedBox(width: 10),
        Flexible(
          child: Text(
            label.toUpperCase(),
            semanticsLabel: label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: stencilFontFamily,
              fontFamilyFallback: stencilFontFallback,
              fontSize: 17,
              letterSpacing: 1.1,
              color: foreground,
            ),
          ),
        ),
      ],
    );

    return Semantics(
      button: true,
      enabled: enabled,
      child: Opacity(
        opacity: enabled || busy ? 1 : 0.45,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: [BoxShadow(color: paint.withValues(alpha: 0.28), blurRadius: 12)],
          ),
          child: Material(
            color: filled ? paint : const Color(0xFF141414),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: paint, width: 2),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: enabled ? onPressed : null,
              splashColor: paint.withValues(alpha: 0.25),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tapered green-to-purple spray line.
class NeonDivider extends StatelessWidget {
  const NeonDivider({super.key, this.height = 10, this.margin = const EdgeInsets.symmetric(vertical: 10)});

  final double height;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: Image.asset(
        GrungeAssets.divider,
        height: height,
        width: double.infinity,
        fit: BoxFit.fill,
        filterQuality: FilterQuality.medium,
        cacheWidth: 960,
        excludeFromSemantics: true,
      ),
    );
  }
}
