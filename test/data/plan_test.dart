import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/data/backup.dart';
import 'package:jodjang/data/database.dart';
import 'package:jodjang/data/day.dart';
import 'package:jodjang/data/entry_filter.dart';
import 'package:jodjang/data/installment.dart';
import 'package:jodjang/data/ledger.dart';
import 'package:jodjang/data/wallet_type.dart';
import 'package:jodjang/money/money.dart';

void main() {
  late AppDatabase db;
  late Ledger ledger;
  final noon = DateTime(2026, 12, 15, 12);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    ledger = Ledger(db, clock: () => noon);
  });
  tearDown(() => db.close());

  Future<Plan> plan() async => (await ledger.watchPlans().first).single;
  Future<List<Entry>> entries() =>
      ledger.watchEntries(const EntryFilter(), limit: 99).first;
  Future<Money> balance(String id) async =>
      (await ledger.watchWallets().first).firstWhere((w) => w.id == id).balance;

  /// A phone for 20,000 baht: 10,000 down, the rest in 10 pieces at 0%.
  Future<String> phone({
    Interest interest = Interest.none,
    int rate = 0,
    int done = 0,
    String? downFrom = 'seed-cash',
  }) => ledger.addPlan(
    PlanDraft(
      name: 'Phone',
      walletId: 'seed-cash',
      categoryId: 'seed-phone',
      price: const Money.baht(20000),
      down: const Money.baht(10000),
      terms: Terms(
        principal: const Money.baht(10000),
        months: 10,
        interest: interest,
        rate: rate,
      ),
      firstDay: const Day(20270105),
      done: done,
    ),
    downFrom: downFrom,
  );

  test('only the down payment is spending on the day', () async {
    await ledger.changeWallet('seed-cash', opening: const Money.baht(50000));
    await phone();
    final p = await plan();
    expect(p.borrowed, const Money.baht(10000));
    expect(p.count, 10);
    expect(p.left, const Money.baht(10000));
    expect(p.next!.payment, const Money.baht(1000));
    expect(p.dayOf(1), const Day(20270105));
    expect(p.dayOf(10), const Day(20271005));
    final down = (await entries()).single;
    expect(down.amount, const Money.baht(10000));
    expect(down.row.planId, p.id);
    expect(down.category?.seedKey, 'phone');
    expect(await balance('seed-cash'), const Money.baht(40000));
  });

  test('a plan from before the app adds nothing and starts later', () async {
    await phone(done: 4, downFrom: null);
    final p = await plan();
    expect(await entries(), isEmpty);
    expect(p.next!.number, 5);
    expect(p.left, const Money.baht(6000));
    expect(p.leftToPay, const Money.baht(6000));
  });

  test('a piece is paid once, and can be taken back', () async {
    await phone(downFrom: null);
    final before = await plan();
    final draft = before.draft(DateTime(2027, 1, 5, 9), note: 'Phone 1/10');
    final done = await ledger.payPiece(before, draft);
    expect(done, isNotNull);
    // A second tap on the same piece does nothing.
    expect(await ledger.payPiece(before, draft), isNull);
    final after = await plan();
    expect(after.next!.number, 2);
    expect(after.left, const Money.baht(9000));
    final entry = (await entries()).single;
    expect(entry.amount, const Money.baht(1000));
    expect(entry.row.note, 'Phone 1/10');
    expect(entry.row.planId, after.id);

    await ledger.undoPlan(done!);
    expect((await plan()).next!.number, 1);
    expect(await entries(), isEmpty);
  });

  test('a late piece keeps the day it was due', () async {
    await phone(downFrom: null);
    final draft = (await plan()).draft(DateTime(2027, 2, 1, 8), note: '');
    expect(Day.of(draft.happenedAt), const Day(20270105));
  });

  test('paying extra makes it end sooner, or the pieces smaller', () async {
    await phone(downFrom: null);
    var p = await plan();
    await ledger.payPiece(p, p.draft(noon, note: ''));
    p = await plan();
    final extra = EntryDraft(
      kind: p.draft(noon, note: '').kind,
      amount: const Money.baht(2500),
      walletId: 'seed-cash',
      happenedAt: noon,
    );
    final sooner = await ledger.payExtra(p, extra, keepMonths: false);
    var now = await plan();
    expect(now.left, const Money.baht(6500));
    expect(now.next!.number, 2);
    expect(now.next!.payment, const Money.baht(1000));
    expect(now.count, 8);
    expect(now.pieces.last.payment, const Money.baht(500));
    expect(now.dayOf(now.next!.number), const Day(20270205));
    expect(now.changed, isTrue);

    await ledger.undoPlan(sooner!);
    expect((await plan()).count, 10);
    expect((await entries()).length, 1);

    await ledger.payExtra(await plan(), extra, keepMonths: true);
    now = await plan();
    expect(now.count, 10);
    expect(now.next!.payment.satang, 72223);
    expect(now.leftToPay, const Money.baht(6500));
  });

  test('extra on a reducing rate saves interest', () async {
    await phone(interest: Interest.reducing, rate: 12 * ratePerCent);
    var p = await plan();
    final interestBefore = p.leftToPay - p.left;
    await ledger.payExtra(
      p,
      EntryDraft(
        kind: p.draft(noon, note: '').kind,
        amount: const Money.baht(5000),
        walletId: 'seed-cash',
        happenedAt: noon,
      ),
      keepMonths: true,
    );
    p = await plan();
    expect(p.left, const Money.baht(5000));
    expect(p.count, 10);
    expect(
      (p.leftToPay - p.left).satang,
      lessThan(interestBefore.satang ~/ 2 + 100),
    );
  });

  test('a flat rate is paid off at once, not in part', () async {
    await phone(interest: Interest.flat, rate: 9 * ratePerCent);
    var p = await plan();
    expect(p.next!.payment, const Money.baht(1075));
    expect(
      () => ledger.payExtra(
        p,
        EntryDraft(
          kind: p.draft(noon, note: '').kind,
          amount: const Money.baht(100),
          walletId: 'seed-cash',
          happenedAt: noon,
        ),
        keepMonths: false,
      ),
      throwsStateError,
    );
    final cost = payoff(p.pieces, 0, Interest.flat);
    expect(cost.satang, lessThan(p.leftToPay.satang));
    final done = await ledger.payOff(
      p,
      EntryDraft(
        kind: p.draft(noon, note: '').kind,
        amount: cost,
        walletId: 'seed-cash',
        happenedAt: noon,
      ),
    );
    p = await plan();
    expect(p.finished, isTrue);
    expect(p.left, Money.zero);
    expect(p.count, 0);
    await ledger.undoPlan(done!);
    expect((await plan()).count, 10);
  });

  test('a plan follows its wallet and category when they merge', () async {
    final card = await ledger.addWallet(name: 'Card', type: WalletType.credit);
    await ledger.addPlan(
      PlanDraft(
        name: 'TV',
        walletId: card,
        categoryId: 'seed-shopping',
        price: const Money.baht(9000),
        terms: const Terms(principal: Money.baht(9000), months: 3),
        firstDay: const Day(20270117),
      ),
    );
    expect(await ledger.walletUses(card), 1);
    expect((await ledger.categoryUses('seed-shopping')).entries, 1);
    final merged = await ledger.mergeWallet(card, 'seed-cash');
    expect((await plan()).wallet.id, 'seed-cash');
    await ledger.unmergeWallet(merged);
    expect((await plan()).wallet.id, card);
    await ledger.mergeCategory('seed-shopping', null);
    expect((await plan()).category, isNull);
  });

  test('a deleted plan comes back, and its payments stay', () async {
    await phone();
    final id = (await plan()).id;
    await ledger.deletePlan(id);
    expect(await ledger.watchPlans().first, isEmpty);
    expect((await entries()).length, 1);
    // A backup has the payment, without the plan it belonged to.
    final file = jsonDecode(utf8.decode(await Backup.write(db))) as Map;
    expect((file['entries'] as List).single['planId'], isNull);
    final other = AppDatabase(NativeDatabase.memory());
    addTearDown(other.close);
    await Backup.read(utf8.encode(jsonEncode(file))).restoreTo(other);
    await ledger.restorePlan(id);
    expect((await plan()).id, id);
  });

  test('a backup brings plans back as they were', () async {
    await phone(interest: Interest.reducing, rate: 15 * ratePerCent);
    final p = await plan();
    await ledger.payPiece(p, p.draft(noon, note: 'Phone 1/10'));
    final other = AppDatabase(NativeDatabase.memory());
    addTearDown(other.close);
    await Backup.read(await Backup.write(db)).restoreTo(other);
    final back = (await Ledger(other).watchPlans().first).single;
    expect(back.row, (await plan()).row);
    final paid = await Ledger(other)
        .watchEntries(const EntryFilter(), limit: 9)
        .first;
    expect(paid.every((e) => e.row.planId == p.id), isTrue);
  });

  test('a plan can be changed until it was paid extra', () async {
    await phone(downFrom: null);
    final p = await plan();
    PlanDraft draft(int months) => PlanDraft(
      name: 'New phone',
      walletId: 'seed-cash',
      price: const Money.baht(20000),
      down: const Money.baht(10000),
      terms: Terms(principal: const Money.baht(10000), months: months),
      firstDay: const Day(20270110),
      done: 2,
    );
    await ledger.changePlan(p.row, draft(5));
    var now = await plan();
    expect(now.row.name, 'New phone');
    expect(now.count, 5);
    expect(now.next!.number, 3);
    await ledger.payExtra(
      now,
      EntryDraft(
        kind: now.draft(noon, note: '').kind,
        amount: const Money.baht(1000),
        walletId: 'seed-cash',
        happenedAt: noon,
      ),
      keepMonths: true,
    );
    now = await plan();
    await ledger.changePlan(now.row, draft(12));
    final after = await plan();
    expect(after.count, now.count);
    expect(after.left, now.left);
  });
}
