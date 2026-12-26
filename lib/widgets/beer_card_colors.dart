import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:flutter/material.dart';

/// The colours of a beer card, chosen by the beer's type.
///
/// The card art is painted in purple and green. Other types reuse the same
/// files through a colour filter that turns the purple into one colour and the
/// green into another while black, grey and white stay as they are. On the
/// back's paper only the paint splash follows the type.
@immutable
class BeerCardColors {
  const BeerCardColors._({
    required this.title,
    required this.label,
    required this.value,
    required this.backText,
    required this.historyTitle,
    required this.paint,
    this.bannerFilter,
    this.paintFilter,
    this.mugFilter,
    this.backBannerFilter,
    this.splashFilter,
  });

  /// [banner] is the title strip, [accent] the text, tickets and hop. [paint]
  /// is the splatters, glow and lines; it defaults to [banner], but a very dark
  /// banner needs something brighter to show up on the black board.
  factory BeerCardColors._from({required Color banner, required Color accent, Color? paint, bool lightTitle = false}) {
    final title = lightTitle ? const Color(0xFFEBDCBB) : original.title;
    final splash = paint ?? banner;
    return BeerCardColors._(
      title: title,
      historyTitle: title,
      label: Color.lerp(Colors.black, accent, 0.68)!,
      value: accent,
      backText: accent,
      paint: _vivid(splash),
      bannerFilter: ColorFilter.matrix(cardArtMatrix(banner, accent)),
      paintFilter: ColorFilter.matrix(cardArtMatrix(splash, accent)),
      backBannerFilter: ColorFilter.matrix(lightTitle ? cardArtMatrix(banner, accent) : cardArtMatrix(banner, accent, purple: _backPurple)),
      splashFilter: ColorFilter.matrix(cardArtMatrix(_inkFor(splash), accent)),
      mugFilter: ColorFilter.matrix(cardArtMatrix(_vivid(splash), accent, purple: _mugPurple)),
    );
  }

  /// The purple and green the art is painted in.
  static const original = BeerCardColors._(
    title: Color(0xFF1F1410),
    label: Color(0xFF4C6B1F),
    value: Color(0xFF7AA331),
    backText: Color(0xFF96C11F),
    historyTitle: Color(0xFF96C11F),
    paint: Color(0xFF9658D6),
  );

  static final Map<BeerType, BeerCardColors> _byType = {
    BeerType.sour: original,
    BeerType.ipa: BeerCardColors._from(banner: const Color(0xFF5F9A2C), accent: const Color(0xFFB08AE0)),
    BeerType.stout: BeerCardColors._from(banner: const Color(0xFF3D2616), accent: const Color(0xFFC08D52), paint: const Color(0xFF9A6530), lightTitle: true),
    BeerType.porter: BeerCardColors._from(banner: const Color(0xFF6A2230), accent: const Color(0xFFD29A72), paint: const Color(0xFF8E2F42), lightTitle: true),
    BeerType.ale: BeerCardColors._from(banner: const Color(0xFFB03A28), accent: const Color(0xFFD9A441)),
    BeerType.amber: BeerCardColors._from(banner: const Color(0xFFD8841F), accent: const Color(0xFFDD6A30)),
    BeerType.lager: BeerCardColors._from(banner: const Color(0xFF42617F), accent: const Color(0xFF93A9BB)),
    BeerType.pilsner: BeerCardColors._from(banner: const Color(0xFFD6B52C), accent: const Color(0xFF8FB552)),
    BeerType.wheat: BeerCardColors._from(banner: const Color(0xFFD8BF8C), accent: const Color(0xFFD8A94A)),
    BeerType.other: BeerCardColors._from(banner: const Color(0xFF7C858F), accent: const Color(0xFFB9C0C6)),
  };

  static BeerCardColors forType(BeerType type) => _byType[type] ?? original;

  /// The colours for [type], or the original ones when "Card colors by type"
  /// is off in Settings.
  static BeerCardColors of(BuildContext context, BeerType type) {
    final byType = AppSettingsScope.maybeOf(context)?.cardColorsByType ?? true;
    return byType ? forType(type) : original;
  }

  /// The beer's name on the banner.
  final Color title;

  /// "Type:", "ABV:" and the other small headings on the front.
  final Color label;

  /// What follows a [label], flavor names, and the card's buttons.
  final Color value;

  /// Scores, dates and headings on the back's dark board.
  final Color backText;

  /// "Drink history", on its own cloth strip.
  final Color historyTitle;

  /// The type's colour as a bar of paint on a dark board, in Stats.
  final Color paint;

  /// For the front's title strip. Null leaves the art as painted.
  final ColorFilter? bannerFilter;

  /// For everything else that is painted purple and green.
  final ColorFilter? paintFilter;

  /// The filled score mugs, a stronger purple than the rest.
  final ColorFilter? mugFilter;

  /// The back's title strips. Their art is darker than the front's, so they are
  /// brightened to keep the dark titles readable.
  final ColorFilter? backBannerFilter;

  /// The paint splash on the notes paper.
  final ColorFilter? splashFilter;

  static const _backPurple = Color(0xFF5C2478);
  static const _mugPurple = Color(0xFF6600F0);

  /// Dark enough to show up as paint on pale paper.
  static Color _inkFor(Color color) {
    final hsl = HSLColor.fromColor(color);
    return hsl.withLightness(hsl.lightness.clamp(0.0, 0.4)).toColor();
  }

  /// Bright enough for a small icon on the black board.
  static Color _vivid(Color color) {
    final hsv = HSVColor.fromColor(color);
    return hsv.withValue(hsv.value.clamp(0.72, 1.0)).toColor();
  }
}

/// A 4x5 colour matrix that maps the art's [purple] to [purpleTo] and its
/// green to [greenTo], and leaves white (so every grey, and black)
/// unchanged. The defaults are the banner's purple and the tickets' green.
@visibleForTesting
List<double> cardArtMatrix(
  Color purpleTo,
  Color greenTo, {
  Color purple = const Color(0xFF8033A8),
}) {
  List<List<double>> columns(Color a, Color b) => [
        [a.r, b.r, 1],
        [a.g, b.g, 1],
        [a.b, b.b, 1],
      ];
  final to = columns(purpleTo, greenTo);
  final inverse = _invert(columns(purple, const Color(0xFF8C9E2E)));
  double cell(int row, int column) => [for (var i = 0; i < 3; i++) to[row][i] * inverse[i][column]].reduce((a, b) => a + b);
  return [
    for (var row = 0; row < 3; row++) ...[cell(row, 0), cell(row, 1), cell(row, 2), 0, 0],
    0, 0, 0, 1, 0,
  ];
}

List<List<double>> _invert(List<List<double>> m) {
  double minor(int r, int c) {
    final rows = [0, 1, 2]..remove(r);
    final columns = [0, 1, 2]..remove(c);
    return m[rows[0]][columns[0]] * m[rows[1]][columns[1]] - m[rows[0]][columns[1]] * m[rows[1]][columns[0]];
  }

  double cofactor(int r, int c) => ((r + c).isEven ? 1 : -1) * minor(r, c);
  final determinant = m[0][0] * cofactor(0, 0) + m[0][1] * cofactor(0, 1) + m[0][2] * cofactor(0, 2);
  return [
    for (var r = 0; r < 3; r++) [for (var c = 0; c < 3; c++) cofactor(c, r) / determinant],
  ];
}
