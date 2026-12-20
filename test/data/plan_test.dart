import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/data/backup.dart';
import 'package:jodjang/data/database.dart';
import 'package:jodjang/data/day.dart';
import 'package:jodjang/data/entry_filter.dart';
import 'package:jodjang/data/installment.dart';
import 'package:jodjang/data/ledger.dart';
import 'package:jodjang/data/wallet_type.dart';
import 'package:jodjang/money/entry_kind.dart';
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
  List<EntryDraft> piece(Plan p, [DateTime? at, String note = '']) =>
      p.drafts(at ?? noon, note: note, interestNote: '$note: interest');
  List<EntryDraft> pay(Plan p, Money amount) =>
      p.payment(amount, walletId: 'seed-cash', at: noon, note: '');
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
    final draft = piece(before, DateTime(2027, 1, 5, 9), 'Phone 1/10');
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
    final draft = piece(await plan(), DateTime(2027, 2, 1, 8)).single;
    expect(Day.of(draft.happenedAt), const Day(20270105));
  });

  test('paying extra makes it end sooner, or the pieces smaller', () async {
    await phone(downFrom: null);
    var p = await plan();
    await ledger.payPiece(p, piece(p));
    p = await plan();
    final extra = pay(p, const Money.baht(2500));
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
    await ledger.payExtra(p, pay(p, const Money.baht(5000)), keepMonths: true);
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
      () =>
          ledger.payExtra(p, pay(p, const Money.baht(100)), keepMonths: false),
      throwsStateError,
    );
    final cost = payoff(p.pieces, 0, Interest.flat);
    expect(cost.satang, lessThan(p.leftToPay.satang));
    final done = await ledger.payOff(p, pay(p, cost));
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
    final file = jsonDecode(utf8.decode((await Backup.write(db)).data)) as Map;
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
    await ledger.payPiece(p, piece(p, noon, 'Phone 1/10'));
    final other = AppDatabase(NativeDatabase.memory());
    addTearDown(other.close);
    await Backup.read((await Backup.write(db)).data).restoreTo(other);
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
      pay(now, const Money.baht(1000)),
      keepMonths: true,
    );
    now = await plan();
    await ledger.changePlan(now.row, draft(12));
    final after = await plan();
    expect(after.count, now.count);
    expect(after.left, now.left);
  });

  test('paid extra before the first piece, the terms stay', () async {
    await phone(downFrom: null);
    var p = await plan();
    expect(p.changed, isFalse);
    await ledger.payExtra(p, pay(p, const Money.baht(2000)), keepMonths: true);
    p = await plan();
    expect(p.row.fromPiece, 1);
    expect(p.changed, isTrue);
    await ledger.changePlan(
      p.row,
      PlanDraft(
        name: 'Renamed',
        walletId: 'seed-cash',
        price: const Money.baht(20000),
        down: const Money.baht(10000),
        terms: const Terms(principal: Money.baht(10000), months: 10),
        firstDay: const Day(20270105),
      ),
    );
    final after = await plan();
    expect(after.row.name, 'Renamed');
    expect(after.left, const Money.baht(8000));
  });

  test('pieces paid before new terms still show, with what was paid', () async {
    await phone(downFrom: null);
    var p = await plan();
    await ledger.payPiece(p, piece(p));
    p = await plan();
    final extra = await ledger.payExtra(
      p,
      pay(p, const Money.baht(2500)),
      keepMonths: false,
    );
    p = await plan();
    final era = p.eras.single;
    expect((era.from, era.until), (1, 2));
    expect(era.paid, const Money.baht(2500));
    expect(era.day, const Day(20261215));
    expect(p.knownFrom, 1);
    expect(
      [for (final piece in p.paidOn(era)) (piece.number, piece.payment)],
      [(1, const Money.baht(1000))],
    );
    expect(p.pieces.first.number, 2);
    expect(p.countBefore, isNull);

    await ledger.undoPlan(extra!);
    expect((await plan()).eras, isEmpty);
  });

  test('paid off, it says how many pieces there were', () async {
    await phone(downFrom: null);
    var p = await plan();
    for (var i = 0; i < 2; i++) {
      await ledger.payPiece(p, piece(p));
      p = await plan();
    }
    await ledger.payExtra(p, pay(p, const Money.baht(2000)), keepMonths: false);
    p = await plan();
    expect(p.count, 8);
    await ledger.payOff(p, pay(p, const Money.baht(6000)));
    p = await plan();
    expect(p.paidOff, isTrue);
    expect(p.count, 2);
    expect(p.countBefore, 8);
    expect(
      [for (final e in p.eras) e.paid],
      [const Money.baht(2000), const Money.baht(6000)],
    );
    expect(p.paidOn(p.eras.first).map((piece) => piece.number), [1, 2]);
    expect(p.paidOn(p.eras.last), isEmpty);
  });

  test('paid off before the first piece', () async {
    await phone(downFrom: null);
    final p = await plan();
    await ledger.payOff(p, pay(p, const Money.baht(10000)));
    final after = await plan();
    expect(after.paidOff, isTrue);
    expect(after.countBefore, 10);
    expect(after.row.done, 0);
  });

  test('terms changed before they were kept show as earlier pieces', () async {
    await phone(downFrom: null, done: 3);
    var p = await plan();
    await ledger.payExtra(p, pay(p, const Money.baht(1000)), keepMonths: true);
    // As a plan changed by an older version: the terms before are gone.
    await (db.update(db.plans))
        .write(const PlansCompanion(earlier: Value('[]')));
    p = await plan();
    expect(p.eras, isEmpty);
    expect(p.knownFrom, 4);
    expect(p.countBefore, isNull);
  });

  test('a backup keeps the terms a plan had before', () async {
    await phone(downFrom: null);
    final p = await plan();
    await ledger.payExtra(p, pay(p, const Money.baht(3000)), keepMonths: true);
    final file = jsonDecode(
      utf8.decode((await Backup.write(db)).data),
    ) as Map<String, Object?>;
    final other = AppDatabase(NativeDatabase.memory());
    addTearDown(other.close);
    await Backup.read(utf8.encode(jsonEncode(file))).restoreTo(other);
    expect(
      (await Ledger(other).watchPlans().first).single.row,
      (await plan()).row,
    );

    // A backup from before they were kept has none.
    file['version'] = 8;
    for (final plan in file['plans']! as List<Object?>) {
      (plan! as Map).remove('earlier');
    }
    final older = AppDatabase(NativeDatabase.memory());
    addTearDown(older.close);
    await Backup.read(utf8.encode(jsonEncode(file))).restoreTo(older);
    expect((await Ledger(older).watchPlans().first).single.eras, isEmpty);

    // Terms that are not terms, or that leave pieces out, are refused.
    file['version'] = 9;
    final row = (file['plans']! as List<Object?>).single! as Map;
    Map<String, Object?> era(int from, int until, {int day = 20261215}) => {
      'from': from,
      'until': until,
      'principal': 1000000,
      'months': 10,
      'payment': null,
      'paid': 300000,
      'day': day,
    };
    expect(row['fromPiece'], 1);
    for (final earlier in [
      [
        {'from': 0},
      ],
      [era(1, 1, day: 9999999999)],
      [era(1, 1, day: 20270230)],
      // A gap, and terms that end after these begin.
      [era(1, 1), era(2, 3)],
      [era(1, 2)],
    ]) {
      row['earlier'] = earlier;
      expect(
        () => Backup.read(utf8.encode(jsonEncode(file))),
        throwsA(isA<NotABackup>()),
        reason: '$earlier',
      );
    }
    row['earlier'] = [era(1, 1), era(1, 1)];
    expect(Backup.read(utf8.encode(jsonEncode(file))), isA<Backup>());
  });

  test('earlier terms that cannot be read are left out', () {
    expect(Era.tryDecode('not json'), isEmpty);
    expect(Era.tryDecode('[{"from": 1}]'), isEmpty);
    expect(Era.tryDecode('[]'), isEmpty);
  });

  test('only a plan with pieces left can be paid off', () async {
    await phone(downFrom: null);
    var p = await plan();
    await ledger.payOff(p, pay(p, const Money.baht(10000)));
    p = await plan();
    expect(p.finished, isTrue);
    expect(
      () => ledger.payOff(p, pay(p, const Money.baht(1))),
      throwsStateError,
    );
  });

  group('loans', () {
    Future<Sum> sum() => ledger.watchSum(const EntryFilter()).first;

    /// 120,000 baht at 12% a year on what is left, in 12 months.
    Future<String> loan({String? into = 'seed-cash', int done = 0}) =>
        ledger.addPlan(
          PlanDraft(
            kind: PlanKind.personal,
            name: 'Loan',
            walletId: 'seed-cash',
            categoryId: 'seed-fees',
            price: const Money.baht(120000),
            terms: Terms(
              principal: const Money.baht(120000),
              months: 12,
              interest: Interest.reducing,
              rate: 12 * ratePerCent,
            ),
            firstDay: const Day(20270115),
            done: done,
          ),
          receivedInto: into,
        );

    test('money that came in is neither income nor spending', () async {
      await loan();
      final p = await plan();
      expect(p.isLoan, isTrue);
      expect(p.paidBack, 0);
      final came = (await entries()).single;
      expect(came.row.kind, EntryKind.debtIn);
      expect(came.amount, const Money.baht(120000));
      expect(came.category, isNull);
      expect(await balance('seed-cash'), const Money.baht(120000));
      final s = await sum();
      expect(s.income, Money.zero);
      expect(s.expense, Money.zero);
    });

    test('a loan from before the app adds no money', () async {
      await loan(into: null, done: 3);
      expect(await entries(), isEmpty);
      expect((await plan()).next!.number, 4);
    });

    test(
      'a piece pays back principal, and only its interest is spending',
      () async {
        await loan();
        final p = await plan();
        final next = p.next!;
        expect(next.interest, const Money.baht(1200));
        final done = await ledger.payPiece(p, piece(p, noon, 'Loan 1/12'));
        final paid = (await entries()).where((e) => e.row.planId == p.id);
        final back = paid.singleWhere((e) => e.row.kind == EntryKind.debtOut);
        final interest = paid.singleWhere(
          (e) => e.row.kind == EntryKind.expense,
        );
        expect(back.amount, next.principal);
        expect(back.category, isNull);
        expect(back.row.note, 'Loan 1/12');
        expect(interest.amount, const Money.baht(1200));
        expect(interest.category?.seedKey, 'fees');
        expect(interest.row.note, 'Loan 1/12: interest');
        expect((await sum()).expense, const Money.baht(1200));
        expect(
          await balance('seed-cash'),
          const Money.baht(120000) - next.payment,
        );
        final after = await plan();
        expect(after.left, next.left);
        expect(after.paidBack, closeTo(next.principal.satang / 12000000, 1e-9));

        await ledger.undoPlan(done!);
        expect((await entries()).length, 1);
        expect((await plan()).next!.number, 1);
      },
    );

    test('extra only pays back principal', () async {
      await loan();
      final p = await plan();
      await ledger.payExtra(
        p,
        pay(p, const Money.baht(20000)),
        keepMonths: false,
      );
      final extra = (await entries()).first;
      expect(extra.row.kind, EntryKind.debtOut);
      expect(extra.amount, const Money.baht(20000));
      expect((await sum()).expense, Money.zero);
      expect((await plan()).left, const Money.baht(100000));
    });

    test('paying off: what is beyond the principal is interest', () async {
      await loan();
      final p = await plan();
      await ledger.payOff(
        p,
        p.payment(
          const Money.baht(120500),
          walletId: 'seed-cash',
          at: noon,
          note: 'Loan: paid off',
          interest: const Money.baht(500),
          interestNote: 'Loan: interest',
        ),
      );
      final paid = (await entries()).take(2).toList();
      expect(
        {for (final e in paid) e.row.kind: e.amount},
        {
          EntryKind.debtOut: const Money.baht(120000),
          EntryKind.expense: const Money.baht(500),
        },
      );
      expect((await plan()).finished, isTrue);
      expect(await balance('seed-cash'), const Money.baht(-500));
    });

    test('a student loan comes once a year and only gets smaller', () async {
      await ledger.addPlan(
        const PlanDraft(
          kind: PlanKind.student,
          name: 'Student loan',
          walletId: 'seed-cash',
          price: Money.baht(100000),
          terms: Terms(
            principal: Money.baht(100000),
            months: 15,
            interest: Interest.student,
            rate: ratePerCent,
          ),
          firstDay: Day(20270705),
        ),
      );
      final p = await plan();
      expect(p.dayOf(2), const Day(20280705));
      expect(p.dayOf(15), const Day(20410705));
      expect(p.endsSooner, isFalse);
      expect(p.afterExtra(const Money.baht(1000), keepMonths: false), isNull);
      // Without interest the first year, the first piece is all principal.
      expect(piece(p).single.kind, EntryKind.debtOut);
      await ledger.payExtra(
        p,
        pay(p, const Money.baht(10000)),
        keepMonths: true,
      );
      final now = await plan();
      expect(now.count, 15);
      expect(now.left, const Money.baht(90000));
      expect(now.next!.principal.satang, lessThan(150000));
    });

    test(
      'a loan keeps its kind in a backup, and holds no card limit',
      () async {
        await loan();
        final other = AppDatabase(NativeDatabase.memory());
        addTearDown(other.close);
        await Backup.read((await Backup.write(db)).data).restoreTo(other);
        final back = (await Ledger(other).watchPlans().first).single;
        expect(back.row.kind, PlanKind.personal);
        final came = (await Ledger(
          other,
        ).watchEntries(const EntryFilter(), limit: 9).first).single;
        expect(came.row.kind, EntryKind.debtIn);
        expect(
          (await Ledger(other).watchWallets().first).first.balance,
          const Money.baht(120000),
        );
      },
    );
  });
}
