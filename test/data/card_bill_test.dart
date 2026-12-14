import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/data/card_bill.dart';
import 'package:jodjang/data/database.dart';
import 'package:jodjang/data/day.dart';
import 'package:jodjang/data/ledger.dart';
import 'package:jodjang/data/wallet_type.dart';
import 'package:jodjang/money/entry_kind.dart';
import 'package:jodjang/money/money.dart';

void main() {
  test('a bill is made up once its day is over', () {
    expect(lastStatement(17, const Day(20261217)), const Day(20261117));
    expect(lastStatement(17, const Day(20261218)), const Day(20261217));
    expect(lastStatement(17, const Day(20270105)), const Day(20261217));
    expect(lastStatement(31, const Day(20270301)), const Day(20270228));
  });

  test('it is due on the next such day', () {
    for (final (statement, statementDay, dueDay, due) in [
      (20261217, 17, 2, 20270102),
      (20261205, 5, 25, 20261225),
      (20261205, 5, 5, 20270105),
      (20270131, 31, 31, 20270228),
      (20261130, 31, 30, 20261230),
      // In a short month both are its last day, not the next bill's.
      (20270430, 30, 31, 20270430),
      (20270530, 30, 31, 20270531),
    ]) {
      expect(
        dueAfter(Day(statement), statementDay: statementDay, dueDay: dueDay),
        Day(due),
      );
    }
  });

  test('the least to pay goes back to 10% in 2029', () {
    CardBill bill(int due, {int paid = 0}) => CardBill(
      walletId: 'c',
      statement: const Day(20261217),
      due: Day(due),
      billed: const Money(1233744),
      paid: Money(paid),
      owed: const Money(1233744),
    );
    expect(bill(20281231).minimum, const Money(98700));
    expect(bill(20290101).minimum, const Money(123375));
    expect(bill(20270102, paid: 50000).minimum, const Money(48700));
    expect(bill(20270102, paid: 98700).minimum, Money.zero);
  });

  test('bills are what was owed on their day, less what was paid', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final ledger = Ledger(db);
    final card = await ledger.addWallet(
      name: 'Card',
      type: WalletType.credit,
      opening: const Money.baht(-1000),
      terms: (
        limit: const Money.baht(30000),
        statementDay: 17,
        dueDay: 2,
        remindDays: 3,
      ),
    );
    // Without its days there is no bill, and other wallets have none.
    await ledger.addWallet(name: 'Other', type: WalletType.credit);
    Future<CardBill> bill(int today) async =>
        (await ledger.watchCardBills(Day(today)).first).single;
    expect((await bill(20261220)).billed, const Money.baht(1000));

    Future<void> add(EntryKind kind, int baht, DateTime at, {String? from}) =>
        ledger.addEntry(
          EntryDraft(
            kind: kind,
            amount: Money.baht(baht),
            walletId: from ?? card,
            toWalletId: from == null ? null : card,
            happenedAt: at,
          ),
        );
    await add(EntryKind.expense, 500, DateTime(2026, 12, 17, 23));
    await add(EntryKind.expense, 70, DateTime(2026, 12, 18));
    final open = await bill(20261220);
    expect(open.due, const Day(20270102));
    expect(open.billed, const Money.baht(1500));
    expect(open.left, const Money.baht(1500));
    expect(open.later, const Money.baht(70));

    await add(
      EntryKind.transfer,
      600,
      DateTime(2026, 12, 19),
      from: 'seed-cash',
    );
    await add(
      EntryKind.transfer,
      900,
      DateTime(2026, 12, 30),
      from: 'seed-cash',
    );
    final part = await bill(20261220);
    expect(part.paid, const Money.baht(600));
    expect(part.left, const Money.baht(900));
    expect(part.later, const Money.baht(70));

    // A refund is no payment, but nobody pays more than is owed.
    await add(EntryKind.income, 70, DateTime(2026, 12, 20));
    final refunded = await bill(20261220);
    expect(refunded.left, const Money.baht(900));
    expect(refunded.later, Money.zero);
    await add(EntryKind.income, 860, DateTime(2026, 12, 20));
    final little = await bill(20261220);
    expect(little.left, const Money.baht(40));
    expect(little.minimum, Money.zero);

    final done = await bill(20261231);
    expect(done.left, Money.zero);
    expect(done.minimum, Money.zero);
    // Paid too much: that already counts for the next one.
    expect((await bill(20270118)).billed, Money.zero);
  });
}
