import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// The card's photo frame, in card design units: the frame art fills a
/// 180 x 304 box and the photo shows through its window, inset 20 on every
/// side (140 x 264). The editor draws the same frame, so what is framed there
/// is what the card shows.
const double photoFrameWidth = 180;
const double photoFrameHeight = 304;
const double photoFrameInset = 20;
const String photoFrameAsset = 'assets/cards/shared/rectangle-photoframev2.png';

/// Smallest and largest zoom for a beer photo inside its frame.
const double framedPhotoMinScale = 1.0;
const double framedPhotoMaxScale = 3.0;

/// A photo cropped to fill its frame, zoomed by [scale] and panned by
/// [alignX]/[alignY] (each -1..1, 0 = centred, ±1 = showing that edge).
///
/// The photo is cover-fitted with that alignment and zoomed about the same
/// point, so it always fills the frame whatever the values are. The values are
/// relative to the frame, so the editor and the card show the same framing at
/// different sizes. Out-of-range values (e.g. from old pixel offsets) are
/// clamped.
class FramedPhoto extends StatelessWidget {
  const FramedPhoto({
    super.key,
    required this.image,
    this.scale = 1,
    this.alignX = 0,
    this.alignY = 0,
    this.filterQuality = FilterQuality.medium,
    this.errorBuilder,
  });

  final ImageProvider image;
  final double scale;
  final double alignX;
  final double alignY;
  final FilterQuality filterQuality;
  final ImageErrorWidgetBuilder? errorBuilder;

  @override
  Widget build(BuildContext context) {
    final alignment = framedPhotoAlignment(alignX, alignY);
    return ClipRect(
      child: Transform.scale(
        scale: clampFramedPhotoScale(scale),
        alignment: alignment,
        child: Image(
          image: image,
          fit: BoxFit.cover,
          alignment: alignment,
          filterQuality: filterQuality,
          errorBuilder: errorBuilder,
        ),
      ),
    );
  }
}

double clampFramedPhotoScale(double scale) =>
    scale.isFinite ? scale.clamp(framedPhotoMinScale, framedPhotoMaxScale).toDouble() : framedPhotoMinScale;

double _clampAlign(double value) => value.isFinite ? value.clamp(-1.0, 1.0).toDouble() : 0.0;

Alignment framedPhotoAlignment(double alignX, double alignY) => Alignment(_clampAlign(alignX), _clampAlign(alignY));

/// The alignment after dragging the photo by [delta] (in frame pixels).
///
/// With cover fit and the zoom anchored at the alignment point, the photo's
/// left edge sits at `(a + 1) / 2 * (frame - scale * coverWidth)`, so moving
/// it by dx changes `a` by `-2 * dx / (scale * coverWidth - frame)`. When the
/// zoomed photo is no wider (or taller) than the frame it cannot move that way.
Offset panFramedPhoto({
  required Size frame,
  required Size image,
  required double scale,
  required Offset alignment,
  required Offset delta,
}) {
  if (frame.isEmpty || image.isEmpty) return alignment;
  final cover = math.max(frame.width / image.width, frame.height / image.height);
  final s = clampFramedPhotoScale(scale);
  final excessX = s * image.width * cover - frame.width;
  final excessY = s * image.height * cover - frame.height;
  final x = excessX > 0.5 ? alignment.dx - 2 * delta.dx / excessX : alignment.dx;
  final y = excessY > 0.5 ? alignment.dy - 2 * delta.dy / excessY : alignment.dy;
  return Offset(_clampAlign(x), _clampAlign(y));
}
