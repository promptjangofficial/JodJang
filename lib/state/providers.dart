import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../art/parrot_stage.dart';
import '../data/card_bill.dart';
import '../data/database.dart';
import '../data/day.dart';
import '../data/entry_filter.dart';
import '../data/goal.dart';
import '../data/ledger.dart';
import '../data/tax.dart';
import '../data/tax_estimate.dart';
import '../data/tax_profile.dart';
import '../data/worth.dart';
import '../money/entry_kind.dart';
import '../money/money.dart';

/// Opened in main before the first frame and handed in from there.
final ledgerProvider = Provider<Ledger>((_) => throw UnimplementedError());

/// The current day. Moves on at midnight and when the app comes back.
final todayProvider = NotifierProvider<TodayNotifier, Day>(TodayNotifier.new);

class TodayNotifier extends Notifier<Day> {
  Timer? _midnight;

  @override
  Day build() {
    final life = AppLifecycleListener(onResume: _refresh);
    ref.onDispose(() {
      _midnight?.cancel();
      life.dispose();
    });
    return _readAndPlan();
  }

  void _refresh() => state = _readAndPlan();

  Day _readAndPlan() {
    final now = DateTime.now();
    final today = Day.of(now);
    _midnight?.cancel();
    _midnight = Timer(
      today.plusDays(1).date.difference(now) + const Duration(seconds: 1),
      _refresh,
    );
    return today;
  }
}

/// Every wallet, hidden ones included.
final allWalletsProvider = StreamProvider<List<Wallet>>(
  (ref) => ref.watch(ledgerProvider).watchWallets(),
);

/// The wallets in use, in the user's order.
final walletsProvider = Provider<List<Wallet>>(
  (ref) => [
    for (final w in ref.watch(allWalletsProvider).value ?? const <Wallet>[])
      if (!w.row.hidden) w,
  ],
);

/// Wallets as bands in the stone: the largest lies at the bottom. Every mark
/// of a wallet uses its place in this list, so band and mark always match.
final bandsProvider = Provider<List<Wallet>>(
  (ref) =>
      [...ref.watch(walletsProvider)]
        ..sort((a, b) => b.balance.satang.compareTo(a.balance.satang)),
);

/// The last bill of every credit card, hidden ones included.
final cardBillsProvider = StreamProvider<List<CardBill>>(
  (ref) => ref.watch(ledgerProvider).watchCardBills(ref.watch(todayProvider)),
);

final totalProvider = Provider<Money>(
  (ref) =>
      ref.watch(walletsProvider).fold(Money.zero, (sum, w) => sum + w.balance),
);

final allCategoriesProvider = StreamProvider<List<CategoryRow>>(
  (ref) => ref.watch(ledgerProvider).watchCategories(),
);

final categoriesProvider = Provider.family<List<CategoryRow>, EntryKind>(
  (ref, kind) => [
    for (final c
        in ref.watch(allCategoriesProvider).value ?? const <CategoryRow>[])
      if (c.kind == kind && !c.hidden) c,
  ],
);

final entriesProvider = StreamProvider.autoDispose
    .family<List<Entry>, ({EntryFilter filter, int limit})>(
      (ref, q) =>
          ref.watch(ledgerProvider).watchEntries(q.filter, limit: q.limit),
    );

final daysProvider = StreamProvider.autoDispose
    .family<Map<Day, Totals>, EntryFilter>(
      (ref, filter) => ref.watch(ledgerProvider).watchDays(filter),
    );

final sumProvider = StreamProvider.autoDispose.family<Sum, EntryFilter>(
  (ref, filter) => ref.watch(ledgerProvider).watchSum(filter),
);

/// Income and expense added up over a whole period.
final totalsProvider = StreamProvider.autoDispose.family<Totals, DayRange>(
  (ref, range) => ref.watch(ledgerProvider).watchTotals(range),
);

/// What came into a wallet and left it this month.
final flowProvider = StreamProvider.autoDispose
    .family<({Money came, Money went}), String>(
      (ref, id) => ref
          .watch(ledgerProvider)
          .watchFlow(id, Period.month.around(ref.watch(todayProvider))),
    );

/// All budgets and how much of them is used this month.
final budgetsProvider = StreamProvider<List<Budget>>(
  (ref) => ref
      .watch(ledgerProvider)
      .watchBudgets(Period.month.around(ref.watch(todayProvider))),
);

/// Everything that comes back, what is due first on top.
final repeatsProvider = StreamProvider<List<Repeat>>(
  (ref) => ref.watch(ledgerProvider).watchRepeats(),
);

/// What waits to be confirmed: it is due, or its reminder has come.
final dueProvider = Provider<List<Repeat>>((ref) {
  final today = ref.watch(todayProvider);
  return [
    for (final r in ref.watch(repeatsProvider).value ?? const <Repeat>[])
      if (r.shownFrom.number <= today.number) r,
  ];
});

/// Everyone money was lent to or borrowed from, those with something owed
/// first.
final peopleProvider = StreamProvider<List<Person>>(
  (ref) => ref.watch(ledgerProvider).watchPeople(),
);

/// Everything bought in instalments and every loan, what is still being
/// paid first.
final plansProvider = StreamProvider<List<Plan>>(
  (ref) => ref.watch(ledgerProvider).watchPlans(),
);

/// Plans whose next piece waits to be confirmed, what is due first on top.
final duePlansProvider = Provider<List<Plan>>((ref) {
  final today = ref.watch(todayProvider);
  return [
    for (final p in ref.watch(plansProvider).value ?? const <Plan>[])
      if (p.shownFrom case final from? when from.number <= today.number) p,
  ]..sort((a, b) => a.nextDay!.number.compareTo(b.nextDay!.number));
});

/// What instalment plans hold of each card's limit: the price still owed.
final heldProvider = Provider<Map<String, Money>>((ref) {
  final held = <String, Money>{};
  for (final p in ref.watch(plansProvider).value ?? const <Plan>[]) {
    // A loan is not bought on the card, so the bank holds nothing for it.
    if (p.left.isZero || p.isLoan) continue;
    held[p.row.walletId] = (held[p.row.walletId] ?? Money.zero) + p.left;
  }
  return held;
});

/// Everything the user owns that is in no wallet, the most valuable first.
final assetsProvider = StreamProvider<List<Asset>>(
  (ref) => ref.watch(ledgerProvider).watchAssets(),
);

/// Everything there is, less everything owed. Null until all of it is read,
/// or it would show a wrong amount first.
final worthProvider = Provider<Worth?>((ref) {
  final wallets = ref.watch(allWalletsProvider).value;
  final plans = ref.watch(plansProvider).value;
  final people = ref.watch(peopleProvider).value;
  final assets = ref.watch(assetsProvider).value;
  if (wallets == null || plans == null || people == null || assets == null) {
    return null;
  }
  return Worth.of(
    wallets: wallets,
    plans: plans,
    people: people,
    assets: assets,
  );
});

final _goalRowsProvider = StreamProvider<List<GoalRow>>(
  (ref) => ref.watch(ledgerProvider).watchGoals(),
);

/// Everything to save for, with how far it is, those still open first. Null
/// until it is read.
final goalsProvider = Provider<List<Goal>?>((ref) {
  final rows = ref.watch(_goalRowsProvider).value;
  final wallets = ref.watch(allWalletsProvider).value;
  return rows == null || wallets == null ? null : goalsOf(rows, wallets);
});

/// What of the money in all wallets in use is for no goal.
final notSetAsideProvider = Provider<Money>(
  (ref) => notSetAside(
    ref.watch(totalProvider),
    ref.watch(goalsProvider) ?? const <Goal>[],
  ),
);

final _taxEntriesProvider = StreamProvider.autoDispose.family<List<Entry>, int>(
  (ref, year) => ref
      .watch(ledgerProvider)
      .watchEntries(
        EntryFilter(
          range: (from: Day(year * 10000 + 101), to: Day(year * 10000 + 1231)),
        ),
        limit: -1,
        taxed: true,
      ),
);

final _taxItemsProvider = StreamProvider.autoDispose
    .family<List<TaxItemRow>, int>(
      (ref, year) => ref.watch(ledgerProvider).watchTaxItems(year),
    );

/// Everything that matters for the tax of a calendar year. Null until it is
/// read.
final taxProvider = Provider.autoDispose.family<TaxYear?, int>((ref, year) {
  final entries = ref.watch(_taxEntriesProvider(year)).value;
  final items = ref.watch(_taxItemsProvider(year)).value;
  final profile = ref.watch(taxProfileProvider(year));
  return entries == null || items == null || profile.isLoading
      ? null
      : TaxYear.of(
          year,
          entries,
          items,
          profile: profile.value ?? const TaxProfile(),
        );
});

/// What the user said about themselves for the tax of a calendar year. Null
/// while they said nothing.
final taxProfileProvider = StreamProvider.autoDispose.family<TaxProfile?, int>(
  (ref, year) => ref.watch(ledgerProvider).watchTaxProfile(year),
);

/// The tax of a calendar year. Null without any income that counts.
final taxEstimateProvider = Provider.autoDispose.family<TaxEstimate?, int>((
  ref,
  year,
) {
  final tax = ref.watch(taxProvider(year));
  if (tax == null || tax.incomes.isEmpty) return null;
  final profile = ref.watch(taxProfileProvider(year)).value;
  final estimate = TaxEstimate.of(tax, profile ?? const TaxProfile());
  return estimate.incomes.isEmpty ? null : estimate;
});

/// Everything on the list, ticked or not, the newest first.
final itemsProvider = StreamProvider<List<ItemRow>>(
  (ref) => ref.watch(ledgerProvider).watchItems(),
);

const Totals noTotals = (income: Money.zero, expense: Money.zero);

final categoryTotalsProvider = StreamProvider.autoDispose
    .family<List<CategoryTotal>, ({EntryKind kind, DayRange range})>(
      (ref, q) =>
          ref.watch(ledgerProvider).watchCategoryTotals(q.kind, q.range),
    );

/// Income and expense of every month that has either.
final monthsProvider = StreamProvider.autoDispose<Map<Month, Totals>>(
  (ref) => ref.watch(ledgerProvider).watchMonths(),
);

/// The largest expenses of a stretch of time.
final largestProvider = StreamProvider.autoDispose
    .family<List<Entry>, DayRange>(
      (ref, range) => ref
          .watch(ledgerProvider)
          .watchEntries(
            EntryFilter(kind: EntryKind.expense, range: range),
            limit: 5,
            largest: true,
          ),
    );

/// The one parrot of the app.
final parrotStageProvider = Provider((_) => ParrotStage());
