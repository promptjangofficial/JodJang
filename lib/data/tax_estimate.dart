import 'package:flutter/foundation.dart';

import '../money/money.dart';
import 'tax.dart';
import 'tax_kind.dart';
import 'tax_profile.dart';

/// Allowances for people, which no entry says anything about.
enum TaxPerson { self, spouse, spouseLife, children, parents, disabled }

/// What is taken off for expenses, for one kind of income or for salary and
/// freelance work together.
typedef TaxExpenseLine = ({
  List<TaxKind> kinds,
  TaxExpense? expense,
  Money amount,
});

/// Exactly one of [person] and [kind] is set.
typedef TaxAllowanceLine = ({TaxPerson? person, TaxKind? kind, Money amount});

/// One step of the tax: what of the net income falls into it.
typedef TaxStep = ({
  Money from,
  Money? to,
  int percent,
  Money amount,
  Money tax,
});

/// The income tax of a year, worked out in the order of the ภ.ง.ด.90 form.
/// See `docs/thai-tax-rules.md`.
@immutable
class TaxEstimate {
  const TaxEstimate._({
    required this.incomes,
    required this.leftOut,
    required this.funds,
    required this.senior,
    required this.expenses,
    required this.afterExpenses,
    required this.allowances,
    required this.afterAllowances,
    required this.donationDouble,
    required this.donation,
    required this.net,
    required this.steps,
    required this.byNet,
    required this.otherIncome,
    required this.byIncome,
    required this.withheld,
    required this.halfYear,
    required this.mustFile,
  });

  factory TaxEstimate.of(TaxYear year, TaxProfile profile) {
    final usual = TaxEstimate._worked(year, profile, salaryLast: false);
    if (!profile.senior) return usual;
    // What is free may come off any income. Off the salary last it can save
    // the 0.5%, which only counts the others.
    final other = TaxEstimate._worked(year, profile, salaryLast: true);
    return other.tax.satang < usual.tax.satang ? other : usual;
  }

  factory TaxEstimate._worked(
    TaxYear year,
    TaxProfile profile, {
    required bool salaryLast,
  }) {
    int total(TaxKind kind) => year.line(kind)?.total.satang ?? 0;
    int counts(TaxKind kind) => year.line(kind)?.counts?.satang ?? 0;

    final isIn = profile.includes;
    final incomes = {
      for (final l in year.incomes)
        if (isIn(l.kind)) l.kind: l.total.satang,
    };
    final left = {...incomes};

    // These savings come off the salary before its expenses. Of the provident
    // fund only what is above 10,000; the rest is an allowance.
    final provident = counts(TaxKind.providentFund);
    final funds = _least(
      counts(TaxKind.stateFund) + _most(provident - TaxYear.providentFirst, 0),
      left[TaxKind.salary] ?? 0,
    );
    if (funds > 0) left[TaxKind.salary] = left[TaxKind.salary]! - funds;

    final senior = profile.senior
        ? _takeSenior(left, profile, salaryLast: salaryLast)
        : 0;

    final expenses = <TaxExpenseLine>[];
    var afterExpenses = 0;
    final pay = (left[TaxKind.salary] ?? 0) + (left[TaxKind.work] ?? 0);
    if (pay > 0) {
      final amount = _half(pay);
      afterExpenses += pay - amount;
      expenses.add((
        kinds: [
          for (final k in const [TaxKind.salary, TaxKind.work])
            if ((left[k] ?? 0) > 0) k,
        ],
        expense: null,
        amount: Money(amount),
      ));
    }
    for (final MapEntry(key: kind, value: income) in left.entries) {
      if (kind == TaxKind.salary || kind == TaxKind.work) continue;
      final expense = profile.expenseOf(kind);
      final amount = expense == null ? 0 : _expense(kind, income, expense);
      afterExpenses += income - amount;
      if (amount > 0) {
        expenses.add((kinds: [kind], expense: expense, amount: Money(amount)));
      }
    }

    final allowances = <TaxAllowanceLine>[
      for (final (person, baht) in [
        (TaxPerson.self, 60000),
        (TaxPerson.spouse, profile.spouse ? 60000 : 0),
        (
          TaxPerson.children,
          30000 * (profile.children + profile.laterChildren),
        ),
        (TaxPerson.parents, 30000 * profile.parentsCounted),
        (TaxPerson.disabled, 60000 * profile.disabled),
      ])
        if (baht > 0) (person: person, kind: null, amount: Money.baht(baht)),
      if (profile.spouse && !profile.spouseLife.isZero)
        (
          person: TaxPerson.spouseLife,
          kind: null,
          amount: Money(_least(profile.spouseLife.satang, 10000 * 100)),
        ),
      for (final l in year.deductions)
        if (switch (l.kind) {
              TaxKind.stateFund ||
              TaxKind.donation ||
              TaxKind.donationDouble => 0,
              TaxKind.providentFund => _least(
                provident,
                TaxYear.providentFirst,
              ),
              _ => l.counts?.satang ?? 0,
            }
            case final amount when amount > 0)
          (person: null, kind: l.kind, amount: Money(amount)),
    ];
    final allowed = allowances.fold(0, (sum, a) => sum + a.amount.satang);
    final afterAllowances = _most(afterExpenses - allowed, 0);

    final doubled = _least(
      total(TaxKind.donationDouble) * 2,
      afterAllowances ~/ 10,
    );
    final donated = _least(
      total(TaxKind.donation),
      (afterAllowances - doubled) ~/ 10,
    );
    final net = afterAllowances - doubled - donated;

    final steps = <TaxStep>[];
    var byNet = 0;
    var from = 0;
    for (final (upTo, percent) in _steps) {
      final to = upTo == null ? null : upTo * 100;
      final amount = _least(net, to ?? net) - from;
      if (amount <= 0) break;
      final tax = amount * percent ~/ 100;
      byNet += tax;
      steps.add((
        from: Money(from),
        to: to == null ? null : Money(to),
        percent: percent,
        amount: Money(amount),
        tax: Money(tax),
      ));
      if (to == null) break;
      from = to;
    }

    var other = 0;
    for (final MapEntry(:key, :value) in left.entries) {
      if (key != TaxKind.salary) other += value;
    }
    final byIncome = other >= 120000 * 100 ? other ~/ 200 : 0;

    // Tax taken off income that is left out stays where it is.
    var withheld = 0;
    for (final e in year.withheldEntries) {
      if (isIn(taxKindOf(e)!)) withheld += e.row.withheld!;
    }
    for (final i in year.withheldItems) {
      if (i.takenFrom == null || isIn(i.takenFrom!)) withheld += i.amount;
    }

    final earned = incomes.values.fold(0, (sum, v) => sum + v);
    final onlySalary = incomes.keys.every((k) => k == TaxKind.salary);
    final free = switch ((onlySalary, profile.spouse)) {
      (true, false) => 120000,
      (true, true) => 220000,
      (false, false) => 60000,
      (false, true) => 120000,
    };
    return TaxEstimate._(
      incomes: [
        for (final MapEntry(:key, :value) in incomes.entries)
          (kind: key, amount: Money(value)),
      ],
      leftOut: [
        for (final l in year.incomes)
          if (!isIn(l.kind)) l.kind,
      ],
      funds: Money(funds),
      senior: Money(senior),
      expenses: expenses,
      afterExpenses: Money(afterExpenses),
      allowances: allowances,
      afterAllowances: Money(afterAllowances),
      donationDouble: Money(doubled),
      donation: Money(donated),
      net: Money(net),
      steps: steps,
      byNet: Money(byNet),
      otherIncome: Money(other),
      byIncome: Money(byIncome),
      withheld: Money(withheld),
      halfYear: profile.halfYear,
      mustFile: earned > free * 100,
    );
  }

  /// What goes into the return, before anything is taken off.
  final List<({TaxKind kind, Money amount})> incomes;

  /// Income that was taxed for good when it arrived.
  final List<TaxKind> leftOut;

  /// Provident and state funds that come off the salary first.
  final Money funds;

  /// What is free from 65 years of age, or with a disability card.
  final Money senior;

  final List<TaxExpenseLine> expenses;
  final Money afterExpenses;
  final List<TaxAllowanceLine> allowances;
  final Money afterAllowances;

  /// What counts of the donations, the first kind twice.
  final Money donationDouble;
  final Money donation;

  final Money net;

  /// The steps the net income reaches.
  final List<TaxStep> steps;
  final Money byNet;

  /// Everything but the salary, and 0.5% of it. Zero below 120,000.
  final Money otherIncome;
  final Money byIncome;

  /// The other way only counts when it comes to more than this.
  static const byIncomeFree = Money.baht(5000);

  bool get usesByIncome =>
      byIncome.satang > byIncomeFree.satang && byIncome.satang > byNet.satang;

  Money get tax => usesByIncome ? byIncome : byNet;

  final Money withheld;
  final Money halfYear;

  /// What is still to pay. Below zero, so much comes back.
  Money get due => tax - withheld - halfYear;

  /// Whether a return has to be handed in, with tax to pay or not.
  final bool mustFile;

  /// Baht up to where each step goes, and its per cent.
  static const List<(int?, int)> _steps = [
    (150000, 0),
    (300000, 5),
    (500000, 10),
    (750000, 15),
    (1000000, 20),
    (2000000, 25),
    (5000000, 30),
    (null, 35),
  ];

  static int _least(int a, int b) => a < b ? a : b;
  static int _most(int a, int b) => a > b ? a : b;

  /// Half of it, at most 100,000.
  static int _half(int income) => _least(income ~/ 2, 100000 * 100);

  static int _expense(TaxKind kind, int income, TaxExpense expense) {
    if (expense.actual case final actual?) {
      return _least(actual.satang, income);
    }
    final percent = expense.percent!;
    if (kind == TaxKind.rights) return _half(income);
    if (kind == TaxKind.business && percent == TaxExpense.performer) {
      final first = _least(income, _performerFirst);
      return _least(
        first * 60 ~/ 100 + (income - first) * 40 ~/ 100,
        600000 * 100,
      );
    }
    return income * percent ~/ 100;
  }

  static const _performerFirst = 300000 * 100;

  /// Takes the free 190,000 off [left] and gives back how much that was. It
  /// may come off any income, so it goes where the least expenses are lost.
  static int _takeSenior(
    Map<TaxKind, int> left,
    TaxProfile profile, {
    required bool salaryLast,
  }) {
    // Parts of the income, with how many per cent of each are left after
    // expenses. The upper parts come first.
    final parts = <({TaxKind kind, int amount, int kept})>[];
    void part(TaxKind kind, int amount, int kept) {
      if (amount > 0) parts.add((kind: kind, amount: amount, kept: kept));
    }

    for (final MapEntry(key: kind, value: income) in left.entries) {
      if (kind == TaxKind.salary || kind == TaxKind.work) continue;
      final expense = profile.expenseOf(kind);
      if (expense == null) {
        part(kind, income, 100);
      } else if (expense.actual case final actual?) {
        part(kind, income - actual.satang, 100);
        part(kind, _least(income, actual.satang), 0);
      } else if (kind == TaxKind.rights) {
        part(kind, income - 200000 * 100, 100);
        part(kind, _least(income, 200000 * 100), 50);
      } else if (expense.percent == TaxExpense.performer) {
        // At 1,350,000 the expenses reach their limit.
        const full = 1350000 * 100;
        part(kind, income - full, 100);
        part(kind, _least(income, full) - _performerFirst, 60);
        part(kind, _least(income, _performerFirst), 40);
      } else {
        part(kind, income, 100 - expense.percent!);
      }
    }
    // Salary and freelance work share one limit. The work goes first: only
    // that counts for the 0.5%.
    const full = 200000 * 100;
    final salary = left[TaxKind.salary] ?? 0;
    final work = left[TaxKind.work] ?? 0;
    final above = _most(salary + work - full, 0);
    final workAbove = _least(work, above);
    part(TaxKind.work, workAbove, 100);
    part(TaxKind.work, work - workAbove, 50);
    final others = parts.length;
    part(TaxKind.salary, above - workAbove, 100);
    part(TaxKind.salary, salary - above + workAbove, 50);

    var free = TaxProfile.seniorFree.satang;
    var taken = 0;
    void take(Iterable<({TaxKind kind, int amount, int kept})> from) {
      for (final p in [...from]..sort((a, b) => b.kept.compareTo(a.kept))) {
        final now = _least(p.amount, free);
        free -= now;
        taken += now;
        left[p.kind] = left[p.kind]! - now;
      }
    }

    if (salaryLast) {
      take(parts.take(others));
      take(parts.skip(others));
    } else {
      take(parts);
    }
    return taken;
  }
}
