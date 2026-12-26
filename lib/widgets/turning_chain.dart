import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// A chain from a pin on the wall to a corner of a card that may be flipping.
///
/// The links are drawn round, not as a flat picture: they turn with the card,
/// crowd together when the chain points at the viewer, and grow toward the
/// near end. The art holds one repeat (two links) seen from [_views] angles.
class TurningChain extends StatelessWidget {
  const TurningChain({super.key, required this.pin, required this.corner, required this.center, required this.flip, required this.turn, this.repeats = 4});

  /// Where the chain starts, on the line the card turns around.
  final Offset pin;

  /// The card's corner while the card is at rest.
  final Offset corner;

  /// The card's middle.
  final Offset center;

  /// The card's flip around [center], and how far along it is.
  final Matrix4 flip;
  final double turn;

  final int repeats;

  static const String asset = 'assets/favorites/chain-turn.webp';
  static const int _views = 24;
  static const double _aspect = 104 / 133;

  @override
  Widget build(BuildContext context) {
    final along = corner - pin;
    final step = along.distance / repeats;
    final linkWidth = step * _aspect;
    final x = corner.dx - center.dx;
    final y = corner.dy - center.dy;
    // How much smaller (above 1) or bigger the corner is drawn.
    final depth = flip.entry(3, 0) * x + flip.entry(3, 1) * y + flip.entry(3, 3);
    final end = center + MatrixUtils.transformPoint(flip, Offset(x, y));
    final span = end - pin;
    final angle = -math.atan2(span.dx, span.dy);

    // Which side of the links faces the viewer.
    final theta = (turn > 0.5 ? turn - 1 : turn) * math.pi;
    final view = math.atan2(along.dy / along.distance * math.sin(theta), math.cos(theta)) / math.pi;
    final frame = (view * _views).round() % _views;

    // Where a point this far along the chain lands on screen, 0 to 1.
    double at(double t) => (t / depth) / ((1 - t) + t / depth);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (var i = 0; i < repeats; i++)
          () {
            final from = at(i / repeats);
            final to = at((i + 1) / repeats);
            final middle = (i + 0.5) / repeats;
            final width = linkWidth / (1 + (depth - 1) * middle);
            // A hair longer, so no seam shows between repeats.
            final height = span.distance * (to - from) + 0.6;
            final spot = pin + span * ((from + to) / 2);
            return Positioned(
              left: spot.dx - width / 2,
              top: spot.dy - height / 2,
              width: width,
              height: height,
              child: Transform.rotate(
                angle: angle,
                child: ClipRect(
                  child: OverflowBox(
                    alignment: Alignment(-1 + 2 * frame / (_views - 1), 0),
                    minWidth: width * _views,
                    maxWidth: width * _views,
                    child: Image.asset(asset, width: width * _views, height: height, fit: BoxFit.fill, filterQuality: FilterQuality.medium, excludeFromSemantics: true),
                  ),
                ),
              ),
            );
          }(),
      ],
    );
  }
}
