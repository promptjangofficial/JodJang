import 'package:flutter/widgets.dart';

import '../../money/entry_kind.dart';
import '../../money/money.dart';

/// What the home and history screens show. Phase 1 fills this from the
/// database.
@immutable
class HomeData {
  const HomeData({
    this.wallets = const [],
    this.entries = const [],
    this.spentToday = Money.zero,
    this.spentThisMonth = Money.zero,
  });

  /// Largest balance first.
  final List<WalletLine> wallets;

  /// Newest first.
  final List<EntryLine> entries;
  final Money spentToday;
  final Money spentThisMonth;

  Money get total => wallets.fold(Money.zero, (sum, w) => sum + w.balance);
}

@immutable
class WalletLine {
  const WalletLine({required this.name, required this.balance});

  final String name;
  final Money balance;
}

@immutable
class EntryLine {
  const EntryLine({
    required this.title,
    required this.detail,
    required this.icon,
    required this.amount,
    required this.kind,
  });

  final String title;
  final String detail;
  final IconData icon;
  final Money amount;
  final EntryKind kind;
}
