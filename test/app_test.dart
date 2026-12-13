import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onyx/app.dart';
import 'package:onyx/preview.dart';
import 'package:onyx/ui/effects.dart';

Future<void> open(WidgetTester tester, Size size, Widget app) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await tester.pumpAndSettle();
}

void main() {
  const sizes = {
    'small phone': Size(320, 600),
    'phone': Size(393, 852),
    'tablet portrait': Size(720, 1152),
    'tablet landscape': Size(1152, 720),
  };

  for (final MapEntry(key: name, value: size) in sizes.entries) {
    testWidgets('every place opens without overflow on a $name', (
      tester,
    ) async {
      await open(tester, size, OnyxApp(data: previewData, onAdd: () {}));
      for (final place in ['History', 'Wallets', 'Settings', 'Home']) {
        await tester.tap(find.text(place).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: place);
      }
    });
  }

  testWidgets('large system text does not break the phone layout', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(
      tester,
      const Size(360, 740),
      OnyxApp(data: previewData, onAdd: () {}),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('language and effects can be changed', (tester) async {
    await open(tester, const Size(393, 852), const OnyxApp());
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('ไทย'));
    await tester.pumpAndSettle();
    expect(find.text('ภาษา'), findsOneWidget);

    expect(Effects.of(tester.element(find.text('ภาษา'))), isTrue);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(Effects.of(tester.element(find.text('ภาษา'))), isFalse);
  });
}
