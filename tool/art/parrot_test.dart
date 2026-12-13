// The parrot's poses, the jars and the landscape on one sheet:
//   flutter test tool/art/parrot_test.dart   ->  build/shots/parrot.png
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/art/jar.dart';
import 'package:jodjang/art/landscape.dart';
import 'package:jodjang/art/parrot.dart';
import 'package:jodjang/theme/app_theme.dart';
import 'package:jodjang/theme/tokens.dart';

import 'sheet_test.dart' show shoot;

void main() {
  testWidgets('parrot', (tester) async {
    await shoot(
      tester,
      Theme(
        data: appTheme(AppColors.light),
        child: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ColoredBox(
              color: AppColors.light.bg,
              child: Column(
                children: [
                  Wrap(
                    children: [
                      for (final p in ParrotPose.values)
                        Parrot(size: 120, pose: p),
                      const Parrot(size: 120, clinging: true),
                      const Parrot(
                        size: 120,
                        facesLeft: true,
                        look: Offset(1, 0.6),
                      ),
                      const Parrot(
                        size: 120,
                        pose: ParrotPose.flying,
                        coin: true,
                      ),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (final (i, l) in [0.0, 0.04, 0.2, 0.5, 1.0].indexed)
                        Jar(
                          level: l,
                          lid: jarLids[i],
                          picture: [
                            'cash',
                            'bank',
                            'eWallet',
                            'savings',
                            'credit',
                          ][i],
                          width: 90,
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  for (final pair in [
                    DayPart.values.take(2),
                    DayPart.values.skip(2),
                  ])
                    SizedBox(
                      height: 300,
                      child: Row(
                        children: [
                          for (final p in pair)
                            Expanded(
                              child: Landscape(
                                part: p,
                                rise: const AlwaysStoppedAnimation(1),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
      'parrot',
      const Size(730, 1020),
    );
  });
}
