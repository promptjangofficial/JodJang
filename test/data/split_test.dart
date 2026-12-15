import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/data/database.dart';
import 'package:jodjang/data/entry_filter.dart';
import 'package:jodjang/data/ledger.dart';
import 'package:jodjang/data/split.dart';
import 'package:jodjang/money/entry_kind.dart';
import 'package:jodjang/money/money.dart';

void main() {
  group('shares', () {
    test('equally, the satang left go to the payer', () {
      const split = SharedBill(
        total: Money(100000),
        paidBy: null,
        sharers: ['b', null, 'c'],
      );
      expect(split.shares, {
        'b': const Money(33333),
        null: const Money(33334),
        'c': const Money(33333),
      });
      expect(split.left, Money.zero);
      expect(split.ready, isTrue);
    });

    test('equally without the payer, one satang each to the first', () {
      const split = SharedBill(
        total: Money(100001),
        paidBy: null,
        sharers: ['a', 'b', 'c'],
      );
      expect(split.shares.values, const [
        Money(33334),
        Money(33334),
        Money(33333),
      ]);
      expect(split.mine, Money.zero);
      expect(split.ready, isTrue);
    });

    test('by amount, the payer pays the rest', () {
      const split = SharedBill(
        total: Money.baht(1200),
        paidBy: 'b',
        sharers: [null, 'b', 'c'],
        amounts: {null: Money.baht(450), 'c': Money.baht(300)},
      );
      expect(split.shares['b'], const Money.baht(450));
      expect(split.mine, const Money.baht(450));
      expect(split.ready, isTrue);
    });

    test('by amount without the payer, it has to add up', () {
      const short = SharedBill(
        total: Money.baht(1000),
        paidBy: null,
        sharers: ['a', 'b'],
        amounts: {'a': Money.baht(400), 'b': Money.baht(500)},
      );
      expect(short.left, const Money.baht(100));
      expect(short.ready, isFalse);
      const over = SharedBill(
        total: Money.baht(1000),
        paidBy: null,
        sharers: ['a', 'b'],
        amounts: {'a': Money.baht(400), 'b': Money.baht(700)},
      );
      expect(over.left, const Money.baht(-100));
      expect(over.ready, isFalse);
    });

    test('the payer cannot pay less than nothing', () {
      const split = SharedBill(
        total: Money.baht(1000),
        paidBy: null,
        sharers: [null, 'a'],
        amounts: {'a': Money.baht(1100)},
      );
      expect(split.mine, const Money.baht(-100));
      expect(split.left, Money.zero);
      expect(split.ready, isFalse);
    });

    test('is not ready when it moves nothing between people', () {
      // The user alone: a plain expense.
      expect(
        const SharedBill(
          total: Money.baht(100),
          paidBy: null,
          sharers: [null],
        ).ready,
        isFalse,
      );
      // Someone else paid for others only.
      expect(
        const SharedBill(
          total: Money.baht(100),
          paidBy: 'a',
          sharers: ['a', 'b'],
        ).ready,
        isFalse,
      );
      expect(
        const SharedBill(
          total: Money.zero,
          paidBy: null,
          sharers: [null, 'a'],
        ).ready,
        isFalse,
      );
      expect(
        const SharedBill(
          total: Money.baht(100),
          paidBy: null,
          sharers: [],
        ).ready,
        isFalse,
      );
    });
  });

  group('written down', () {
    late AppDatabase db;
    late Ledger ledger;
    final noon = DateTime(2026, 12, 15, 12);

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      ledger = Ledger(db, clock: () => noon);
    });
    tearDown(() => db.close());

    Future<Money> owed(String id) async =>
        (await ledger.watchPeople().first).firstWhere((p) => p.id == id).owed;
    Future<Money> cash() async => (await ledger.watchWallets().first)
        .firstWhere((w) => w.id == 'seed-cash')
        .balance;
    Future<List<String>> write(SharedBill split) => ledger.addEntries(
      split.drafts(
        walletId: 'seed-cash',
        at: noon,
        note: 'Dinner',
        categoryId: 'seed-food',
        shareNote: (id) => 'share of $id',
        paidNote: (id) => '$id paid',
      ),
    );

    test(
      'paid by the user: their share is spending, the rest is lent',
      () async {
        final ann = await ledger.addPerson('Ann');
        final bee = await ledger.addPerson('Bee');
        await write(
          SharedBill(
            total: const Money.baht(900),
            paidBy: null,
            sharers: [null, ann, bee],
          ),
        );
        expect(await cash(), const Money.baht(-900));
        expect(await owed(ann), const Money.baht(300));
        expect(await owed(bee), const Money.baht(300));
        final sum = await ledger.watchSum(const EntryFilter()).first;
        expect(sum.expense, const Money.baht(300));
        expect(sum.income, Money.zero);
        final food = await ledger
            .watchSum(const EntryFilter(categoryId: 'seed-food'))
            .first;
        expect(food.expense, const Money.baht(300));
      },
    );

    test(
      'paid by someone else: the share is spending and owed to them',
      () async {
        final ann = await ledger.addPerson('Ann');
        final bee = await ledger.addPerson('Bee');
        final ids = await write(
          SharedBill(
            total: const Money.baht(900),
            paidBy: ann,
            sharers: [null, ann, bee],
          ),
        );
        expect(ids, hasLength(2));
        expect(await cash(), Money.zero);
        expect(await owed(ann), const Money.baht(-300));
        // What Bee owes Ann is not the user's.
        expect(await owed(bee), Money.zero);
        final sum = await ledger.watchSum(const EntryFilter()).first;
        expect(sum.expense, const Money.baht(300));

        final rows = await db.select(db.entries).get();
        final debt = rows.firstWhere((e) => e.kind == EntryKind.debtIn);
        expect(debt.note, '$ann paid');
        expect(debt.personId, ann);
        final spent = rows.firstWhere((e) => e.kind == EntryKind.expense);
        expect(spent.personId, isNull);
        expect(spent.categoryId, 'seed-food');
      },
    );

    test('treating others is lent in full, and comes back', () async {
      final ann = await ledger.addPerson('Ann');
      final ids = await write(
        SharedBill(total: const Money.baht(500), paidBy: null, sharers: [ann]),
      );
      expect(ids, hasLength(1));
      expect(await owed(ann), const Money.baht(500));
      final rows = await db.select(db.entries).get();
      expect(rows.single.note, 'share of $ann');
      await ledger.deleteEntries(ids);
      expect(await owed(ann), Money.zero);
      expect(await cash(), Money.zero);
    });
  });
}
