import 'package:flutter/foundation.dart' show immutable;

import '../money/money.dart';
import 'database.dart';
import 'day.dart';
import 'goal_kind.dart';
import 'ledger.dart';

/// Something to save for, and how far that is.
@immutable
class Goal {
  const Goal(this.row, {required this.saved, this.wallet});

  final GoalRow row;

  /// All that is in [wallet], or what was set aside by hand.
  final Money saved;

  /// The wallet kept for this goal. Null when money is set aside by hand.
  final Wallet? wallet;

  String get id => row.id;
  bool get isWish => row.kind == GoalKind.wish;
  bool get done => row.doneDay != null;
  Money get target => Money(row.target);

  Day? get due => switch (row.dueDay) {
    final day? => Day(day),
    null => null,
  };

  /// Never below zero.
  Money get left => saved.satang < target.satang ? target - saved : Money.zero;
  bool get reached => left.isZero;

  /// How far it is. Above 1 when more is saved than needed.
  double get share => saved.satang / target.satang;

  /// The same in whole per cent, so that only all of it is 100.
  int get percent => saved.satang * 100 ~/ target.satang;

  /// What to put in each month to be there in time, this month included, in
  /// whole baht. Null when there is nothing to work out.
  Money? monthly(Day today) {
    final due = this.due;
    if (done || reached || due == null || due.number < today.number) {
      return null;
    }
    final between = Month.of(due).since(Month.of(today));
    final months = between < 1 ? 1 : between;
    return Money.baht((left.satang + months * 100 - 1) ~/ (months * 100));
  }
}

/// The goals in [rows] with what is saved for them, those still open first. A
/// wallet only counts for one open goal, the first that has it, so that no
/// money is counted twice.
List<Goal> goalsOf(Iterable<GoalRow> rows, Iterable<Wallet> wallets) {
  final free = {for (final w in wallets) w.id: w};
  final open = <Goal>[];
  final done = <Goal>[];
  for (final row in rows) {
    if (row.doneDay != null) {
      done.add(Goal(row, saved: Money(row.saved)));
      continue;
    }
    final wallet = free.remove(row.walletId);
    open.add(
      Goal(
        row,
        wallet: wallet,
        saved: switch (wallet?.balance) {
          null => Money(row.saved),
          final in_ when in_.isNegative => Money.zero,
          final in_ => in_,
        },
      ),
    );
  }
  return [...open, ...done];
}

/// What of [total], the money in the wallets in use, is for no goal. Below
/// zero when more was set aside than there is.
Money notSetAside(Money total, Iterable<Goal> goals) => goals
    // What is in a hidden wallet is not in the total either.
    .where((g) => !g.done && !(g.wallet?.row.hidden ?? false))
    .fold(total, (left, g) => left - g.saved);
