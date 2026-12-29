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
import 'package:jodjang/data/ledger.dart';
import 'package:jodjang/data/seed.dart';
import 'package:jodjang/data/wallet_brand.dart';
import 'package:jodjang/features/categories/category_editor.dart';
import 'package:jodjang/features/entry/open_entry.dart';
import 'package:jodjang/features/home/scene.dart';
import 'package:jodjang/features/wallets/wallet_editor.dart';
import 'package:jodjang/l10n/gen/strings.dart';
import 'package:jodjang/money/entry_kind.dart';
import 'package:jodjang/money/money.dart';
import 'package:jodjang/preview.dart';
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

/// Saves what is on the screen under a name.
Future<void> Function(String page) shooter(
  WidgetTester tester,
  Size size,
  String look,
) {
  final folder = Directory('build/shots/pages')..createSync(recursive: true);
  return (page) async {
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final layer =
          // The whole screen, panels included.
          // ignore: invalid_use_of_protected_member
          tester.binding.renderViews.first.layer! as OffsetLayer;
      final image = await layer.toImage(Offset.zero & size, pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final name = '$page $look'.replaceAll(' ', '-');
      File('${folder.path}/$name.png')
          .writeAsBytesSync(png!.buffer.asUint8List());
    });
  };
}

void main() {
  // Every tab there is, with something on each   ->  tab-*.png
  // The same with nothing in it yet              ->  empty-*.png
  for (final (empty, (device, size, theme, language)) in [
    for (final look in _looks) ...[(false, look), (true, look)],
  ]) {
    final look = '$device $theme $language';
    final word = empty ? 'empty' : 'tab';
    testWidgets('$word $look', (tester) async {
      await tester.runAsync(loadFonts);
      await app.open(
        tester,
        size,
        fill: empty ? null : fillWithEverything,
        saved: {
          'theme': theme,
          'language': language,
          if (!empty) ...{
            'backupEvery': 'week',
            'backupFolder': 'content://none',
            'backupFolderName': 'JodJang',
            'backupId': 'abc123',
            'backupLast': '${DateTime.now().millisecondsSinceEpoch}',
          },
        },
      );
      final shoot = shooter(tester, size, look);
      final s = Strings.of(tester.element(find.byType(Scaffold).first));
      for (final (place, tabs) in [
        (
          s.navHome,
          [
            (s.list, 'list'),
            (s.tabSpending, 'spending'),
            (s.summary, 'summary'),
            (s.budgets, 'budgets'),
            (s.recurring, 'recurring'),
            (s.tabTax, 'tax'),
          ],
        ),
        (s.navHistory, [(s.tabAll, 'history')]),
        (
          s.navWallets,
          [(s.tabDebts, 'debts'), (s.tabGoals, 'goals'), (s.worth, 'worth')],
        ),
        (s.navSettings, [(s.tabGeneral, 'general'), (s.tabBackup, 'backup')]),
      ]) {
        await tester.tap(find.bySemanticsLabel(place).last);
        await tester.pumpAndSettle();
        for (final (label, name) in tabs) {
          final tab = find.bySemanticsLabel(label).first;
          await tester.ensureVisible(tab);
          await tester.pumpAndSettle();
          await tester.tap(tab);
          await shoot('$word $name');
          if (name != 'debts') continue;
          for (final (sub, name) in [
            (s.tabLoans, 'loans'),
            (s.tabPeople, 'people'),
          ]) {
            await tester.tap(find.bySemanticsLabel(sub).first);
            await shoot('$word $name');
          }
        }
      }
    });
  }

  for (final (device, size, theme, language) in _looks) {
    final look = '$device $theme $language';
    testWidgets(look, (tester) async {
      await tester.runAsync(loadFonts);
      final ledger = await app.open(
        tester,
        size,
        samples: true,
        attachments: app.FakeAttachments()
          ..qr['slip'] = [
            '0041000600000101030060220C20261220123456789015102TH91043029',
          ],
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

      final shoot = shooter(tester, size, look);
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
      await tester.tap(find.bySemanticsLabel(s.arrangeCategories));
      await shoot('categories-arrange');
      await tester.tap(find.bySemanticsLabel(s.close).last);
      await tester.pumpAndSettle();
      showCategoryEditor(context, kind: EntryKind.expense);
      await shoot('new-category');
      await tester.drag(find.text(s.icon), const Offset(0, -500));
      await shoot('new-category-more');
      await back();
      await tester.tap(find.bySemanticsLabel(s.addEntry).last);
      await shoot('entry');
      if (device == 'phone') await back();
      // A slip that is an entry already.
      await app.read(
        tester,
        ledger.addEntry(
          EntryDraft(
            kind: EntryKind.expense,
            amount: const Money.baht(120),
            walletId: seedWallet,
            categoryId: 'seed-food',
            happenedAt: DateTime.now().subtract(const Duration(days: 4)),
            attachments: const [(file: 'slip.webp', hash: 'slip')],
          ),
        ),
      );
      final made = await app.read(
        tester,
        ledger.samePicture('slip').getSingle(),
      );
      showEntryPanel(context, entry: made);
      await shoot('entry-slip');
      await tester.tap(find.byTooltip(s.entryTime).last);
      await shoot('entry-time');
    });
  }
}
