import 'package:flutter/foundation.dart';

import '../money/entry_kind.dart';
import '../money/money.dart';
import 'day.dart';

/// Which entries to show. Null means any.
@immutable
class EntryFilter {
  const EntryFilter({
    this.kind,
    this.walletId,
    this.categoryId,
    this.personId,
    this.range = allDays,
    this.withSlip = false,
    this.words = const [],
  });

  final EntryKind? kind;

  /// Either side of a transfer counts.
  final String? walletId;
  final String? categoryId;
  final String? personId;
  final DayRange range;

  /// Only those with a payment slip.
  final bool withSlip;

  /// An entry has to fit every one of them.
  final List<SearchWord> words;

  @override
  bool operator ==(Object other) =>
      other is EntryFilter &&
      other.kind == kind &&
      other.walletId == walletId &&
      other.categoryId == categoryId &&
      other.personId == personId &&
      other.range == range &&
      other.withSlip == withSlip &&
      listEquals(other.words, words);

  @override
  int get hashCode => Object.hash(
    kind,
    walletId,
    categoryId,
    personId,
    range,
    withSlip,
    Object.hashAll(words),
  );
}

/// One word the user searches for. It fits an entry when it is in the note,
/// is the amount or part of the reference of a slip, or when the entry has one of these categories, wallets or kinds.
/// Their names are translated, so the database cannot look in them itself.
@immutable
class SearchWord {
  const SearchWord(
    this.text, {
    this.categoryIds = const {},
    this.walletIds = const {},
    this.kinds = const {},
  });

  final String text;
  final Set<String> categoryIds;
  final Set<String> walletIds;

  /// For entries that are listed by the name of their kind, like transfers.
  final Set<EntryKind> kinds;

  /// What it can be of the reference of a slip. Null when it is so short that
  /// it would be in many of them by chance, like an amount.
  String? get reference => text.length < 6 ? null : text;

  /// The amounts it can stand for, both included: `65` is also ฿65.50, but
  /// `65.5` is only that. Null when it is not a number.
  ({Money from, Money to})? get amounts {
    final digits = text.startsWith('฿') ? text.substring(1) : text;
    if (!digits.contains(RegExp(r'\d'))) return null;
    final from = Money.tryParse(digits);
    if (from == null) return null;
    final whole = !digits.contains(RegExp(r'\.\d'));
    return (from: from, to: whole ? from + const Money(99) : from);
  }

  @override
  bool operator ==(Object other) =>
      other is SearchWord &&
      other.text == text &&
      setEquals(other.categoryIds, categoryIds) &&
      setEquals(other.walletIds, walletIds) &&
      setEquals(other.kinds, kinds);

  @override
  int get hashCode => Object.hash(
    text,
    Object.hashAllUnordered(categoryIds),
    Object.hashAllUnordered(walletIds),
    Object.hashAllUnordered(kinds),
  );
}
