import 'package:flutter/foundation.dart';

import '../money/entry_kind.dart';
import '../money/money.dart';
import 'database.dart';
import 'ledger.dart';
import 'tax_kind.dart';
import 'tax_profile.dart';

/// The year whose rules were looked up last, see `docs/thai-tax-rules.md`.
const taxRulesYear = 2026;

/// The most that counts of one kind of deduction in a year.
@immutable
class TaxLimit {
  const TaxLimit(this.most, {this.ofIncome, this.ofWages});

  /// Null when all of it counts.
  final Money? most;

  /// And at most this many per cent of the income, or of the wages.
  final int? ofIncome;
  final int? ofWages;
}

/// Several kinds that together have one limit.
enum TaxGroup {
  insurance(Money.baht(100000), [
    TaxKind.lifeInsurance,
    TaxKind.healthInsurance,
  ]),
  retirement(Money.baht(500000), [
    TaxKind.providentFund,
    TaxKind.stateFund,
    TaxKind.savingsFund,
    TaxKind.pensionInsurance,
    TaxKind.rmf,
  ]);

  const TaxGroup(this.most, this.kinds);

  final Money most;
  final List<TaxKind> kinds;

  static TaxGroup? of(TaxKind kind) =>
      values.where((g) => g.kinds.contains(kind)).firstOrNull;
}

/// The limit of [kind] in a calendar [year]. Null when it does not count then.
TaxLimit? taxLimit(TaxKind kind, int year) => switch (kind) {
  TaxKind.social => const TaxLimit(null),
  TaxKind.lifeInsurance => const TaxLimit(Money.baht(100000)),
  TaxKind.healthInsurance => const TaxLimit(Money.baht(25000)),
  TaxKind.parentsHealth => const TaxLimit(Money.baht(15000)),
  TaxKind.pensionInsurance => const TaxLimit(Money.baht(200000), ofIncome: 15),
  TaxKind.providentFund => const TaxLimit(Money.baht(500000), ofWages: 15),
  TaxKind.stateFund => const TaxLimit(Money.baht(500000)),
  TaxKind.savingsFund => const TaxLimit(Money.baht(30000)),
  TaxKind.rmf => const TaxLimit(Money.baht(500000), ofIncome: 30),
  TaxKind.thaiEsg => switch (year) {
    >= 2024 && <= 2026 => const TaxLimit(Money.baht(300000), ofIncome: 30),
    >= 2023 && <= 2032 => const TaxLimit(Money.baht(100000), ofIncome: 30),
    _ => null,
  },
  TaxKind.homeLoan => const TaxLimit(Money.baht(100000)),
  TaxKind.birth => const TaxLimit(Money.baht(60000)),
  TaxKind.socialEnterprise => const TaxLimit(Money.baht(100000)),
  TaxKind.art when year >= 2025 && year <= 2027 => const TaxLimit(
    Money.baht(100000),
  ),
  TaxKind.solar when year >= 2026 && year <= 2028 => const TaxLimit(
    Money.baht(200000),
  ),
  TaxKind.floodHome when year == 2026 => const TaxLimit(Money.baht(100000)),
  TaxKind.floodVehicle when year == 2026 => const TaxLimit(Money.baht(30000)),
  TaxKind.politics => const TaxLimit(Money.baht(10000)),
  TaxKind.donationDouble || TaxKind.donation => const TaxLimit(null),
  _ => null,
};

/// What [entry] counts as: what it was marked as itself, or else what its
/// category is. Null when it has nothing to do with tax.
TaxKind? taxKindOf(Entry entry) =>
    taxKindFor(entry.row.kind, entry.row.tax, entry.category);

/// The same for an entry that is not written down yet.
TaxKind? taxKindFor(EntryKind kind, TaxKind? own, CategoryRow? category) {
  final tax = own ?? category?.tax;
  if (tax == null) return null;
  return switch (kind) {
        EntryKind.income => tax.isIncome,
        // An investment is often a transfer to the wallet it is in.
        EntryKind.expense || EntryKind.transfer => tax.isDeduction,
        _ => false,
      }
      ? tax
      : null;
}

/// One kind of income or deduction, with everything that makes it up.
@immutable
class TaxLine {
  const TaxLine({
    required this.kind,
    required this.total,
    this.limit,
    this.counts,
    this.entries = const [],
    this.items = const [],
  });

  final TaxKind kind;

  /// What was paid, or earned before anything was taken off.
  final Money total;

  /// The most that can count, as far as it is known. Null for income, and
  /// when there is none.
  final Money? limit;

  /// How much of [total] counts. Null when the app cannot know.
  final Money? counts;

  /// The newest first.
  final List<Entry> entries;
  final List<TaxItemRow> items;
}

/// Everything that matters for the tax of one calendar year.
@immutable
class TaxYear {
  const TaxYear._({
    required this.year,
    required this.incomes,
    required this.deductions,
    required this.withheld,
    required this.withheldEntries,
    required this.withheldItems,
  });

  /// [profile] says whether some of the income is free, which the limits
  /// depend on.
  factory TaxYear.of(
    int year,
    List<Entry> all,
    List<TaxItemRow> items, {
    TaxProfile profile = const TaxProfile(),
  }) {
    final entries = <TaxKind, List<Entry>>{};
    final total = <TaxKind, int>{};
    void add(TaxKind kind, int satang) =>
        total[kind] = (total[kind] ?? 0) + satang;

    final withheldEntries = <Entry>[];
    for (final e in all) {
      final kind = taxKindOf(e);
      if (kind == null) continue;
      (entries[kind] ??= []).add(e);
      add(kind, e.row.amount);
      final taken = e.row.withheld;
      if (kind.isIncome && taken != null) {
        // It was earned too, although it never arrived.
        add(kind, taken);
        add(TaxKind.withheld, taken);
        withheldEntries.add(e);
      }
    }
    for (final i in items) {
      add(i.kind, i.amount);
      if (i.takenFrom case final from?) add(from, i.amount);
    }

    final limits = _limits(year, total, _taxed(total, profile));
    TaxLine line(TaxKind kind) => TaxLine(
      kind: kind,
      total: Money(total[kind] ?? 0),
      limit: limits[kind]?.limit,
      counts: limits[kind]?.counts,
      entries: entries[kind] ?? const [],
      items: [
        for (final i in items)
          if (i.kind == kind || i.takenFrom == kind) i,
      ],
    );
    return TaxYear._(
      year: year,
      incomes: [
        for (final k in TaxKind.incomes)
          if (total.containsKey(k)) line(k),
      ],
      deductions: [
        for (final k in TaxKind.deductions)
          if (total.containsKey(k)) line(k),
      ],
      withheld: Money(total[TaxKind.withheld] ?? 0),
      withheldEntries: withheldEntries,
      withheldItems: [
        for (final i in items)
          if (i.kind == TaxKind.withheld) i,
      ],
    );
  }

  final int year;

  /// Only kinds that have something, in the order of the tax form.
  final List<TaxLine> incomes;
  final List<TaxLine> deductions;

  /// Tax that was already taken off, and where that is written down.
  final Money withheld;
  final List<Entry> withheldEntries;
  final List<TaxItemRow> withheldItems;

  Money get income => incomes.fold(Money.zero, (sum, l) => sum + l.total);

  bool get isEmpty => incomes.isEmpty && deductions.isEmpty && withheld.isZero;

  TaxLine? line(TaxKind kind) =>
      [...incomes, ...deductions].where((l) => l.kind == kind).firstOrNull;

  /// The income the shares of the limits are taken of: what is taxed. Null
  /// while there is none.
  static int? _taxed(Map<TaxKind, int> total, TaxProfile profile) {
    var all = 0;
    var inReturn = 0;
    for (final kind in TaxKind.incomes) {
      final earned = total[kind] ?? 0;
      // Interest and dividends too, even when they are left out of the return:
      // the form asks for them just for these limits.
      all += earned;
      if (profile.includes(kind)) inReturn += earned;
    }
    if (all == 0) return null;
    final salary = total[TaxKind.salary] ?? 0;
    final provident = _least(
      total[TaxKind.providentFund] ?? 0,
      salary * 15 ~/ 100,
    );
    final funds = _least(
      _least(
        (total[TaxKind.stateFund] ?? 0) +
            (provident > providentFirst ? provident - providentFirst : 0),
        TaxGroup.retirement.most.satang,
      ),
      salary,
    );
    final free = profile.senior
        ? _least(TaxProfile.seniorFree.satang, inReturn - funds)
        : 0;
    return all - funds - free;
  }

  /// Of a provident fund this much is an allowance. The rest comes off the
  /// salary before its expenses.
  static const providentFirst = 10000 * 100;

  static int _least(int a, int b) => a < b ? a : b;

  /// The limit of each kind, and how much of [total] counts.
  static Map<TaxKind, ({Money? limit, Money? counts})> _limits(
    int year,
    Map<TaxKind, int> total,
    int? earned,
  ) {
    final wages = total[TaxKind.salary] ?? 0;
    final result = <TaxKind, ({Money? limit, Money? counts})>{};

    /// The limit of [kind] by itself, with its share of what was earned. While
    /// no income is written down, a share of it would only be wrong.
    int? alone(TaxKind kind) {
      final rule = taxLimit(kind, year);
      if (rule == null) return 0;
      final most = rule.most?.satang;
      if (most == null) return null;
      if (rule.ofIncome case final p? when earned != null) {
        return _least(most, earned * p ~/ 100);
      }
      if (rule.ofWages case final p? when earned != null) {
        return _least(most, wages * p ~/ 100);
      }
      return most;
    }

    var insured = 0;
    var retired = 0;
    for (final kind in TaxKind.deductions) {
      final paid = total[kind];
      if (paid == null) continue;
      final rule = taxLimit(kind, year);
      if (rule != null &&
          (kind == TaxKind.donation || kind == TaxKind.donationDouble)) {
        // At most a tenth of what is left after everything else, which the
        // app does not work out.
        result[kind] = (limit: null, counts: null);
        continue;
      }
      var limit = alone(kind);
      int counts;
      switch (TaxGroup.of(kind)) {
        case TaxGroup.insurance:
          final left = TaxGroup.insurance.most.satang - insured;
          counts = _least(paid, _least(limit!, left));
          insured += counts;
        case TaxGroup.retirement:
          // Pension insurance first fills what life and health insurance left
          // of theirs. They come before it in the list.
          final spare = kind == TaxKind.pensionInsurance
              ? TaxGroup.insurance.most.satang - insured
              : 0;
          final filled = _least(paid, spare);
          insured += filled;
          final left = TaxGroup.retirement.most.satang - retired;
          final rest = _least(paid - filled, _least(limit!, left));
          retired += rest;
          counts = filled + rest;
          limit += spare;
        case null:
          counts = limit == null ? paid : _least(paid, limit);
      }
      result[kind] = (
        limit: limit == null ? null : Money(limit),
        counts: Money(counts),
      );
    }
    return result;
  }
}
