import 'package:beer_tracker/models/beer_entry.dart';
import 'package:flutter/material.dart';

class BeerBottleRating extends StatelessWidget {
  const BeerBottleRating({
    super.key,
    required this.value,
    required this.onChanged,
    this.size = 34,
    this.spacing = 8,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final double size;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    const active = Color(0xFFD1A14A);
    const inactive = Color(0xFF6E6255);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(beerRatingMax, (index) {
        final bottleValue = index + 1;
        final selected = bottleValue <= value;
        return Padding(
          padding: EdgeInsets.only(right: index == beerRatingMax - 1 ? 0 : spacing),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => onChanged(bottleValue),
            child: SizedBox(
              width: size,
              height: size * 1.24,
              child: Opacity(
                opacity: selected ? 1 : 0.56,
                child: ColorFiltered(
                  colorFilter: ColorFilter.mode(
                    selected ? active : inactive,
                    BlendMode.modulate,
                  ),
                  child: Image.asset(
                    'assets/beer-icon.png',
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                    cacheWidth: 150,
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}
