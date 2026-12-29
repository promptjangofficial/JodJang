import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:jodjang/app.dart';
import 'package:jodjang/art/parrot.dart';
import 'package:jodjang/data/asset_kind.dart';
import 'package:jodjang/data/backup.dart';
import 'package:jodjang/data/database.dart';
import 'package:jodjang/data/day.dart';
import 'package:jodjang/data/ledger.dart';
import 'package:jodjang/data/rhythm.dart';
import 'package:jodjang/data/slip_reference.dart';
import 'package:jodjang/data/tax_kind.dart';
import 'package:jodjang/data/tax_profile.dart';
import 'package:jodjang/data/wallet_brand.dart';
import 'package:jodjang/data/wallet_type.dart';
import 'package:jodjang/features/attachments/attachment_files.dart';
import 'package:jodjang/features/attachments/attachments.dart';
import 'package:jodjang/features/budgets/budgets.dart';
import 'package:jodjang/features/categories/arrange_categories.dart';
import 'package:jodjang/features/entry/entry_form.dart';
import 'package:jodjang/features/entry/entry_parts.dart';
import 'package:jodjang/features/entry/quick_add.dart';
import 'package:jodjang/features/goals/goals.dart';
import 'package:jodjang/features/history/entry_list.dart';
import 'package:jodjang/features/home/arrange_home.dart';
import 'package:jodjang/features/home/home_cards.dart';
import 'package:jodjang/features/home/home_layout.dart';
import 'package:jodjang/features/home/scene.dart';
import 'package:jodjang/features/lock/device_lock.dart';
import 'package:jodjang/features/lock/lock.dart';
import 'package:jodjang/features/people/split_form.dart';
import 'package:jodjang/features/repeats/reminders.dart';
import 'package:jodjang/features/repeats/repeats.dart';
import 'package:jodjang/features/settings/licenses_page.dart';
import 'package:jodjang/features/settings/settings.dart';
import 'package:jodjang/features/setup/setup_page.dart';
import 'package:jodjang/features/slips/slip_note.dart';
import 'package:jodjang/features/slips/slip_reading.dart';
import 'package:jodjang/features/slips/slips.dart';
import 'package:jodjang/features/tax/tax_profile_editor.dart';
import 'package:jodjang/features/tax/tax_tag.dart';
import 'package:jodjang/features/wallets/manage_wallet.dart';
import 'package:jodjang/features/worth/worth.dart';
import 'package:jodjang/l10n/gen/strings.dart';
import 'package:jodjang/money/entry_kind.dart';
import 'package:jodjang/money/money.dart';
import 'package:jodjang/preview.dart';
import 'package:jodjang/state/providers.dart';
import 'package:jodjang/theme/app_theme.dart';
import 'package:jodjang/theme/tokens.dart';
import 'package:jodjang/ui/card.dart';
import 'package:jodjang/ui/chip.dart';
import 'package:jodjang/ui/switch_card.dart';
import 'package:jodjang/ui/take_over.dart';

const phone = Size(393, 852);
const tablet = Size(1152, 720);

/// Starts the app on an empty in-memory database, or one with sample data.
Future<Ledger> open(
  WidgetTester tester,
  Size size, {
  bool samples = false,
  Future<void> Function(Ledger ledger)? fill,
  bool started = true,
  Reminders reminders = const Reminders(),
  DeviceLock lock = const DeviceLock(),
  QuickAdd quickAdd = const QuickAdd(),
  AttachmentFiles attachments = const AttachmentFiles(),
  DateTime Function()? clock,
  Map<String, String> saved = const {},
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  final ledger = Ledger(
    AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    ),
  );
  addTearDown(ledger.db.close);
  if (samples) await fillWithSamples(ledger);
  await fill?.call(ledger);
  if (started) await ledger.setPreference('started', 'yes');
  for (final MapEntry(:key, :value) in saved.entries) {
    await ledger.setPreference(key, value);
  }
  final settings = Settings(await ledger.preferences());
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ledgerProvider.overrideWithValue(ledger),
        savedSettingsProvider.overrideWithValue(settings),
        remindersProvider.overrideWithValue(reminders),
        deviceLockProvider.overrideWithValue(lock),
        quickAddProvider.overrideWithValue(quickAdd),
        attachmentFilesProvider.overrideWithValue(attachments),
        if (clock != null) clockProvider.overrideWithValue(clock),
      ],
      child: const JodJangApp(),
    ),
  );
  await tester.pumpAndSettle();
  return ledger;
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  // Or it would be tapped where it was before.
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Goes straight through the setup of the first start.
Future<void> finishSetup(WidgetTester tester) async {
  for (final button in ['Next', 'Next', 'Start']) {
    await tap(tester, find.text(button));
  }
}

final addButton = find.bySemanticsLabel('Add entry');
final saveKey = find.bySemanticsLabel('Save');
final searchTab = find.bySemanticsLabel('Search');

/// [text] in the form for a split bill, not on the page behind it.
Finder inSplit(String text) =>
    find.descendant(of: find.byType(SplitForm), matching: find.text(text));

/// Waits for the database. Time stands still in a widget test, so it has to
/// be moved along meanwhile.
Future<T> read<T>(WidgetTester tester, Future<T> future) async {
  T? value;
  var done = false;
  future.then((v) {
    value = v;
    done = true;
  }).ignore();
  for (var i = 0; i < 100 && !done; i++) {
    await tester.pump(const Duration(milliseconds: 1));
  }
  expect(done, isTrue, reason: 'the database did not answer');
  return value as T;
}

/// What is stored, newest first, without deleted entries.
Future<List<EntryRow>> entries(WidgetTester tester, Ledger ledger) async {
  final rows = await read(tester, ledger.db.select(ledger.db.entries).get());
  return rows.where((e) => e.deletedAt == null).toList().reversed.toList();
}

/// Remembers what Android would have been given.
class FakeReminders extends Reminders {
  List<Reminder> all = const [];
  bool allows = false;
  VoidCallback? opened;

  @override
  Future<void> set(List<Reminder> all, {required String channel}) async =>
      this.all = all;

  @override
  Future<bool> allowed() async => allows;

  @override
  Future<bool> allow() async => allows;

  @override
  void onOpened(VoidCallback? then) => opened = then;
}

/// A device whose owner answers as told, or not yet.
class FakeLock extends DeviceLock {
  LockAnswer? answer = LockAnswer.no;
  final asked = <String>[];
  bool covered = false;
  Completer<LockAnswer>? waiting;

  @override
  Future<LockAnswer> ask(String title) {
    asked.add(title);
    if (answer case final answer?) return Future.value(answer);
    return (waiting = Completer()).future;
  }

  @override
  Future<void> cover({required bool on}) async => covered = on;
}

/// A user who picks pictures. There are no files behind them.
class FakeAttachments extends AttachmentFiles {
  Picked next = const [];
  Completer<Picked>? waiting;
  int _made = 0;

  /// Picks [count] new ones the next time.
  void give(int count) => next = [
    for (var i = 0; i < count; i++)
      (file: '${_made + i}.webp', hash: 'hash ${_made++ + i}'),
  ];

  /// Slips that were shared, and what the user picks. Null is a damaged one.
  final List<String?> shared = [];
  List<String?> picks = const [];
  VoidCallback? _onSlips;

  /// What the QR codes say, by the name of the slip.
  final Map<String, List<String>> qr = {};

  @override
  Future<List<String>> codes(String file) async =>
      qr[file.replaceAll('.webp', '')] ?? const [];

  /// What is read on a slip, by its name. Ways that are missing find nothing.
  final Map<String, Map<ReadingWay, String>> words = {};

  /// Keeps the reading of a slip from ending.
  final Map<String, Completer<void>> slow = {};

  /// Every look that was taken.
  final List<String> looks = [];

  @override
  Future<String> text(String file, ReadingWay way) async {
    final name = file.replaceAll('.webp', '');
    looks.add('$name ${way.name}');
    await slow[name]?.future;
    return words[name]?[way] ?? '';
  }

  Future<void> share(WidgetTester tester, List<String?> names) async {
    shared.addAll(names);
    _onSlips?.call();
    await tester.pumpAndSettle();
  }

  @override
  Future<bool> pickSlips() async {
    shared.addAll(picks);
    return picks.isNotEmpty;
  }

  @override
  Future<({NewSlip? slip})?> nextSlip() async {
    if (shared.isEmpty) return null;
    final name = shared.removeAt(0);
    return (
      slip: name == null
          ? null
          : (file: '$name.webp', hash: name, name: '$name.png', savedAt: null),
    );
  }

  @override
  void onSlips(VoidCallback? then) => _onSlips = then;

  /// The files that are there, and those that were moved in.
  final Set<String> here = {};
  final List<String> taken = [];

  @override
  Future<Picked> pick() async => waiting?.future ?? next;

  @override
  Future<Set<String>> among(Set<String> files) async =>
      files.intersection(here);

  @override
  Future<void> take(Directory from, Set<String> files) async =>
      taken.addAll(files);
}

/// A home screen with the widget on it.
class FakeQuickAdd extends QuickAdd {
  FakeQuickAdd([this.waiting]);

  EntryKind? waiting;
  VoidCallback? tapped;
  String? language;
  int placed = 0;
  bool placing = true;

  Future<void> tap(WidgetTester tester, EntryKind kind) async {
    waiting = kind;
    tapped?.call();
    await tester.pumpAndSettle();
  }

  @override
  Future<EntryKind?> take() async {
    final kind = waiting;
    waiting = null;
    return kind;
  }

  @override
  void onTapped(VoidCallback? then) => tapped = then;

  @override
  Future<void> setLanguage(String? code) async => language = code;

  @override
  Future<void> place() async {
    if (placing) placed++;
  }

  @override
  Future<int> count() async => placed;
}

void main() {
  const sizes = {
    'small phone': Size(320, 600),
    'phone': phone,
    'phone on its side': Size(852, 393),
    'tablet portrait': Size(720, 1152),
    'tablet landscape': tablet,
  };

  for (final MapEntry(key: name, value: size) in sizes.entries) {
    testWidgets('everything opens without overflow on a $name', (tester) async {
      await open(tester, size, samples: true);
      for (final (place, tabs) in [
        ('History', ['Spending', 'Income', 'Transfers']),
        ('Wallets', ['Categories', 'Debts']),
        ('Settings', ['Backup']),
        (
          'Home',
          ['List', 'Spending', 'Income', 'Summary', 'Budgets', 'Recurring'],
        ),
      ]) {
        await tester.tap(find.text(place).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: place);
        for (final tab in tabs) {
          await tap(tester, find.text(tab).first);
          expect(tester.takeException(), isNull, reason: '$place, $tab');
        }
        if (place == 'Home') {
          await tap(tester, find.text('Add recurring entry'));
          expect(tester.takeException(), isNull, reason: 'editor');
          await tap(tester, find.byTooltip('Close'));
        }
        if (place == 'Wallets') {
          await tap(tester, find.text('Add instalment plan'));
          expect(tester.takeException(), isNull, reason: 'plan editor');
          await tap(tester, find.byTooltip('Close'));
          await tap(tester, find.text('iPhone'));
          expect(tester.takeException(), isNull, reason: 'plan page');
          await tap(tester, find.text('Pay off'));
          expect(tester.takeException(), isNull, reason: 'pay off');
          await tap(tester, find.byTooltip('Close').last);
          await tap(tester, find.byTooltip('Close').last);
          await tap(tester, find.text('Loans'));
          expect(tester.takeException(), isNull, reason: 'loans');
          await tap(tester, find.text('Add loan'));
          await tap(tester, find.text('Student loan fund'));
          expect(tester.takeException(), isNull, reason: 'loan editor');
          await tap(tester, find.byTooltip('Close'));
          for (final loan in ['Yaris', 'กยศ.']) {
            await tap(tester, find.text(loan));
            expect(tester.takeException(), isNull, reason: loan);
            await tap(tester, find.byTooltip('Close').last);
          }
          await tap(tester, find.text('People'));
          expect(tester.takeException(), isNull, reason: 'people');
          await tap(tester, find.text('Add person'));
          await tap(tester, find.text('They owe me'));
          expect(tester.takeException(), isNull, reason: 'person editor');
          await tap(tester, find.byTooltip('Close'));
          await tap(tester, find.text('แอน'));
          expect(tester.takeException(), isNull, reason: 'person');
          await tap(tester, find.text('Got back'));
          expect(tester.takeException(), isNull, reason: 'got back');
          await tap(tester, find.byTooltip('Close').last);
          await tap(tester, find.byTooltip('Close').last);
        }
        if (place == 'History') {
          await tap(tester, searchTab);
          for (final filter in ['Date', 'Wallet', 'Category']) {
            await tap(tester, find.text(filter));
            expect(tester.takeException(), isNull, reason: filter);
            await tap(tester, find.byTooltip('Close'));
          }
        }
      }
      await tester.tap(addButton.first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'entry form');
    });
  }

  for (final size in [phone, tablet]) {
    testWidgets('an instalment plan spends its down payment, then each piece, '
        '${size.width.round()} wide', (tester) async {
      final ledger = await open(tester, size);
      await tester.tap(find.text('Wallets').last);
      await tester.pumpAndSettle();
      await tap(tester, find.text('Debts'));
      expect(find.text('Nothing in instalments'), findsOneWidget);
      await tap(tester, find.text('Add instalment plan'));
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Phone');
      await tester.enterText(fields.at(1), '20000');
      await tester.enterText(fields.at(2), '10000');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Flat rate'));
      await tester.enterText(find.byType(TextField).at(3), '0.89');
      await tester.enterText(find.byType(TextField).at(4), '10');
      await tester.pumpAndSettle();
      expect(find.text('฿1,089 a month for 10 months'), findsOneWidget);
      await tap(tester, find.text('Save'));
      expect(find.textContaining('0 of 10 paid'), findsOneWidget);

      var paid = await entries(tester, ledger);
      expect(paid.single.amount, 1000000);
      expect(paid.single.walletId, 'seed-cash');
      expect(paid.single.note, 'Phone');

      await tap(tester, find.text('Phone'));
      await tap(tester, find.text('Pay'));
      paid = await entries(tester, ledger);
      expect(paid.first.amount, 108900);
      expect(paid.first.note, 'Phone 1/10');
      expect(find.textContaining('1 of 10 paid'), findsWidgets);
      // The panel stays open, so its Undo must be in front of it.
      final undo = find.text('Undo').hitTestable();
      expect(undo, findsOneWidget);
      await tap(tester, undo);
      expect(await entries(tester, ledger), hasLength(1));
      expect(find.text('Undo').hitTestable(), findsNothing);
    });
  }

  for (final size in [phone, tablet]) {
    testWidgets('money lent to someone comes back in parts, '
        '${size.width.round()} wide', (tester) async {
      final ledger = await open(tester, size);
      await tester.tap(find.text('Wallets').last);
      await tester.pumpAndSettle();
      await tap(tester, find.text('Debts'));
      await tap(tester, find.text('People'));
      expect(find.text('No one yet'), findsOneWidget);
      await tap(tester, find.text('Add person'));
      await tester.enterText(find.byType(TextField).first, 'Ann');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Save'));
      // Her page opens right away, with nothing between them yet.
      expect(find.text('Nothing written down yet'), findsOneWidget);

      await tap(tester, find.text('Lend'));
      await tester.enterText(find.byType(TextField).first, '3000');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Save'));
      var made = await entries(tester, ledger);
      expect(made.single.kind, EntryKind.debtOut);
      expect(made.single.amount, 300000);
      expect(made.single.note, 'Lent to Ann');
      expect(find.text('Owes you'), findsWidgets);

      // What she owes is there already; a part of it is typed over it.
      await tap(tester, find.text('Got back'));
      expect(find.text('3000'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, '1000');
      await tester.enterText(find.byType(TextField).at(1), 'cash');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Save'));
      made = await entries(tester, ledger);
      expect(made.first.kind, EntryKind.debtIn);
      expect(made.first.note, 'Ann paid back: cash');
      expect(find.textContaining('฿2,000'), findsWidgets);

      // Paying back more than is owed makes the rest interest.
      await tap(tester, find.text('Got back'));
      await tester.enterText(find.byType(TextField).first, '2100');
      await tester.pumpAndSettle();
      expect(
        find.text('฿100 more than owed is saved as interest.'),
        findsOneWidget,
      );
      await tap(tester, find.text('Save'));
      made = await entries(tester, ledger);
      expect(made.take(2).map((e) => e.kind).toSet(), {
        EntryKind.income,
        EntryKind.debtIn,
      });
      expect(find.text('Nothing owed'), findsWidgets);
      final undo = find.text('Undo').hitTestable();
      await tap(tester, undo);
      expect(await entries(tester, ledger), hasLength(2));
    });
  }

  for (final size in [phone, tablet]) {
    testWidgets('a split bill is spending only for the share of the user, '
        '${size.width.round()} wide', (tester) async {
      final ledger = await open(tester, size);
      final ann = await read(tester, ledger.addPerson('Ann'));
      final bee = await read(tester, ledger.addPerson('Bee'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Wallets').last);
      await tester.pumpAndSettle();
      await tap(tester, find.text('Debts'));
      await tap(tester, find.text('People'));
      await tap(tester, find.text('Split a bill'));
      await tester.enterText(find.byType(TextField).at(0), '900');
      await tester.enterText(find.byType(TextField).at(1), 'Dinner');
      await tester.pumpAndSettle();
      expect(find.text('Choose who shares it with you.'), findsOneWidget);
      expect(find.text('Save').hitTestable(), findsOneWidget);
      // Paid by, then shared by.
      await tap(tester, inSplit('Ann').at(1));
      await tap(tester, inSplit('Bee').at(1));
      expect(
        find.text(
          'Your share of ฿300 is spending. The other ฿600 is lent, and '
          'shows in People until it comes back.',
        ),
        findsOneWidget,
      );
      await tap(tester, find.text('Save').hitTestable());
      var made = await entries(tester, ledger);
      expect(made, hasLength(3));
      expect(
        {for (final e in made) (e.kind, e.amount, e.personId, e.note)},
        {
          (EntryKind.expense, 30000, null, 'Dinner'),
          (EntryKind.debtOut, 30000, ann, "Ann's share: Dinner"),
          (EntryKind.debtOut, 30000, bee, "Bee's share: Dinner"),
        },
      );
      expect(find.textContaining('Owes you'), findsNWidgets(2));

      // Ann paid the next one, and the user's share is typed.
      await tap(tester, find.text('Split a bill'));
      await tester.enterText(find.byType(TextField).at(0), '1000');
      await tester.pumpAndSettle();
      await tap(tester, inSplit('Ann').at(1));
      await tap(tester, find.text('By amount'));
      expect(find.text('The rest'), findsOneWidget);
      await tester.enterText(find.byType(TextField).at(2), '300');
      await tester.pumpAndSettle();
      expect(inSplit('฿700'), findsOneWidget);
      // What the user paid as the rest stays theirs once Ann paid.
      await tap(tester, inSplit('Ann').first);
      expect(find.text('700'), findsOneWidget);
      expect(inSplit('฿300'), findsOneWidget);
      await tester.enterText(find.byType(TextField).at(2), '400');
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Your share of ฿400 is spending, and you owe it to Ann. What the '
          'others owe Ann is between them.',
        ),
        findsOneWidget,
      );
      await tap(tester, find.text('Save').hitTestable());
      made = await entries(tester, ledger);
      expect(made, hasLength(5));
      expect(
        {for (final e in made.take(2)) (e.kind, e.amount, e.personId, e.note)},
        {
          (EntryKind.expense, 40000, null, ''),
          (EntryKind.debtIn, 40000, ann, 'Ann paid a bill'),
        },
      );
      await tap(tester, find.text('Undo').hitTestable());
      expect(await entries(tester, ledger), hasLength(3));
    });
  }

  testWidgets('an expense being typed can be split instead', (tester) async {
    final ledger = await open(tester, phone);
    final ann = await read(tester, ledger.addPerson('Ann'));
    await tester.pumpAndSettle();
    await tap(tester, addButton);
    await tap(tester, find.text('5'));
    await tap(tester, find.text('00'));
    await tap(tester, find.text('Food'));
    await tap(tester, find.text('Split'));
    expect(find.text('500'), findsOneWidget);
    await tap(tester, inSplit('Ann').at(1));
    await tap(tester, find.text('Save').hitTestable());
    final made = await entries(tester, ledger);
    expect(
      {for (final e in made) (e.kind, e.amount, e.personId, e.categoryId)},
      {
        (EntryKind.expense, 25000, null, 'seed-food'),
        (EntryKind.debtOut, 25000, ann, null),
      },
    );
    // The entry form is done with it.
    expect(saveKey, findsNothing);
  });

  for (final size in [phone, tablet]) {
    testWidgets('a loan brings money that is not income, and only its '
        'interest is spending, ${size.width.round()} wide', (tester) async {
      final ledger = await open(tester, size);
      await tester.tap(find.text('Wallets').last);
      await tester.pumpAndSettle();
      await tap(tester, find.text('Debts'));
      await tap(tester, find.text('Loans'));
      expect(find.text('No loans'), findsOneWidget);
      await tap(tester, find.text('Add loan'));
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Bank loan');
      await tester.enterText(fields.at(1), '120000');
      await tester.pumpAndSettle();
      // Saving waits until it is said where the money went.
      await tester.enterText(find.byType(TextField).at(2), '12');
      await tester.enterText(find.byType(TextField).at(3), '12');
      await tester.pumpAndSettle();
      expect(find.text('฿10,661.86 a month for 12 months'), findsOneWidget);
      await tap(tester, find.text('Save'));
      expect(find.text('Add loan'), findsWidgets);
      expect(await entries(tester, ledger), isEmpty);
      await tap(tester, find.text('Cash').first);
      await tap(tester, find.text('Save'));
      expect(find.textContaining('0 of 12 paid'), findsOneWidget);

      var paid = await entries(tester, ledger);
      expect(paid.single.kind, EntryKind.debtIn);
      expect(paid.single.amount, 12000000);

      await tap(tester, find.text('Bank loan'));
      expect(find.text('Principal left'), findsOneWidget);
      await tap(tester, find.text('Pay'));
      paid = await entries(tester, ledger);
      expect(
        {for (final e in paid.take(2)) e.kind: e.amount},
        {EntryKind.debtOut: 946186, EntryKind.expense: 120000},
      );
      expect(paid.first.categoryId, 'seed-fees');
      expect(find.textContaining('7% of the principal paid back'), findsOne);
      await tap(tester, find.text('Undo').hitTestable());
      expect(await entries(tester, ledger), hasLength(1));
    });
  }

  testWidgets('large system text fits on a phone', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, const Size(360, 740), samples: true);
    expect(tester.takeException(), isNull);
    for (final place in ['History', 'Wallets', 'Settings']) {
      await tester.tap(find.text(place).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: place);
    }
    await tester.tap(addButton.first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'entry form');
  });

  group('the first start', () {
    Future<List<(String?, WalletType, int)>> wallets(
      WidgetTester tester,
      Ledger ledger,
    ) async => [
      for (final w in await read(tester, ledger.watchWallets().first))
        (w.row.name, w.row.type, w.balance.satang),
    ];

    testWidgets('can be gone straight through', (tester) async {
      final ledger = await open(tester, phone, started: false);
      expect(find.byType(SetupPage), findsOneWidget);
      await tap(tester, find.text('Next'));
      await tap(tester, find.text('Next'));
      expect((await read(tester, ledger.preferences()))['started'], isNull);
      await tap(tester, find.text('Start'));
      expect(find.byType(SetupPage), findsNothing);
      expect(find.text('In all wallets'), findsOneWidget);
      expect((await read(tester, ledger.preferences()))['started'], 'yes');
      expect(await wallets(tester, ledger), [(null, WalletType.cash, 0)]);
    });

    testWidgets('makes the chosen wallets with what is in them', (
      tester,
    ) async {
      final ledger = await open(tester, phone, started: false);
      await tap(tester, find.text('Next'));
      await tap(tester, find.text('KBank').first);
      await tap(tester, find.text('TrueMoney').first);
      await tap(tester, find.text('SCB').first);
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), '500');
      await tester.enterText(fields.at(1), '12000.50');
      await tester.pumpAndSettle();
      await tap(tester, find.text('SCB').first);

      // Everything is still there after a look back.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Welcome to JodJang'), findsOneWidget);
      await tap(tester, find.text('Next'));
      expect(find.text('12000.50'), findsOneWidget);
      await tap(tester, find.text('Next'));
      // Nothing is written before the end.
      expect(await wallets(tester, ledger), [(null, WalletType.cash, 0)]);
      await tap(tester, find.text('Start'));
      expect(await wallets(tester, ledger), [
        (null, WalletType.cash, 50000),
        ('KBank', WalletType.bank, 1200050),
        ('TrueMoney', WalletType.eWallet, 0),
      ]);
    });

    testWidgets('can do without cash, but not without a wallet', (
      tester,
    ) async {
      final ledger = await open(tester, phone, started: false);
      await tap(tester, find.text('Next'));
      await tester.enterText(find.byType(TextField), '20');
      await tap(tester, find.text('Cash').first);
      expect(find.byType(TextField), findsNothing);
      await tap(tester, find.text('Next'));
      expect(find.text('Where is your money?'), findsOneWidget);
      await tap(tester, find.text('KBank'));
      await tap(tester, find.text('Next'));
      await tap(tester, find.text('Start'));
      expect(await wallets(tester, ledger), [('KBank', WalletType.bank, 0)]);

      // The first entry goes into it.
      await tap(tester, addButton);
      await tap(tester, find.text('6'));
      await tap(tester, saveKey);
      expect((await entries(tester, ledger)).single.amount, 600);
    });

    testWidgets('keeps typing in the same wallet when another one goes', (
      tester,
    ) async {
      await open(tester, phone, started: false);
      await tap(tester, find.text('Next'));
      await tap(tester, find.text('KBank').first);
      await tap(tester, find.byType(TextField).at(1));
      tester.testTextInput.enterText('70');
      await tap(tester, find.text('Cash').first);
      final left = tester.widget<EditableText>(find.byType(EditableText));
      expect(left.controller.text, '70');
      expect(left.focusNode.hasFocus, isTrue);
    });

    testWidgets('stays and can be tried again when saving fails', (
      tester,
    ) async {
      final ledger = await open(tester, phone, started: false);
      await tap(tester, find.text('Next'));
      await tap(tester, find.text('KBank').first);
      await tap(tester, find.text('Next'));
      const trigger =
          'CREATE TRIGGER full BEFORE INSERT ON preferences '
          "BEGIN SELECT RAISE(ABORT, 'full'); END";
      await read(tester, ledger.db.customStatement(trigger));
      await tap(tester, find.text('Start'));
      expect(find.byType(SetupPage), findsOneWidget);
      expect(await wallets(tester, ledger), hasLength(1));
      await read(tester, ledger.db.customStatement('DROP TRIGGER full'));
      await tap(tester, find.text('Start'));
      expect(find.byType(SetupPage), findsNothing);
      expect(await wallets(tester, ledger), hasLength(2));
    });

    testWidgets('changes language, theme and lock', (tester) async {
      final lock = FakeLock()..answer = LockAnswer.yes;
      final ledger = await open(tester, phone, started: false, lock: lock);
      await tap(tester, find.text('ไทย'));
      expect(find.text('ยินดีต้อนรับสู่จดจัง'), findsOneWidget);
      await tap(tester, find.text('ต่อไป'));
      await tap(tester, find.text('ต่อไป'));
      await tap(tester, find.text('มืด'));
      await tap(tester, find.byType(Switch));
      final saved = await read(tester, ledger.preferences());
      expect(saved['language'], 'th');
      expect(saved['theme'], 'dark');
      expect(saved['lock'], 'yes');
      await tap(tester, find.text('เริ่มใช้งาน'));
      expect(find.byType(SetupPage), findsNothing);
    });

    for (final MapEntry(key: name, value: size) in sizes.entries) {
      testWidgets('fits with large text on a $name', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await open(
          tester,
          size,
          started: false,
          saved: {'language': 'th', 'effects': 'light'},
        );
        expect(tester.takeException(), isNull);
        await tap(tester, find.text('ต่อไป'));
        await tap(tester, find.text('Bangkok Bank').first);
        expect(tester.takeException(), isNull);
        await tap(tester, find.text('ต่อไป'));
        expect(tester.takeException(), isNull);
        await tap(tester, find.text('เริ่มใช้งาน'));
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('an expense takes five taps on a phone', (tester) async {
    final ledger = await open(tester, phone);
    await tap(tester, addButton);
    await tap(tester, find.text('6'));
    await tap(tester, find.text('5'));
    await tap(tester, find.text('Food'));
    await tap(tester, saveKey);

    final entry = (await entries(tester, ledger)).single;
    expect(entry.amount, 6500);
    expect(entry.categoryId, 'seed-food');
    expect(entry.walletId, 'seed-cash');
    expect(saveKey, findsNothing);

    await tap(tester, find.text('Undo'));
    expect(await entries(tester, ledger), isEmpty);
  });

  testWidgets('on a tablet the form stays open beside the page', (
    tester,
  ) async {
    final ledger = await open(tester, tablet);
    await tap(tester, find.text('4'));
    await tap(tester, find.text('00'));
    await tap(tester, saveKey);
    await tap(tester, find.text('7'));
    await tap(tester, saveKey);
    expect((await entries(tester, ledger)).map((e) => e.amount), [700, 40000]);
  });

  testWidgets('a transfer needs two different wallets', (tester) async {
    final ledger = await open(tester, phone);
    await tap(tester, addButton);
    await tap(tester, find.text('Transfer'));
    await tap(tester, find.text('5'));
    await tap(tester, saveKey);
    expect(await entries(tester, ledger), isEmpty);

    await read(tester, ledger.addWallet(name: 'KBank', type: WalletType.bank));
    await tester.pumpAndSettle();
    await tap(tester, saveKey);
    final entry = (await entries(tester, ledger)).single;
    expect(entry.walletId, 'seed-cash');
    expect(entry.toWalletId, isNot('seed-cash'));
  });

  testWidgets('an entry can be changed, deleted and brought back', (
    tester,
  ) async {
    final ledger = await open(tester, phone, samples: true);
    final before = (await entries(tester, ledger)).length;
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    await tap(tester, find.text('BTS'));
    await tap(tester, find.bySemanticsLabel('Erase last digit'));
    await tap(tester, find.text('9'));
    await tap(tester, saveKey);
    final bts = (await entries(
      tester,
      ledger,
    )).firstWhere((e) => e.note == 'BTS');
    expect(bts.amount, 4900);
    expect(bts.happenedAt.hour, 7);

    await tap(tester, find.text('BTS'));
    await tap(tester, find.byTooltip('Delete'));
    expect(await entries(tester, ledger), hasLength(before - 1));
    await tap(tester, find.text('Undo'));
    expect(await entries(tester, ledger), hasLength(before));
  });

  group('the time of an entry', () {
    Future<void> choose(WidgetTester tester, String hour, String minute) async {
      await tap(tester, find.byIcon(Icons.keyboard_outlined));
      final fields = find.descendant(
        of: find.byType(TimePickerDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.first, hour);
      await tester.enterText(fields.last, minute);
      await tap(tester, find.text('OK'));
    }

    for (final MapEntry(key: name, value: size) in sizes.entries) {
      testWidgets('is chosen and shown on a $name', (tester) async {
        final ledger = await open(tester, size);
        if (size != tablet) await tap(tester, addButton.first);
        await tap(tester, find.text('9').last);
        await tap(tester, find.byTooltip('Time'));
        await choose(tester, '12', '42');
        expect(tester.takeException(), isNull);
        expect(find.text('12:42'), findsOneWidget);
        await tap(tester, saveKey.last);
        final now = DateTime.now();
        final made = (await entries(tester, ledger)).single;
        expect(made.happenedAt, DateTime(now.year, now.month, now.day, 12, 42));
        await tap(tester, find.text('History').last);
        expect(find.text('12:42 · Cash'), findsOneWidget);
      });
    }

    testWidgets('changes alone, and the day stays', (tester) async {
      final ledger = await open(tester, phone);
      await read(
        tester,
        ledger.addEntry(
          EntryDraft(
            kind: EntryKind.expense,
            amount: const Money.baht(20),
            walletId: 'seed-cash',
            happenedAt: DateTime(2020, 12, 1, 7, 31),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Days are mixed on the home page, so it says which.
      await tap(tester, find.text('Tue 1 Dec 2020 · Cash'));
      await tap(tester, find.text('07:31'));
      await choose(tester, '23', '5');
      expect(find.text('23:05'), findsOneWidget);
      await tap(tester, saveKey.last);
      final row = (await entries(tester, ledger)).single;
      expect(row.happenedAt, DateTime(2020, 12, 1, 23, 5));
      expect(row.day, 20201201);
    });

    testWidgets('is left out when it belongs to another day', (tester) async {
      // Made in another time zone.
      final ledger = await open(tester, phone);
      await read(
        tester,
        ledger.addEntry(
          EntryDraft(
            kind: EntryKind.expense,
            amount: const Money.baht(20),
            walletId: 'seed-cash',
            happenedAt: DateTime(2020, 12, 2, 1, 30),
            day: const Day(20201201),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tap(tester, find.text('History').last);
      await tap(tester, find.text('All time'));
      expect(find.textContaining('01:30'), findsNothing);
      await tap(tester, find.text('Cash').last);
      expect(find.text('Tue 1 Dec 2020'), findsWidgets);
      await tap(tester, find.byTooltip('Time'));
      await choose(tester, '12', '42');
      await tap(tester, saveKey.last);
      expect(find.text('12:42 · Cash'), findsOneWidget);
      final row = (await entries(tester, ledger)).single;
      expect(row.happenedAt, DateTime(2020, 12, 1, 12, 42));
      expect(row.day, 20201201);
    });

    testWidgets('fits in a form of any height', (tester) async {
      final ledger = await open(tester, const Size(320, 560));
      await read(
        tester,
        ledger.addEntry(
          EntryDraft(
            kind: EntryKind.expense,
            amount: const Money.baht(20),
            walletId: 'seed-cash',
            happenedAt: DateTime(2020, 12, 22, 12, 42),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tap(tester, find.text('Tue 22 Dec 2020 · Cash'));
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final scale in [1.0, 1.3, 1.6, 2.0]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        for (final width in [320.0, 360.0, 393.0, 600.0]) {
          for (var height = 540.0; height <= 900; height += 30) {
            tester.view.physicalSize = Size(width, height);
            await tester.pumpAndSettle();
            final reason = '$width x $height, text x $scale';
            expect(tester.takeException(), isNull, reason: reason);
            expect(find.text('12:42'), findsOneWidget, reason: reason);
            final note = tester.getSize(find.byType(TextField));
            expect(note.width, greaterThanOrEqualTo(72), reason: reason);
          }
        }
      }
    });

    testWidgets('leaves a written note room to be read', (tester) async {
      await open(tester, phone, samples: true);
      await tap(tester, find.text('ข้าวกะเพราไก่ไข่ดาว').first);
      final note = find.byType(TextField);
      expect(tester.getSize(note).width, greaterThan(300));
      expect(saveKey.last.hitTestable(), findsOneWidget);
      await tap(tester, find.byTooltip('Close').last);
      await tap(tester, addButton.first);
      expect(
        tester.getCenter(note).dy,
        closeTo(tester.getCenter(find.byTooltip('Time')).dy, 1),
      );
    });

    for (final language in ['en', 'th']) {
      testWidgets('fits with large text in $language', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final ledger = await open(
          tester,
          const Size(320, 700),
          saved: {'language': language},
        );
        await read(
          tester,
          ledger.addEntry(
            EntryDraft(
              kind: EntryKind.expense,
              amount: const Money.baht(123456),
              walletId: 'seed-cash',
              note: 'note',
              happenedAt: DateTime(2020, 12, 22, 12, 42),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tap(tester, find.text('note'));
        expect(tester.takeException(), isNull);
        await tap(tester, find.text('12:42'));
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('search finds entries by note, category, wallet and amount', (
    tester,
  ) async {
    await open(tester, phone, samples: true);
    await tap(tester, find.text('History'));
    await tap(tester, searchTab);
    final field = find.byType(TextField);
    Future<void> type(String text) async {
      await tester.enterText(field, text);
      await tester.pumpAndSettle();
    }

    await type('bts');
    expect(find.text('BTS'), findsOneWidget);
    expect(find.text('1 entry'), findsOneWidget);
    await type('912.75');
    expect(find.text('ค่าไฟ'), findsOneWidget);
    await type('transport truemoney');
    expect(find.text('BTS'), findsOneWidget);
    expect(find.text('1 entry'), findsOneWidget);
    await type('zzz');
    expect(find.text('Nothing found'), findsOneWidget);
    expect(find.text('0 entries'), findsOneWidget);

    // Still there after a look at another place.
    await tap(tester, find.text('Home').last);
    await tap(tester, find.text('History'));
    expect(find.text('Nothing found'), findsOneWidget);
    await tap(tester, find.bySemanticsLabel('Clear'));
    expect(find.text('BTS'), findsOneWidget);
    expect(find.text('Nothing found'), findsNothing);
  });

  group('entries with a slip', () {
    const code = '0041000600000101030060220C20261220123456789015102TH91043029';

    /// One with the slip of a bank, one with that of a True App bill, one with
    /// a slip that was attached by hand and one with another picture.
    Future<Ledger> start(WidgetTester tester, FakeAttachments files) async {
      files.qr['hand'] = [code];
      return open(
        tester,
        phone,
        attachments: files,
        fill: (ledger) async {
          Future<String> add(String note, List<String> pictures) =>
              ledger.addEntry(
                EntryDraft(
                  kind: EntryKind.expense,
                  amount: const Money.baht(20),
                  walletId: 'seed-cash',
                  note: note,
                  attachments: [for (final p in pictures) (file: p, hash: p)],
                  happenedAt: DateTime.now(),
                ),
              );
          await add('Bank', ['bank.webp']);
          await add('Bill', ['bill.webp']);
          await add('Hand', ['photo.webp', 'hand.webp']);
          await add('Photo', ['other.webp']);
          await add('Nothing', []);
          for (final (file, reference) in [
            ('bank.webp', '015357123456ABC99999'),
            ('bill.webp', 'bill:261220184205123456'),
          ]) {
            await (ledger.db.update(ledger.db.attachments)
                  ..where((a) => a.file.equals(file)))
                .write(AttachmentsCompanion(reference: Value(reference)));
          }
        },
      );
    }

    void shows(List<String> notes) {
      for (final note in ['Bank', 'Bill', 'Hand', 'Photo', 'Nothing']) {
        expect(
          find.text(note),
          notes.contains(note) ? findsOneWidget : findsNothing,
          reason: note,
        );
      }
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 8; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pumpAndSettle();
      }
    }

    testWidgets('are found by its reference', (tester) async {
      final files = FakeAttachments();
      final ledger = await start(tester, files);
      await tap(tester, find.text('History'));
      await tap(tester, searchTab);
      Future<void> look(String text, List<String> found) async {
        await tester.enterText(find.byType(TextField), text);
        await tester.pumpAndSettle();
        shows(found);
      }

      await look('015357123456abc99999', ['Bank']);
      await look('6abc99', ['Bank']);
      await look('261220184205123456', ['Bill']);
      // Both have it, but it is as short as an amount.
      await look('12345', []);
      await look('123456', ['Bank', 'Bill']);
      // This is only what the app puts before it.
      await look('bill:26', []);
      await look('C2026122012345678901', []);

      // The one attached by hand is found once the app has read it.
      final work = SlipReferences(ledger, files).start();
      addTearDown(work.cancel);
      await settle(tester);
      shows(['Hand']);
      // And one that is attached from now on.
      files.qr['new'] = [code];
      final id = (await entries(
        tester,
        ledger,
      )).firstWhere((e) => e.note == 'Nothing').id;
      await read(
        tester,
        ledger.addAttachments(id, [(file: 'new.webp', hash: 'new')]),
      );
      await settle(tester);
      shows(['Hand', 'Nothing']);

      // A backup from before starts again.
      final backup = await read(tester, Backup.write(ledger.db));
      final old = utf8
          .decode(backup.data)
          .replaceAll('C2026122012345678901', '')
          .replaceAll('"reference": ""', '"reference": null');
      await read(
        tester,
        Backup.read(Uint8List.fromList(utf8.encode(old))).restoreTo(ledger.db),
      );
      await settle(tester);
      shows(['Hand', 'Nothing']);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('are read again when a backup comes in between', (
      tester,
    ) async {
      final files = FakeAttachments();
      final ledger = await start(tester, files);
      final hand = (await entries(
        tester,
        ledger,
      )).firstWhere((e) => e.note == 'Hand').id;
      // The first picture there will be another one, and one cannot be read.
      final data = await read<({Uint8List data, List<String> files})>(
        tester,
        Backup.write(ledger.db),
      );
      final json = jsonDecode(utf8.decode(data.data)) as Map<String, Object?>;
      final pictures = json['attachments']! as List<Object?>;
      json['attachments'] = [
        for (final p in pictures.cast<Map<String, Object?>>().reversed)
          {...p, 'reference': null},
      ];
      final backup = Backup.read(
        Uint8List.fromList(utf8.encode(jsonEncode(json))),
      );
      await read<void>(
        tester,
        ledger.db
            .update(ledger.db.attachments)
            .write(const AttachmentsCompanion(reference: Value(null))),
      );
      final looked = <String>[];
      await read<void>(
        tester,
        ledger.readReferences((file) async {
          looked.add(file);
          if (looked.length == 1) await backup.restoreTo(ledger.db);
          return file == 'hand.webp' ? const SlipReference('C1') : null;
        }),
      );
      expect(looked.first, 'bank.webp');
      expect(looked.skip(1), [
        'other.webp',
        'hand.webp',
        'photo.webp',
        'bill.webp',
        'bank.webp',
      ]);
      final rows = await read<List<AttachmentRow>>(
        tester,
        ledger.db.select(ledger.db.attachments).get(),
      );
      final found = rows.singleWhere((a) => a.reference != null);
      expect(found.entryId, hand);
      expect(found.file, 'hand.webp');
    });

    testWidgets('are shown alone in the search and the history', (
      tester,
    ) async {
      await start(tester, FakeAttachments());
      await tap(tester, find.text('History'));
      shows(['Bank', 'Bill', 'Hand', 'Photo', 'Nothing']);
      // Not with [tap], which would scroll the tabs to reach the button.
      await tester.tap(find.byTooltip('Filter'));
      await tester.pumpAndSettle();
      await tap(tester, find.widgetWithText(ChoiceTile, 'With slip'));
      await tap(tester, find.text('Show 2 entries'));
      shows(['Bank', 'Bill']);
      await tap(tester, find.text('Clear filters'));
      shows(['Bank', 'Bill', 'Hand', 'Photo', 'Nothing']);

      await tap(tester, searchTab);
      await tap(tester, find.widgetWithText(ChoiceTile, 'With slip'));
      shows(['Bank', 'Bill']);
      expect(find.text('2 entries'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'bank');
      await tester.pumpAndSettle();
      shows(['Bank']);
      await tap(tester, find.widgetWithText(ChoiceTile, 'With slip'));
      expect(find.text('Clear filters'), findsNothing);
    });
  });

  testWidgets('search filters can be chosen, combined and cleared', (
    tester,
  ) async {
    await open(tester, phone, samples: true);
    await tap(tester, find.text('History'));
    await tap(tester, searchTab);
    await tap(tester, find.text('Category'));
    await tap(tester, find.text('Food'));
    expect(find.text('2 entries'), findsOneWidget);
    expect(find.text('BTS'), findsNothing);
    await tester.enterText(find.byType(TextField), '65');
    await tester.pumpAndSettle();
    expect(find.text('1 entry'), findsOneWidget);

    await tester.showKeyboard(find.byType(TextField));
    await tap(tester, find.text('Date'));
    await tap(tester, find.byTooltip('Close'));
    expect(tester.testTextInput.isVisible, isFalse, reason: 'closed for good');

    await tap(tester, find.text('Clear filters'));
    expect(find.text('Category'), findsOneWidget);
    expect(find.text('1 entry'), findsOneWidget, reason: 'the text stays');

    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Wallet'));
    await tap(tester, find.text('NEXT').last);
    expect(find.text('2 entries'), findsOneWidget);
    await tap(tester, find.text('Date'));
    await tap(tester, find.text('All time').last);
    expect(find.text('2 entries'), findsOneWidget);
  });

  testWidgets('holding + opens the wheel, sliding chooses', (tester) async {
    await open(tester, phone);
    final centre = tester.getCenter(addButton);
    final finger = await tester.startGesture(centre);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('Report'), findsOneWidget);
    // Far left, the first slice.
    await finger.moveTo(centre + const Offset(-110, -20));
    await tester.pump();
    await finger.up();
    await tester.pumpAndSettle();
    expect(find.text('Report'), findsNothing);
    expect(find.text('This month'), findsOneWidget);
    expect(find.text('Left over'), findsOneWidget);
  });

  testWidgets('a released wheel stays open and can be tapped away', (
    tester,
  ) async {
    await open(tester, phone);
    await tester.longPress(addButton);
    await tester.pumpAndSettle();
    expect(find.text('Report'), findsOneWidget);
    await tester.tapAt(const Offset(200, 100));
    await tester.pumpAndSettle();
    expect(find.text('Report'), findsNothing);
  });

  testWidgets('a wallet is added from a ready-made one', (tester) async {
    final ledger = await open(tester, phone);
    await tester.tap(find.text('Wallets').last);
    await tester.pumpAndSettle();
    await tap(tester, find.text('Add wallet'));
    await tap(tester, find.text('TrueMoney'));
    await tester.enterText(find.byType(TextField).last, '1,250.50');
    await tap(tester, find.text('Save'));
    final wallet = (await read(
      tester,
      ledger.db.select(ledger.db.wallets).get(),
    )).last;
    expect(wallet.name, 'TrueMoney');
    expect(wallet.type, WalletType.eWallet);
    expect(wallet.brand, WalletBrand.trueMoney);
    expect(wallet.opening, 125050);
  });

  testWidgets('a balance is fixed with a correction that can be undone', (
    tester,
  ) async {
    final ledger = await open(tester, phone);
    Future<int> cash() async =>
        (await read(tester, ledger.watchWallets().first)).single.balance.satang;
    await tap(tester, find.text('Wallets').last);
    await tap(tester, find.text('Cash').last);
    await tap(tester, find.text('Fix balance'));
    final field = find.byType(TextField);

    await tester.enterText(field, '0');
    await tester.pumpAndSettle();
    expect(find.text('That is what JodJang has too.'), findsOneWidget);
    await tap(tester, find.text('Save'));
    expect(field, findsOneWidget, reason: 'nothing to save');

    await tester.enterText(field, '-120.50');
    await tester.pumpAndSettle();
    expect(find.textContaining('−฿120.50'), findsOneWidget);
    await tester.enterText(field, '1,250.50');
    await tester.pumpAndSettle();
    expect(find.textContaining('+฿1,250.50'), findsOneWidget);
    await tap(tester, find.text('Save'));
    expect(field, findsNothing);
    expect(await cash(), 125050);

    await tap(tester, find.text('Balance correction'));
    await tap(tester, find.byTooltip('Delete'));
    expect(await cash(), 0);
    await tap(tester, find.text('Undo'));
    expect(await cash(), 125050);
  });

  testWidgets('what is owed on a card is typed without a minus', (
    tester,
  ) async {
    final ledger = await open(tester, phone);
    await read(
      tester,
      ledger.addWallet(
        name: 'Card',
        type: WalletType.credit,
        opening: const Money.baht(-100),
      ),
    );
    await tester.pumpAndSettle();
    await tap(tester, find.text('Wallets').last);
    await tap(tester, find.text('Card').last);
    await tap(tester, find.text('Fix balance'));
    expect(find.text('In JodJang: ฿100'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '300');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Save'));
    final wallets = await read(tester, ledger.watchWallets().first);
    expect(wallets.last.balance, const Money.baht(-300));
  });

  group('a credit card', () {
    final now = DateTime.now();
    final statement = now.subtract(const Duration(days: 4));
    final due = now.add(const Duration(days: 11));
    final date = DateFormat('d MMM').format(due);

    Future<(Ledger, String)> start(
      WidgetTester tester,
      Size size, {
      Reminders reminders = const Reminders(),
      Map<String, String> saved = const {},
    }) async {
      final ledger = await open(
        tester,
        size,
        reminders: reminders,
        saved: saved,
      );
      final card = await read(
        tester,
        ledger.addWallet(
          name: 'KTC',
          type: WalletType.credit,
          terms: (
            limit: const Money.baht(30000),
            statementDay: statement.day,
            dueDay: due.day,
            remindDays: 3,
          ),
        ),
      );
      for (final (daysAgo, baht) in [(6, 12000), (1, 500)]) {
        await read(
          tester,
          ledger.addEntry(
            EntryDraft(
              kind: EntryKind.expense,
              amount: Money.baht(baht),
              walletId: card,
              happenedAt: DateTime(now.year, now.month, now.day - daysAgo),
            ),
          ),
        );
      }
      await tester.pumpAndSettle();
      return (ledger, card);
    }

    Future<void> openCard(WidgetTester tester) async {
      await tap(tester, find.text('Wallets').last);
      await tap(tester, find.text('KTC').last);
    }

    /// The bar at the bottom would be in front of it otherwise.
    Future<void> pay(WidgetTester tester) async {
      final button = find.bySemanticsLabel('Pay: KTC');
      await Scrollable.ensureVisible(tester.element(button), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text('KTC bill'), findsOneWidget);
    }

    testWidgets('gets its days and limit in the editor', (tester) async {
      final ledger = await open(tester, phone);
      await tap(tester, find.text('Wallets').last);
      await tap(tester, find.text('Add wallet'));
      await tap(tester, find.text('Savings'));
      expect(find.text('Day the bill is made up'), findsNothing);
      await tester.enterText(find.byType(TextField).first, 'KTC');
      await tap(tester, find.text('Credit card'));
      await tester.enterText(find.byType(TextField).last, '30000');
      await tap(tester, find.text('Choose').first);
      await tap(tester, find.bySemanticsLabel('Day 17'));
      await tap(tester, find.text('Choose'));
      await tap(tester, find.bySemanticsLabel('Last day of the month'));
      expect(find.text('Day 17'), findsOneWidget);
      await tester.drag(
        find.text('Day it has to be paid by'),
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();
      await tap(tester, find.text('1 day before'));
      await tap(tester, find.text('Save'));
      final wallet = (await read(tester, ledger.watchWallets().first)).last;
      expect(wallet.terms, (
        limit: const Money.baht(30000),
        statementDay: 17,
        dueDay: 31,
        remindDays: 1,
      ));

      // Something else than a card has none of it.
      await tap(tester, find.text('KTC').last);
      await tap(tester, find.byTooltip('Edit wallet'));
      await tap(tester, find.text('Bank'));
      await tap(tester, find.text('Save'));
      expect(
        (await read(tester, ledger.watchWallets().first)).last.row.statementDay,
        isNull,
      );
    });

    for (final (name, size) in [('phone', phone), ('tablet', tablet)]) {
      testWidgets('is paid from its bill on a $name', (tester) async {
        final (ledger, card) = await start(tester, size);
        expect(find.text('Card bills due'), findsOneWidget);
        expect(find.text(date), findsOneWidget);
        await pay(tester);
        await tap(tester, saveKey.last);
        final paid = (await entries(tester, ledger)).first;
        expect(paid.kind, EntryKind.transfer);
        expect(paid.amount, 1200000);
        expect((paid.walletId, paid.toWalletId), ('seed-cash', card));
        expect(find.text('Card bills due'), findsNothing);

        await openCard(tester);
        expect(find.text('Nothing left to pay on this bill.'), findsOneWidget);
        expect(find.text('฿500 will be on the next bill.'), findsOneWidget);
        expect(find.text('฿29,500 of ฿30,000 left to use'), findsOneWidget);
      });
    }

    testWidgets('is in sight when it is paid', (tester) async {
      final (ledger, _) = await start(tester, phone);
      for (final name in ['KBank', 'NEXT', 'BAAC', 'TrueMoney']) {
        final id = await read(
          tester,
          ledger.addWallet(name: name, type: WalletType.bank),
        );
        // In front of the card.
        await read(
          tester,
          (ledger.db.update(ledger.db.wallets)..where((w) => w.id.equals(id)))
              .write(const WalletsCompanion(position: Value(0))),
        );
      }
      await tester.pumpAndSettle();
      await pay(tester);
      final chips = find.widgetWithText(ChoiceTile, 'KTC');
      expect(tester.widget<ChoiceTile>(chips.last).selected, isTrue);
      expect(tester.getRect(chips.last).right, lessThan(phone.width));
    });

    testWidgets('says what is the least to pay', (tester) async {
      await start(tester, phone);
      await openCard(tester);
      expect(find.textContaining('The least is about ฿960'), findsOneWidget);
      expect(find.text('฿17,500 of ฿30,000 left to use'), findsOneWidget);
    });

    testWidgets('fits with large text on a small phone', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await start(tester, const Size(320, 600));
      expect(tester.takeException(), isNull);
      await pay(tester);
      expect(tester.takeException(), isNull);
      await tap(tester, find.byTooltip('Close'));
      await openCard(tester);
      expect(tester.takeException(), isNull);
      await tap(tester, find.byTooltip('Edit wallet'));
      await tap(tester, find.text('Day ${statement.day}'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('reminds of the open bill and of the next', (tester) async {
      final reminders = FakeReminders();
      final (ledger, card) = await start(tester, phone, reminders: reminders);
      expect(reminders.all, hasLength(2));
      final first = reminders.all.first;
      expect(first.title, 'KTC bill');
      expect(first.body, contains('฿12,000'));
      expect(first.day, Day.of(due).plusDays(-3));
      expect(reminders.all.last.body, isNot(contains('฿')));
      await read(
        tester,
        ledger.addEntry(
          EntryDraft(
            kind: EntryKind.transfer,
            amount: const Money.baht(12500),
            walletId: 'seed-cash',
            toWalletId: card,
            happenedAt: now,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(reminders.all, isEmpty);
    });

    testWidgets('hides its amounts', (tester) async {
      final reminders = FakeReminders();
      await start(
        tester,
        phone,
        reminders: reminders,
        saved: {'hideAmounts': 'yes'},
      );
      expect(reminders.all.first.body, isNot(contains('฿')));
      await openCard(tester);
      for (final t in tester.widgetList<RichText>(find.byType(RichText))) {
        expect(
          t.text.toPlainText(),
          isNot(matches('12,000|30,000|17,500|960|500')),
        );
      }
    });
  });

  testWidgets('a budget is set, used, changed and removed', (tester) async {
    final ledger = await open(tester, phone);
    final tab = find.text('Budgets');
    expect(tab, findsOneWidget, reason: 'no card before there is a budget');
    await tap(tester, tab);
    expect(find.text('No budgets yet'), findsOneWidget);
    await tap(tester, find.text('Add budget'));
    expect(
      tester
          .widgetList<ChoiceTile>(find.byType(ChoiceTile))
          .where((t) => t.selected),
      isEmpty,
      reason: 'nothing is chosen yet',
    );
    await tap(tester, find.text('Food').last);
    await tester.enterText(find.byType(TextField), '300');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Save'));
    expect(find.text('฿300 left'), findsOneWidget);

    await read(
      tester,
      ledger.addEntry(
        EntryDraft(
          kind: EntryKind.expense,
          amount: const Money.baht(365),
          walletId: 'seed-cash',
          categoryId: 'seed-food',
          happenedAt: DateTime.now(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('฿65 over'), findsOneWidget);
    expect(find.text('฿365 of ฿300'), findsOneWidget);

    await tap(tester, find.text('Add budget'));
    expect(find.text('All spending'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(ChoiceTile), matching: find.text('Food')),
      findsNothing,
      reason: 'it has a budget already',
    );
    await tap(tester, find.byTooltip('Close'));

    await tap(tester, find.text('฿65 over'));
    await tester.enterText(find.byType(TextField), '1,000');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Save'));
    expect(find.text('฿635 left'), findsOneWidget);
    await tap(tester, find.text('Overview'));
    expect(find.text('฿635 left'), findsOneWidget, reason: 'on the home page');

    await tap(tester, tab.first);
    await tap(tester, find.text('฿635 left'));
    await tap(tester, find.text('Remove budget'));
    expect(find.text('No budgets yet'), findsOneWidget);
    await tap(tester, find.text('Undo'));
    expect(find.text('฿635 left'), findsOneWidget);
  });

  testWidgets('what comes back is set up, then waits to be confirmed', (
    tester,
  ) async {
    final reminders = FakeReminders();
    final ledger = await open(tester, phone, reminders: reminders);
    expect(find.text('Due'), findsNothing);
    await tap(tester, find.text('Recurring'));
    await tap(tester, find.text('Add recurring entry'));
    await tester.enterText(find.byType(TextField).first, '419');
    await tester.enterText(find.byType(TextField).last, 'Netflix');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Subscriptions'));
    await tap(tester, find.text('Save'));
    expect(find.text('Every month, Today'), findsOneWidget);
    expect(
      find.text('Notifications are off'),
      findsWidgets,
      reason: 'a reminder is on, but Android does not show it',
    );
    expect(await entries(tester, ledger), isEmpty);

    final today = Day.of(DateTime.now());
    final next = Rhythm.month.after(today, today);
    expect(reminders.all.first.day, today);
    expect(reminders.all.first.title, 'Netflix');
    expect(reminders.all.first.body, startsWith('฿419, due '));
    expect(reminders.all, hasLength(9));

    await tap(tester, find.text('Overview'));
    expect(find.text('Due'), findsOneWidget);
    final confirm = find.bySemanticsLabel('Confirm: Netflix');
    await tap(tester, confirm);
    expect(find.text('Due'), findsNothing);
    final saved = (await entries(tester, ledger)).single;
    expect((saved.amount, saved.note), (41900, 'Netflix'));
    expect(saved.categoryId, 'seed-subscriptions');
    expect(reminders.all.first.day, next);

    await tap(tester, find.text('Undo'));
    expect(confirm, findsOneWidget);
    expect(await entries(tester, ledger), isEmpty);
    expect(reminders.all.first.day, today);

    reminders.allows = true;
    await tap(tester, find.text('Wallets').last);
    reminders.opened!();
    await tester.pumpAndSettle();
    expect(confirm, findsOneWidget, reason: 'a tapped reminder opens Home');
  });

  testWidgets('what is due can be changed or skipped first', (tester) async {
    final ledger = await open(tester, phone);
    final today = Day.of(DateTime.now());
    final due = today.plusDays(-3);
    await read(
      tester,
      ledger.addRepeat(
        RepeatDraft(
          kind: EntryKind.expense,
          amount: const Money.baht(900),
          walletId: 'seed-cash',
          note: 'Power',
          rhythm: Rhythm.week,
          next: due,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tap(tester, find.text('Power'));
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.bySemanticsLabel('Erase last digit'));
      await tester.pump();
    }
    await tester.tap(find.text('8'));
    await tester.tap(find.text('7'));
    await tester.tap(find.text('5'));
    await tester.pumpAndSettle();
    await tap(tester, saveKey);
    final saved = (await entries(tester, ledger)).single;
    expect((saved.amount, saved.day), (87500, due.number));
    expect(find.text('Due'), findsNothing, reason: 'next is in four days');

    await tap(tester, find.text('Undo'));
    await tap(tester, find.text('Power'));
    await tap(tester, find.byTooltip('Skip this time'));
    expect(find.text('Due'), findsNothing);
    expect(await entries(tester, ledger), isEmpty);
    await tap(tester, find.text('Undo'));
    expect(find.text('Due'), findsOneWidget);

    await tap(tester, find.text('Recurring'));
    await tap(tester, find.text('Power'));
    await tap(tester, find.text('Remove'));
    expect(find.text('Nothing recurring yet'), findsOneWidget);
    await tap(tester, find.text('Undo'));
    expect(find.text('Power'), findsOneWidget);

    await tap(tester, find.text('Power'));
    await tester.enterText(find.byType(TextField).last, '');
    await tap(tester, find.text('Save'));
    expect(
      find.text('Expense'),
      findsOneWidget,
      reason: 'without a name or category it still says what it is',
    );
  });

  testWidgets('a short page starts at the top', (tester) async {
    await open(tester, phone);
    for (final (place, tab, sub) in [
      ('Home', 'Spending', 'This month'),
      ('Home', 'Income', 'This month'),
      ('History', 'Spending', 'This month'),
      ('Wallets', 'Categories', 'Expense'),
    ]) {
      await tap(tester, find.text(place).last);
      await tap(tester, find.text(tab).first);
      final under = tester.getBottomLeft(find.text(sub).last).dy;
      final cards = [
        for (final card in find.byType(FlatCard).evaluate())
          tester.getTopLeft(find.byWidget(card.widget)).dy,
      ].where((y) => y > under);
      expect(
        cards.reduce(math.min) - under,
        lessThan(40),
        reason: '$place, $tab',
      );
    }
  });

  testWidgets('a list is written, changed, ticked and bought as one', (
    tester,
  ) async {
    final ledger = await open(tester, phone);
    await tap(tester, find.text('List'));
    expect(find.text('Nothing on the list'), findsOneWidget);
    final add = find.bySemanticsLabel('Add to list');
    Future<void> write(String name, [String price = '']) async {
      await tester.enterText(find.byType(TextField).first, name);
      await tester.enterText(find.byType(TextField).last, price);
      await tester.pumpAndSettle();
      await tap(tester, add);
    }

    await write('Milk', '47.50');
    await write('Eggs');
    await write('Call the bank');
    await tap(tester, add);
    final items = await read(
      tester,
      ledger.db.select(ledger.db.listItems).get(),
    );
    expect(items, hasLength(3), reason: 'an empty one is not added');

    await tap(tester, find.text('Eggs'));
    await tester.enterText(find.byType(TextField).last, '65');
    await tester.enterText(find.widgetWithText(TextField, 'Eggs'), 'Ten eggs');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Save'));
    expect(find.text('Ten eggs'), findsOneWidget);

    await tap(tester, find.bySemanticsLabel('Tick: Milk'));
    await tap(tester, find.bySemanticsLabel('Tick: Ten eggs'));
    await tap(tester, find.text('Save as expense'));
    await tap(tester, saveKey.last);
    final saved = (await entries(tester, ledger)).single;
    expect(saved.amount, 11250);
    expect(saved.categoryId, 'seed-groceries');
    expect(saved.note, allOf(contains('Milk'), contains('Ten eggs')));
    expect(find.text('Milk'), findsNothing);
    expect(find.text('Call the bank'), findsOneWidget);

    await tap(tester, find.text('Undo'));
    expect(find.text('Milk'), findsOneWidget);
    expect(await entries(tester, ledger), isEmpty);

    await tap(tester, find.text('Take off the list'));
    expect(find.text('Milk'), findsNothing);
    await tap(tester, find.text('Undo'));
    expect(find.text('Milk'), findsOneWidget);

    await tap(tester, find.text('Overview'));
    expect(find.text('Call the bank'), findsOneWidget, reason: 'on Home');
    expect(find.text('2 ticked'), findsOneWidget);
    await tap(tester, find.text('Call the bank'));
    await tap(tester, find.byTooltip('Delete'));
    expect(find.text('Call the bank'), findsNothing);
  });

  testWidgets('language and effects are saved', (tester) async {
    final ledger = await open(tester, phone);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tap(tester, find.text('ไทย'));
    expect(find.text('ภาษา'), findsOneWidget);
    await tap(tester, find.byType(Switch).last);
    final saved = Settings(await read(tester, ledger.preferences()));
    expect(saved.locale, const Locale('th'));
    expect(saved.fullEffects, isFalse);
  });

  /// Opens a keyboard that takes [height] from the bottom of the window.
  void showKeyboard(WidgetTester tester, double height) {
    tester.view.viewInsets = FakeViewPadding(bottom: height);
    addTearDown(tester.view.resetViewInsets);
  }

  for (final MapEntry(key: name, value: size) in sizes.entries) {
    testWidgets('a note can be typed on a $name', (tester) async {
      final ledger = await open(tester, size);
      if (size != tablet) await tap(tester, addButton.first);
      final note = find.byType(TextField);
      await tap(tester, find.text('9'));
      await tester.ensureVisible(note);
      await tester.showKeyboard(note);
      showKeyboard(tester, size.height * 0.45);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(saveKey, findsNothing, reason: 'the keypad makes room');
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isTrue,
      );
      tester.testTextInput.enterText('BTS');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      await tap(tester, saveKey);
      expect((await entries(tester, ledger)).single.note, 'BTS');
    });
  }

  testWidgets('on a tablet a draft survives a look at another place', (
    tester,
  ) async {
    await open(tester, tablet, samples: true);
    await tap(tester, find.text('00'));
    await tap(tester, find.text('8'));
    expect(find.text('฿8'), findsOneWidget);
    await tap(tester, find.text('Settings'));
    expect(find.text('฿8'), findsNothing);
    await tap(tester, find.text('History'));
    expect(find.text('฿8'), findsOneWidget);

    // An entry that was open for changes is not kept.
    await tap(tester, find.text('BTS').first);
    expect(find.text('Edit entry'), findsOneWidget);
    await tap(tester, find.text('Settings'));
    await tap(tester, find.text('History'));
    expect(find.text('Edit entry'), findsNothing);
    expect(find.text('Add entry'), findsOneWidget);
  });

  testWidgets('a wallet gets another icon and keeps its name and type', (
    tester,
  ) async {
    final ledger = await open(tester, phone);
    final id = await read(
      tester,
      ledger.addWallet(name: 'Rainy days', type: WalletType.savings),
    );
    Future<WalletRow> row() async => (await read(
      tester,
      ledger.db.select(ledger.db.wallets).get(),
    )).firstWhere((w) => w.id == id);
    await tap(tester, find.text('Wallets').last);
    await tap(tester, find.text('Rainy days'));
    await tap(tester, find.bySemanticsLabel('Edit wallet'));
    await tap(tester, find.text('Change icon'));
    await tap(tester, find.text('GSB'));
    await tap(tester, find.text('Save'));
    var now = await row();
    expect(now.brand, WalletBrand.gsb);
    expect((now.name, now.type), ('Rainy days', WalletType.savings));

    // The way back leaves everything as it was, and a type takes it off.
    await tap(tester, find.bySemanticsLabel('Edit wallet'));
    await tap(tester, find.text('Change icon'));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Save'), findsOneWidget);
    await tap(tester, find.text('Change icon'));
    await tap(tester, find.text('Savings').last);
    await tap(tester, find.text('Save'));
    now = await row();
    expect(now.brand, isNull);
    expect(now.type, WalletType.savings);
  });

  testWidgets('a new card stays a card when it gets the icon of a bank', (
    tester,
  ) async {
    final ledger = await open(tester, phone);
    await tap(tester, find.text('Wallets').last);
    await tap(tester, find.text('Add wallet'));
    // Without a word about the type, it is what the bank or app usually is.
    await tap(tester, find.text('KBank'));
    await tap(tester, find.text('Change icon'));
    await tap(tester, find.text('TrueMoney'));
    await tap(tester, find.text('Credit card'));
    await tap(tester, find.text('Change icon'));
    await tap(tester, find.text('SCB'));
    await tester.enterText(find.byType(TextField).at(1), '10000');
    await tap(tester, find.text('Save'));
    final card = (await read(
      tester,
      ledger.watchWallets().first,
    )).firstWhere((w) => w.row.brand == WalletBrand.scb);
    expect(card.row.name, 'SCB');
    expect(card.row.type, WalletType.credit);
    expect(card.balance, const Money.baht(-10000));
  });

  testWidgets('deleting a wallet leaves room to choose with large text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(AppColors.light),
        localizationsDelegates: Strings.localizationsDelegates,
        home: Scaffold(
          body: TakeOver(
            title: 'Delete',
            question: 'Where to?',
            choices: [ChoiceTile(label: 'Cash', onTap: () {})],
            notes: ['A long note. ' * 12, 'Another one. ' * 12],
            hide: 'Hide',
            onHide: () {},
            onMove: () {},
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(ListView)).height, greaterThan(100));
  });

  testWidgets('a new entry starts with the wallet whose page it is', (
    tester,
  ) async {
    final ledger = await open(tester, phone);
    final id = await read(
      tester,
      ledger.addWallet(name: 'Second', type: WalletType.bank),
    );
    await tap(tester, find.text('Wallets').last);
    await tap(tester, find.text('Second'));
    await tap(tester, find.text('Add entry'));
    await tap(tester, find.text('6'));
    await tap(tester, saveKey);
    expect((await entries(tester, ledger)).single.walletId, id);
    expect(find.text('Went out this month'), findsOneWidget);
  });

  testWidgets('tapping save twice adds one wallet', (tester) async {
    final ledger = await open(tester, phone);
    await tester.tap(find.text('Wallets').last);
    await tester.pumpAndSettle();
    await tap(tester, find.text('Add wallet'));
    await tap(tester, find.text('Krungthai'));
    final save = tester.getCenter(find.text('Save'));
    await tester.tapAt(save);
    await tester.tapAt(save);
    await tester.pumpAndSettle();
    final wallets = await read(
      tester,
      ledger.db.select(ledger.db.wallets).get(),
    );
    expect(wallets, hasLength(2));
    expect(find.text('Add wallet'), findsOneWidget);
  });

  testWidgets('the last wallet in use cannot be hidden', (tester) async {
    await open(tester, phone);
    await tester.tap(find.text('Wallets').last);
    await tester.pumpAndSettle();
    await tap(tester, find.text('Cash').last);
    await tap(tester, find.byTooltip('Edit wallet'));
    expect(find.text('Hide wallet'), findsNothing);
  });

  group('History', () {
    /// Three expenses, A to C, from two wallets, and one income.
    Future<Ledger> start(WidgetTester tester, Size size) async {
      final ledger = await open(tester, size);
      final bank = await read(
        tester,
        ledger.addWallet(name: 'Trip', type: WalletType.bank),
      );
      final categories = await read(
        tester,
        ledger.db.select(ledger.db.categories).get(),
      );
      final food = categories.firstWhere((c) => c.seedKey == 'food').id;
      for (final (note, baht, kind, wallet, category) in [
        ('A', 10, EntryKind.expense, 'seed-cash', food),
        ('B', 20, EntryKind.expense, bank, food),
        ('C', 40, EntryKind.expense, bank, null),
        ('D', 500, EntryKind.income, bank, null),
      ]) {
        await read(
          tester,
          ledger.addEntry(
            EntryDraft(
              kind: kind,
              amount: Money.baht(baht),
              walletId: wallet,
              categoryId: category,
              note: note,
              happenedAt: DateTime.now(),
            ),
          ),
        );
      }
      await tester.tap(find.text('History').last);
      await tester.pumpAndSettle();
      return ledger;
    }

    Finder row(String note) => find.byWidgetPredicate(
      (w) => w is EntryRowTile && w.entry.row.note == note,
    );

    /// Not with [tap], which would scroll the tabs to reach the button.
    Future<void> openFilter(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Filter'));
      await tester.pumpAndSettle();
    }

    Future<Set<String>> notes(WidgetTester tester, Ledger ledger) async => {
      for (final e in await entries(tester, ledger)) e.note,
    };

    testWidgets('entries are chosen by holding one, deleted and brought back', (
      tester,
    ) async {
      final ledger = await start(tester, phone);
      await tester.longPress(row('A'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      await tap(tester, row('C'));
      await tap(tester, row('B'));
      await tap(tester, row('B'));
      expect(find.text('2 selected'), findsOneWidget);
      await tap(tester, find.text('Delete'));
      expect(await notes(tester, ledger), {'B', 'D'});
      expect(find.textContaining('selected'), findsNothing);
      expect(find.text('2 entries deleted'), findsOneWidget);
      await tap(tester, find.text('Undo'));
      expect(await notes(tester, ledger), {'A', 'B', 'C', 'D'});
    });

    testWidgets('all that are listed can be chosen, and let go of', (
      tester,
    ) async {
      final ledger = await start(tester, phone);
      await tap(tester, find.text('Spending').last);
      await tester.longPress(row('A'));
      await tester.pumpAndSettle();
      await tap(tester, find.text('All').last);
      expect(find.text('3 selected'), findsOneWidget);
      // Going back only ends choosing.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.textContaining('selected'), findsNothing);
      expect(row('A'), findsOneWidget);
      expect(await notes(tester, ledger), hasLength(4));
    });

    for (final MapEntry(key: name, value: size) in sizes.entries) {
      testWidgets('choosing and filtering fit on a $name', (tester) async {
        await start(tester, size);
        await tester.longPress(row('D'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tap(tester, find.byTooltip('Cancel'));
        await openFilter(tester);
        expect(tester.takeException(), isNull);
        await tap(tester, find.widgetWithText(ChoiceTile, 'Trip').last);
        await tap(tester, find.text('Show 3 entries'));
        expect(tester.takeException(), isNull);
        expect(find.text('3 entries'), findsOneWidget);
      });
    }

    testWidgets('is filtered by wallet and category in every tab', (
      tester,
    ) async {
      await start(tester, phone);
      await openFilter(tester);
      await tap(tester, find.widgetWithText(ChoiceTile, 'Trip'));
      await tap(tester, find.widgetWithText(ChoiceTile, 'Food'));
      await tap(tester, find.text('Show 1 entry'));
      expect(row('B'), findsOneWidget);
      expect(row('A'), findsNothing);
      expect(row('C'), findsNothing);
      // A category of spending means nothing among income.
      await tap(tester, find.text('Income').first);
      expect(row('D'), findsOneWidget);
      await tap(tester, find.text('Clear filters'));
      await tap(tester, find.text('All').first);
      expect(row('A'), findsOneWidget);
    });

    testWidgets('a chosen entry is let go of when it leaves the list', (
      tester,
    ) async {
      final ledger = await start(tester, phone);
      await tap(tester, find.text('Spending').last);
      await tester.longPress(row('A'));
      await tester.pumpAndSettle();
      await tap(tester, row('C'));
      final a = (await entries(
        tester,
        ledger,
      )).firstWhere((e) => e.note == 'A');
      await read(
        tester,
        ledger.changeEntry(
          a.id,
          EntryDraft(
            kind: EntryKind.income,
            amount: const Money.baht(10),
            walletId: a.walletId,
            note: 'A',
            happenedAt: a.happenedAt,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      await tap(tester, find.text('Delete'));
      expect(await notes(tester, ledger), {'A', 'B', 'D'});
    });

    testWidgets('lets go of an entry in the form when it is deleted', (
      tester,
    ) async {
      final ledger = await start(tester, tablet);
      await tap(tester, row('A'));
      expect(find.text('Edit entry'), findsOneWidget);
      await tester.longPress(row('A'));
      await tester.pumpAndSettle();
      await tap(tester, find.text('Delete').first);
      expect(await notes(tester, ledger), {'B', 'C', 'D'});
      expect(find.text('Edit entry'), findsNothing);
    });
  });

  group('holding a wallet', () {
    Future<List<WalletRow>> wallets(WidgetTester tester, Ledger ledger) async =>
        (await read(
          tester,
          ledger.db.select(ledger.db.wallets).get(),
        )).where((w) => w.deletedAt == null).toList();

    /// The app on the Wallets page with Cash and an empty "Trip".
    Future<(Ledger, String)> start(
      WidgetTester tester,
      Size size, {
      int money = 0,
    }) async {
      final ledger = await open(tester, size);
      final trip = await read(
        tester,
        ledger.addWallet(
          name: 'Trip',
          type: WalletType.bank,
          opening: Money.baht(money),
        ),
      );
      await tester.tap(find.text('Wallets').last);
      await tester.pumpAndSettle();
      return (ledger, trip);
    }

    Future<void> choose(
      WidgetTester tester,
      String wallet,
      String action,
    ) async {
      await tester.longPress(find.text(wallet).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(action).last);
      await tester.pumpAndSettle();
    }

    Future<void> spend(
      WidgetTester tester,
      Ledger ledger,
      EntryKind kind,
      int baht,
      String from, [
      String? to,
    ]) => read(
      tester,
      ledger.addEntry(
        EntryDraft(
          kind: kind,
          amount: Money.baht(baht),
          walletId: from,
          toWalletId: to,
          happenedAt: DateTime.now(),
        ),
      ),
    );

    for (final MapEntry(key: name, value: size) in sizes.entries) {
      testWidgets('opens a wheel that fits on a $name', (tester) async {
        await start(tester, size);
        await tester.longPress(find.text('Trip').first);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        for (final label in [
          'Edit',
          'Rename',
          'Fix balance',
          'Hide',
          'Delete',
        ]) {
          final at = tester.getRect(find.text(label).last);
          expect((Offset.zero & size).contains(at.topLeft), isTrue);
          expect((Offset.zero & size).contains(at.bottomRight), isTrue);
        }
        // Letting go without moving chose nothing, a tap outside closes it.
        await tester.tapAt(const Offset(2, 2));
        await tester.pumpAndSettle();
        expect(find.text('Rename'), findsNothing);
      });
    }

    testWidgets('renames it', (tester) async {
      final (ledger, _) = await start(tester, phone);
      await choose(tester, 'Trip', 'Rename');
      await tester.enterText(find.byType(TextField).last, 'Japan');
      await tester.pump();
      await tap(tester, find.text('Save'));
      expect((await wallets(tester, ledger)).last.name, 'Japan');
    });

    testWidgets('hides it, with a way back', (tester) async {
      final (ledger, _) = await start(tester, phone);
      await choose(tester, 'Trip', 'Hide');
      expect((await wallets(tester, ledger)).last.hidden, isTrue);
      await tap(tester, find.text('Undo'));
      expect((await wallets(tester, ledger)).last.hidden, isFalse);
    });

    testWidgets('deletes an empty one right away, with a way back', (
      tester,
    ) async {
      final (ledger, _) = await start(tester, phone);
      await choose(tester, 'Trip', 'Delete');
      expect(await wallets(tester, ledger), hasLength(1));
      expect(find.text('Trip'), findsNothing);
      await tap(tester, find.text('Undo'));
      expect(await wallets(tester, ledger), hasLength(2));
    });

    testWidgets('asks where its money goes when it has no entries', (
      tester,
    ) async {
      final (ledger, _) = await start(tester, phone, money: 500);
      await choose(tester, 'Trip', 'Delete');
      expect(find.textContaining('฿500 is in Trip'), findsOneWidget);
      await tap(tester, find.widgetWithText(ChoiceTile, 'Cash'));
      await tap(tester, find.text('Move and delete'));
      expect((await wallets(tester, ledger)).single.opening, 50000);
    });

    testWidgets('moves what is in it before deleting it', (tester) async {
      final (ledger, trip) = await start(tester, phone, money: 500);
      await spend(tester, ledger, EntryKind.expense, 120, trip);
      await spend(tester, ledger, EntryKind.transfer, 50, trip, 'seed-cash');
      await tester.pumpAndSettle();
      await choose(tester, 'Trip', 'Delete');
      expect(find.textContaining('2 entries are in Trip'), findsOneWidget);
      expect(await wallets(tester, ledger), hasLength(2));
      // Nothing happens until a wallet is chosen.
      await tap(tester, find.text('Move and delete'));
      expect(await wallets(tester, ledger), hasLength(2));
      await tap(tester, find.widgetWithText(ChoiceTile, 'Cash'));
      expect(find.textContaining('1 transfer between'), findsOneWidget);
      await tap(tester, find.text('Move and delete'));
      final left = await wallets(tester, ledger);
      expect(left.single.opening, 50000);
      expect((await entries(tester, ledger)).single.walletId, 'seed-cash');
      await tap(tester, find.text('Undo'));
      expect(await wallets(tester, ledger), hasLength(2));
      expect(await entries(tester, ledger), hasLength(2));
    });

    testWidgets('offers no way to lose the last one', (tester) async {
      await open(tester, phone);
      await tester.tap(find.text('Wallets').last);
      await tester.pumpAndSettle();
      await tester.longPress(find.byType(WalletHold).last);
      await tester.pumpAndSettle();
      expect(find.text('Rename'), findsOneWidget);
      expect(find.text('Hide'), findsNothing);
      expect(find.text('Delete'), findsNothing);
    });

    testWidgets('its page closes when it is deleted from there', (
      tester,
    ) async {
      final (ledger, _) = await start(tester, phone);
      await tap(tester, find.text('Trip').first);
      await tap(tester, find.byTooltip('Edit wallet'));
      await tap(tester, find.text('Delete wallet'));
      expect(await wallets(tester, ledger), hasLength(1));
      expect(find.byTooltip('Edit wallet'), findsNothing);
      expect(find.text('Add wallet'), findsOneWidget);
    });

    testWidgets('works on the jars at home too', (tester) async {
      await open(tester, phone, samples: true);
      final jar = find.byType(WalletHold).first;
      await tester.ensureVisible(jar);
      await tester.longPress(jar);
      await tester.pumpAndSettle();
      expect(find.text('Rename'), findsOneWidget);
    });
  });

  group('holding', () {
    Future<void> choose(WidgetTester tester, Finder what, String action) async {
      await tester.ensureVisible(what);
      await tester.pumpAndSettle();
      await tester.longPress(what);
      await tester.pumpAndSettle();
      await tester.tap(find.text(action).last);
      await tester.pumpAndSettle();
    }

    Future<Set<String>> categories(WidgetTester tester, Ledger ledger) async =>
        {
          for (final c in await read(
            tester,
            ledger.db.select(ledger.db.categories).get(),
          ))
            if (c.deletedAt == null && !c.hidden) c.name ?? c.seedKey!,
        };

    testWidgets('a category renames, hides and deletes it', (tester) async {
      final ledger = await open(tester, phone);
      await tester.tap(find.text('Wallets').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Categories'));
      await tester.pumpAndSettle();
      await choose(tester, find.text('Drinks'), 'Rename');
      await tester.enterText(find.byType(TextField).last, 'Coffee');
      await tester.pump();
      await tap(tester, find.text('Save'));
      expect(await categories(tester, ledger), contains('Coffee'));
      await choose(tester, find.text('Coffee'), 'Hide');
      expect(await categories(tester, ledger), isNot(contains('Coffee')));
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      await choose(tester, find.text('Coffee'), 'Delete');
      expect(find.text('Category deleted'), findsOneWidget);
      expect(await categories(tester, ledger), isNot(contains('Coffee')));
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(await categories(tester, ledger), contains('Coffee'));
    });

    testWidgets('a category with entries asks where they go', (tester) async {
      final ledger = await open(tester, phone);
      final food = (await read(
        tester,
        ledger.db.select(ledger.db.categories).get(),
      )).firstWhere((c) => c.seedKey == 'food').id;
      await read(
        tester,
        ledger.addEntry(
          EntryDraft(
            kind: EntryKind.expense,
            amount: const Money.baht(60),
            walletId: 'seed-cash',
            categoryId: food,
            happenedAt: DateTime.now(),
          ),
        ),
      );
      await read(tester, ledger.setBudget(food, const Money.baht(900)));
      await tester.tap(find.text('Wallets').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Categories'));
      await tester.pumpAndSettle();
      await choose(tester, find.text('Food'), 'Delete');
      expect(find.textContaining('1 entry is in Food'), findsOneWidget);
      expect(find.text('Its budget will be deleted too.'), findsOneWidget);
      await tap(tester, find.widgetWithText(ChoiceTile, 'No category'));
      await tap(tester, find.text('Move and delete'));
      expect((await entries(tester, ledger)).single.categoryId, isNull);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect((await entries(tester, ledger)).single.categoryId, food);
    });

    testWidgets('a budget deletes it, with a way back', (tester) async {
      final ledger = await open(tester, phone);
      await read(tester, ledger.setBudget(null, const Money.baht(900)));
      await tap(tester, find.text('Budgets').first);
      await choose(tester, find.byType(BudgetLine).last, 'Delete');
      expect(find.byType(BudgetLine), findsNothing);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.byType(BudgetLine), findsWidgets);
    });

    testWidgets('what comes back skips or deletes it', (tester) async {
      final ledger = await open(tester, phone);
      final today = Day.of(DateTime.now());
      await read(
        tester,
        ledger.addRepeat(
          RepeatDraft(
            kind: EntryKind.expense,
            amount: const Money.baht(149),
            walletId: 'seed-cash',
            note: 'Music',
            rhythm: Rhythm.week,
            next: today,
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<RepeatRow> row() async => (await read(
        tester,
        ledger.db.select(ledger.db.repeats).get(),
      )).single;
      // On the home page, where it waits.
      await choose(tester, find.text('Music').first, 'Skip');
      expect((await row()).nextDay, today.plusDays(7).number);
      await tap(tester, find.text('Recurring').first);
      await choose(tester, find.text('Music').last, 'Delete');
      expect((await row()).deletedAt, isNotNull);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect((await row()).deletedAt, isNull);
    });

    testWidgets('a thing on the list ticks or deletes it', (tester) async {
      final ledger = await open(tester, phone);
      await read(tester, ledger.addItem('Milk'));
      await tap(tester, find.text('List').first);
      Future<ItemRow> row() async => (await read(
        tester,
        ledger.db.select(ledger.db.listItems).get(),
      )).single;
      await choose(tester, find.text('Milk').last, 'Tick');
      expect((await row()).tickedAt, isNotNull);
      await choose(tester, find.text('Milk').last, 'Untick');
      expect((await row()).tickedAt, isNull);
      await choose(tester, find.text('Milk').last, 'Delete');
      expect((await row()).deletedAt, isNotNull);
    });

    group('a new entry takes the category of its note', () {
      /// The categories by what the app calls them inside.
      late Map<String, String> ids;

      Future<Ledger> start(WidgetTester tester) async {
        final ledger = await open(tester, tablet);
        ids = {
          for (final c in await read(
            tester,
            ledger.db.select(ledger.db.categories).get(),
          ))
            ?c.seedKey: c.id,
        };
        return ledger;
      }

      Future<void> add(
        WidgetTester tester,
        Ledger ledger,
        String note,
        String? category, {
        EntryKind kind = EntryKind.expense,
        int day = 1,
      }) => read(
        tester,
        ledger.addEntry(
          EntryDraft(
            kind: kind,
            amount: const Money.baht(20),
            walletId: 'seed-cash',
            categoryId: category == null ? null : ids[category],
            note: note,
            happenedAt: DateTime(2020, 12, day, 9),
          ),
        ),
      );

      Future<void> type(WidgetTester tester, String note) async {
        await tester.enterText(find.byType(TextField).last, note);
        for (var i = 0; i < 3; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pumpAndSettle();
        }
      }

      /// Saves the form and gives the category it had.
      Future<String?> saved(WidgetTester tester, Ledger ledger) async {
        await tap(tester, find.text('7'));
        await tap(tester, saveKey);
        final id = (await read(
          tester,
          (ledger.db.select(
            ledger.db.entries,
          )..where((e) => e.amount.equals(700))).get(),
        )).last.categoryId;
        await read(
          tester,
          (ledger.db.delete(
            ledger.db.entries,
          )..where((e) => e.amount.equals(700))).go(),
        );
        return ids.entries.where((e) => e.value == id).firstOrNull?.key;
      }

      testWidgets('had last, whatever the letters', (tester) async {
        final ledger = await start(tester);
        await add(tester, ledger, 'Market', 'food', day: 1);
        await add(tester, ledger, 'Market', 'groceries', day: 3);
        await add(tester, ledger, 'Market', null, day: 4);
        await add(tester, ledger, 'Market', 'food', day: 2);
        await type(tester, ' market ');
        expect(await saved(tester, ledger), 'groceries');
        // The next one starts with nothing.
        expect(await saved(tester, ledger), isNull);
        // And only the same note counts.
        await type(tester, 'Market');
        await type(tester, 'Markets');
        expect(await saved(tester, ledger), isNull);
      });

      testWidgets('but what the user picks stays', (tester) async {
        final ledger = await start(tester);
        await add(tester, ledger, 'Market', 'groceries');
        await tap(tester, find.text('Food'));
        await type(tester, 'Market');
        expect(await saved(tester, ledger), 'food');
        // None is a choice too.
        await type(tester, 'Market');
        await tap(tester, find.text('Groceries'));
        await type(tester, 'market');
        expect(await saved(tester, ledger), isNull);
      });

      testWidgets('of its own kind, and none that is hidden', (tester) async {
        final ledger = await start(tester);
        await add(tester, ledger, 'Ann', 'food');
        await add(tester, ledger, 'Ann', 'salary', kind: EntryKind.income);
        await type(tester, 'Ann');
        await tap(tester, find.text('Income').last);
        await type(tester, 'Ann');
        expect(await saved(tester, ledger), 'salary');
        await read(
          tester,
          (ledger.db.update(ledger.db.categories)
                ..where((c) => c.id.equals(ids['salary']!)))
              .write(const CategoriesCompanion(hidden: Value(true))),
        );
        await type(tester, 'Ann');
        expect(await saved(tester, ledger), isNull);
      });
    });

    testWidgets('a half-typed entry lets go of a deleted category', (
      tester,
    ) async {
      final ledger = await open(tester, tablet);
      final food = (await read(
        tester,
        ledger.db.select(ledger.db.categories).get(),
      )).firstWhere((c) => c.seedKey == 'food').id;
      await tap(tester, find.text('Food'));
      await tap(tester, find.text('7'));
      await read(tester, ledger.mergeCategory(food, null));
      await tester.pumpAndSettle();
      await tap(tester, saveKey);
      final entry = (await entries(tester, ledger)).single;
      expect(entry.amount, 700);
      expect(entry.categoryId, isNull);
    });
  });

  group('the lock', () {
    const on = {'lock': 'yes'};
    late FakeLock lock;
    late DateTime now;
    setUp(() {
      lock = FakeLock();
      now = DateTime(2026, 12, 14, 9);
    });

    Future<void> leave(WidgetTester tester) async {
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
    }

    Future<void> comeBack(WidgetTester tester) async {
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
    }

    testWidgets('shows nothing before it is opened', (tester) async {
      final ledger = await open(
        tester,
        phone,
        samples: true,
        lock: lock,
        saved: on,
      );
      expect(lock.covered, isTrue);
      // It asked by itself, once.
      expect(lock.asked, ['Unlock JodJang']);
      expect(find.text('JodJang is locked'), findsOneWidget);
      expect(find.text('In all wallets', skipOffstage: false), findsNothing);
      lock.answer = LockAnswer.yes;
      await tap(tester, find.text('Unlock'));
      expect(find.text('JodJang is locked'), findsNothing);
      expect(find.text('In all wallets'), findsOneWidget);
      expect(await read(tester, ledger.preferences()), contains('lock'));
    });

    testWidgets('closes after a minute away and keeps what was open', (
      tester,
    ) async {
      lock.answer = LockAnswer.yes;
      await open(tester, phone, lock: lock, clock: () => now, saved: on);
      await tap(tester, addButton);
      await tap(tester, find.text('7'));
      lock.asked.clear();

      await leave(tester);
      now = now.add(const Duration(seconds: 59));
      await comeBack(tester);
      expect(lock.asked, isEmpty);

      lock.answer = LockAnswer.no;
      await leave(tester);
      now = now.add(const Duration(seconds: 60));
      await comeBack(tester);
      expect(lock.asked, hasLength(1));
      expect(find.text('JodJang is locked'), findsOneWidget);
      expect(find.text('Add entry'), findsNothing);

      // Going back leaves the app instead of closing what is behind.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      lock.answer = LockAnswer.yes;
      await tap(tester, find.text('Unlock'));
      expect(find.text('Add entry'), findsOneWidget);
      expect(find.textContaining('7', findRichText: true), findsWidgets);
    });

    testWidgets('asks again when the user comes back to it', (tester) async {
      await open(tester, phone, lock: lock, clock: () => now, saved: on);
      expect(lock.asked, hasLength(1));
      await leave(tester);
      await comeBack(tester);
      expect(lock.asked, hasLength(2));
    });

    testWidgets('a back gesture closes nothing behind it', (tester) async {
      Future<void> swipe() async {
        Future<void> send(String method, [Object? arguments]) =>
            tester.binding.defaultBinaryMessenger.handlePlatformMessage(
              'flutter/backgesture',
              const StandardMethodCodec().encodeMethodCall(
                MethodCall(method, arguments),
              ),
              (_) {},
            );
        await send('startBackGesture', {
          'touchOffset': [5.0, 300.0],
          'progress': 0.0,
          'swipeEdge': 0,
        });
        await tester.pump();
        await send('commitBackGesture');
        await tester.pumpAndSettle();
      }

      lock.answer = LockAnswer.yes;
      await open(tester, phone, lock: lock, clock: () => now, saved: on);
      await tester.tap(find.text('Settings').last);
      await tester.pumpAndSettle();
      await tap(tester, find.text('Licenses'));
      final page = find.byType(LicensesPage, skipOffstage: false);
      expect(page, findsOneWidget);

      lock.answer = LockAnswer.no;
      await leave(tester);
      now = now.add(const Duration(minutes: 5));
      await comeBack(tester);
      expect(find.text('JodJang is locked'), findsOneWidget);
      await swipe();

      // Only now, because nothing moves behind the lock: a page that was
      // closed would go away after it opens.
      lock.answer = LockAnswer.yes;
      await tap(tester, find.text('Unlock'));
      expect(page, findsOneWidget);
      await swipe();
      expect(page, findsNothing);
    });

    testWidgets('closes when the clock was set back', (tester) async {
      lock.answer = LockAnswer.yes;
      await open(tester, phone, lock: lock, clock: () => now, saved: on);
      lock.answer = LockAnswer.no;
      await leave(tester);
      now = now.subtract(const Duration(hours: 1));
      await comeBack(tester);
      expect(find.text('JodJang is locked'), findsOneWidget);
    });

    testWidgets("does not ask for ever when Android's page covers the app", (
      tester,
    ) async {
      lock.answer = null;
      await open(tester, phone, lock: lock, clock: () => now, saved: on);
      await leave(tester);
      now = now.add(const Duration(minutes: 5));
      lock.waiting!.complete(LockAnswer.no);
      await comeBack(tester);
      expect(lock.asked, hasLength(1));
      await tap(tester, find.text('Unlock'));
      await leave(tester);
      now = now.add(const Duration(minutes: 5));
      lock.waiting!.complete(LockAnswer.yes);
      await comeBack(tester);
      expect(find.text('JodJang is locked'), findsNothing);
      expect(lock.asked, hasLength(2));
    });

    testWidgets('closes when the app was left while it asked', (tester) async {
      lock.answer = LockAnswer.yes;
      await open(tester, phone, lock: lock, clock: () => now, saved: on);
      await tester.tap(find.text('Settings').last);
      await tester.pumpAndSettle();
      lock.answer = null;
      await tap(tester, find.text('App lock'));
      await leave(tester);
      now = now.add(const Duration(minutes: 5));
      lock.waiting!.complete(LockAnswer.no);
      lock.answer = LockAnswer.no;
      await comeBack(tester);
      expect(find.text('JodJang is locked'), findsOneWidget);
    });

    testWidgets('is turned on and off only with the screen lock', (
      tester,
    ) async {
      final ledger = await open(tester, phone, lock: lock);
      Future<bool> isOn() async =>
          (await read(tester, ledger.preferences()))['lock'] == 'yes';
      await tester.tap(find.text('Settings').last);
      await tester.pumpAndSettle();
      await tap(tester, find.text('App lock'));
      expect(await isOn(), isFalse);
      lock.answer = LockAnswer.none;
      await tap(tester, find.text('App lock'));
      expect(await isOn(), isFalse);
      expect(find.textContaining('Set a screen lock'), findsOneWidget);
      lock.answer = LockAnswer.yes;
      await tap(tester, find.text('App lock'));
      expect(await isOn(), isTrue);
      expect(lock.covered, isTrue);
      lock.answer = LockAnswer.no;
      await tap(tester, find.text('App lock'));
      expect(await isOn(), isTrue);
      lock.answer = LockAnswer.yes;
      await tap(tester, find.text('App lock'));
      expect(await isOn(), isFalse);
      expect(lock.covered, isFalse);
    });

    testWidgets('lets the owner in when the screen lock is gone', (
      tester,
    ) async {
      lock.answer = LockAnswer.none;
      await open(tester, phone, lock: lock, saved: on);
      expect(find.text('In all wallets'), findsOneWidget);
    });

    for (final MapEntry(key: name, value: size) in sizes.entries) {
      testWidgets('fits on a $name', (tester) async {
        await open(tester, size, lock: lock, saved: on);
        expect(tester.takeException(), isNull);
        expect(find.text('Unlock').hitTestable(), findsOneWidget);
      });
    }
  });

  group('the widget', () {
    EntryKind shown(WidgetTester tester) =>
        tester.widget<KindSwitch>(find.byType(KindSwitch)).kind;

    for (final (name, size) in [('phone', phone), ('tablet', tablet)]) {
      testWidgets('starts the app with its form on a $name', (tester) async {
        await open(tester, size, quickAdd: FakeQuickAdd(EntryKind.income));
        expect(shown(tester), EntryKind.income);
      });

      testWidgets('keeps what was typed on a $name', (tester) async {
        final widget = FakeQuickAdd();
        await open(tester, size, quickAdd: widget);
        await widget.tap(tester, EntryKind.expense);
        await tap(tester, find.text('7'));
        await widget.tap(tester, EntryKind.transfer);
        // One form, not a second one on top.
        expect(shown(tester), EntryKind.transfer);
        expect(find.textContaining('฿7', findRichText: true), findsOneWidget);
      });
    }

    testWidgets('opens one form after the setup', (tester) async {
      await open(
        tester,
        phone,
        started: false,
        quickAdd: FakeQuickAdd(EntryKind.income),
      );
      expect(find.byType(EntryForm, skipOffstage: false), findsNothing);
      await finishSetup(tester);
      expect(find.byType(EntryForm, skipOffstage: false), findsOneWidget);
      expect(shown(tester), EntryKind.income);
    });

    testWidgets('leaves something else that is open as it was', (tester) async {
      final widget = FakeQuickAdd();
      await open(tester, phone, quickAdd: widget);
      await tap(tester, find.text('Settings').last);
      await tap(tester, find.text('Licenses'));
      expect(find.byType(LicensesPage), findsOneWidget);
      await widget.tap(tester, EntryKind.expense);
      expect(find.byType(EntryForm), findsOneWidget);
      await tap(tester, find.byIcon(Icons.close_rounded));
      expect(find.byType(LicensesPage), findsOneWidget);
    });

    testWidgets('shows the form beside the page on a tablet', (tester) async {
      final widget = FakeQuickAdd();
      await open(tester, tablet, quickAdd: widget);
      await tap(tester, find.text('Settings').last);
      expect(find.byType(EntryForm), findsNothing);
      await widget.tap(tester, EntryKind.income);
      expect(shown(tester), EntryKind.income);
    });

    testWidgets('waits behind the lock', (tester) async {
      final lock = FakeLock();
      final widget = FakeQuickAdd(EntryKind.income);
      await open(
        tester,
        phone,
        quickAdd: widget,
        lock: lock,
        saved: {'lock': 'yes'},
      );
      expect(find.byType(EntryForm, skipOffstage: false), findsNothing);
      lock.answer = LockAnswer.yes;
      await tap(tester, find.text('Unlock'));
      expect(shown(tester), EntryKind.income);
    });

    testWidgets('speaks the language of the app and can be placed from it', (
      tester,
    ) async {
      final widget = FakeQuickAdd();
      await open(tester, phone, quickAdd: widget);
      expect(widget.language, isNull);
      await tap(tester, find.text('Settings').last);
      final byHand = find.textContaining('Hold an empty spot');
      await tap(tester, find.text('Home screen widget'));
      await tester.pump(const Duration(seconds: 2));
      expect(widget.placed, 1);
      expect(byHand, findsNothing);
      expect(find.text('It is on the home screen now'), findsOneWidget);
      widget.placing = false;
      await tap(tester, find.text('Home screen widget'));
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(byHand, findsOneWidget);
      await tap(tester, find.text('ไทย'));
      expect(widget.language, 'th');
    });
  });

  group('the summary', () {
    final now = DateTime.now();
    final thisMonth = Month.of(Day.of(now));

    Future<Ledger> start(
      WidgetTester tester, {
      Map<String, String> saved = const {},
    }) async {
      final ledger = await open(tester, phone, saved: saved);
      Future<void> add(int back, int baht, String category, String note) =>
          read(
            tester,
            ledger.addEntry(
              EntryDraft(
                kind: EntryKind.expense,
                amount: Money.baht(baht),
                walletId: 'seed-cash',
                categoryId: 'seed-$category',
                note: note,
                happenedAt: DateTime(now.year, now.month - back),
              ),
            ),
          );
      await add(0, 300, 'food', 'Noodles');
      await add(1, 100, 'food', 'Rice');
      await add(1, 900, 'shopping', 'Shoes');
      await add(8, 70, 'fun', 'Cinema');
      await tester.pumpAndSettle();
      await tap(tester, find.text('This month'));
      return ledger;
    }

    Finder month(int back) => find.bySemanticsLabel(
      RegExp(
        '^${DateFormat('MMMM y').format(thisMonth.plus(-back).range.from.date)}:',
      ),
    );

    testWidgets('compares a month with the one before it', (tester) async {
      await start(tester);
      expect(find.textContaining('฿700 less than '), findsOneWidget);
      expect(find.text('฿200 more'), findsOneWidget);
      expect(find.text('฿900 less'), findsOneWidget);
      expect(find.text('Noodles', skipOffstage: false), findsOneWidget);
      expect(find.text('Shoes', skipOffstage: false), findsNothing);
    });

    testWidgets('goes to the month that is tapped, and further back', (
      tester,
    ) async {
      await start(tester);
      await tap(tester, month(1));
      expect(find.text('Shoes', skipOffstage: false), findsOneWidget);
      // Nothing to hold it against, so each gets its share.
      expect(find.text('90%'), findsOneWidget);
      expect(find.textContaining('less'), findsNothing);

      expect(month(8), findsNothing);
      for (var i = 0; i < 7; i++) {
        await tap(tester, find.bySemanticsLabel('Month before'));
      }
      expect(month(8), findsOneWidget);
      expect(find.text('Cinema', skipOffstage: false), findsOneWidget);
      expect(find.bySemanticsLabel('Month before'), findsNothing);
    });

    testWidgets('follows what is changed', (tester) async {
      await start(tester);
      await tap(tester, find.text('Noodles', skipOffstage: false));
      await tap(tester, find.byTooltip('Delete'));
      expect(find.textContaining('฿1,000 less than '), findsOneWidget);
      expect(find.text('Noodles', skipOffstage: false), findsNothing);
    });

    testWidgets('lets go of a later month with its last entry', (tester) async {
      final ledger = await start(tester);
      final id = await read(
        tester,
        ledger.addEntry(
          EntryDraft(
            kind: EntryKind.expense,
            amount: const Money.baht(55),
            walletId: 'seed-cash',
            note: 'Later',
            happenedAt: DateTime(now.year, now.month + 3),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (var i = 0; i < 3; i++) {
        await tap(tester, find.bySemanticsLabel('Month after'));
      }
      expect(month(-3), findsOneWidget);
      expect(find.text('Later', skipOffstage: false), findsOneWidget);
      await read(tester, ledger.deleteEntry(id));
      await tester.pumpAndSettle();
      expect(month(-3), findsNothing);
      expect(month(-1), findsNothing);
      expect(find.text('Noodles', skipOffstage: false), findsOneWidget);
    });

    testWidgets('keeps hidden amounts to itself', (tester) async {
      await start(tester, saved: {'hideAmounts': 'yes'});
      expect(find.textContaining('฿••• less than '), findsOneWidget);
      final texts = tester.widgetList<RichText>(
        find.byType(RichText, skipOffstage: false),
      );
      for (final t in texts) {
        expect(t.text.toPlainText(), isNot(matches(r'300|700|900|200|500')));
      }
    });
  });

  testWidgets('categories are arranged, shown and hidden in one place', (
    tester,
  ) async {
    final ledger = await open(tester, phone);
    await tap(tester, find.text('Wallets').last);
    await tap(tester, find.text('Categories'));
    await tap(tester, find.bySemanticsLabel('Arrange categories'));
    Finder inPanel(Finder f) =>
        find.descendant(of: find.byType(ArrangeCategories), matching: f);
    Future<List<CategoryRow>> rows() async =>
        (await read(
            tester,
            ledger.db.select(ledger.db.categories).get(),
          )).where((c) => c.kind == EntryKind.expense).toList()
          ..sort((a, b) => a.position.compareTo(b.position));
    expect((await rows()).take(3).map((c) => c.seedKey), [
      'food',
      'drinks',
      'groceries',
    ]);

    // Food goes below Groceries.
    final handle = inPanel(find.byIcon(Icons.drag_handle_rounded)).first;
    final row = tester.getSize(
      find.ancestor(of: handle, matching: find.byType(SwitchCard)),
    );
    final drag = await tester.startGesture(tester.getCenter(handle));
    for (var i = 0; i < 5; i++) {
      await drag.moveBy(Offset(0, row.height / 2));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await drag.up();
    await tester.pumpAndSettle();
    final moved = await rows();
    expect(moved.first.seedKey, 'drinks');
    expect(
      [for (final c in moved) c.position],
      [for (var i = 0; i < moved.length; i++) i],
    );

    await tap(tester, inPanel(find.text('Drinks')));
    expect((await rows()).first.hidden, isTrue);
    await tap(tester, find.bySemanticsLabel('Close').last);
    await tap(tester, addButton);
    final grid = find.byType(CategoryGrid);
    expect(
      find.descendant(of: grid, matching: find.text('Drinks')),
      findsNothing,
    );
  });

  group('arranging the home page', () {
    final link = find.text('Arrange the home page');
    Finder inPanel(Finder f) =>
        find.descendant(of: find.byType(ArrangeHome), matching: f);

    testWidgets('a card is hidden, moved, and all is put back', (tester) async {
      final ledger = await open(tester, phone, samples: true);
      double top(Type card) =>
          tester.getTopLeft(find.byType(card, skipOffstage: false)).dy;
      expect(top(MonthCard), lessThan(top(LatestCard)));

      await tap(tester, link);
      await tap(tester, inPanel(find.text('Total and wallets')));
      final handles = inPanel(find.byIcon(Icons.drag_handle_rounded));
      await tester.scrollUntilVisible(
        inPanel(find.text('Latest')),
        200,
        scrollable: inPanel(find.byType(Scrollable)).first,
      );
      await tester.pumpAndSettle();
      await tap(tester, inPanel(find.text('Where it went')));
      // Latest, the last one, is dragged up.
      await tester.ensureVisible(handles.last);
      await tester.pumpAndSettle();
      final row = tester.getSize(
        find.ancestor(of: handles.last, matching: find.byType(SwitchCard)),
      );
      final drag = await tester.startGesture(tester.getCenter(handles.last));
      for (var i = 0; i < 8; i++) {
        await drag.moveBy(Offset(0, -row.height / 2));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await drag.up();
      await tester.pumpAndSettle();
      final saved = (await read(tester, ledger.preferences()))['home']!;
      expect(saved, startsWith('-scene,'));
      expect(saved, contains('-spending'));
      expect(saved, isNot(endsWith('latest')));

      await tester.tap(find.bySemanticsLabel('Close').last);
      await tester.pumpAndSettle();
      expect(find.byType(HomeScene, skipOffstage: false), findsNothing);
      expect(find.text('Where it went', skipOffstage: false), findsNothing);

      await tap(tester, link);
      await tester.tap(find.bySemanticsLabel('Back to the first order'));
      await tester.pumpAndSettle();
      expect(await read(tester, ledger.preferences()), isNot(contains('home')));
      await tester.tap(find.bySemanticsLabel('Close').last);
      await tester.pumpAndSettle();
      expect(find.byType(HomeScene, skipOffstage: false), findsOneWidget);
    });

    testWidgets('can be done with a screen reader', (tester) async {
      final handle = tester.ensureSemantics();
      final ledger = await open(tester, phone, samples: true);
      await tap(tester, link);
      // Touching the handle changes nothing.
      await tester.tap(inPanel(find.byIcon(Icons.drag_handle_rounded)).first);
      await tester.pumpAndSettle();
      expect(await read(tester, ledger.preferences()), isNot(contains('home')));

      final node = tester.getSemantics(
        inPanel(
          find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.label == 'This month',
          ),
        ),
      );
      final data = node.getSemanticsData();
      expect(data.label, 'This month');
      final up = data.customSemanticsActionIds!.firstWhere(
        (id) => CustomSemanticsAction.getAction(id)!.label == 'Move up',
      );
      node.owner!.performAction(node.id, SemanticsAction.customAction, up);
      await tester.pumpAndSettle();
      expect(
        (await read(tester, ledger.preferences()))['home'],
        startsWith('scene,due,month,bills,'),
      );
      handle.dispose();
    });

    testWidgets('a saved order is there from the start', (tester) async {
      await open(
        tester,
        phone,
        samples: true,
        saved: {'home': 'scene,latest,-due,month'},
      );
      double top(Type card) =>
          tester.getTopLeft(find.byType(card, skipOffstage: false)).dy;
      expect(top(LatestCard), lessThan(top(MonthCard)));
      expect(find.byType(DueCard, skipOffstage: false), findsNothing);
    });

    testWidgets('an empty page still has the way back', (tester) async {
      await open(
        tester,
        phone,
        samples: true,
        saved: {'home': HomeCard.values.map((c) => '-${c.name}').join(',')},
      );
      expect(find.byType(FlatCard), findsNothing);
      await tap(tester, link);
      expect(find.byType(ArrangeHome), findsOneWidget);
    });

    testWidgets('fits with large Thai text on a small phone', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(
        tester,
        const Size(320, 600),
        samples: true,
        saved: {'language': 'th'},
      );
      await tap(tester, find.text('จัดหน้าแรก'));
      expect(find.byType(ArrangeHome), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('hidden amounts', () {
    /// Everything that can be read on the screen and looks like an amount.
    List<String> amounts(WidgetTester tester) => [
      for (final w in tester.widgetList<RichText>(find.byType(RichText)))
        if (RegExp(r'฿\d').hasMatch(w.text.toPlainText())) w.text.toPlainText(),
    ];

    testWidgets('are hidden everywhere, and shown again', (tester) async {
      final ledger = await open(tester, phone, samples: true);
      expect(amounts(tester), isNotEmpty);
      await tester.tap(find.text('In all wallets'));
      await tester.pumpAndSettle();
      expect((await read(tester, ledger.preferences()))['hideAmounts'], 'yes');
      for (final (place, tabs) in [
        (
          'Home',
          ['Overview', 'List', 'Spending', 'Income', 'Budgets', 'Recurring'],
        ),
        ('History', ['All', 'Spending', 'Income', 'Transfers']),
        ('Wallets', ['Wallets']),
      ]) {
        await tester.tap(find.text(place).last);
        await tester.pumpAndSettle();
        for (final tab in tabs) {
          await tap(tester, find.text(tab).first);
          expect(amounts(tester), isEmpty, reason: '$place, $tab');
        }
      }
      await tester.tap(find.text('Home').last);
      await tester.pumpAndSettle();
      await tap(tester, find.text('Overview').first);
      await tester.tap(find.text('In all wallets'));
      await tester.pumpAndSettle();
      expect(amounts(tester), isNotEmpty);
    });

    testWidgets('are not given away by fixing a balance', (tester) async {
      await open(tester, phone, samples: true, saved: {'hideAmounts': 'yes'});
      await tester.tap(find.text('Wallets').last);
      await tester.pumpAndSettle();
      await tap(tester, find.text('KBank').last);
      await tap(tester, find.text('Fix balance'));
      final field = find.byType(TextField).last;
      expect(tester.widget<TextField>(field).decoration!.hintText, isNull);
      await tester.enterText(field, '5');
      await tester.pumpAndSettle();
      expect(amounts(tester), isEmpty);
      await tap(tester, find.text('Save'));
      expect(find.text('Balance fixed'), findsOneWidget);
      expect(amounts(tester), isEmpty);
    });

    for (final key in ['hideAmounts', 'lock']) {
      testWidgets('are not in reminders either with $key', (tester) async {
        final reminders = FakeReminders();
        await open(
          tester,
          phone,
          samples: true,
          reminders: reminders,
          saved: {key: 'yes'},
        );
        expect(reminders.all, isNotEmpty);
        expect(reminders.all.where((r) => r.body.contains('฿')), isEmpty);
      });
    }
  });

  group('goals', () {
    Future<List<GoalRow>> stored(WidgetTester tester, Ledger ledger) =>
        read(tester, ledger.db.select(ledger.db.goals).get());

    Future<void> goTo(WidgetTester tester, {bool wishes = false}) async {
      await tap(tester, find.text('Wallets').last);
      await tap(tester, find.text('Goals').first);
      if (wishes) await tap(tester, find.text('Wishlist'));
    }

    Finder onPage(String text) =>
        find.descendant(of: find.byType(GoalPage), matching: find.text(text));

    testWidgets('a goal is added, saved for and finished', (tester) async {
      final ledger = await open(tester, phone);
      await goTo(tester);
      expect(find.text('No goals yet'), findsOneWidget);
      await tap(tester, find.text('Add goal'));
      await tester.enterText(find.byType(TextField).at(0), 'Trip');
      await tester.enterText(find.byType(TextField).at(1), '4000');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Save'));
      expect(find.text('฿0 of ฿4,000'), findsOneWidget);

      await tap(tester, find.text('Trip'));
      expect(onPage('Take money out'), findsNothing);
      await tap(tester, onPage('Put money in'));
      await tester.enterText(find.byType(TextField), '1000');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Save'));
      expect((await stored(tester, ledger)).single.saved, 100000);
      expect(onPage('฿3,000 to go until ฿4,000'), findsOneWidget);
      expect(await entries(tester, ledger), isEmpty);

      await tap(tester, onPage('Take money out'));
      await tap(tester, find.text('All of it  ฿1,000'));
      await tap(tester, find.text('Save'));
      expect((await stored(tester, ledger)).single.saved, 0);
      await tap(tester, find.text('Undo').last);
      expect((await stored(tester, ledger)).single.saved, 100000);

      await tap(tester, onPage('Finish'));
      expect((await stored(tester, ledger)).single.doneDay, isNotNull);
      await tap(tester, onPage('Open again'));
      expect((await stored(tester, ledger)).single.doneDay, isNull);
    });

    testWidgets('a wish is bought as one expense', (tester) async {
      final ledger = await open(tester, phone, samples: true);
      final before = (await entries(tester, ledger)).length;
      await goTo(tester, wishes: true);
      await tap(tester, find.text('หูฟัง'));
      expect(onPage('All of it is there'), findsOneWidget);
      await tap(tester, onPage('Buy it'));
      await tap(tester, saveKey.last);
      final all = await entries(tester, ledger);
      expect(all, hasLength(before + 1));
      final bought = all.firstWhere((e) => e.note == 'หูฟัง');
      expect(bought.amount, 699000);
      expect(bought.kind, EntryKind.expense);
      expect(onPage('Open again'), findsOneWidget);
      await tap(tester, find.text('Undo').last);
      expect(await entries(tester, ledger), hasLength(before));
      expect(onPage('Buy it'), findsOneWidget);
    });

    testWidgets('money for a goal with a wallet is a transfer to it', (
      tester,
    ) async {
      final ledger = await open(tester, phone, samples: true);
      await goTo(tester);
      await tap(tester, find.text('เงินสำรองฉุกเฉิน'));
      expect(onPage('Everything in BAAC counts for this.'), findsOneWidget);
      await tap(tester, onPage('Put money in'));
      await tap(tester, find.text('5').last);
      await tap(tester, find.text('00').last);
      await tap(tester, saveKey.last);
      final made = (await entries(
        tester,
        ledger,
      )).firstWhere((e) => e.amount == 50000 && e.kind == EntryKind.transfer);
      final goal = (await stored(
        tester,
        ledger,
      )).firstWhere((g) => g.walletId != null);
      expect(made.toWalletId, goal.walletId);
      expect(onPage('฿41,500 to go until ฿50,000'), findsOneWidget);
    });

    testWidgets('a finished goal keeps its wallet when it is changed', (
      tester,
    ) async {
      final ledger = await open(tester, phone, samples: true);
      await goTo(tester);
      await tap(tester, find.text('เงินสำรองฉุกเฉิน'));
      await tap(tester, onPage('Finish'));
      await tap(tester, find.byTooltip('Edit goal'));
      await tap(tester, find.text('Save').last);
      await tap(tester, onPage('Open again'));
      expect(onPage('Everything in BAAC counts for this.'), findsOneWidget);
      expect(
        (await stored(tester, ledger)).where((g) => g.walletId != null),
        hasLength(1),
      );
    });

    testWidgets('a wallet that has a goal is not offered to another', (
      tester,
    ) async {
      await open(tester, phone, samples: true);
      await goTo(tester);
      await tap(tester, find.text('Add goal'));
      expect(find.text('KBank', skipOffstage: false), findsOneWidget);
      expect(find.text('BAAC', skipOffstage: false), findsNothing);
    });

    testWidgets('holding one deletes it, with a way back', (tester) async {
      final ledger = await open(tester, phone, samples: true);
      await goTo(tester, wishes: true);
      await tester.longPress(find.text('PlayStation 5'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('PlayStation 5'), findsNothing);
      await tap(tester, find.text('Undo'));
      expect(find.text('PlayStation 5'), findsOneWidget);
      expect(
        (await stored(tester, ledger)).where((g) => g.deletedAt != null),
        isEmpty,
      );
    });

    for (final (name, size) in [('phone', phone), ('tablet', tablet)]) {
      testWidgets('are on the home page of a $name and lead to theirs', (
        tester,
      ) async {
        await open(tester, size, samples: true);
        expect(find.text('Goals', skipOffstage: false), findsOneWidget);
        await tap(tester, find.text('เที่ยวญี่ปุ่น', skipOffstage: false));
        expect(find.byType(GoalPage), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    for (final language in ['en', 'th']) {
      testWidgets('fit a narrow phone with large text in $language', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        await open(
          tester,
          const Size(360, 700),
          samples: true,
          saved: {'language': language},
        );
        final en = language == 'en';
        await tap(tester, find.text(en ? 'Wallets' : 'กระเป๋า').last);
        await tap(tester, find.text(en ? 'Goals' : 'เป้าหมาย').first);
        await tap(tester, find.text('เที่ยวญี่ปุ่น'));
        await tap(tester, onPage(en ? 'Put money in' : 'เพิ่มเงิน'));
        await tap(tester, find.byTooltip(en ? 'Close' : 'ปิด').last);
        await tap(tester, find.byTooltip(en ? 'Edit goal' : 'แก้ไขเป้าหมาย'));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('keep hidden amounts to themselves', (tester) async {
      await open(tester, phone, samples: true, saved: {'hideAmounts': 'yes'});
      await goTo(tester);
      await tap(tester, find.text('เที่ยวญี่ปุ่น'));
      for (final w in tester.widgetList<RichText>(
        find.byType(RichText, skipOffstage: false),
      )) {
        expect(w.text.toPlainText(), isNot(matches(r'฿\d')));
      }
    });
  });

  group('net worth', () {
    for (final (name, size) in [('phone', phone), ('tablet', tablet)]) {
      testWidgets('is added up and leads to its parts on a $name', (
        tester,
      ) async {
        await open(tester, size, samples: true);
        await tap(tester, find.text('Net worth').first);
        expect(find.text('You have'), findsWidgets);
        for (final (part, there) in [
          ('Lent to people', 'แอน'),
          ('Borrowed from people', 'พี่โอ๊ต'),
          ('Loans', 'กยศ.'),
          ('Instalments', 'iPhone'),
          ('Wallets', 'KBank'),
        ]) {
          await tap(
            tester,
            find.descendant(
              of: find.byType(WorthTab),
              matching: find.text(part),
            ),
          );
          expect(find.byType(WorthTab), findsNothing, reason: part);
          expect(find.text(there), findsWidgets, reason: part);
          await tap(tester, find.text('Net worth').first);
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('shows at home once there is more than wallets', (
      tester,
    ) async {
      final ledger = await open(tester, phone);
      expect(find.text('Net worth', skipOffstage: false), findsNothing);
      await read(
        tester,
        ledger.addPerson('Ann', opening: const Money.baht(40)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Net worth', skipOffstage: false), findsOneWidget);
    });

    testWidgets('counts a thing that is added, changed and deleted', (
      tester,
    ) async {
      final ledger = await open(tester, phone);
      Future<AssetRow> stored() =>
          read(tester, ledger.db.select(ledger.db.assets).getSingle());
      await tap(tester, find.text('Wallets').last);
      await tap(tester, find.text('Net worth'));
      await tap(tester, find.text('Add something you own'));
      await tap(tester, find.text('Gold'));
      await tester.enterText(find.byType(TextField).first, 'Necklace');
      await tester.enterText(find.byType(TextField).last, '62000');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Save'));
      expect((await stored()).kind, AssetKind.gold);
      expect(find.text('Things you own'), findsOneWidget);

      await tap(tester, find.text('Necklace'));
      await tester.enterText(find.byType(TextField).last, '63500.50');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Save'));
      expect((await stored()).value, 6350050);

      await tap(tester, find.text('Necklace'));
      await tap(tester, find.byTooltip('Delete'));
      expect(find.text('Necklace'), findsNothing);
      await tap(tester, find.text('Undo'));
      expect(find.text('Necklace'), findsOneWidget);
    });

    for (final locale in ['en', 'th']) {
      testWidgets('fits a narrow phone with large text in $locale', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        await open(
          tester,
          const Size(360, 700),
          samples: true,
          saved: {'language': locale},
        );
        final name = locale == 'en' ? 'Net worth' : 'ความมั่งคั่งสุทธิ';
        await tap(tester, find.text(name).first);
        await tap(
          tester,
          find.text(
            locale == 'en' ? 'Add something you own' : 'เพิ่มทรัพย์สินอื่น',
          ),
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('keeps hidden amounts to itself', (tester) async {
      await open(tester, phone, samples: true, saved: {'hideAmounts': 'yes'});
      await tap(tester, find.text('Net worth').first);
      for (final w in tester.widgetList<RichText>(
        find.byType(RichText, skipOffstage: false),
      )) {
        expect(w.text.toPlainText(), isNot(matches(r'฿\d')));
      }
    });
  });

  testWidgets('a resting home page draws nothing, parrot and all', (
    tester,
  ) async {
    await open(tester, phone, samples: true);
    expect(find.byType(Parrot), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('the total is right before the parrot has landed', (
    tester,
  ) async {
    final ledger = await open(tester, phone);
    await tap(tester, addButton);
    await tap(tester, find.text('Income').last);
    await tap(tester, find.text('9'));
    await tap(tester, saveKey);
    expect(await entries(tester, ledger), hasLength(1));
    expect(find.text('฿9', findRichText: true), findsWidgets);
  });

  testWidgets('the theme can be chosen and is remembered', (tester) async {
    final ledger = await open(tester, phone);
    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();
    for (final (label, dark) in [('Dark', true), ('Light', false)]) {
      await tap(tester, find.text(label));
      expect(tester.element(find.text(label)).colors.dark, dark);
    }
    expect((await read(tester, ledger.preferences()))['theme'], 'light');
  });

  testWidgets('licenses are listed by name, JodJang first', (tester) async {
    LicenseRegistry.reset();
    addTearDown(LicenseRegistry.reset);
    LicenseRegistry.addLicense(
      () => Stream.fromIterable(const [
        LicenseEntryWithLineBreaks(['zlib', 'apples'], 'Shared text.'),
        LicenseEntryWithLineBreaks(['jodjang'], 'All rights reserved.'),
        LicenseEntryWithLineBreaks(['apples'], 'Second text.'),
      ]),
    );
    await open(tester, phone);
    await tap(tester, find.text('Settings').last);
    await tap(tester, find.text('Licenses'));
    double top(String name) => tester.getTopLeft(find.text(name)).dy;
    expect(top('JodJang'), lessThan(top('apples')));
    expect(top('apples'), lessThan(top('zlib')));

    await tap(tester, find.text('apples'));
    expect(find.text('Shared text.'), findsOneWidget);
    expect(find.text('Second text.'), findsOneWidget);
    expect(find.text('All rights reserved.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  group('tax', () {
    final year = DateTime.now().year;
    final button = find.byType(TaxButton);

    testWidgets('income counts by its category, with what was taken off', (
      tester,
    ) async {
      final ledger = await open(tester, phone);
      await tap(tester, addButton);
      await tap(tester, find.text('Income').hitTestable().last);
      await tap(tester, find.text('9'));
      await tap(tester, find.text('00'));
      await tap(tester, find.text('Side work').last);
      await tap(tester, button.last);
      expect(find.text('As its category: Freelance'), findsOneWidget);
      await tester.enterText(
        find.descendant(
          of: find.byType(TaxTagForm),
          matching: find.byType(TextField),
        ),
        '100',
      );
      await tap(
        tester,
        find.descendant(of: find.byType(TaxTagForm), matching: saveKey),
      );
      await tap(tester, saveKey);
      final row = (await entries(tester, ledger)).single;
      expect((row.tax, row.withheld), (null, 10000));

      await tap(tester, find.text('Tax').last);
      expect(find.text('฿1,000'), findsWidgets);
      await tap(tester, find.text('Freelance'));
      expect(find.textContaining('Tax taken off ฿100'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tax taken off goes with a category that does not count', (
      tester,
    ) async {
      final ledger = await open(tester, phone);
      await tap(tester, addButton);
      await tap(tester, find.text('Income').hitTestable().last);
      await tap(tester, find.text('9'));
      await tap(tester, find.text('Salary'));
      await tap(tester, button.last);
      await tester.enterText(
        find.descendant(
          of: find.byType(TaxTagForm),
          matching: find.byType(TextField),
        ),
        '1',
      );
      await tap(
        tester,
        find.descendant(of: find.byType(TaxTagForm), matching: saveKey),
      );
      await tap(tester, find.text('Selling').last);
      await tap(tester, saveKey);
      expect((await entries(tester, ledger)).single.withheld, isNull);
    });

    testWidgets('an expense is marked by itself, and cleared with its kind', (
      tester,
    ) async {
      final ledger = await open(tester, phone);
      await tap(tester, addButton);
      await tap(tester, find.text('5'));
      await tap(tester, button.last);
      await tap(tester, find.text('Health insurance'));
      expect(find.textContaining('Up to ฿25,000'), findsOneWidget);
      await tap(
        tester,
        find.descendant(of: find.byType(TaxTagForm), matching: saveKey),
      );
      await tap(tester, saveKey);
      expect(
        (await entries(tester, ledger)).single.tax,
        TaxKind.healthInsurance,
      );
      await tap(tester, find.text('Tax').last);
      expect(find.text('฿5 of ฿25,000'), findsOneWidget);
    });

    testWidgets('an amount is added by hand, changed and deleted', (
      tester,
    ) async {
      final ledger = await open(tester, phone);
      Future<List<TaxItemRow>> items() async => [
        for (final i in await read(
          tester,
          ledger.db.select(ledger.db.taxItems).get(),
        ))
          if (i.deletedAt == null) i,
      ];
      await tap(tester, find.text('Tax').last);
      await tap(tester, find.text('Add by hand'));
      await tester.enterText(find.byType(TextField).first, '1200');
      await tester.pumpAndSettle();
      await tap(tester, saveKey);
      final item = (await items()).single;
      expect(
        (item.kind, item.amount, item.year, item.takenFrom),
        (TaxKind.withheld, 120000, year, TaxKind.salary),
      );
      // It was earned as well.
      expect(find.text('Salary, bonus'), findsOneWidget);
      await tap(tester, find.text('Salary, bonus'));
      await tap(tester, find.text('Tax taken off').last);
      await tap(tester, find.byTooltip('Delete'));
      expect(await items(), isEmpty);
      await tap(tester, find.text('Undo').last);
      expect(await items(), hasLength(1));
    });

    testWidgets('the tax is worked out, and follows what the user says', (
      tester,
    ) async {
      final ledger = await open(tester, phone);
      for (final (kind, baht, from) in [
        (TaxKind.salary, 480000, null),
        (TaxKind.withheld, 20000, TaxKind.salary),
      ]) {
        await read(
          tester,
          ledger.addTaxItem(
            TaxItemDraft(
              kind: kind,
              amount: Money.baht(baht),
              year: year,
              takenFrom: from,
            ),
          ),
        );
      }
      await tester.pumpAndSettle();
      await tap(tester, find.text('Tax').last);
      // 500,000 less 100,000 and 60,000 is 340,000: 7,500 and 4,000.
      expect(find.text('Comes back'), findsOneWidget);
      expect(find.text('฿8,500'), findsOneWidget);
      expect(find.textContaining('for one person without'), findsOneWidget);

      await tap(tester, find.text('Tax for $year'));
      expect(find.text('Net income'), findsOneWidget);
      expect(find.text('฿340,000'), findsOneWidget);
      await tap(tester, find.byTooltip('About you'));
      await tester.scrollUntilVisible(
        find.text('Husband or wife without income'),
        120,
        scrollable: find
            .descendant(
              of: find.byType(TaxProfileEditor),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tap(tester, find.text('Husband or wife without income'));
      await tester.scrollUntilVisible(
        find.byTooltip('One more: Children'),
        120,
        scrollable: find
            .descendant(
              of: find.byType(TaxProfileEditor),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tap(tester, find.byTooltip('One more: Children'));
      await tap(tester, saveKey);
      // 90,000 less: 250,000 comes to 5,000.
      expect(find.text('฿250,000'), findsOneWidget);
      expect(find.text('฿15,000'), findsWidgets);
      final saved = (await read(
        tester,
        ledger.db.select(ledger.db.taxProfiles).get(),
      )).single;
      final profile = TaxProfile.decode(saved.answers);
      expect((profile.children, profile.spouse), (1, true));
      expect(tester.takeException(), isNull);
    });

    testWidgets('expenses are chosen for each kind of income', (tester) async {
      final ledger = await open(tester, phone);
      await read(
        tester,
        ledger.addTaxItem(
          TaxItemDraft(
            kind: TaxKind.business,
            amount: const Money.baht(1200000),
            year: year,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tap(tester, find.text('Tax').last);
      expect(find.text('฿19,500'), findsOneWidget);
      await tap(tester, find.text('About you'));
      await tap(tester, find.text('What was really spent'));
      await tester.enterText(
        find
            .descendant(
              of: find.byType(TaxProfileEditor),
              matching: find.byType(TextField),
            )
            .first,
        '1150000',
      );
      await tap(tester, saveKey);
      expect(find.text('฿6,000'), findsOneWidget);
      await tap(tester, find.text('Tax for $year'));
      expect(
        find.text('It is more than the steps, so this counts.'),
        findsOneWidget,
      );
    });

    testWidgets('its tab stays in sight when the screen gets narrow', (
      tester,
    ) async {
      await open(tester, tablet);
      await tap(tester, find.text('Tax').last);
      tester.view.physicalSize = phone;
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.text('Tax').first).right,
        lessThanOrEqualTo(phone.width),
      );
    });

    testWidgets('a whole category can count', (tester) async {
      final ledger = await open(tester, phone);
      await tap(tester, find.text('Wallets').last);
      await tap(tester, find.text('Categories').first);
      await tap(tester, find.text('Health'));
      await tap(tester, find.text('Not for tax'));
      await tap(tester, find.text('Health insurance'));
      await tap(tester, saveKey);
      final health = (await read(
        tester,
        ledger.db.select(ledger.db.categories).get(),
      )).firstWhere((c) => c.seedKey == 'health');
      expect(health.tax, TaxKind.healthInsurance);
    });

    testWidgets('fits a narrow phone in Thai with large text', (tester) async {
      final ledger = await open(
        tester,
        const Size(360, 780),
        saved: {'language': 'th'},
      );
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final kind in [...TaxKind.deductions, ...TaxKind.incomes]) {
        await read(
          tester,
          ledger.addTaxItem(
            TaxItemDraft(
              kind: kind,
              amount: const Money.baht(1234567),
              year: year,
            ),
          ),
        );
      }
      await tester.pumpAndSettle();
      await tap(tester, find.text('ภาษี').last);
      expect(tester.takeException(), isNull);
      await tap(tester, find.text('ภาษีปี ${year + 543}'));
      expect(tester.takeException(), isNull);
      for (var i = 0; i < 6; i++) {
        await tester.drag(
          find.byType(ListView).hitTestable().last,
          const Offset(0, -500),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await tap(tester, find.byTooltip('ข้อมูลของคุณ'));
      for (var i = 0; i < 6; i++) {
        await tester.drag(
          find.byType(ListView).hitTestable().last,
          const Offset(0, -500),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await tap(tester, find.byTooltip('ปิด').last);
      await tap(tester, find.byTooltip('ปิด').last);
      await tap(tester, find.text('Thai ESG'));
      expect(tester.takeException(), isNull);
      await tap(tester, find.byTooltip('เพิ่มเอง'));
      expect(tester.takeException(), isNull);
    });
  });

  group('pictures', () {
    Finder add() => find.bySemanticsLabel('Add pictures');
    Finder picture(int at, int count) =>
        find.bySemanticsLabel('Picture $at of $count');
    Future<List<String>> files(WidgetTester tester, Ledger ledger) async => [
      for (final a in await read(
        tester,
        ledger.db.select(ledger.db.attachments).get(),
      ))
        if (a.deletedAt == null) a.file,
    ];
    Future<void> type(WidgetTester tester, String digits) async {
      for (final d in digits.split('')) {
        await tester.tap(find.bySemanticsLabel(d).last);
        await tester.pump();
      }
    }

    for (final size in [phone, tablet]) {
      testWidgets('go with a new entry, ${size.width.round()} wide', (
        tester,
      ) async {
        final picker = FakeAttachments()..give(2);
        final ledger = await open(tester, size, attachments: picker);
        if (size == phone) await tap(tester, addButton.first);
        await tap(tester, add());
        expect(picture(2, 2), findsOneWidget);
        // Nothing is written before the entry is.
        expect(await files(tester, ledger), isEmpty);

        // One is taken off, put back, and taken off again.
        await tap(tester, picture(1, 2));
        expect(find.text('Picture 1 of 2'), findsOneWidget);
        await tap(tester, find.byTooltip('Remove picture'));
        expect(picture(1, 1), findsOneWidget);
        await tap(tester, find.text('Undo').hitTestable());
        expect(picture(2, 2), findsOneWidget);
        await tap(tester, picture(2, 2));
        await tap(tester, find.byTooltip('Remove picture'));
        // The message covers the keys for a while.
        await tester.pump(const Duration(seconds: 8));
        await tester.pumpAndSettle();

        await type(tester, '35');
        await tap(tester, saveKey.last);
        expect((await entries(tester, ledger)).single.amount, 3500);
        expect(await files(tester, ledger), ['0.webp']);
        // The list says so, and the next entry starts without any.
        expect(find.byIcon(Icons.attach_file_rounded), findsWidgets);
        if (size == phone) await tap(tester, addButton.first);
        expect(picture(1, 1), findsNothing);
      });
    }

    testWidgets('change at once with an entry that is saved', (tester) async {
      final picker = FakeAttachments()..give(1);
      final ledger = await open(
        tester,
        phone,
        samples: true,
        attachments: picker,
      );
      await tap(tester, find.text('ข้าวกะเพราไก่ไข่ดาว').first);
      await tap(tester, add());
      expect(await files(tester, ledger), ['0.webp']);
      await tap(tester, picture(1, 1));
      await tap(tester, find.byTooltip('Remove picture'));
      expect(await files(tester, ledger), isEmpty);
      await tap(tester, find.text('Undo').hitTestable());
      expect(await files(tester, ledger), ['0.webp']);
      expect(picture(1, 1), findsOneWidget);
    });

    testWidgets('go with money lent, which has no form', (tester) async {
      final picker = FakeAttachments()..give(1);
      final ledger = await open(
        tester,
        phone,
        samples: true,
        attachments: picker,
      );
      await tester.tap(find.text('History').last);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('แอน คืนเงิน'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tap(tester, find.text('แอน คืนเงิน'));
      await tap(tester, find.byTooltip('Add pictures'));
      expect(picture(1, 1), findsOneWidget);
      expect(await files(tester, ledger), ['0.webp']);
    });

    testWidgets('only the one in sight is removed, whatever came back', (
      tester,
    ) async {
      final picker = FakeAttachments()..give(2);
      final ledger = await open(tester, phone, attachments: picker);
      await tap(tester, addButton.first);
      await type(tester, '7');
      await tap(tester, add());
      await tap(tester, picture(1, 2));
      await tap(tester, find.byTooltip('Remove picture'));
      // The second is looked at while the first is put back before it.
      await tap(tester, picture(1, 1));
      await tap(tester, find.text('Undo').hitTestable());
      await tap(tester, find.byTooltip('Remove picture'));
      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();
      await tap(tester, saveKey.last);
      expect(await files(tester, ledger), ['0.webp']);
    });

    testWidgets('go along when the bill is split', (tester) async {
      final picker = FakeAttachments()..give(1);
      final ledger = await open(tester, phone, attachments: picker);
      await read(tester, ledger.addPerson('Ann'));
      await tap(tester, addButton.first);
      await type(tester, '90');
      await tap(tester, add());
      await tap(tester, find.text('Split'));
      await tap(tester, inSplit('Ann').at(1));
      await tap(tester, find.text('Save').last);
      expect(await entries(tester, ledger), hasLength(2));
      expect(await files(tester, ledger), ['0.webp']);
    });

    testWidgets('are waited for, and say when one is damaged', (tester) async {
      final waiting = Completer<Picked>();
      final picker = FakeAttachments()..waiting = waiting;
      final ledger = await open(tester, phone, attachments: picker);
      await tap(tester, addButton.first);
      await type(tester, '5');
      await tap(tester, add());
      await tap(tester, saveKey.last);
      expect(await entries(tester, ledger), isEmpty);
      waiting.complete([(file: 'a', hash: 'x'), null]);
      await tester.pumpAndSettle();
      expect(find.text('A picture could not be read.'), findsWidgets);
      expect(picture(1, 1), findsOneWidget);
      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();
      await tap(tester, saveKey.last);
      expect(await files(tester, ledger), ['a']);
    });

    testWidgets('get larger with a double tap, then do not turn over', (
      tester,
    ) async {
      final picker = FakeAttachments()..give(2);
      await open(tester, phone, attachments: picker);
      await tap(tester, addButton.first);
      await tap(tester, add());
      await tap(tester, picture(1, 2));
      double scale() => tester
          .widget<InteractiveViewer>(find.byType(InteractiveViewer).first)
          .transformationController!
          .value
          .getMaxScaleOnAxis();
      final middle = tester.getCenter(find.byType(PageView));
      Future<void> twice() async {
        await tester.tapAt(middle);
        await tester.pump(const Duration(milliseconds: 80));
        await tester.tapAt(middle);
        await tester.pumpAndSettle();
      }

      await twice();
      expect(scale(), 2.5);
      await tester.dragFrom(middle, const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(find.text('Picture 1 of 2'), findsOneWidget);
      await twice();
      expect(scale(), 1);
      await tester.dragFrom(middle, const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(find.text('Picture 2 of 2'), findsOneWidget);
    });

    for (final MapEntry(key: name, value: size) in sizes.entries) {
      testWidgets('fit in the form with large text on a $name', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final picker = FakeAttachments()..give(10);
        await open(
          tester,
          size,
          attachments: picker,
          saved: {'language': 'th'},
        );
        if (find.byType(EntryForm).evaluate().isEmpty) {
          await tap(tester, find.bySemanticsLabel('เพิ่มรายการ').first);
        }
        await tap(tester, find.bySemanticsLabel('เพิ่มรูป'));
        expect(tester.takeException(), isNull);
        expect(find.byType(AttachmentStrip), findsOneWidget);
        await tap(tester, find.bySemanticsLabel('รูปที่ 1 จาก 10'));
        expect(tester.takeException(), isNull);
        expect(find.byType(AttachmentPage), findsOneWidget);
      });
    }
  });

  group('slips', () {
    Future<List<String>> waiting(WidgetTester tester, Ledger ledger) async => [
      for (final s in await read(
        tester,
        ledger.db.select(ledger.db.slips).get(),
      ))
        if (s.deletedAt == null) s.hash,
    ];
    Future<void> type(WidgetTester tester, String digits) async {
      for (final d in digits.split('')) {
        await tester.tap(find.bySemanticsLabel(d).last);
        await tester.pump();
      }
    }

    for (final (name, size) in [('phone', phone), ('tablet', tablet)]) {
      testWidgets('are written down one after another on a $name', (
        tester,
      ) async {
        final files = FakeAttachments();
        final ledger = await open(tester, size, attachments: files);
        await files.share(tester, ['a', 'b', 'c']);
        expect(find.text('Slip 1/3'), findsOneWidget);
        expect(find.bySemanticsLabel('Picture 1 of 1'), findsOneWidget);
        await type(tester, '35');
        await tap(tester, saveKey.last);
        expect(find.text('Slip 2/3'), findsOneWidget);
        expect(await waiting(tester, ledger), ['b', 'c']);

        // More may come while the first ones are open.
        await files.share(tester, ['d']);
        expect(find.byType(SlipQueue), findsOneWidget);
        expect(find.text('Slip 2/4'), findsOneWidget);
        await tap(tester, find.byTooltip('Later'));
        expect(find.text('Slip 3/4'), findsOneWidget);
        await tap(tester, find.byTooltip('Remove slip'));
        expect(find.text('Slip 4/4'), findsOneWidget);
        expect(find.byTooltip('Later'), findsNothing);
        await type(tester, '9');
        await tap(tester, saveKey.last);
        expect(find.byType(SlipQueue), findsNothing);

        final made = await entries(tester, ledger);
        expect([for (final e in made) e.amount], unorderedEquals([3500, 900]));
        expect(
          [
            for (final a in await read(
              tester,
              ledger.db.select(ledger.db.attachments).get(),
            ))
              a.file,
          ],
          ['a.webp', 'd.webp'],
        );
        // What was left for later is on the home page.
        expect(await waiting(tester, ledger), ['b']);
        await tap(tester, find.text('1 slip is waiting'));
        expect(find.text('Slip'), findsOneWidget);
      });
    }

    testWidgets('wait again when the entry is undone', (tester) async {
      final files = FakeAttachments()..shared.add('a');
      final ledger = await open(tester, phone, attachments: files);
      // It was what started the app.
      await type(tester, '35');
      await tap(tester, saveKey.last);
      expect(await waiting(tester, ledger), isEmpty);
      await tap(tester, find.text('Undo').hitTestable());
      expect(await waiting(tester, ledger), ['a']);
      expect(find.text('1 slip is waiting'), findsOneWidget);
    });

    testWidgets('that are new come before those left for later', (
      tester,
    ) async {
      final files = FakeAttachments();
      final ledger = await open(tester, phone, attachments: files);
      await files.share(tester, ['old']);
      await tap(tester, find.byIcon(Icons.close_rounded));
      await files.share(tester, ['new']);
      expect(find.text('Slip 1/2'), findsOneWidget);
      await type(tester, '1');
      await tap(tester, saveKey.last);
      expect(await waiting(tester, ledger), ['old']);
      expect(find.text('Slip 2/2'), findsOneWidget);
    });

    testWidgets('can be split', (tester) async {
      final files = FakeAttachments();
      final ledger = await open(tester, phone, attachments: files);
      await read(tester, ledger.addPerson('Ann'));
      await files.share(tester, ['a', 'b']);
      await type(tester, '90');
      await tap(tester, find.byTooltip('Split'));
      await tap(tester, inSplit('Ann').at(1));
      await tap(tester, find.text('Save').last);
      expect(await entries(tester, ledger), hasLength(2));
      expect(await waiting(tester, ledger), ['b']);
      expect(find.text('Slip 2/2'), findsOneWidget);
      await tap(tester, find.text('Undo').hitTestable());
      expect(await waiting(tester, ledger), ['a', 'b']);
      // It is in line again.
      expect(find.text('Slip 1/2'), findsOneWidget);
    });

    testWidgets('wait behind the lock', (tester) async {
      final lock = FakeLock();
      final files = FakeAttachments()..shared.add('a');
      final ledger = await open(
        tester,
        phone,
        attachments: files,
        lock: lock,
        saved: {'lock': 'yes'},
      );
      expect(find.byType(SlipQueue, skipOffstage: false), findsNothing);
      // It is stored already, or it would be lost without unlocking.
      expect(await waiting(tester, ledger), ['a']);
      lock.answer = LockAnswer.yes;
      await tap(tester, find.text('Unlock'));
      expect(find.byType(SlipQueue), findsOneWidget);
    });

    for (final (name, size) in [
      ('phone', phone),
      ('small phone', const Size(320, 600)),
      ('tablet', tablet),
    ]) {
      testWidgets('say who sent them, or that they are none, on a $name', (
        tester,
      ) async {
        final files = FakeAttachments()
          ..qr.addAll({
            'bank': [
              '0041000600000101030060220C20261220123456789015102TH91043029',
            ],
            'changed': [
              '0041000600000101030060220C20251220123456789015102TH91043029',
            ],
            'asks': [
              '00020101021129370016A000000677010111011300668000000005303764'
                  '5802TH63046547',
            ],
            'true': [
              '00490002010102010203P2P03141234567890123404082012202691042B20',
            ],
            'new bank': ['0023000600000101030990202X15102TH91040D7C'],
            'link': ['https://example.com'],
          });
        final copied = <String?>[];
        var works = true;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method != 'Clipboard.setData') return null;
            if (!works) throw PlatformException(code: 'no');
            copied.add((call.arguments as Map)['text'] as String?);
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
        await open(tester, size, attachments: files);
        await files.share(tester, [
          'bank',
          'changed',
          'asks',
          'true',
          'new bank',
          'link',
          'none',
        ]);
        Future<void> next() => tap(tester, find.byTooltip('Later'));
        expect(find.text('Krungthai'), findsOneWidget);
        final reference = find.text('Ref. C2026122012345678901');
        await tap(tester, reference);
        expect(copied, ['C2026122012345678901']);
        // In its own place, as a message would cover the keypad.
        expect(reference, findsNothing);
        expect(find.text('Reference copied'), findsOneWidget);
        await tester.pump(const Duration(seconds: 2));
        expect(
          find.bySemanticsLabel(
            'Krungthai, Ref. C2026122012345678901, Copy the reference',
          ),
          findsOneWidget,
        );
        works = false;
        await tap(tester, reference);
        expect(find.text('It could not be copied.'), findsWidgets);
        await next();
        expect(find.textContaining('may not be a real slip'), findsOneWidget);
        await next();
        expect(find.textContaining('asks for money'), findsOneWidget);
        await next();
        expect(find.text('Ref. 12345678901234'), findsOneWidget);
        await next();
        expect(find.text('Bank 099'), findsOneWidget);
        await next();
        expect(find.textContaining('not that of a slip'), findsOneWidget);
        await next();
        // True App and PaoTang have none, and that is fine.
        expect(find.text('Slip 7/7'), findsOneWidget);
        expect(find.textContaining('QR'), findsNothing);
      });
    }

    testWidgets('say it beside their own picture, also with large text', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final files = FakeAttachments()
        ..qr['a'] = [
          '0041000600000101030060220C20261220123456789015102TH91043029',
        ];
      await open(tester, const Size(320, 900), attachments: files);
      await files.share(tester, ['a']);
      files.give(2);
      await tester.ensureVisible(find.byType(AttachButton));
      await tap(tester, find.byType(AttachButton));
      final note = tester.getRect(find.byType(SlipNote));
      final own = find.bySemanticsLabel('Picture 1 of 3');
      final next = find.bySemanticsLabel('Picture 2 of 3');
      expect(tester.getRect(own).right, lessThan(note.left));
      expect(note.right, lessThan(tester.getRect(next).left));
      // Adding one can be seen.
      expect(tester.getRect(next).right, lessThanOrEqualTo(320));
    });

    const krungthai =
        '0041000600000101030060220C20261220123456789015102TH91043029';

    String slipText(String amount, {String fee = '0.00', String? at}) =>
        'โอนเงินสำเร็จ\n${at ?? '1 ธ.ค. 2563 07:31'}\n'
        'จำนวนเงิน   $amount บาท\nค่าธรรมเนียม   $fee บาท';

    testWidgets('fill in the amount and the day', (tester) async {
      final files = FakeAttachments()
        ..words.addAll({
          'a': {ReadingWay.lines: slipText('1,234.50')},
          'b': {
            ReadingWay.lines: '1 ธ.ค. 2563 07:31',
            ReadingWay.scattered: slipText('100.00', fee: '5.00'),
          },
        });
      final ledger = await open(tester, phone, attachments: files);
      await files.share(tester, ['a', 'b']);
      // Everything was found at the first look, and the next one is ready.
      expect(files.looks, ['a lines', 'b lines', 'b scattered']);
      await tap(tester, saveKey.last);
      expect(find.text('With a fee of ฿5'), findsOneWidget);
      await tap(tester, saveKey.last);
      final made = await entries(tester, ledger);
      expect([
        for (final e in made) e.amount,
      ], unorderedEquals([123450, 10500]));
      for (final e in made) {
        expect(e.happenedAt, DateTime(2020, 12, 1, 7, 31));
        expect(e.day, 20201201);
      }
      // Looked at once only.
      expect(files.looks, hasLength(3));
    });

    for (final (name, size) in [('phone', phone), ('tablet', tablet)]) {
      testWidgets('say who sent them once they are entries, on a $name', (
        tester,
      ) async {
        final files = FakeAttachments()
          ..qr['a'] = [krungthai]
          ..words['a'] = {ReadingWay.lines: slipText('10.00')};
        final ledger = await open(tester, size, attachments: files);
        await files.share(tester, ['a', 'PaoTang_1']);
        await tap(tester, saveKey.last);
        await type(tester, '7');
        await tap(tester, saveKey.last);
        expect(find.byType(SlipQueue), findsNothing);
        await tap(tester, find.text('History').last);
        await tap(tester, find.text('All time'));
        expect(find.byIcon(Icons.receipt_long_rounded), findsWidgets);
        expect(
          find.byIcon(Icons.attach_file_rounded),
          findsNWidgets(size == tablet ? 1 : 0),
        );

        // PaoTang has no QR, but a name that tells.
        await tap(tester, find.textContaining(' · Cash').first);
        expect(find.text('PaoTang'), findsOneWidget);
        if (size == phone) await tap(tester, find.byTooltip('Close').last);
        final old = find.text('07:31 · Cash');
        await tap(tester, old);
        expect(find.text('Krungthai'), findsOneWidget);
        expect(find.textContaining('Ref. '), findsOneWidget);
        expect(find.bySemanticsLabel('Time 07:31'), findsOneWidget);

        // Not once its picture is taken off.
        await tap(tester, find.bySemanticsLabel('Picture 1 of 1'));
        await tap(tester, find.byTooltip('Remove picture'));
        expect(find.text('Krungthai'), findsNothing);
        expect(await entries(tester, ledger), hasLength(2));
      });
    }

    testWidgets('fill in the day when only the time was chosen', (
      tester,
    ) async {
      final files = FakeAttachments()
        ..slow['a'] = Completer<void>()
        ..words['a'] = {ReadingWay.lines: slipText('10.00')};
      final ledger = await open(tester, phone, attachments: files);
      await files.share(tester, ['a']);
      await tap(tester, find.byTooltip('Time'));
      await tap(tester, find.byIcon(Icons.keyboard_outlined));
      final fields = find.descendant(
        of: find.byType(TimePickerDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.first, '12');
      await tester.enterText(fields.last, '42');
      // It is read while the time is still being chosen.
      files.slow['a']!.complete();
      await tester.pumpAndSettle();
      await tap(tester, find.text('OK'));
      await tap(tester, saveKey.last);
      final made = (await entries(tester, ledger)).single;
      expect(made.happenedAt, DateTime(2020, 12, 1, 12, 42));
    });

    testWidgets('keep their time when the day is changed', (tester) async {
      final files = FakeAttachments()
        ..words['a'] = {ReadingWay.lines: slipText('10.00')};
      final ledger = await open(tester, phone, attachments: files);
      await files.share(tester, ['a']);
      await tap(tester, find.text('Tue 1 Dec 2020'));
      await tap(
        tester,
        find
            .descendant(
              of: find.byType(DatePickerDialog),
              matching: find.text('9'),
            )
            .hitTestable(),
      );
      await tap(tester, find.text('OK'));
      await tap(tester, saveKey.last);
      final made = (await entries(tester, ledger)).single;
      expect(made.happenedAt, DateTime(2020, 12, 9, 7, 31));
      expect(made.day, 20201209);
    });

    testWidgets('stay where they are when the window changes', (tester) async {
      final files = FakeAttachments();
      final ledger = await open(tester, phone, attachments: files);
      await files.share(tester, ['a', 'b']);
      await type(tester, '35');
      await tap(tester, saveKey.last);
      expect(find.text('Slip 2/2'), findsOneWidget);
      await type(tester, '12');
      for (final size in [tablet, phone, const Size(852, 393)]) {
        tester.view.physicalSize = size * tester.view.devicePixelRatio;
        await tester.pumpAndSettle();
        expect(find.text('Slip 2/2'), findsOneWidget);
      }
      await tester.ensureVisible(saveKey.last);
      await tap(tester, saveKey.last);
      final made = await entries(tester, ledger);
      expect([for (final e in made) e.amount], unorderedEquals([3500, 1200]));
    });

    testWidgets('leave alone what was typed meanwhile', (tester) async {
      final slow = Completer<void>();
      final files = FakeAttachments()
        ..slow['a'] = slow
        ..words['a'] = {ReadingWay.lines: slipText('1,234.50')};
      final ledger = await open(tester, phone, attachments: files);
      await files.share(tester, ['a']);
      expect(find.text('Reading the amount…'), findsOneWidget);
      await type(tester, '7');
      slow.complete();
      await tester.pumpAndSettle();
      expect(find.text('Reading the amount…'), findsNothing);
      await tap(tester, saveKey.last);
      final made = await entries(tester, ledger);
      expect(made.single.amount, 700);
      // The day was not touched.
      expect(made.single.day, 20201201);
    });

    testWidgets('leave the keypad in sight, whatever is said beside them', (
      tester,
    ) async {
      for (final height in [628.0, 640.0, 660.0, 700.0, 800.0]) {
        final files = FakeAttachments()
          ..qr['a'] = [
            '0041000600000101030060220C20261220123456789015102TH91043029',
          ]
          ..words['a'] = {ReadingWay.lines: slipText('1.00', fee: '5.00')};
        final ledger = await open(
          tester,
          Size(320, height),
          attachments: files,
        );
        await read(
          tester,
          ledger.addWallet(name: 'Other', type: WalletType.bank),
        );
        await files.share(tester, ['a']);
        expect(find.textContaining('Check the wallet'), findsOneWidget);
        expect(find.text('With a fee of ฿5'), findsOneWidget);
        expect(saveKey.hitTestable(), findsOneWidget, reason: '$height');
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      }
    });

    testWidgets('say when the amount cannot be read', (tester) async {
      final files = FakeAttachments()
        // A day that is still to come was misread.
        ..words['a'] = {ReadingWay.lines: '1 ธ.ค. 2599 07:31'};
      final ledger = await open(tester, phone, attachments: files);
      await files.share(tester, ['a']);
      expect(files.looks, ['a lines', 'a scattered', 'a contrast']);
      expect(find.text('The amount could not be read.'), findsOneWidget);
      await type(tester, '5');
      await tap(tester, saveKey.last);
      final made = await entries(tester, ledger);
      expect(made.single.happenedAt.year, lessThan(2050));
    });

    const hint = 'Check the wallet. Next time it is picked for you.';
    Finder chosenWallet(String name) => find.byWidgetPredicate(
      (w) => w is ChoiceTile && w.label == name && w.selected,
    );
    Future<List<String>> walletsOf(WidgetTester tester, Ledger ledger) async =>
        [for (final e in (await entries(tester, ledger)).reversed) e.walletId];
    Future<List<String>> addWallets(WidgetTester tester, Ledger ledger) async {
      final ids = <String>[];
      for (var i = 1; i < 8; i++) {
        ids.add(
          (await read(
            tester,
            ledger.addWallet(name: 'Pocket $i', type: WalletType.bank),
          )),
        );
      }
      await tester.pumpAndSettle();
      return ids;
    }

    testWidgets('remember the wallet for each kind of slip', (tester) async {
      final files = FakeAttachments()
        ..qr.addAll({
          'a': [krungthai],
          'c': ['0041000600000101030060220C20261220123456789025102TH910448D3'],
          'd': ['0041000600000101030060220C20261220123456789035102TH9104909A'],
        })
        ..words['PaoTang_b'] = {ReadingWay.lines: slipText('20.00')}
        ..words['a'] = {ReadingWay.lines: slipText('10.00')}
        ..words['c'] = {ReadingWay.lines: slipText('30.00')};
      final ledger = await open(tester, phone, attachments: files);
      final ids = await addWallets(tester, ledger);
      await files.share(tester, ['a', 'PaoTang_b', 'c', 'none']);
      expect(find.text(hint), findsOneWidget);
      await tap(tester, find.widgetWithText(ChoiceTile, 'Pocket 7').last);
      await tap(tester, saveKey.last);
      // Of another kind, so it is asked again.
      expect(find.text(hint), findsOneWidget);
      await tap(tester, find.widgetWithText(ChoiceTile, 'Cash').last);
      await tap(tester, saveKey.last);
      expect(find.text(hint), findsNothing);
      expect(chosenWallet('Pocket 7'), findsOneWidget);
      // It is at the far end, and has to be seen.
      expect(chosenWallet('Pocket 7').hitTestable(), findsOneWidget);
      await tap(tester, saveKey.last);
      // Nothing tells where the last one is from.
      expect(find.text(hint), findsNothing);
      await type(tester, '4');
      await tap(tester, saveKey.last);
      expect(await walletsOf(tester, ledger), [
        ids.last,
        'seed-cash',
        ids.last,
        ids.last,
      ]);

      // Once it is hidden, it is asked again.
      await read(tester, ledger.setWalletHidden(ids.last, hidden: true));
      await files.share(tester, ['d']);
      expect(find.text(hint), findsOneWidget);
      expect(chosenWallet('Pocket 7'), findsNothing);
    });

    testWidgets('leave a wallet alone that was picked meanwhile', (
      tester,
    ) async {
      final slow = Completer<void>();
      final files = FakeAttachments()
        ..slow['a'] = slow
        ..words['a'] = {ReadingWay.lines: 'truemoney\n${slipText('10.00')}'};
      final ledger = await open(
        tester,
        phone,
        attachments: files,
        saved: {'slipWallet.trueMoney': 'seed-cash'},
      );
      final ids = await addWallets(tester, ledger);
      await files.share(tester, ['a']);
      await tap(tester, find.widgetWithText(ChoiceTile, 'Pocket 2').last);
      slow.complete();
      await tester.pumpAndSettle();
      expect(chosenWallet('Pocket 2'), findsOneWidget);
      await tap(tester, saveKey.last);
      expect(await walletsOf(tester, ledger), [ids[1]]);
      expect(
        (await read(tester, ledger.preferences()))['slipWallet.trueMoney'],
        ids[1],
      );
    });

    testWidgets('show the wallet once it is known', (tester) async {
      final slow = Completer<void>();
      final files = FakeAttachments()
        ..slow['a'] = slow
        ..words['a'] = {ReadingWay.lines: 'truemoney\n${slipText('10.00')}'};
      final ledger = await open(tester, phone, attachments: files);
      final ids = await addWallets(tester, ledger);
      await read(tester, ledger.setPreference('x', 'y'));
      await files.share(tester, ['a']);
      await tap(tester, find.widgetWithText(ChoiceTile, 'Pocket 7').last);
      slow.complete();
      await tester.pumpAndSettle();
      await tap(tester, saveKey.last);
      final again = Completer<void>();
      files
        ..slow['b'] = again
        ..words['b'] = files.words['a']!;
      // The last entry was in another one.
      await tap(tester, addButton.first);
      await tap(tester, find.widgetWithText(ChoiceTile, 'Cash').last);
      await type(tester, '1');
      await tap(tester, saveKey.last);
      await files.share(tester, ['b']);
      expect(chosenWallet('Cash'), findsWidgets);
      again.complete();
      await tester.pumpAndSettle();
      expect(chosenWallet('Pocket 7').hitTestable(), findsOneWidget);
      await tap(tester, saveKey.last);
      expect(
        (await walletsOf(tester, ledger)).where((w) => w == ids.last),
        hasLength(2),
      );
    });

    testWidgets('forget the wallet again with undo', (tester) async {
      final files = FakeAttachments()
        ..qr['a'] = [krungthai]
        ..words['a'] = {ReadingWay.lines: slipText('10.00')};
      final ledger = await open(
        tester,
        phone,
        attachments: files,
        saved: {'slipWallet.006': 'seed-cash'},
      );
      await addWallets(tester, ledger);
      await files.share(tester, ['a']);
      expect(chosenWallet('Cash').hitTestable(), findsOneWidget);
      await tap(tester, find.widgetWithText(ChoiceTile, 'Pocket 1').last);
      await tap(tester, saveKey.last);
      Future<String?> remembered() async =>
          (await read(tester, ledger.preferences()))['slipWallet.006'];
      expect(await remembered(), isNot('seed-cash'));
      await tap(tester, find.text('Undo').hitTestable());
      expect(await remembered(), 'seed-cash');
      expect(await waiting(tester, ledger), ['a']);
    });

    testWidgets('remember the wallet of a bill shared before it was read', (
      tester,
    ) async {
      final slow = Completer<void>();
      final files = FakeAttachments()
        ..slow['a'] = slow
        ..words['a'] = {ReadingWay.lines: 'truemoney\n${slipText('10.00')}'};
      final ledger = await open(tester, phone, attachments: files);
      await read(tester, ledger.addPerson('Ann'));
      await files.share(tester, ['a']);
      await type(tester, '90');
      await tap(tester, find.byTooltip('Split'));
      slow.complete();
      await tester.pumpAndSettle();
      await tap(tester, inSplit('Ann').at(1));
      await tap(tester, find.text('Save').last);
      Future<String?> remembered() async =>
          (await read(tester, ledger.preferences()))['slipWallet.trueMoney'];
      expect(await remembered(), 'seed-cash');
      await tap(tester, find.text('Undo').hitTestable());
      expect(await remembered(), isNull);
    });

    testWidgets('do not say where an income went', (tester) async {
      final files = FakeAttachments()..qr['b'] = [krungthai];
      final ledger = await open(tester, phone, attachments: files);
      final ids = await addWallets(tester, ledger);
      await files.share(tester, ['b']);
      expect(find.text(hint), findsOneWidget);
      await tap(tester, find.text('Income').last);
      expect(find.text(hint), findsNothing);
      await tap(tester, find.text('Expense').last);
      await tap(tester, find.widgetWithText(ChoiceTile, 'Pocket 1').last);
      await type(tester, '5');
      await tap(tester, saveKey.last);
      // The last entry was in another one.
      await tap(tester, addButton.first);
      await tap(tester, find.widgetWithText(ChoiceTile, 'Cash').last);
      await type(tester, '1');
      await tap(tester, saveKey.last);
      files.qr['c'] = [
        '0041000600000101030060220C20261220123456789025102TH910448D3',
      ];
      await files.share(tester, ['c']);
      expect(chosenWallet('Pocket 1'), findsOneWidget);
      await tap(tester, find.text('Income').last);
      expect(chosenWallet('Pocket 1'), findsNothing);
      await tap(tester, find.text('Transfer').last);
      expect(chosenWallet('Pocket 1'), findsOneWidget);
      await type(tester, '2');
      await tap(tester, saveKey.last);
      final made = await entries(tester, ledger);
      expect(made.first.walletId, ids.first);
      expect(made.first.toWalletId, 'seed-cash');
    });

    testWidgets('do not remember where an income went', (tester) async {
      final files = FakeAttachments()..qr['a'] = [krungthai];
      final ledger = await open(tester, phone, attachments: files);
      await files.share(tester, ['a']);
      await tap(tester, find.text('Income').last);
      await type(tester, '5');
      await tap(tester, saveKey.last);
      expect(await entries(tester, ledger), hasLength(1));
      expect(
        (await read(tester, ledger.preferences())).keys,
        isNot(contains('slipWallet.006')),
      );
    });

    testWidgets('remember the wallet of a shared bill', (tester) async {
      final files = FakeAttachments()..qr['a'] = [krungthai];
      final ledger = await open(tester, phone, attachments: files);
      await read(tester, ledger.addPerson('Ann'));
      await files.share(tester, ['a']);
      await type(tester, '90');
      await tap(tester, find.byTooltip('Split'));
      await tap(tester, inSplit('Ann').at(1));
      await tap(tester, find.text('Save').last);
      expect(
        (await read(tester, ledger.preferences()))['slipWallet.006'],
        'seed-cash',
      );
    });

    final twice = find.textContaining('Already written down:');
    final maybe = find.textContaining('Maybe written down already:');

    testWidgets('say when they were written down before', (tester) async {
      final files = FakeAttachments()
        ..qr.addAll({
          for (final name in ['a', 'b']) name: [krungthai],
        })
        ..words['a'] = {ReadingWay.lines: slipText('10.00')}
        ..words['b'] = {ReadingWay.lines: slipText('10.00')};
      final ledger = await open(tester, phone, attachments: files);
      // The same payment from two pictures at once.
      await files.share(tester, ['a', 'b']);
      expect(twice, findsNothing);
      await tester.tap(saveKey.last);
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 20));
        // The one that is on its way out is not its own twin.
        expect(twice.evaluate().length, lessThan(2));
      }
      await tester.pumpAndSettle();
      expect(find.text('Slip 2/2'), findsOneWidget);
      expect(
        find.text('Already written down: ฿10, Tue 1 Dec 2020 07:31, Cash'),
        findsOneWidget,
      );
      await tap(tester, saveKey.last);
      await tap(tester, find.text('Cancel'));
      expect(await entries(tester, ledger), hasLength(1));
      expect(twice, findsOneWidget);
      // Asked again, however fast.
      await tester.tap(saveKey.last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      await tester.tap(saveKey.last, warnIfMissed: false);
      await tester.pumpAndSettle();
      if (find.text('Cancel').evaluate().isEmpty) {
        await tap(tester, saveKey.last);
      }
      await tap(tester, find.text('Write down again'));
      expect(await entries(tester, ledger), hasLength(2));
      expect(find.byType(SlipQueue), findsNothing);

      // Not once the picture is taken off: it may be about something else.
      await files.share(tester, ['a']);
      expect(twice, findsOneWidget);
      await tap(tester, find.bySemanticsLabel('Picture 1 of 1'));
      await tap(tester, find.byTooltip('Remove picture'));
      expect(find.byType(SlipQueue), findsOneWidget);
      expect(twice, findsNothing);
    });

    testWidgets('are asked about when a bill is shared as well', (
      tester,
    ) async {
      final files = FakeAttachments()
        ..qr.addAll({
          for (final name in ['a', 'b']) name: [krungthai],
        })
        ..words['a'] = {ReadingWay.lines: slipText('10.00')}
        ..words['b'] = {ReadingWay.lines: slipText('10.00')};
      final ledger = await open(tester, phone, attachments: files);
      await read(tester, ledger.addPerson('Ann'));
      await files.share(tester, ['a', 'b']);
      Future<void> split() async {
        await tap(tester, find.byTooltip('Split'));
        await tap(tester, inSplit('Ann').at(1));
        await tester.tap(find.text('Save').last);
        for (var i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 20));
          // The one that is on its way out is not its own twin.
          expect(twice.evaluate().length, lessThan(3));
        }
        await tester.pumpAndSettle();
      }

      await split();
      expect(await entries(tester, ledger), hasLength(2));
      expect(find.text('Slip 2/2'), findsOneWidget);
      expect(twice, findsOneWidget);
      await split();
      expect(find.text('Write it down twice?'), findsOneWidget);
      await tap(tester, find.text('Cancel').last);
      expect(await entries(tester, ledger), hasLength(2));
      await tap(tester, find.text('Save').last);
      await tap(tester, find.text('Write down again'));
      expect(await entries(tester, ledger), hasLength(4));
      expect(find.byType(SlipQueue), findsNothing);
    });

    testWidgets('say when they may have been written down by hand', (
      tester,
    ) async {
      final files = FakeAttachments()
        ..words['a'] = {ReadingWay.lines: slipText('100.00', fee: '5.00')};
      final ledger = await open(tester, phone, attachments: files);
      await read(
        tester,
        ledger.addEntry(
          EntryDraft(
            kind: EntryKind.expense,
            amount: const Money.baht(105),
            walletId: 'seed-cash',
            happenedAt: DateTime(2020, 12, 1, 7, 36),
          ),
        ),
      );
      await files.share(tester, ['a']);
      expect(maybe, findsOneWidget);
      // It may well be another one, so nothing is asked.
      await tap(tester, saveKey.last);
      expect(await entries(tester, ledger), hasLength(2));
      expect(find.byType(SlipQueue), findsNothing);
    });

    testWidgets('are known again in True App and TrueMoney', (tester) async {
      final files = FakeAttachments()
        ..words['a'] = {
          ReadingWay.lines: 'x 20261220101112123456\n${slipText('10.00')}',
        }
        ..words['b'] = {
          ReadingWay.lines:
              'truemoney\nx 10261220101112123456\n'
              '${slipText('10.00', at: '3 ธ.ค. 2563 07:31')}',
        };
      await open(tester, phone, attachments: files);
      await files.share(tester, ['a', 'b']);
      await tap(tester, saveKey.last);
      expect(twice, findsOneWidget);
    });

    testWidgets('are not skipped by tapping twice', (tester) async {
      final files = FakeAttachments();
      final ledger = await open(tester, phone, attachments: files);
      await files.share(tester, ['a', 'b', 'c']);
      await tester.tap(find.byTooltip('Later'));
      await tester.tap(find.byTooltip('Later'));
      await tester.pumpAndSettle();
      expect(find.text('Slip 2/3'), findsOneWidget);
      await tap(tester, find.byTooltip('Later'));
      await tester.tap(find.byTooltip('Remove slip'));
      await tester.tap(find.byTooltip('Remove slip'));
      await tester.pumpAndSettle();
      // The page behind it is still there.
      expect(find.text('In all wallets'), findsOneWidget);
      expect(await waiting(tester, ledger), ['a', 'b']);
      await tester.tap(find.text('2 slips are waiting'));
      await tester.tap(find.text('2 slips are waiting'));
      await tester.pumpAndSettle();
      expect(find.byType(SlipQueue), findsOneWidget);
    });

    testWidgets('wait until the setup is done', (tester) async {
      final files = FakeAttachments()..shared.add('a');
      await open(tester, phone, started: false, attachments: files);
      expect(find.byType(SlipQueue), findsNothing);
      await finishSetup(tester);
      expect(find.byType(SlipQueue), findsOneWidget);
    });

    testWidgets('are picked with the wheel, and say when one is damaged', (
      tester,
    ) async {
      final files = FakeAttachments()..picks = [null, 'a'];
      await open(tester, phone, attachments: files);
      await tester.longPress(addButton.first);
      await tester.pumpAndSettle();
      await tap(tester, find.bySemanticsLabel('Slip'));
      expect(find.byType(SlipQueue), findsOneWidget);
      expect(find.text('A picture could not be read.'), findsWidgets);
    });

    for (final MapEntry(key: name, value: size) in sizes.entries) {
      testWidgets('fit with large text on a $name', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final files = FakeAttachments()..shared.addAll(['a', 'b']);
        await open(tester, size, attachments: files, saved: {'language': 'th'});
        expect(find.text('สลิป 1/2'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tap(tester, find.byIcon(Icons.close_rounded));
        expect(tester.takeException(), isNull);
        expect(find.text('มีสลิปรออยู่ 2 ใบ'), findsOneWidget);
      });
    }
  });

  group('a backup', () {
    const channel = MethodChannel('jodjang/files');
    late List<MethodCall> calls;

    /// Answers instead of Android.
    void answer(WidgetTester tester, Future<Object?> Function(MethodCall) how) {
      calls = [];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) {
        calls.add(call);
        return how(call);
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
    }

    Future<Ledger> start(WidgetTester tester, FakeAttachments files) async {
      final ledger = await open(
        tester,
        phone,
        samples: true,
        attachments: files,
      );
      final id = (await entries(tester, ledger)).first.id;
      await read(
        tester,
        ledger.addAttachments(id, [
          for (final f in ['a', 'b', 'c']) (file: '$f.webp', hash: f),
        ]),
      );
      await tap(tester, find.text('Settings').last);
      await tap(tester, find.text('Backup').first);
      return ledger;
    }

    Future<int> count(WidgetTester tester, Ledger ledger) async => (await read(
      tester,
      ledger.db.select(ledger.db.attachments).get(),
    )).length;

    /// Lets the database work, which takes real time.
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pumpAndSettle();
      }
    }

    testWidgets('is saved with its pictures and brings them back', (
      tester,
    ) async {
      final files = FakeAttachments()..here.add('b.webp');
      answer(tester, (_) async => true);
      final ledger = await start(tester, files);
      await tap(tester, find.text('Save a backup'));
      await settle(tester);
      expect(find.text('File saved'), findsWidgets);
      final saved = calls.single.arguments as Map;
      expect(saved['name'], endsWith('.zip'));
      expect(saved['files'], ['a.webp', 'b.webp', 'c.webp']);
      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();

      // One is in the file, one only here, and one is nowhere.
      answer(
        tester,
        (_) async => {
          'data': saved['bytes'],
          'folder': '/nowhere/restore',
          'files': ['a.webp', 'other.webp'],
        },
      );
      await tap(tester, find.text('Restore a backup'));
      await settle(tester);
      expect(find.textContaining('and 2 pictures.'), findsOneWidget);
      expect(find.textContaining('1 picture is missing'), findsOneWidget);
      expect(files.taken, isEmpty);
      await tap(tester, find.text('Replace'));
      await settle(tester);
      expect(find.text('Backup restored'), findsWidgets);
      expect(files.taken, ['a.webp']);
      expect(await count(tester, ledger), 2);
    });

    group('the app makes by itself', () {
      final today = DateTime.now();
      Map<String, String> plan(int daysAgo, {String every = 'day'}) => {
        'backupEvery': every,
        'backupFolder': 'content://tree/a',
        'backupFolderName': 'Safe',
        'backupId': 'abc123',
        'backupLast':
            '${DateTime(today.year, today.month, today.day - daysAgo, 12).millisecondsSinceEpoch}',
      };
      Future<void> to(
        WidgetTester tester,
        List<AppLifecycleState> states,
      ) async {
        for (final state in states) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        await settle(tester);
      }

      const away = [AppLifecycleState.inactive, AppLifecycleState.hidden];
      const back = [AppLifecycleState.inactive, AppLifecycleState.resumed];
      Iterable<MethodCall> saves() =>
          calls.where((c) => c.method == 'saveInto');

      testWidgets('is set up with a folder and made at once', (tester) async {
        Object? folder;
        answer(tester, (call) async {
          return call.method == 'pickFolder' ? folder : null;
        });
        final ledger = await start(tester, FakeAttachments());
        // Backed out: nothing is set up.
        await tap(tester, find.text('Every week'));
        expect(find.text('Back up now'), findsNothing);
        expect(
          await read(tester, ledger.preferences()),
          isNot(contains('backupEvery')),
        );

        folder = {'uri': 'content://tree/a', 'name': 'Safe'};
        await tap(tester, find.text('Every week'));
        await settle(tester);
        final call = saves().single.arguments as Map;
        expect(call['into'], 'content://tree/a');
        expect(call['keep'], 5);
        expect(call['files'], ['a.webp', 'b.webp', 'c.webp']);
        expect(call['id'], matches(r'^[0-9a-f]{6}$'));
        expect(find.text('Safe'), findsOneWidget);
        expect(find.textContaining('Last saved: Today'), findsOneWidget);

        // Its files are still known after it was off.
        await tap(tester, find.text('Never'));
        expect(find.text('Safe'), findsNothing);
        await tap(tester, find.text('Every day'));
        await settle(tester);
        expect((saves().last.arguments as Map)['id'], call['id']);
      });

      for (final (every, days, due) in [
        ('day', 0, false),
        ('day', 1, true),
        ('week', 6, false),
        ('week', 7, true),
        ('month', 29, false),
        ('month', 30, true),
        // The clock was set back.
        ('month', -2, true),
      ]) {
        testWidgets('is ${due ? '' : 'not '}made when leaving, every $every '
            'after $days days', (tester) async {
          answer(tester, (_) async => null);
          final ledger = await open(
            tester,
            phone,
            samples: true,
            saved: plan(days, every: every),
          );
          await to(tester, away);
          expect(saves(), hasLength(due ? 1 : 0));
          // Once is enough.
          await to(tester, back);
          await to(tester, away);
          expect(saves(), hasLength(due ? 1 : 0));
          await to(tester, back);
          expect(await entries(tester, ledger), isNotEmpty);
        });
      }

      testWidgets('is made while the app is open once it is late', (
        tester,
      ) async {
        answer(tester, (_) async => null);
        for (final days in [0, 1]) {
          await open(tester, phone, samples: true, saved: plan(days));
          await tester.pump(const Duration(seconds: 21));
          await settle(tester);
          expect(saves(), isEmpty);
          await tester.pumpWidget(const SizedBox());
        }
        await open(tester, phone, samples: true, saved: plan(2));
        await tester.pump(const Duration(seconds: 21));
        await settle(tester);
        expect(saves(), hasLength(1));
      });

      testWidgets('waits while a file or folder is picked', (tester) async {
        var picked = Completer<Object?>();
        answer(tester, (call) async {
          return call.method == 'saveInto' || call.method == 'releaseFolder'
              ? null
              : picked.future;
        });
        await open(tester, phone, samples: true, saved: plan(1));
        await tap(tester, find.text('Settings').last);
        await tap(tester, find.text('Backup').first);
        // What is about to be replaced is not saved over a good one.
        await tap(tester, find.text('Restore a backup'));
        await to(tester, away);
        expect(saves(), isEmpty);
        picked.complete(null);
        await to(tester, back);
        expect(saves(), isEmpty);

        picked = Completer();
        await tap(tester, find.text('Safe'));
        await to(tester, away);
        expect(saves(), isEmpty);
        picked.complete({'uri': 'content://tree/b', 'name': 'Other'});
        await to(tester, back);
        expect((saves().single.arguments as Map)['into'], 'content://tree/b');
        final left = calls.singleWhere((c) => c.method == 'releaseFolder');
        expect((left.arguments as Map)['uri'], 'content://tree/a');
        expect(find.text('Other'), findsOneWidget);
      });

      testWidgets('says so at home when it did not work', (tester) async {
        var works = false;
        answer(tester, (call) async {
          if (call.method == 'pickFolder') return null;
          if (!works) throw PlatformException(code: 'file');
          return null;
        });
        await open(tester, phone, samples: true, saved: plan(1));
        final card = find.text('The last backup did not work.');
        await to(tester, away);
        await to(tester, back);
        expect(card, findsOneWidget);
        // Still not: another folder can be picked.
        await tap(tester, card);
        await settle(tester);
        expect(calls.last.method, 'pickFolder');
        expect(card, findsOneWidget);
        works = true;
        await tap(tester, card);
        await settle(tester);
        expect(card, findsNothing);
      });
    });

    testWidgets('that does not fit on the device changes nothing', (
      tester,
    ) async {
      answer(tester, (_) => throw PlatformException(code: 'space'));
      final ledger = await start(tester, FakeAttachments());
      await tap(tester, find.text('Restore a backup'));
      await settle(tester);
      expect(find.textContaining('not enough space'), findsWidgets);
      expect(await count(tester, ledger), 3);
    });
  });

  testWidgets('everything works with animation off', (tester) async {
    final ledger = await open(tester, phone, samples: true);
    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();
    await tap(tester, find.text('Animation'));
    final before = (await entries(tester, ledger)).length;
    await tap(tester, addButton);
    await tap(tester, find.text('5'));
    await tap(tester, saveKey);
    expect(await entries(tester, ledger), hasLength(before + 1));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
