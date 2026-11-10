import 'package:beer_tracker/widgets/lightning_rule.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('decodes at exactly the size it is drawn, so nothing rescales it', (tester) async {
    tester.view.physicalSize = const Size(400, 400) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(
      home: Center(child: SizedBox(width: 80, child: LightningRule('assets/lightning-green.png', height: 8))),
    ));

    final image = tester.widget<Image>(find.byType(Image)).image as ResizeImage;
    expect(image.width, 240);
    expect(image.height, 24);
    expect(tester.getSize(find.byType(LightningRule)), const Size(80, 8));
  });
}
