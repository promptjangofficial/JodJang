import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/data/backup.dart';
import 'package:jodjang/data/database.dart';
import 'package:jodjang/data/day.dart';
import 'package:jodjang/data/entry_filter.dart';
import 'package:jodjang/data/ledger.dart';
import 'package:jodjang/data/rhythm.dart';
import 'package:jodjang/data/wallet_type.dart';
import 'package:jodjang/money/entry_kind.dart';
import 'package:jodjang/money/money.dart';

void main() {
  late AppDatabase db;
  late Ledger ledger;
  final noon = DateTime(2026, 12, 13, 12);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    ledger = Ledger(db, clock: () => noon);
  });
  tearDown(() => db.close());

  Future<Money> balance(String id) async =>
      (await ledger.watchWallets().first).firstWhere((w) => w.id == id).balance;

  EntryDraft draft(
    EntryKind kind,
    int baht, {
    String wallet = 'seed-cash',
    String? to,
    String? category,
    DateTime? at,
    String note = '',
  }) => EntryDraft(
    kind: kind,
    amount: Money.baht(baht),
    walletId: wallet,
    toWalletId: to,
    categoryId: category,
    note: note,
    happenedAt: at ?? noon,
  );

  Future<List<Entry>> entries({
    EntryKind? kind,
    String? wallet,
    DayRange range = allDays,
  }) => ledger
      .watchEntries(
        EntryFilter(kind: kind, walletId: wallet, range: range),
        limit: 100,
      )
      .first;

  test('a new database has a cash wallet and categories', () async {
    final wallets = await ledger.watchWallets().first;
    expect(wallets.single.row.type, WalletType.cash);
    final categories = await ledger.watchCategories().first;
    expect(categories.where((c) => c.kind == EntryKind.expense), isNotEmpty);
    expect(categories.where((c) => c.kind == EntryKind.income), isNotEmpty);
  });

  test('balances follow income, expense and transfers', () async {
    final bank = await ledger.addWallet(
      name: 'KBank',
      type: WalletType.bank,
      opening: const Money.baht(1000),
    );
    await ledger.addEntry(draft(EntryKind.income, 500, wallet: bank));
    await ledger.addEntry(draft(EntryKind.expense, 200, wallet: bank));
    await ledger.addEntry(
      draft(EntryKind.transfer, 300, wallet: bank, to: 'seed-cash'),
    );
    expect(await balance(bank), const Money.baht(1000));
    expect(await balance('seed-cash'), const Money.baht(300));
  });

  test(
    'a correction makes the balance right and counts nowhere else',
    () async {
      await ledger.addEntry(draft(EntryKind.expense, 65));
      final up = await ledger.correctBalance(
        'seed-cash',
        const Money.baht(100),
      );
      expect(up!.change, const Money.baht(165));
      expect(await balance('seed-cash'), const Money.baht(100));
      final down = await ledger.correctBalance('seed-cash', const Money(-50));
      expect(down!.change, const Money(-10050));
      expect(await balance('seed-cash'), const Money(-50));
      expect(
        await ledger.correctBalance('seed-cash', const Money(-50)),
        isNull,
      );

      expect((await entries()).map((e) => e.row.kind), [
        EntryKind.correctionDown,
        EntryKind.correctionUp,
        EntryKind.expense,
      ]);
      expect(await ledger.watchTotals(allDays).first, (
        income: Money.zero,
        expense: const Money.baht(65),
      ));
      expect(
        (await ledger.watchDays(const EntryFilter()).first).values.single,
        (income: Money.zero, expense: const Money.baht(65)),
      );

      await ledger.deleteEntry(down.id);
      expect(await balance('seed-cash'), const Money.baht(100));
    },
  );

  test('deleting and undoing puts the balance back', () async {
    final id = await ledger.addEntry(draft(EntryKind.expense, 65));
    expect(await balance('seed-cash'), const Money.baht(-65));
    await ledger.deleteEntry(id);
    expect(await balance('seed-cash'), Money.zero);
    expect(await entries(), isEmpty);
    await ledger.restoreEntry(id);
    expect(await balance('seed-cash'), const Money.baht(-65));
  });

  test('changing a transfer into an expense clears the other wallet', () async {
    final bank = await ledger.addWallet(name: 'NEXT', type: WalletType.bank);
    final id = await ledger.addEntry(
      draft(EntryKind.transfer, 100, wallet: bank, to: 'seed-cash'),
    );
    await ledger.changeEntry(
      id,
      draft(EntryKind.expense, 80, wallet: bank, category: 'seed-food'),
    );
    expect(await balance(bank), const Money.baht(-80));
    expect(await balance('seed-cash'), Money.zero);
    expect((await entries()).single.category!.seedKey, 'food');
  });

  test('the database refuses entries that make no sense', () async {
    await expectLater(
      ledger.addEntry(draft(EntryKind.expense, 0)),
      throwsA(anything),
    );
    await expectLater(
      ledger.addEntry(draft(EntryKind.transfer, 10)),
      throwsA(anything),
    );
    await expectLater(
      ledger.addEntry(draft(EntryKind.transfer, 10, to: 'seed-cash')),
      throwsA(anything),
    );
    await expectLater(
      ledger.addEntry(draft(EntryKind.expense, 10, wallet: 'nowhere')),
      throwsA(anything),
    );
  });

  test('filters by kind, wallet and days, newest first', () async {
    final bank = await ledger.addWallet(name: 'BAAC', type: WalletType.bank);
    final old = await ledger.addEntry(
      draft(EntryKind.expense, 1, at: DateTime(2026, 11, 30, 23, 59)),
    );
    final income = await ledger.addEntry(
      draft(EntryKind.income, 2, wallet: bank, at: DateTime(2026, 12, 1)),
    );
    final move = await ledger.addEntry(
      draft(EntryKind.transfer, 3, wallet: bank, to: 'seed-cash'),
    );
    Iterable<String> ids(List<Entry> list) => list.map((e) => e.row.id);

    expect(ids(await entries()), [move, income, old]);
    expect(ids(await entries(kind: EntryKind.income)), [income]);
    expect(ids(await entries(wallet: 'seed-cash')), [move, old]);
    expect(ids(await entries(range: Period.month.around(Day.of(noon)))), [
      move,
      income,
    ]);
  });

  group('search words', () {
    Future<List<int>> found(List<SearchWord> words, {String? category}) async {
      final filter = EntryFilter(words: words, categoryId: category);
      final list = await ledger.watchEntries(filter, limit: 100).first;
      expect((await ledger.watchSum(filter).first).count, list.length);
      return [for (final e in list) e.row.amount ~/ 100]..sort();
    }

    late String bank;
    setUp(() async {
      bank = await ledger.addWallet(name: 'KBank', type: WalletType.bank);
      for (final d in [
        draft(EntryKind.expense, 1, note: 'Iced Coffee 50%'),
        draft(EntryKind.expense, 2, note: 'กาแฟเย็น', category: 'seed-drinks'),
        draft(EntryKind.expense, 3, wallet: bank, category: 'seed-drinks'),
        draft(EntryKind.transfer, 4, to: bank),
      ]) {
        await ledger.addEntry(d);
      }
    });

    test('are found in notes, in any case and in Thai', () async {
      expect(await found(const [SearchWord('coffee')]), [1]);
      expect(await found(const [SearchWord('COFF')]), [1]);
      expect(await found(const [SearchWord('แฟ')]), [2]);
      expect(await found(const [SearchWord('tea')]), isEmpty);
    });

    test('are plain text, whatever is in them', () async {
      expect(await found(const [SearchWord('%')]), [1]);
      expect(await found(const [SearchWord('_')]), isEmpty);
      expect(await found(const [SearchWord("'; DROP TABLE entries")]), isEmpty);
    });

    test('fit by category, wallet and transfer', () async {
      expect(
        await found([
          const SearchWord('x', categoryIds: {'seed-drinks'}),
        ]),
        [2, 3],
      );
      expect(
        await found([
          SearchWord('x', walletIds: {bank}),
        ]),
        [3, 4],
      );
      expect(
        await found([
          const SearchWord('x', kinds: {EntryKind.transfer}),
        ]),
        [4],
      );
    });

    test('must all fit', () async {
      const drinks = SearchWord('x', categoryIds: {'seed-drinks'});
      expect(
        await found([
          drinks,
          SearchWord('x', walletIds: {bank}),
        ]),
        [3],
      );
      expect(await found([drinks, const SearchWord('coffee')]), isEmpty);
      expect(await found(const [SearchWord('แฟ')], category: 'seed-drinks'), [
        2,
      ]);
      expect(
        await found(const [SearchWord('แฟ')], category: 'seed-food'),
        isEmpty,
      );
    });

    test('are amounts, whole baht with any satang', () async {
      for (final satang in [120000, 120050, 120100]) {
        await ledger.addEntry(
          EntryDraft(
            kind: EntryKind.expense,
            amount: Money(satang),
            walletId: 'seed-cash',
            happenedAt: noon,
          ),
        );
      }
      expect(await found(const [SearchWord('1200')]), [1200, 1200]);
      expect(await found(const [SearchWord('฿1,200')]), [1200, 1200]);
      expect(await found(const [SearchWord('1200.5')]), [1200]);
      expect(await found(const [SearchWord('1200.25')]), isEmpty);
      expect(await found(const [SearchWord('.')]), isEmpty);
    });
  });

  test('sums per day and per category leave out transfers', () async {
    final bank = await ledger.addWallet(name: 'K', type: WalletType.bank);
    await ledger.addEntry(draft(EntryKind.expense, 65, category: 'seed-food'));
    await ledger.addEntry(draft(EntryKind.expense, 35, category: 'seed-food'));
    await ledger.addEntry(draft(EntryKind.expense, 10));
    await ledger.addEntry(draft(EntryKind.income, 500));
    await ledger.addEntry(draft(EntryKind.transfer, 999, to: bank));

    const any = EntryFilter();
    final days = await ledger.watchDays(any).first;
    expect(days[Day.of(noon)], (
      income: const Money.baht(500),
      expense: const Money.baht(110),
    ));

    final totals = await ledger
        .watchCategoryTotals(EntryKind.expense, allDays)
        .first;
    expect(totals.map((t) => (t.category?.seedKey, t.total)), [
      ('food', const Money.baht(100)),
      (null, const Money.baht(10)),
    ]);
  });

  test('sums per month leave out transfers and deleted entries', () async {
    final bank = await ledger.addWallet(name: 'K', type: WalletType.bank);
    Future<String> add(EntryKind kind, int baht, DateTime at, {String? to}) =>
        ledger.addEntry(
          EntryDraft(
            kind: kind,
            amount: Money.baht(baht),
            walletId: 'seed-cash',
            toWalletId: to,
            happenedAt: at,
          ),
        );
    await add(EntryKind.expense, 40, DateTime(2027));
    await add(EntryKind.expense, 65, DateTime(2026, 12, 31));
    await add(EntryKind.expense, 35, DateTime(2026, 12));
    await add(EntryKind.income, 500, DateTime(2026, 12, 4));
    await add(EntryKind.transfer, 999, DateTime(2026, 10), to: bank);
    await ledger.deleteEntry(
      await add(EntryKind.expense, 7, DateTime(2026, 9)),
    );
    final months = await ledger.watchMonths().first;
    expect(months.keys, const [Month(202612), Month(202701)]);
    expect(months[const Month(202612)], (
      income: const Money.baht(500),
      expense: const Money.baht(100),
    ));

    final largest = await ledger
        .watchEntries(
          const EntryFilter(kind: EntryKind.expense),
          limit: 2,
          largest: true,
        )
        .first;
    expect(largest.map((e) => e.amount), const [
      Money.baht(65),
      Money.baht(40),
    ]);
  });

  test('budgets count this month only, and only what was spent', () async {
    final month = Period.month.around(Day.of(noon));
    Future<List<(String?, int, int)>> budgets() async => [
      for (final b in await ledger.watchBudgets(month).first)
        (b.category?.seedKey, b.limit.satang ~/ 100, b.spent.satang ~/ 100),
    ];
    expect(await budgets(), isEmpty);
    await ledger.setBudget('seed-drinks', const Money.baht(50));
    await ledger.setBudget('seed-food', const Money.baht(100));
    await ledger.setBudget(null, const Money.baht(500));

    final last = DateTime(2026, 11, 30, 23, 59);
    for (final d in [
      draft(EntryKind.expense, 65, category: 'seed-food'),
      draft(EntryKind.expense, 60, category: 'seed-food'),
      draft(EntryKind.expense, 10),
      draft(EntryKind.expense, 99, category: 'seed-food', at: last),
      draft(EntryKind.income, 900),
    ]) {
      await ledger.addEntry(d);
    }
    await ledger.correctBalance('seed-cash', Money.zero);
    await ledger.deleteEntry(
      await ledger.addEntry(draft(EntryKind.expense, 7, category: 'seed-food')),
    );
    expect(await budgets(), [
      (null, 500, 135),
      ('food', 100, 125),
      ('drinks', 50, 0),
    ]);

    await ledger.setBudget('seed-food', const Money.baht(200));
    await ledger.setBudget('seed-drinks', null);
    expect(await budgets(), [(null, 500, 135), ('food', 200, 125)]);
    await ledger.setBudget('seed-drinks', const Money.baht(70));
    expect((await budgets()).last, ('drinks', 70, 0));
    await expectLater(
      ledger.setBudget('seed-food', Money.zero),
      throwsA(anything),
    );
  });

  group('what comes back', () {
    RepeatDraft rent({int next = 20261231, int? remindDays = 0}) => RepeatDraft(
      kind: EntryKind.expense,
      amount: const Money.baht(4500),
      walletId: 'seed-cash',
      categoryId: 'seed-home',
      note: ' ค่าห้อง ',
      rhythm: Rhythm.month,
      next: Day(next),
      remindDays: remindDays,
    );
    Future<Repeat> only() async => (await ledger.watchRepeats().first).single;
    Future<Money> cash() async =>
        (await ledger.watchWallets().first).single.balance;

    test('adds nothing until it is confirmed, and then once', () async {
      await ledger.addRepeat(rent());
      final due = await only();
      expect(due.row.note, 'ค่าห้อง');
      expect(await cash(), Money.zero);

      final draft = due.draft(DateTime(2027, 1, 2, 9, 30));
      expect(draft.happenedAt, DateTime(2026, 12, 31, 9, 30));
      expect(await ledger.confirmRepeat(due, draft), isNotNull);
      expect(await ledger.confirmRepeat(due, draft), isNull);
      expect(await cash(), const Money.baht(-4500));
      expect((await only()).next, const Day(20270131));

      await ledger.skipRepeat(await only());
      await ledger.skipRepeat(await only());
      expect((await only()).next, const Day(20270331));
      expect(await cash(), const Money.baht(-4500));
    });

    test('confirming and skipping can be taken back', () async {
      await ledger.addRepeat(rent());
      final due = await only();
      final id = await ledger.confirmRepeat(due, due.draft(noon));
      await ledger.reopenRepeat(due, entryId: id);
      expect((await only()).next, due.next);
      expect(await cash(), Money.zero);
      expect(await ledger.skipRepeat(due), isTrue);
      await ledger.reopenRepeat(due);
      expect((await only()).next, due.next);
    });

    test('paid ahead is written down now', () async {
      await ledger.addRepeat(rent());
      expect((await only()).draft(noon).happenedAt, noon);
    });

    test('an entry that cannot be saved does not move it on', () async {
      await ledger.addRepeat(rent());
      final due = await only();
      await expectLater(
        ledger.confirmRepeat(
          due,
          EntryDraft(
            kind: EntryKind.expense,
            amount: Money.zero,
            walletId: 'seed-cash',
            happenedAt: noon,
          ),
        ),
        throwsA(anything),
      );
      expect((await only()).next, due.next);
    });

    test(
      'changing the amount keeps the 31st, changing the day moves it',
      () async {
        await ledger.addRepeat(rent());
        await ledger.skipRepeat(await only());
        await ledger.skipRepeat(await only());
        final february = await only();
        expect(february.next, const Day(20270228));
        await ledger.changeRepeat(
          february.row,
          rent(next: 20270228, remindDays: 3),
        );
        expect((await only()).shownFrom, const Day(20270225));
        await ledger.skipRepeat(await only());
        expect((await only()).next, const Day(20270331));
        await ledger.changeRepeat((await only()).row, rent(next: 20270305));
        await ledger.skipRepeat(await only());
        expect((await only()).next, const Day(20270405));
      },
    );

    test('a removed one is gone, and can come back', () async {
      final id = await ledger.addRepeat(rent());
      final due = await only();
      await ledger.deleteRepeat(id);
      expect(await ledger.watchRepeats().first, isEmpty);
      expect(await ledger.confirmRepeat(due, due.draft(noon)), isNull);
      await ledger.restoreRepeat(id);
      expect((await only()).next, due.next);
    });
  });

  test('several entries are deleted at once and come back', () async {
    final ids = [
      for (var i = 1; i <= 4; i++)
        await ledger.addEntry(draft(EntryKind.expense, i)),
    ];
    await ledger.deleteEntry(ids[0]);
    // The first one was deleted before, so it does not come back with them.
    final gone = await ledger.deleteEntries(ids.take(3));
    expect(gone.toSet(), {ids[1], ids[2]});
    expect((await entries()).single.row.id, ids[3]);
    await ledger.restoreEntries(gone);
    expect(await entries(), hasLength(3));
    expect(await ledger.entryIds(const EntryFilter()), ids.skip(1).toSet());
    expect(
      await ledger.entryIds(const EntryFilter(kind: EntryKind.income)),
      isEmpty,
    );
  });

  test('more entries than one question can hold are deleted', () async {
    await ledger.db.batch((b) {
      for (var i = 0; i < 12000; i++) {
        b.insert(
          ledger.db.entries,
          EntriesCompanion.insert(
            id: 'e$i',
            kind: EntryKind.expense,
            amount: 100,
            walletId: 'seed-cash',
            day: 20261213,
            happenedAt: noon,
            createdAt: noon,
            updatedAt: noon,
          ),
        );
      }
    });
    final all = await ledger.entryIds(const EntryFilter());
    final gone = await ledger.deleteEntries(all);
    expect(gone, hasLength(12000));
    expect((await balance('seed-cash')).isZero, isTrue);
    await ledger.restoreEntries(gone);
    expect(await balance('seed-cash'), const Money.baht(-12000));
  });

  group('a category that is no longer needed', () {
    late String own;
    late String food;
    Future<List<String>> everything() async => [
      for (final c in await ledger.watchCategories().first) c.id,
      for (final e
          in await ledger.watchEntries(const EntryFilter(), limit: -1).first)
        '${e.row.id} ${e.row.amount} ${e.category?.id}',
      for (final r in await ledger.watchRepeats().first)
        '${r.id} ${r.category?.id}',
      for (final b
          in await ledger.watchBudgets(Period.month.around(Day.of(noon))).first)
        '${b.category?.id} ${b.limit.satang} ${b.spent.satang}',
    ];

    setUp(() async {
      own = await ledger.addCategory(
        name: 'Own',
        kind: EntryKind.expense,
        icon: 'star',
      );
      food = (await ledger.watchCategories().first)
          .firstWhere((c) => c.seedKey == 'food')
          .id;
    });

    Future<void> fill() async {
      await ledger.addEntry(draft(EntryKind.expense, 30, category: own));
      await ledger.addEntry(draft(EntryKind.expense, 50, category: own));
      await ledger.addEntry(draft(EntryKind.expense, 70, category: food));
      await ledger.addRepeat(
        RepeatDraft(
          kind: EntryKind.expense,
          amount: const Money.baht(5),
          walletId: 'seed-cash',
          categoryId: own,
          rhythm: Rhythm.month,
          next: const Day(20261231),
        ),
      );
      await ledger.setBudget(own, const Money.baht(500));
      await ledger.setBudget(food, const Money.baht(900));
    }

    test('knows what is in it', () async {
      expect(await ledger.categoryUses(own), (entries: 0, budget: false));
      await fill();
      expect(await ledger.categoryUses(own), (entries: 3, budget: true));
    });

    for (final (name, into) in [('another one', true), ('none', false)]) {
      test('goes into $name, and comes back with everything', () async {
        await fill();
        final before = await everything();
        final total = await balance('seed-cash');
        final done = await ledger.mergeCategory(own, into ? food : null);

        expect(await ledger.categoryUses(own), (entries: 0, budget: false));
        expect(
          (await ledger.watchCategories().first).any((c) => c.id == own),
          isFalse,
        );
        expect(await balance('seed-cash'), total);
        final budgets = await ledger
            .watchBudgets(Period.month.around(Day.of(noon)))
            .first;
        expect(budgets.single.spent, Money.baht(into ? 150 : 70));
        expect(
          (await ledger.watchRepeats().first).single.category?.id,
          into ? food : null,
        );

        await ledger.unmergeCategory(done);
        expect(await everything(), before);
      });
    }

    test('comes back around what was changed meanwhile', () async {
      final a = await ledger.addEntry(
        draft(EntryKind.expense, 30, category: own),
      );
      final b = await ledger.addEntry(
        draft(EntryKind.expense, 40, category: own),
      );
      final done = await ledger.mergeCategory(own, null);
      // Neither of these can be in a category of spending.
      await ledger.changeEntry(
        a,
        draft(
          EntryKind.transfer,
          30,
          to: await ledger.addWallet(name: 'B', type: WalletType.bank),
        ),
      );
      await ledger.changeEntry(b, draft(EntryKind.income, 40));
      await ledger.unmergeCategory(done);
      expect((await entries()).map((e) => e.category), [null, null]);
      expect(
        (await ledger.watchCategories().first).any((c) => c.id == own),
        isTrue,
      );
    });

    test('only goes into another one of its kind', () async {
      final income = (await ledger.watchCategories().first)
          .firstWhere((c) => c.kind == EntryKind.income)
          .id;
      expect(ledger.mergeCategory(own, own), throwsStateError);
      expect(ledger.mergeCategory(own, income), throwsStateError);
      final done = await ledger.mergeCategory(own, null);
      expect(ledger.mergeCategory(own, food), throwsStateError);
      expect(ledger.mergeCategory(food, own), throwsStateError);
      await ledger.unmergeCategory(done);
      await ledger.unmergeCategory(done);
      expect((await everything()).where((c) => c == own), hasLength(1));
    });

    test('is not in a backup once it is gone', () async {
      await fill();
      await ledger.mergeCategory(own, null);
      final before = await everything();
      final other = AppDatabase(NativeDatabase.memory());
      addTearDown(other.close);
      await Backup.read((await Backup.write(ledger.db)).data).restoreTo(other);
      ledger = Ledger(other);
      expect(await everything(), before);
    });
  });

  group('a wallet that is no longer needed', () {
    late String bank;
    late String card;
    Future<Map<String, int>> balances() async => {
      for (final w in await ledger.watchWallets().first)
        w.row.name ?? 'Cash': w.balance.satang ~/ 100,
    };
    Future<List<String>> everything() async => [
      for (final w in await ledger.watchWallets().first)
        '${w.id} ${w.row.opening} ${w.balance.satang}',
      for (final e
          in await ledger.watchEntries(const EntryFilter(), limit: -1).first)
        '${e.row.id} ${e.row.amount} ${e.wallet.id} ${e.toWallet?.id}',
      for (final r in await ledger.watchRepeats().first)
        '${r.id} ${r.wallet.id} ${r.toWallet?.id}',
    ];

    setUp(() async {
      await ledger.changeWallet('seed-cash', opening: const Money.baht(1000));
      bank = await ledger.addWallet(
        name: 'Bank',
        type: WalletType.bank,
        opening: const Money.baht(500),
      );
      card = await ledger.addWallet(name: 'Card', type: WalletType.credit);
    });

    /// Entries of every kind, in every direction.
    Future<void> fill() async {
      for (final d in [
        draft(EntryKind.expense, 100, wallet: bank),
        draft(EntryKind.income, 900, wallet: bank),
        draft(EntryKind.transfer, 50, wallet: bank, to: 'seed-cash'),
        draft(EntryKind.transfer, 70, wallet: 'seed-cash', to: bank),
        draft(EntryKind.transfer, 30, wallet: bank, to: card),
        draft(EntryKind.transfer, 20, wallet: card, to: bank),
        draft(EntryKind.expense, 10),
      ]) {
        await ledger.addEntry(d);
      }
      await ledger.correctBalance(bank, const Money.baht(2000));
      for (final to in ['seed-cash', card]) {
        await ledger.addRepeat(
          RepeatDraft(
            kind: EntryKind.transfer,
            amount: const Money.baht(5),
            walletId: bank,
            toWalletId: to,
            rhythm: Rhythm.month,
            next: const Day(20261231),
          ),
        );
      }
    }

    test('is deleted when nothing is in it, and can come back', () async {
      expect(await ledger.deleteWallet(card), isTrue);
      expect((await balances()).keys, ['Cash', 'Bank']);
      await ledger.restoreWallet(card);
      expect((await balances())['Card'], 0);
    });

    test('is not deleted with the money it started with', () async {
      expect(await ledger.walletUses(bank), 0);
      expect(await ledger.deleteWallet(bank), isFalse);
      final done = await ledger.mergeWallet(bank, 'seed-cash');
      expect(await balances(), {'Cash': 1500, 'Card': 0});
      await ledger.unmergeWallet(done);
      expect(await balances(), {'Cash': 1000, 'Bank': 500, 'Card': 0});
    });

    test('comes back around what was changed meanwhile', () async {
      final transfer = await ledger.addEntry(
        draft(EntryKind.transfer, 20, wallet: card, to: bank),
      );
      final spent = await ledger.addEntry(
        draft(EntryKind.expense, 100, wallet: bank),
      );
      final done = await ledger.mergeWallet(bank, 'seed-cash');
      // One is no transfer any more, the other went to a third wallet.
      await ledger.changeEntry(
        transfer,
        draft(EntryKind.expense, 20, wallet: card),
      );
      await ledger.changeEntry(
        spent,
        draft(EntryKind.expense, 100, wallet: card),
      );
      await ledger.unmergeWallet(done);
      expect(await balances(), {'Cash': 1000, 'Bank': 500, 'Card': -120});
      // Once more does nothing.
      await ledger.unmergeWallet(done);
      expect(await balances(), {'Cash': 1000, 'Bank': 500, 'Card': -120});
    });

    test('only goes into one that is in use', () async {
      await ledger.deleteWallet(card);
      expect(ledger.mergeWallet(bank, card), throwsStateError);
      expect(ledger.mergeWallet(card, bank), throwsStateError);
      expect(ledger.mergeWallet(bank, bank), throwsStateError);
      await ledger.setWalletHidden('seed-cash', hidden: true);
      await expectLater(
        ledger.mergeWallet(bank, 'seed-cash'),
        throwsStateError,
      );
      expect(await ledger.setWalletHidden(bank, hidden: true), isFalse);
      expect(await balances(), {'Cash': 1000, 'Bank': 500});
    });

    test('says how many transfers go with it, recurring ones too', () async {
      await fill();
      expect(await ledger.transfersBetween(bank, 'seed-cash'), 3);
      expect(await ledger.transfersBetween(card, bank), 3);
    });

    test('is not deleted while something is in it', () async {
      await fill();
      final before = await everything();
      expect(await ledger.walletUses(bank), 9);
      expect(await ledger.deleteWallet(bank), isFalse);
      expect(await everything(), before);
    });

    test('is not deleted when it is the last one in use', () async {
      await ledger.mergeWallet(bank, 'seed-cash');
      await ledger.changeWallet(card, hidden: true);
      expect(await ledger.deleteWallet('seed-cash'), isFalse);
      expect(await ledger.deleteWallet(card), isTrue);
    });

    test('goes into another one without changing the total', () async {
      await fill();
      final before = await balances();
      final totals = await ledger.watchTotals(allDays).first;
      final undo = await everything();
      final done = await ledger.mergeWallet(bank, 'seed-cash');

      final after = await balances();
      expect(after.keys, ['Cash', 'Card']);
      expect(after['Cash'], before['Cash']! + before['Bank']!);
      expect(after['Card'], before['Card']);
      expect(await ledger.watchTotals(allDays).first, totals);
      expect(await ledger.walletUses(bank), 0);
      expect(
        (await ledger.watchRepeats().first).single.toWallet!.id,
        card,
        reason: 'the transfer between the two is gone',
      );

      await ledger.unmergeWallet(done);
      expect(await everything(), undo);
    });

    test('is not in a backup once it is gone', () async {
      await fill();
      await ledger.mergeWallet(bank, 'seed-cash');
      final before = await everything();
      final other = AppDatabase(NativeDatabase.memory());
      addTearDown(other.close);
      await Backup.read((await Backup.write(ledger.db)).data).restoreTo(other);
      ledger = Ledger(other);
      expect(await everything(), before);
    });
  });

  group('the list', () {
    Future<List<String>> names() async => [
      for (final i in await ledger.watchItems().first)
        '${i.name}${i.price == null ? '' : ' ${i.price}'}'
            '${i.tickedAt == null ? '' : ' x'}',
    ];

    test('what is bought becomes one entry and leaves the list', () async {
      final milk = await ledger.addItem(' Milk ', price: const Money(4750));
      final eggs = await ledger.addItem('Eggs');
      await ledger.addItem('Call the bank');
      await ledger.changeItem(eggs, 'Ten eggs', price: const Money.baht(65));
      await ledger.tickItem(milk, ticked: true);
      await ledger.tickItem(eggs, ticked: true);
      expect(await names(), [
        'Call the bank',
        'Ten eggs 6500 x',
        'Milk 4750 x',
      ]);

      final id = await ledger.buyItems([
        milk,
        eggs,
      ], draft(EntryKind.expense, 112));
      expect(await names(), ['Call the bank']);
      expect(
        (await ledger.watchWallets().first).single.balance,
        const Money.baht(-112),
      );
      await ledger.unbuyItems([milk, eggs], id);
      expect(await names(), hasLength(3));
      expect((await ledger.watchWallets().first).single.balance, Money.zero);
      await ledger.tickItem(milk, ticked: false);
      expect(await names(), contains('Milk 4750'));
    });

    test('nothing leaves it when the entry cannot be saved', () async {
      final milk = await ledger.addItem('Milk');
      await expectLater(
        ledger.buyItems([milk], draft(EntryKind.expense, 0)),
        throwsA(anything),
      );
      expect(await names(), ['Milk']);
    });

    test('a price can be taken away again', () async {
      final milk = await ledger.addItem('Milk', price: const Money.baht(50));
      await ledger.changeItem(milk, 'Milk');
      expect(await names(), ['Milk']);
    });
  });

  test('watching picks up new entries', () async {
    final counts = ledger
        .watchEntries(const EntryFilter(), limit: 10)
        .map((e) => e.length);
    final seen = expectLater(counts, emitsInOrder([0, 1]));
    await pumpEventQueue();
    await ledger.addEntry(draft(EntryKind.expense, 1));
    await seen;
  });

  test('preferences can be set, replaced and forgotten', () async {
    await ledger.setPreference('language', 'th');
    await ledger.setPreference('language', 'en');
    expect(await ledger.preferences(), {'language': 'en'});
    await ledger.setPreference('language', null);
    expect(await ledger.preferences(), isEmpty);
  });

  test('correcting an entry keeps the day it was made on', () async {
    final id = await ledger.addEntry(draft(EntryKind.expense, 5));
    // As if read in another time zone, where it was still the day before.
    await ledger.changeEntry(
      id,
      EntryDraft(
        kind: EntryKind.expense,
        amount: const Money.baht(6),
        walletId: 'seed-cash',
        happenedAt: DateTime(2026, 12, 12, 23),
        day: const Day(20261213),
      ),
    );
    expect((await entries()).single.row.day, 20261213);
  });

  test('sums over a period leave out transfers and deleted entries', () async {
    final bank = await ledger.addWallet(name: 'K', type: WalletType.bank);
    await ledger.addEntry(draft(EntryKind.income, 500));
    await ledger.addEntry(draft(EntryKind.expense, 65));
    await ledger.addEntry(draft(EntryKind.transfer, 10, to: bank));
    await ledger.deleteEntry(
      await ledger.addEntry(draft(EntryKind.expense, 9)),
    );
    expect(await ledger.watchTotals(allDays).first, (
      income: const Money.baht(500),
      expense: const Money.baht(65),
    ));
    expect(
      await ledger.watchTotals(Period.day.around(const Day(20250101))).first,
      (income: Money.zero, expense: Money.zero),
    );
  });

  test('the newest entries are read without sorting them all', () async {
    final plan = await db
        .customSelect(
          'EXPLAIN QUERY PLAN SELECT * FROM entries WHERE deleted_at IS NULL '
          'AND day BETWEEN 0 AND 99991231 '
          'ORDER BY day DESC, happened_at DESC, id DESC LIMIT 6',
        )
        .get();
    final steps = plan.map((r) => r.read<String>('detail')).join(', ');
    expect(steps, contains('entries_by_day'));
    expect(steps, isNot(contains('TEMP B-TREE')));
  });
}
