import 'package:flutter/foundation.dart' show immutable;

import '../money/entry_kind.dart';
import '../money/money.dart';
import 'ledger.dart';

/// A bill shared by the user and people. Sharers and the payer are person
/// ids, with null for the user.
///
/// Only what touches the user is written down. When the user paid, their
/// share is spending and every other share is lent to that person. When
/// someone else paid, the user's share is spending and borrowed from them;
/// what the others owe that person is between them.
@immutable
class SharedBill {
  const SharedBill({
    required this.total,
    required this.paidBy,
    required this.sharers,
    this.amounts,
  });

  final Money total;
  final String? paidBy;

  /// In the order they are shown.
  final List<String?> sharers;

  /// Null to share equally. Otherwise what each sharer pays, except the payer
  /// when they share, who pays the rest.
  final Map<String?, Money>? amounts;

  bool get equally => amounts == null;

  /// Who pays what is left: the payer when they share, else no one.
  bool get payerShares => sharers.contains(paidBy);

  /// What everyone in [sharers] pays. Shared equally, the satang that do not
  /// divide go to the payer, or one each to the first sharers when the payer
  /// does not share. Empty when no one shares.
  Map<String?, Money> get shares {
    final n = sharers.length;
    if (n == 0) return const {};
    final given = amounts;
    if (given == null) {
      final each = total.satang ~/ n;
      final rest = total.satang % n;
      return {
        for (final (i, who) in sharers.indexed)
          who: Money(
            each +
                (payerShares ? (who == paidBy ? rest : 0) : (i < rest ? 1 : 0)),
          ),
      };
    }
    final shares = {
      for (final who in sharers)
        if (!(payerShares && who == paidBy)) who: given[who] ?? Money.zero,
    };
    if (!payerShares) return shares;
    final others = shares.values.fold(Money.zero, (a, b) => a + b);
    return {
      for (final who in sharers)
        who: who == paidBy ? total - others : shares[who]!,
    };
  }

  /// What is not shared yet: above zero when too little is, below zero when
  /// too much is.
  Money get left => total - shares.values.fold(Money.zero, (a, b) => a + b);

  /// The user's share. Zero when they do not share.
  Money get mine => shares[null] ?? Money.zero;

  /// Whether it can be written down: everything is shared, and something of
  /// it moves money between the user and someone.
  bool get ready {
    if (total.satang <= 0 || sharers.isEmpty || !left.isZero) return false;
    final shares = this.shares;
    if (shares.values.any((m) => m.isNegative)) return false;
    return paidBy == null
        ? shares.entries.any((e) => e.key != null && e.value.satang > 0)
        : mine.satang > 0;
  }

  /// The entries for it. [walletId] is what the user paid from, or where
  /// what they borrowed comes in and goes out again when someone else paid.
  /// [shareNote] names the share of a person, [paidNote] what the payer did.
  List<EntryDraft> drafts({
    required String walletId,
    required DateTime at,
    required String note,
    String? categoryId,
    required String Function(String personId) shareNote,
    required String Function(String personId) paidNote,
  }) {
    final mine = this.mine;
    final payer = paidBy;
    return [
      if (mine.satang > 0)
        EntryDraft(
          kind: EntryKind.expense,
          amount: mine,
          walletId: walletId,
          categoryId: categoryId,
          note: note,
          happenedAt: at,
        ),
      if (payer == null)
        for (final MapEntry(key: who, value: share) in shares.entries)
          if (who != null && share.satang > 0)
            EntryDraft(
              kind: EntryKind.debtOut,
              amount: share,
              walletId: walletId,
              note: shareNote(who),
              personId: who,
              happenedAt: at,
            ),
      if (payer != null && mine.satang > 0)
        EntryDraft(
          kind: EntryKind.debtIn,
          amount: mine,
          walletId: walletId,
          note: paidNote(payer),
          personId: payer,
          happenedAt: at,
        ),
    ];
  }
}
