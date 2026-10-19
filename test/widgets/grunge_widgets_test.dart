import 'dart:io';
import 'dart:ui' as ui;

import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/widgets/grunge/grunge.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child) {
  return MaterialApp(
    theme: buildPintDexTheme(ThemePreset.rusticPub),
    home: Scaffold(body: Center(child: SizedBox(width: 360, child: child))),
  );
}

/// The laid-out paragraph under a [Text], past any semantics wrapper.
RenderParagraph _paragraph(WidgetTester tester, Finder text) =>
    tester.renderObject<RenderParagraph>(find.descendant(of: text, matching: find.byType(RichText)));

String? _assetName(Image image) {
  final provider = image.image;
  if (provider is AssetImage) return provider.assetName;
  if (provider is ResizeImage && provider.imageProvider is AssetImage) {
    return (provider.imageProvider as AssetImage).assetName;
  }
  return null;
}

Set<String> _decorationAssets(WidgetTester tester) {
  final names = <String>{};
  for (final box in tester.widgetList<DecoratedBox>(find.byType(DecoratedBox))) {
    final decoration = box.decoration;
    if (decoration is! BoxDecoration || decoration.image == null) continue;
    final image = decoration.image!.image;
    if (image is AssetImage) names.add(image.assetName);
    if (image is ResizeImage && image.imageProvider is AssetImage) {
      names.add((image.imageProvider as AssetImage).assetName);
    }
  }
  return names;
}

void main() {
  group('NeonTone', () {
    test('has distinct paint and text colours', () {
      expect(NeonTone.green.color, isNot(NeonTone.purple.color));
      for (final tone in NeonTone.values) {
        expect(tone.onColor, isNot(tone.color));
      }
    });
  });

  group('GrungeAssets', () {
    test('builds icon, banner and frame paths per tone', () {
      expect(GrungeAssets.icon(NeonGlyph.camera, NeonTone.green), 'assets/ui/icon-camera-green.png');
      expect(GrungeAssets.banner(NeonTone.purple), 'assets/ui/banner-purple.png');
      expect(GrungeAssets.panelFrame(NeonTone.green), 'assets/ui/panel-frame-green.png');
    });

    test('lists every icon in both tones without duplicates', () {
      final all = GrungeAssets.all;
      expect(all.toSet().length, all.length);
      expect(all.where((p) => p.contains('/icon-')).length, NeonGlyph.values.length * NeonTone.values.length);
    });

    test('slices sit inside their source images', () {
      const frame = Rect.fromLTWH(0, 0, GrungeAssets.panelFrameSize, GrungeAssets.panelFrameSize);
      expect(frame.contains(GrungeAssets.panelSlice.topLeft), isTrue);
      expect(frame.contains(GrungeAssets.panelSlice.bottomRight), isTrue);
      final banner = Offset.zero & GrungeAssets.bannerSize;
      expect(banner.contains(GrungeAssets.bannerSlice.topLeft), isTrue);
      expect(banner.contains(GrungeAssets.bannerSlice.bottomRight), isTrue);
    });
  });

  group('GrungeBackground', () {
    testWidgets('paints the cement wall behind its child', (tester) async {
      await tester.pumpWidget(_host(const GrungeBackground(child: Text('inside'))));
      expect(find.text('inside'), findsOneWidget);
      expect(_decorationAssets(tester), contains(GrungeAssets.cementBackground));
    });

    testWidgets('dims the wall when asked', (tester) async {
      await tester.pumpWidget(_host(const GrungeBackground(dim: 0.5, child: SizedBox(height: 20))));
      final box = tester.widget<DecoratedBox>(find.byType(DecoratedBox).first);
      expect((box.decoration as BoxDecoration).image!.colorFilter, isNotNull);
    });
  });

  group('GrungePanel', () {
    for (final tone in NeonTone.values) {
      testWidgets('renders ${tone.name} frame, fill, title and child', (tester) async {
        await tester.pumpWidget(_host(GrungePanel(tone: tone, title: 'Ratings', child: const Text('body'))));
        expect(find.text('body'), findsOneWidget);
        expect(find.text('RATINGS'), findsOneWidget);
        final assets = _decorationAssets(tester);
        expect(assets, contains(GrungeAssets.panelFrame(tone)));
        expect(assets, contains(GrungeAssets.panelFill));
        // The header uses the opposite tone so it stands out from the frame.
        final other = tone == NeonTone.green ? NeonTone.purple : NeonTone.green;
        expect(assets, contains(GrungeAssets.banner(other)));
      });
    }

    testWidgets('omits the header without a title', (tester) async {
      await tester.pumpWidget(_host(const GrungePanel(child: Text('body'))));
      expect(find.byType(SprayHeader), findsNothing);
    });

    testWidgets('frame never blocks taps on content', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(GrungePanel(
          title: 'Tap',
          trailing: NeonIconButton(glyph: NeonGlyph.edit, tooltip: 'Edit', onPressed: () => taps++),
          child: TextButton(onPressed: () => taps++, child: const Text('Go')),
        )),
      );
      await tester.tap(find.text('Go'));
      await tester.tap(find.byTooltip('Edit'));
      expect(taps, 2);
    });

    testWidgets('keeps a minimum size so the corners never overlap', (tester) async {
      await tester.pumpWidget(_host(const Align(alignment: Alignment.topLeft, child: GrungePanel(padding: EdgeInsets.zero, child: SizedBox.shrink()))));
      final size = tester.getSize(find.byType(GrungePanel));
      expect(size.width, greaterThanOrEqualTo(80));
      expect(size.height, greaterThanOrEqualTo(80));
    });

    for (final tone in NeonTone.values) {
      testWidgets('frameInset covers the ${tone.name} frame paint', (tester) async {
        // Inner edge of the paint along the middle row/column, in logical pixels.
        final inset = await tester.runAsync(() async {
          final bytes = File(GrungeAssets.panelFrame(tone)).readAsBytesSync();
          final codec = await ui.instantiateImageCodec(bytes);
          final image = (await codec.getNextFrame()).image;
          final data = (await image.toByteData())!;
          final w = image.width;
          final h = image.height;
          bool opaque(int x, int y) => data.getUint8((y * w + x) * 4 + 3) > 128;
          int innerEdge(int Function(int) x, int Function(int) y) {
            var i = 0;
            while (!opaque(x(i), y(i))) {
              i++;
            }
            while (opaque(x(i), y(i))) {
              i++;
            }
            return i;
          }

          const scale = GrungeAssets.panelFrameScale;
          return EdgeInsets.fromLTRB(
            innerEdge((i) => i, (_) => h ~/ 2) / scale,
            innerEdge((_) => w ~/ 2, (i) => i) / scale,
            innerEdge((i) => w - 1 - i, (_) => h ~/ 2) / scale,
            innerEdge((_) => w ~/ 2, (i) => h - 1 - i) / scale,
          );
        });
        const frame = GrungePanel.frameInset;
        expect(frame.left, greaterThanOrEqualTo(inset!.left));
        expect(frame.top, greaterThanOrEqualTo(inset.top));
        expect(frame.right, greaterThanOrEqualTo(inset.right));
        expect(frame.bottom, greaterThanOrEqualTo(inset.bottom));
      });
    }

    testWidgets('title with a trailing action keeps its natural width', (tester) async {
      await tester.pumpWidget(_host(const UnconstrainedBox(child: SprayHeader('Panel green', tone: NeonTone.purple))));
      final natural = tester.getSize(find.byType(SprayHeader)).width;

      Widget panelAt(double width) => MaterialApp(
            theme: buildPintDexTheme(ThemePreset.rusticPub),
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: width,
                  child: GrungePanel(
                    title: 'Panel green',
                    trailing: NeonIconButton(glyph: NeonGlyph.edit, onPressed: () {}),
                    child: const SizedBox(height: 20),
                  ),
                ),
              ),
            ),
          );

      // Phone width: plenty of room, so the title must not be squeezed.
      await tester.pumpWidget(panelAt(412));
      expect(tester.getSize(find.byType(SprayHeader)).width, moreOrLessEquals(natural));

      // Too narrow: the title gives way to the action instead of overflowing.
      await tester.pumpWidget(panelAt(240));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(SprayHeader)).width, lessThan(natural));
    });

    testWidgets('default padding keeps content clear of the frame paint', (tester) async {
      const frame = GrungePanel.frameInset;
      const padding = GrungePanel.defaultPadding;
      expect(padding.left - frame.left, greaterThanOrEqualTo(8));
      expect(padding.top - frame.top, greaterThanOrEqualTo(8));
      expect(padding.right - frame.right, greaterThanOrEqualTo(8));
      expect(padding.bottom - frame.bottom, greaterThanOrEqualTo(8));

      await tester.pumpWidget(_host(const GrungePanel(child: SizedBox(key: Key('content'), height: 40))));
      final panel = tester.getRect(find.byType(GrungePanel));
      final content = tester.getRect(find.byKey(const Key('content')));
      expect(content.left - panel.left, greaterThanOrEqualTo(frame.left + 8));
      expect(panel.right - content.right, greaterThanOrEqualTo(frame.right + 8));
    });
  });

  testWidgets('nine-slice art paints at any size once decoded', (tester) async {
    // paintImage asserts when a box is smaller than the fixed corners, but
    // only once the image has decoded, so decode first and then paint tiny.
    await tester.pumpWidget(_host(const SizedBox.shrink()));
    final context = tester.element(find.byType(SizedBox).last);
    await tester.runAsync(() async {
      for (final tone in NeonTone.values) {
        await precacheImage(AssetImage(GrungeAssets.panelFrame(tone)), context);
        await precacheImage(AssetImage(GrungeAssets.banner(tone)), context);
      }
    });

    for (final size in [const Size(1, 1), const Size(40, 40), const Size(80, 80), const Size(300, 30)]) {
      for (final tone in NeonTone.values) {
        await tester.pumpWidget(
          _host(Align(
            alignment: Alignment.topLeft,
            child: OverflowBox(
              minWidth: size.width,
              maxWidth: size.width,
              minHeight: size.height,
              maxHeight: size.height,
              child: Stack(
                children: [
                  GrungePanel(tone: tone, padding: EdgeInsets.zero, child: const SizedBox.shrink()),
                  SprayHeader('x', tone: tone, height: 12),
                ],
              ),
            ),
          )),
        );
        expect(tester.takeException(), isNull, reason: '$size ${tone.name}');
      }
    }
  });

  group('SprayHeader', () {
    testWidgets('uses the requested tone and height', (tester) async {
      await tester.pumpWidget(_host(const Align(alignment: Alignment.centerLeft, child: SprayHeader('Flavors', tone: NeonTone.green, height: 44))));
      expect(find.text('FLAVORS'), findsOneWidget);
      expect(tester.getSize(find.byType(SprayHeader)).height, 44);
      expect(_decorationAssets(tester), contains(GrungeAssets.banner(NeonTone.green)));
      final text = tester.widget<Text>(find.text('FLAVORS'));
      expect(text.semanticsLabel, 'Flavors');
      expect(text.style?.fontFamily, stencilFontFamily);
      expect(text.style?.color, NeonTone.green.onColor);
    });

    testWidgets('ellipsizes long titles instead of overflowing', (tester) async {
      await tester.pumpWidget(_host(const SprayHeader('An extremely long header that will not fit in the space available here')));
      expect(tester.takeException(), isNull);
      final label = find.textContaining('AN EXTREMELY LONG HEADER');
      expect(tester.widget<Text>(label).style?.fontSize, closeTo(38 * 0.48 * SprayHeader.minTextScale, 0.001));
      expect(_paragraph(tester, label).didExceedMaxLines, isTrue);
    });

    testWidgets('keeps its full size when the title fits', (tester) async {
      await tester.pumpWidget(_host(const Align(alignment: Alignment.centerLeft, child: SprayHeader('Ratings', height: 40))));
      expect(tester.widget<Text>(find.text('RATINGS')).style?.fontSize, 40 * 0.48);
    });

    testWidgets('shrinks a title that only just overflows so it shows in full', (tester) async {
      const label = 'SUNSET HAZY IPA';
      Widget header({double? width}) => MaterialApp(
            theme: buildPintDexTheme(ThemePreset.rusticPub),
            home: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: width == null
                    ? const UnconstrainedBox(child: SprayHeader('Sunset Hazy IPA', height: 34))
                    : SizedBox(width: width, child: const SprayHeader('Sunset Hazy IPA', height: 34)),
              ),
            ),
          );
      await tester.pumpWidget(header());
      final natural = tester.getSize(find.byType(SprayHeader)).width;
      final textWidth = tester.getSize(find.text(label)).width;

      // Leave the text 85% of the room it needs.
      await tester.pumpWidget(header(width: natural - textWidth * 0.15));
      final fontSize = tester.widget<Text>(find.text(label)).style!.fontSize!;
      expect(fontSize, lessThan(34 * 0.48));
      expect(fontSize, greaterThanOrEqualTo(34 * 0.48 * SprayHeader.minTextScale));
      expect(_paragraph(tester, find.text(label)).didExceedMaxLines, isFalse);
      expect(tester.takeException(), isNull);
    });
  });

  group('NeonIcon', () {
    testWidgets('loads the glyph asset at the requested size', (tester) async {
      await tester.pumpWidget(_host(const NeonIcon(NeonGlyph.camera, tone: NeonTone.purple, size: 32)));
      final image = tester.widget<Image>(find.byType(Image));
      expect(_assetName(image), GrungeAssets.icon(NeonGlyph.camera, NeonTone.purple));
      expect(image.width, 32);
      expect(image.height, 32);
    });

    testWidgets('caps decode width at the source size', (tester) async {
      await tester.pumpWidget(_host(const NeonIcon(NeonGlyph.add, size: 200)));
      final image = tester.widget<Image>(find.byType(Image));
      final provider = image.image as ResizeImage;
      expect(provider.width, lessThanOrEqualTo(240));
    });

    testWidgets('is hidden from semantics unless labelled', (tester) async {
      await tester.pumpWidget(_host(const NeonIcon(NeonGlyph.clock)));
      expect(tester.widget<Image>(find.byType(Image)).excludeFromSemantics, isTrue);
      await tester.pumpWidget(_host(const NeonIcon(NeonGlyph.clock, semanticLabel: 'Last drank')));
      expect(find.bySemanticsLabel('Last drank'), findsOneWidget);
    });
  });

  group('NeonIconButton', () {
    testWidgets('calls onPressed and shows its tooltip', (tester) async {
      var pressed = false;
      await tester.pumpWidget(_host(NeonIconButton(glyph: NeonGlyph.tune, tooltip: 'Settings', onPressed: () => pressed = true)));
      await tester.tap(find.byTooltip('Settings'));
      expect(pressed, isTrue);
    });

    testWidgets('fades out when disabled', (tester) async {
      await tester.pumpWidget(_host(const NeonIconButton(glyph: NeonGlyph.tune, onPressed: null)));
      expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, lessThan(1));
    });
  });

  group('NeonButton', () {
    testWidgets('shows label and icon and handles taps', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_host(NeonButton(label: 'Save beer', glyph: NeonGlyph.save, onPressed: () => taps++)));
      expect(find.text('SAVE BEER'), findsOneWidget);
      expect(tester.widget<Text>(find.text('SAVE BEER')).semanticsLabel, 'Save beer');
      expect(find.byType(NeonIcon), findsOneWidget);
      await tester.tap(find.byType(NeonButton));
      expect(taps, 1);
    });

    testWidgets('ignores taps when disabled', (tester) async {
      await tester.pumpWidget(_host(const NeonButton(label: 'Nope', onPressed: null)));
      await tester.tap(find.byType(NeonButton));
      expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, lessThan(1));
    });

    testWidgets('shows a spinner and ignores taps while busy', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_host(NeonButton(label: 'Saving', glyph: NeonGlyph.save, busy: true, onPressed: () => taps++)));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(NeonIcon), findsNothing);
      await tester.tap(find.byType(NeonButton));
      expect(taps, 0);
    });

    testWidgets('filled buttons use paint colour with readable text', (tester) async {
      await tester.pumpWidget(_host(NeonButton(label: 'Go', filled: true, tone: NeonTone.purple, onPressed: () {})));
      final material = tester.widget<Material>(find.descendant(of: find.byType(NeonButton), matching: find.byType(Material)));
      expect(material.color, NeonTone.purple.color);
      expect(tester.widget<Text>(find.text('GO')).style?.color, NeonTone.purple.onColor);
    });

    testWidgets('expand stretches to the available width', (tester) async {
      await tester.pumpWidget(_host(NeonButton(label: 'Wide', expand: true, onPressed: () {})));
      expect(tester.getSize(find.byType(NeonButton)).width, 360);
    });
  });

  group('NeonDivider', () {
    testWidgets('fills the width at the given height', (tester) async {
      await tester.pumpWidget(_host(const NeonDivider(height: 8, margin: EdgeInsets.zero)));
      final image = tester.widget<Image>(find.byType(Image));
      expect(_assetName(image), GrungeAssets.divider);
      expect(tester.getSize(find.byType(Image)), const Size(360, 8));
    });
  });
}
