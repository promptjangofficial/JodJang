// Draws every picture on one sheet, to look at without a device:
//   flutter test tool/art/sheet_test.dart   ->  build/shots/art.png
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/art/marks.dart';
import 'package:jodjang/art/pictures.dart';
import 'package:jodjang/data/wallet_brand.dart';
import 'package:jodjang/theme/app_theme.dart';
import 'package:jodjang/theme/tokens.dart';

Future<void> shoot(
  WidgetTester tester,
  Widget sheet,
  String name,
  Size size,
) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final key = GlobalKey();
  await tester.pumpWidget(RepaintBoundary(key: key, child: sheet));
  await tester.pump();
  await tester.runAsync(() async {
    final box =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await box.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('build/shots/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  testWidgets('pictures', (tester) async {
    Widget half(AppColors c) => Expanded(
      child: Theme(
        data: appTheme(c),
        child: ColoredBox(
          color: c.bg,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final k in allPictures) Art(k, size: 72, tinted: true),
              ],
            ),
          ),
        ),
      ),
    );
    await shoot(
      tester,
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(children: [half(AppColors.light), half(AppColors.night)]),
      ),
      'art',
      const Size(1160, 1500),
    );
  });

  // Every mark in the sizes it is used in   ->  build/shots/marks.png
  testWidgets('marks', (tester) async {
    Widget half(AppColors c) => Expanded(
      child: ColoredBox(
        color: c.surface,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (final size in const [96.0, 48.0, 24.0])
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final b in WalletBrand.values) Mark(b, size: size),
                ],
              ),
          ],
        ),
      ),
    );
    await shoot(
      tester,
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(children: [half(AppColors.light), half(AppColors.night)]),
      ),
      'marks',
      const Size(1500, 480),
    );
  });
}
