import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:beer_tracker/widgets/framed_photo.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// A solid red PNG of [size].
Future<Uint8List> _redPng(Size size) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFF0000));
  final image = await recorder.endRecording().toImage(size.width.toInt(), size.height.toInt());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  return bytes!.buffer.asUint8List();
}

void main() {
  group('panFramedPhoto', () {
    const frame = Size(100, 200);
    // A landscape photo cover-fits by height: 400 x 200 drawn, 300 px spare width.
    const landscape = Size(800, 400);

    test('moves along the axis the photo overflows, by the spare width', () {
      // Dragging right by half the spare width moves from centre to the left edge.
      final next = panFramedPhoto(frame: frame, image: landscape, scale: 1, alignment: Offset.zero, delta: const Offset(150, 0));
      expect(next.dx, closeTo(-1, 1e-9));
      final quarter = panFramedPhoto(frame: frame, image: landscape, scale: 1, alignment: Offset.zero, delta: const Offset(-75, 0));
      expect(quarter.dx, closeTo(0.5, 1e-9));
    });

    test('cannot move along an axis that exactly fits the frame', () {
      final next = panFramedPhoto(frame: frame, image: landscape, scale: 1, alignment: Offset.zero, delta: const Offset(0, 80));
      expect(next.dy, 0);
    });

    test('zooming in makes room to move on both axes', () {
      // At 2x the photo is 800 x 400 in a 100 x 200 frame: 200 px spare height.
      final next = panFramedPhoto(frame: frame, image: landscape, scale: 2, alignment: Offset.zero, delta: const Offset(0, -100));
      expect(next.dy, closeTo(1, 1e-9));
    });

    test('stops at the edges however far it is dragged', () {
      final next = panFramedPhoto(frame: frame, image: landscape, scale: 3, alignment: Offset.zero, delta: const Offset(-5000, 5000));
      expect(next, const Offset(1, -1));
    });

    test('leaves the alignment alone without sizes', () {
      const start = Offset(0.25, -0.5);
      expect(panFramedPhoto(frame: Size.zero, image: landscape, scale: 1, alignment: start, delta: const Offset(40, 40)), start);
      expect(panFramedPhoto(frame: frame, image: Size.zero, scale: 1, alignment: start, delta: const Offset(40, 40)), start);
    });
  });

  test('scale and alignment are clamped to the supported range', () {
    expect(clampFramedPhotoScale(0.2), framedPhotoMinScale);
    expect(clampFramedPhotoScale(9), framedPhotoMaxScale);
    expect(clampFramedPhotoScale(double.nan), framedPhotoMinScale);
    // Old pixel offsets fall back to an edge instead of leaving the frame.
    expect(framedPhotoAlignment(35, -12), const Alignment(1, -1));
  });

  testWidgets('the photo always fills its frame', (tester) async {
    const frame = Size(100, 170);
    for (final photoSize in const [Size(80, 40), Size(40, 120)]) {
      final png = (await tester.runAsync(() => _redPng(photoSize)))!;
      final provider = MemoryImage(png);
      for (final scale in [1.0, 2.0, 3.0]) {
        for (final align in const [Offset(-1, -1), Offset(1, 1), Offset(-1, 1), Offset(0, 0), Offset(0.6, -0.3)]) {
          final key = GlobalKey();
          await tester.pumpWidget(Center(
            child: RepaintBoundary(
              key: key,
              child: SizedBox.fromSize(
                size: frame,
                child: ColoredBox(
                  color: const Color(0xFF0000FF),
                  child: FramedPhoto(image: provider, scale: scale, alignX: align.dx, alignY: align.dy),
                ),
              ),
            ),
          ));
          await tester.runAsync(() => precacheImage(provider, key.currentContext!));
          await tester.pump();
          final pixels = (await tester.runAsync(() async {
            final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
            return (await image.toByteData())!;
          }))!;
          int blue(int x, int y) => pixels.getUint8((y * frame.width.toInt() + x) * 4 + 2);
          for (final (x, y) in [(0, 0), (99, 0), (0, 169), (99, 169), (50, 0), (50, 169), (0, 85), (99, 85), (50, 85)]) {
            expect(blue(x, y), 0, reason: 'background shows at ($x, $y) for $photoSize at ${scale}x, align $align');
          }
        }
      }
    }
  });
}
