// Draws the main pages with sample data, to look at without a device:
//   flutter test tool/art/pages_test.dart   ->  build/shots/pages/
//
// Each look is a test of its own, so one can be drawn alone, such as
//   flutter test tool/art/pages_test.dart --plain-name 'phone light en'
// or all of them side by side with --total-shards and --shard-index.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/data/seed.dart';
import 'package:jodjang/data/wallet_brand.dart';
import 'package:jodjang/features/categories/category_editor.dart';
import 'package:jodjang/features/home/scene.dart';
import 'package:jodjang/features/wallets/wallet_editor.dart';
import 'package:jodjang/l10n/gen/strings.dart';
import 'package:jodjang/money/entry_kind.dart';
import 'package:jodjang/money/money.dart';
import 'package:jodjang/ui/card.dart';

import '../../test/app_test.dart' as app;

const _looks = [
  ('phone', Size(393, 873), 'light', 'en'),
  ('phone', Size(393, 873), 'light', 'th'),
  ('phone', Size(393, 873), 'dark', 'th'),
  ('tablet', Size(1152, 720), 'light', 'th'),
];

/// Tests draw boxes instead of letters unless the fonts are loaded.
Future<void> loadFonts() async {
  for (final (family, files) in const [
    ('Mitr', ['Mitr-Medium']),
    ('Prompt', ['Prompt-Regular', 'Prompt-Medium']),
  ]) {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(rootBundle.load('assets/fonts/$file.ttf'));
    }
    await loader.load();
  }
  await (FontLoader(
    'MaterialIcons',
  )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
}

void main() {
  for (final (device, size, theme, language) in _looks) {
    final look = '$device $theme $language';
    testWidgets(look, (tester) async {
      await tester.runAsync(loadFonts);
      final ledger = await app.open(
        tester,
        size,
        samples: true,
        saved: {'theme': theme, 'language': language},
      );
      for (final (brand, baht, limit) in const [
        (WalletBrand.scb, 1520, null),
        (WalletBrand.ktc, -5400, Money.baht(45000)),
      ]) {
        await app.read(
          tester,
          ledger.addWallet(
            name: brand.title,
            type: brand.type,
            brand: brand,
            opening: Money.baht(baht),
            terms: (
              limit: limit,
              statementDay: null,
              dueDay: null,
              remindDays: null,
            ),
          ),
        );
      }
      await tester.pumpAndSettle();

      final folder = Directory('build/shots/pages')
        ..createSync(recursive: true);
      Future<void> shoot(String page) async {
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          final layer =
              // The whole screen, panels included.
              // ignore: invalid_use_of_protected_member
              tester.binding.renderViews.first.layer! as OffsetLayer;
          final image = await layer.toImage(Offset.zero & size, pixelRatio: 2);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          File(
            '${folder.path}/$page ${look.replaceAll(' ', '-')}.png'.replaceAll(
              ' ',
              '-',
            ),
          ).writeAsBytesSync(png!.buffer.asUint8List());
        });
      }

      final context = tester.element(find.byType(Scaffold).first);
      final s = Strings.of(context);
      Future<void> back() async {
        Navigator.of(context).pop();
        await tester.pumpAndSettle();
      }

      await shoot('home');
      await tester.tap(find.bySemanticsLabel(s.navWallets).last);
      await shoot('wallets');
      openWallet(context, seedWallet);
      await shoot('wallet');
      await back();
      showWalletEditor(context);
      await shoot('new-wallet');
      await tester.tap(find.text('TrueMoney').last);
      await shoot('new-wallet-form');
      await back();
      await tester.tap(find.bySemanticsLabel(s.tabCategories).first);
      await shoot('categories');
      await tester.drag(find.byType(FlatCard).first, const Offset(0, -1400));
      await shoot('categories-end');
      showCategoryEditor(context, kind: EntryKind.expense);
      await shoot('new-category');
      await tester.drag(find.text(s.icon), const Offset(0, -500));
      await shoot('new-category-more');
      await back();
      await tester.tap(find.bySemanticsLabel(s.addEntry).last);
      await shoot('entry');
    });
  }
}
