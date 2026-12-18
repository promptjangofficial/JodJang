import 'package:flutter/foundation.dart' show immutable;

import '../money/money.dart';
import 'ledger.dart';
import 'wallet_type.dart';

/// What net worth is made of: first what the user has, then what they owe.
enum WorthPart {
  wallets,
  hiddenWallets,
  lent,
  things,
  cards,
  overdrawn,
  hiddenOwed,
  plans,
  loans,
  borrowed;

  bool get isOwed => index >= cards.index;
}

/// Everything the user has, less everything they owe. Interest still to come
/// is not owed yet, so it is left out.
@immutable
class Worth {
  const Worth._(this.parts, {required this.beyondWallets});

  factory Worth.of({
    required Iterable<Wallet> wallets,
    required Iterable<Plan> plans,
    required Iterable<Person> people,
    required Iterable<Asset> assets,
  }) {
    final sums = <WorthPart, Money>{};
    var beyond = false;
    void add(WorthPart part, Money amount, {bool inTotal = false}) {
      if (amount.isZero) return;
      sums[part] = (sums[part] ?? Money.zero) + amount.abs;
      if (!inTotal) beyond = true;
    }

    for (final w in wallets) {
      add(
        w.row.hidden
            ? w.balance.isNegative
                  ? WorthPart.hiddenOwed
                  : WorthPart.hiddenWallets
            : !w.balance.isNegative
            ? WorthPart.wallets
            : w.row.type == WalletType.credit
            ? WorthPart.cards
            : WorthPart.overdrawn,
        w.balance,
        inTotal: !w.row.hidden,
      );
    }
    // What a card plan still owes is not in the balance of the card.
    for (final p in plans) {
      add(p.isLoan ? WorthPart.loans : WorthPart.plans, p.left);
    }
    for (final p in people) {
      add(p.owed.isNegative ? WorthPart.borrowed : WorthPart.lent, p.owed);
    }
    for (final a in assets) {
      add(WorthPart.things, a.value);
    }
    return Worth._({
      for (final part in WorthPart.values) part: ?sums[part],
    }, beyondWallets: beyond);
  }

  /// Every part there is something in, all above zero.
  final Map<WorthPart, Money> parts;

  /// Whether it counts anything the total of the wallets in use does not.
  final bool beyondWallets;

  Money get have => _sum(owed: false);
  Money get owe => _sum(owed: true);
  Money get net => have - owe;

  Money _sum({required bool owed}) => parts.entries
      .where((e) => e.key.isOwed == owed)
      .fold(Money.zero, (sum, e) => sum + e.value);
}
