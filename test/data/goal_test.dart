import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/data/database.dart';
import 'package:jodjang/data/day.dart';
import 'package:jodjang/data/entry_filter.dart';
import 'package:jodjang/data/goal.dart';
import 'package:jodjang/data/goal_kind.dart';
import 'package:jodjang/data/ledger.dart';
import 'package:jodjang/data/wallet_type.dart';
import 'package:jodjang/money/entry_kind.dart';
import 'package:jodjang/money/money.dart';

void main() {
  late Ledger ledger;
  final now = DateTime(2026, 12, 19, 12);
  const today = Day(20261219);

  setUp(() {
    ledger = Ledger(AppDatabase(NativeDatabase.memory()), clock: () => now);
  });
  tearDown(() => ledger.db.close());

  Future<List<Goal>> goals() async => goalsOf(
    await ledger.watchGoals().first,
    await ledger.watchWallets().first,
  );
  Future<Goal> only() async => (await goals()).single;

  GoalDraft draft({
    GoalKind kind = GoalKind.saving,
    String name = 'Trip',
    int target = 1000,
    int saved = 0,
    String? walletId,
    Day? due,
  }) => GoalDraft(
    kind: kind,
    name: name,
    icon: 'flight',
    target: Money.baht(target),
    saved: Money.baht(saved),
    walletId: walletId,
    due: due,
  );

  Future<String> savings(int baht) => ledger.addWallet(
    name: 'Savings',
    type: WalletType.savings,
    opening: Money.baht(baht),
  );

  test('setting money aside moves none', () async {
    await ledger.changeWallet('seed-cash', opening: const Money.baht(500));
    final id = await ledger.addGoal(draft(saved: 100));
    expect(
      await ledger.setAside(id, const Money.baht(150)),
      const Money.baht(150),
    );
    expect((await only()).saved, const Money.baht(250));
    expect((await only()).left, const Money.baht(750));
    expect((await only()).share, 0.25);
    expect(
      (await ledger.watchWallets().first).single.balance,
      const Money.baht(500),
    );
    expect(
      await ledger.watchEntries(const EntryFilter(), limit: 9).first,
      isEmpty,
    );
    expect(
      notSetAside(const Money.baht(500), await goals()),
      const Money.baht(250),
    );
  });

  test('no more can be taken out than there is, and undo knows it', () async {
    final id = await ledger.addGoal(draft(saved: 100));
    final taken = await ledger.setAside(id, const Money.baht(-300));
    expect(taken, const Money.baht(-100));
    expect((await only()).saved, Money.zero);
    await ledger.setAside(id, -taken);
    expect((await only()).saved, const Money.baht(100));
  });

  test('a goal follows its wallet', () async {
    final wallet = await savings(400);
    // What was typed by hand does not count beside a wallet.
    await ledger.addGoal(draft(saved: 50, walletId: wallet));
    expect((await only()).saved, const Money.baht(400));
    await ledger.addEntry(
      EntryDraft(
        kind: EntryKind.expense,
        amount: const Money.baht(500),
        walletId: wallet,
        happenedAt: now,
      ),
    );
    expect((await only()).saved, Money.zero);
  });

  test('one wallet counts for one open goal only', () async {
    final wallet = await savings(400);
    final first = await ledger.addGoal(draft(name: 'A', walletId: wallet));
    await ledger.addGoal(draft(name: 'B', walletId: wallet));
    Future<Map<String, int>> saved() async => {
      for (final g in await goals()) g.row.name: g.saved.satang,
    };
    expect(await saved(), {'A': 40000, 'B': 0});
    await ledger.finishGoal(first);
    expect(await saved(), {'B': 40000, 'A': 0});
  });

  test('a hidden wallet takes nothing from what is in use', () async {
    final wallet = await savings(400);
    await ledger.addGoal(draft(walletId: wallet));
    expect(
      notSetAside(const Money.baht(900), await goals()),
      const Money.baht(500),
    );
    await ledger.setWalletHidden(wallet, hidden: true);
    expect((await only()).saved, const Money.baht(400));
    expect(
      notSetAside(const Money.baht(500), await goals()),
      const Money.baht(500),
    );
  });

  test(
    'progress outlives the wallet, and follows it when it returns',
    () async {
      final wallet = await savings(400);
      await ledger.addGoal(draft(walletId: wallet));
      final merged = await ledger.mergeWallet(wallet, 'seed-cash');
      expect((await only()).wallet, isNull);
      expect((await only()).saved, const Money.baht(400));
      await ledger.unmergeWallet(merged);
      expect((await only()).wallet?.id, wallet);
      expect((await only()).saved, const Money.baht(400));

      // Once it is empty, nothing old comes back either.
      await ledger.changeWallet(wallet, opening: Money.zero);
      expect(await ledger.deleteWallet(wallet), isTrue);
      expect((await only()).saved, Money.zero);
    },
  );

  test('only the goal a wallet counts for keeps what was in it', () async {
    final wallet = await savings(400);
    final old = await ledger.addGoal(draft(name: 'Old', walletId: wallet));
    await ledger.finishGoal(old);
    await ledger.addGoal(draft(name: 'Now', walletId: wallet));
    final other = await ledger.addGoal(draft(name: 'Other', walletId: wallet));
    await ledger.setAside(other, const Money.baht(30));
    final merged = await ledger.mergeWallet(wallet, 'seed-cash');
    await ledger.reopenGoal(old);
    Future<Map<String, int>> saved() async => {
      for (final g in await goals()) g.row.name: g.saved.satang,
    };
    expect(await saved(), {'Old': 0, 'Now': 40000, 'Other': 3000});
    await ledger.finishGoal(old);
    await ledger.unmergeWallet(merged);
    expect(await saved(), {'Now': 40000, 'Other': 3000, 'Old': 0});
    // Nothing of it is left beside the wallet.
    expect(
      [for (final g in await ledger.watchGoals().first) g.saved],
      [0, 0, 3000],
    );
  });

  test('per cent are whole, and 100 only when it is all there', () async {
    for (final (saved, percent) in [(290, 29), (580, 58), (999, 99)]) {
      final id = await ledger.addGoal(draft(saved: saved));
      final goal = (await goals()).firstWhere((g) => g.id == id);
      expect(goal.percent, percent);
    }
  });

  test('what each month takes is in whole baht and never too little', () async {
    Future<Money?> monthly(Day due, {int target = 1000, int saved = 0}) async {
      final id = await ledger.addGoal(
        draft(target: target, saved: saved, due: due),
      );
      final goal = (await goals()).firstWhere((g) => g.id == id);
      return goal.monthly(today);
    }

    expect(await monthly(const Day(20270301)), const Money.baht(334));
    expect(await monthly(const Day(20261231)), const Money.baht(1000));
    expect(await monthly(const Day(20270101)), const Money.baht(1000));
    expect(await monthly(const Day(20261218)), isNull);
    expect(await monthly(const Day(20270301), saved: 1000), isNull);
  });

  test('a wish that is bought is one expense, and can be taken back', () async {
    final id = await ledger.addGoal(draft(kind: GoalKind.wish, saved: 300));
    final entry = await ledger.buyGoal(
      id,
      EntryDraft(
        kind: EntryKind.expense,
        amount: const Money.baht(950),
        walletId: 'seed-cash',
        happenedAt: now,
      ),
    );
    expect((await only()).done, isTrue);
    expect((await only()).row.doneDay, 20261219);
    expect(notSetAside(Money.zero, await goals()), Money.zero);
    expect(
      (await ledger.watchWallets().first).single.balance,
      const Money.baht(-950),
    );
    await ledger.unbuyGoal(id, entry);
    expect((await only()).done, isFalse);
    expect((await only()).saved, const Money.baht(300));
    expect((await ledger.watchWallets().first).single.balance, Money.zero);
  });

  test('what is due first is on top, and what is done last', () async {
    final done = await ledger.addGoal(
      draft(name: 'Done', due: const Day(20270101)),
    );
    await ledger.finishGoal(done);
    await ledger.addGoal(draft(name: 'Any time'));
    await ledger.addGoal(draft(name: 'Later', due: const Day(20280101)));
    await ledger.addGoal(draft(name: 'Soon', due: const Day(20270201)));
    final gone = await ledger.addGoal(draft(name: 'Gone'));
    await ledger.deleteGoal(gone);
    expect(
      [for (final g in await goals()) g.row.name],
      ['Soon', 'Later', 'Any time', 'Done'],
    );
    await ledger.restoreGoal(gone);
    expect(await goals(), hasLength(5));
  });
}
