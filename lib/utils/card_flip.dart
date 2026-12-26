import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Half the thickness of a card's board, for a card 420 wide.
const double cardHalfDepth = 9;

/// The flip as a board with some thickness turning around its middle.
///
/// [turn] goes from 0 (front) to 1 (back). The result places something flat on
/// the side that faces the viewer, and is meant for a [Transform] around the
/// card's center. It changes nothing at 0 and 1.
Matrix4 cardFlipTransform(double turn, {double cardWidth = 420}) {
  if (turn <= 0 || turn >= 1) {
    return Matrix4.identity();
  }
  final depth = cardHalfDepth * cardWidth / 420;
  return _flipSpace(turn > 0.5 ? turn + 1 : turn, cardWidth)..translate(0.0, 0.0, -depth);
}

/// Places a strip, `2 * cardHalfDepth` wide, on the edge of a 420 wide board
/// that shows during the flip.
Matrix4 cardEdgeTransform(double turn) => _flipSpace(turn, 420)
  ..translate(210.0)
  ..rotateY(math.pi / 2);

/// The middle of the board, pushed back so its near side starts on the screen.
Matrix4 _flipSpace(double turn, double cardWidth) => Matrix4.identity()
  ..setEntry(3, 2, 0.0012 * 420 / cardWidth)
  ..translate(0.0, 0.0, cardHalfDepth * cardWidth / 420)
  ..rotateY(turn * math.pi);
