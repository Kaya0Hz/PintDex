import 'package:flutter/widgets.dart';

/// The thin lightning divider in the counter tiles.
///
/// It is drawn far smaller across than its art but barely smaller in height,
/// which the GPU's scaling blurs badly. So it is decoded at exactly the size
/// it is drawn, and needs no scaling at all.
class LightningRule extends StatelessWidget {
  const LightningRule(this.asset, {super.key, required this.height});

  final String asset;
  final double height;

  @override
  Widget build(BuildContext context) {
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = (constraints.maxWidth * pixelRatio).round();
          final tall = (height * pixelRatio).round();
          if (width <= 0 || tall <= 0) {
            return const SizedBox.shrink();
          }
          return Image.asset(asset, fit: BoxFit.fill, filterQuality: FilterQuality.medium, cacheWidth: width, cacheHeight: tall);
        },
      ),
    );
  }
}
