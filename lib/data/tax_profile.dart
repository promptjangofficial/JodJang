import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../money/money.dart';
import 'tax_kind.dart';

/// What is taken off a kind of income before tax: a share of it that the law
/// sets, or what was really spent.
@immutable
class TaxExpense {
  const TaxExpense.share(int this.percent) : actual = null;
  const TaxExpense.real(Money this.actual) : percent = null;

  final int? percent;
  final Money? actual;

  /// For business, the share of performers: 60% of the first 300,000, 40% of
  /// the rest, at most 600,000.
  static const performer = 40;

  /// The shares the law has for [kind], the usual one first. Empty when
  /// nothing can be chosen.
  static List<int> sharesOf(TaxKind kind) => switch (kind) {
    TaxKind.rights => const [50],
    // Buildings and vehicles, farm land, other land, anything else.
    TaxKind.rent => const [30, 20, 15, 10],
    // Medicine and fine arts have the higher one.
    TaxKind.profession => const [30, 60],
    TaxKind.contract => const [60],
    TaxKind.business => const [60, performer],
    _ => const [],
  };

  @override
  bool operator ==(Object other) =>
      other is TaxExpense && other.percent == percent && other.actual == actual;

  @override
  int get hashCode => Object.hash(percent, actual);
}

/// What the tax of a year depends on and no entry can tell.
@immutable
class TaxProfile {
  const TaxProfile({
    this.senior = false,
    this.spouse = false,
    this.spouseLife = Money.zero,
    this.children = 0,
    this.laterChildren = 0,
    this.parents = 0,
    this.disabled = 0,
    this.interest = false,
    this.halfYear = Money.zero,
    this.expenses = const {},
  });

  /// Throws when something in it cannot be.
  factory TaxProfile.decode(String text) {
    final m = jsonDecode(text) as Map<String, Object?>;
    int within(String key, int most) {
      final n = m[key] as int? ?? 0;
      if (n < 0 || n > most) throw FormatException('$key is $n');
      return n;
    }

    return TaxProfile(
      senior: m['senior'] as bool? ?? false,
      spouse: m['spouse'] as bool? ?? false,
      spouseLife: Money(within('spouseLife', _mostSatang)),
      children: within('children', mostPeople),
      laterChildren: within('laterChildren', within('children', mostPeople)),
      parents: within('parents', mostParents),
      disabled: within('disabled', mostPeople),
      interest: m['interest'] as bool? ?? false,
      halfYear: Money(within('halfYear', _mostSatang)),
      expenses: {
        for (final MapEntry(:key, value: v)
            in (m['expenses'] as Map<String, Object?>? ?? const {}).entries)
          TaxKind.values.byName(key): _expense(TaxKind.values.byName(key), v),
      },
    );
  }

  static TaxExpense _expense(TaxKind kind, Object? json) {
    final m = json! as Map<String, Object?>;
    final shares = TaxExpense.sharesOf(kind);
    if (m['actual'] case final int satang
        when satang >= 0 && satang <= _mostSatang && shares.isNotEmpty) {
      return TaxExpense.real(Money(satang));
    }
    final percent = m['percent']! as int;
    if (!shares.contains(percent)) {
      throw FormatException('${kind.name} has no share of $percent%');
    }
    return TaxExpense.share(percent);
  }

  static const _mostSatang = 99999999999999;
  static const mostPeople = 10;

  /// Both of the user's, and both of a husband's or wife's.
  static const mostParents = 4;

  /// At least 65 years old, or with a disability card.
  final bool senior;

  /// Then so much of the income is not taxed.
  static const seniorFree = Money.baht(190000);

  /// Married to someone without income.
  final bool spouse;

  /// What was paid for the life insurance of that person.
  final Money spouseLife;

  final int children;

  /// How many of [children] are not the first one, and born in 2018 or later.
  final int laterChildren;

  /// From 60 years of age, with hardly any income.
  final int parents;

  /// People with a disability card the user cares for.
  final int disabled;

  /// Whether interest goes into the return, although 15% was taken off.
  final bool interest;

  /// Tax paid with the half-year return.
  final Money halfYear;

  /// Where the user chose something else than the usual share.
  final Map<TaxKind, TaxExpense> expenses;

  /// Whether income of this kind goes into the return.
  bool includes(TaxKind kind) => switch (kind) {
    // Taken in, they bring a tax credit that depends on each company.
    TaxKind.dividends => false,
    TaxKind.interest => interest,
    _ => true,
  };

  /// Those that count: without a husband or wife only the user's own two.
  int get parentsCounted => parents > 2 && !spouse ? 2 : parents;

  /// Null for income that nothing is taken off from, or not by choice.
  TaxExpense? expenseOf(TaxKind kind) {
    final shares = TaxExpense.sharesOf(kind);
    return shares.isEmpty
        ? null
        : expenses[kind] ?? TaxExpense.share(shares.first);
  }

  /// The same people in another year, without what was paid in this one.
  TaxProfile forAnotherYear() => TaxProfile(
    senior: senior,
    spouse: spouse,
    children: children,
    laterChildren: laterChildren,
    parents: parents,
    disabled: disabled,
    expenses: {
      for (final MapEntry(:key, :value) in expenses.entries)
        if (value.actual == null) key: value,
    },
  );

  String encode() => jsonEncode({
    'senior': senior,
    'spouse': spouse,
    'spouseLife': spouseLife.satang,
    'children': children,
    'laterChildren': laterChildren,
    'parents': parents,
    'disabled': disabled,
    'interest': interest,
    'halfYear': halfYear.satang,
    'expenses': {
      for (final MapEntry(:key, :value) in expenses.entries)
        key.name: {
          if (value.actual case final actual?)
            'actual': actual.satang
          else
            'percent': value.percent,
        },
    },
  });
}
