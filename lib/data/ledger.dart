import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:uuid/uuid.dart';

import '../money/entry_kind.dart';
import '../money/money.dart';
import 'asset_kind.dart';
import 'card_bill.dart';
import 'database.dart';
import 'day.dart';
import 'entry_filter.dart';
import 'goal_kind.dart';
import 'installment.dart';
import 'rhythm.dart';
import 'seed.dart';
import 'slip_reference.dart';
import 'tax_kind.dart';
import 'tax_profile.dart';
import 'wallet_brand.dart';
import 'wallet_type.dart';

@immutable
class Wallet {
  const Wallet(this.row, this.balance);

  final WalletRow row;
  final Money balance;

  String get id => row.id;

  CardTerms get terms => row.type == WalletType.credit
      ? (
          limit: switch (row.creditLimit) {
            final limit? => Money(limit),
            null => null,
          },
          statementDay: row.statementDay,
          dueDay: row.dueDay,
          remindDays: row.remindDays,
        )
      : noTerms;
}

/// An entry together with the wallets and category it points to.
@immutable
class Entry {
  const Entry({
    required this.row,
    required this.wallet,
    this.toWallet,
    this.category,
    this.attached = false,
    this.slip = false,
  });

  final EntryRow row;
  final WalletRow wallet;
  final WalletRow? toWallet;
  final CategoryRow? category;

  /// Whether there are pictures with it.
  final bool attached;

  /// Whether one of them is a payment slip.
  final bool slip;

  Money get amount => Money(row.amount);

  /// When it was, in local time. Null when that is another day than the one it
  /// was made on, as in another time zone: the two would not fit together.
  DateTime? get at =>
      Day.of(row.happenedAt).number == row.day ? row.happenedAt : null;
}

/// Everything the user fills in for something that counts for tax but is no
/// entry.
@immutable
class TaxItemDraft {
  const TaxItemDraft({
    required this.kind,
    required this.amount,
    required this.year,
    this.takenFrom,
    this.note = '',
  });

  final TaxKind kind;
  final Money amount;
  final int year;

  /// The income it was taken from before that arrived.
  final TaxKind? takenFrom;
  final String note;
}

/// Everything the user fills in for one entry.
@immutable
class EntryDraft {
  const EntryDraft({
    required this.kind,
    required this.amount,
    required this.walletId,
    required this.happenedAt,
    this.day,
    this.toWalletId,
    this.categoryId,
    this.note = '',
    this.planId,
    this.personId,
    this.tax,
    this.withheld,
    this.attachments = const [],
    this.slipId,
    this.slipReference,
  });

  final EntryKind kind;
  final Money amount;
  final String walletId;
  final String? toWalletId;
  final String? categoryId;
  final String note;

  /// What it counts as for tax. Null for what its category says.
  final TaxKind? tax;

  /// Tax taken off income before it arrived, on top of [amount].
  final Money? withheld;

  /// The plan a new entry pays for. An entry that is changed keeps its own.
  final String? planId;

  /// The person a new entry is lent to, borrowed from or paid back by. An
  /// entry that is changed keeps its own.
  final String? personId;

  /// Pictures a new entry is saved with. An entry that is changed keeps its
  /// own.
  final List<NewAttachment> attachments;

  /// The slip a new entry is made from. It waits no longer then.
  final String? slipId;

  /// Kept with the picture of that slip, to know it again.
  final SlipReference? slipReference;

  /// Local time.
  final DateTime happenedAt;

  /// Leave out to use the day of [happenedAt]. An entry that is only being
  /// corrected keeps the day it had, even in another time zone.
  final Day? day;
}

/// A picture whose file is there already, but not with any entry yet.
typedef NewAttachment = ({String file, String hash});

/// A slip that was just received.
typedef NewSlip = ({String file, String hash, String? name, DateTime? savedAt});

typedef Totals = ({Money income, Money expense});

/// What [Ledger.mergeWallet] did, so that it can be taken back.
@immutable
class WalletMerge {
  const WalletMerge._({
    required this.from,
    required this.into,
    required this.opening,
    required this.out,
    required this.incoming,
    required this.between,
    required this.repeatsOut,
    required this.repeatsIn,
    required this.repeatsBetween,
    required this.plans,
  });

  final String from;
  final String into;
  final int opening;
  final List<String> out;
  final List<String> incoming;
  final List<String> between;
  final List<String> repeatsOut;
  final List<String> repeatsIn;
  final List<String> repeatsBetween;
  final List<String> plans;
}

/// What [Ledger.mergeCategory] did, so that it can be taken back.
@immutable
class CategoryMerge {
  const CategoryMerge._({
    required this.from,
    required this.into,
    required this.kind,
    required this.entries,
    required this.repeats,
    required this.plans,
    required this.budget,
  });

  final String from;
  final String? into;
  final EntryKind kind;
  final List<String> entries;
  final List<String> repeats;
  final List<String> plans;

  /// Whether it had a budget, which is deleted with it.
  final bool budget;
}

/// What may be spent in a month, and what already was.
@immutable
class Budget {
  const Budget({
    required this.category,
    required this.limit,
    required this.spent,
  });

  /// Null for all spending together.
  final CategoryRow? category;
  final Money limit;
  final Money spent;

  /// Below zero when more was spent.
  Money get left => limit - spent;
}

/// An entry that comes back, with the wallets and category it points to.
@immutable
class Repeat {
  const Repeat({
    required this.row,
    required this.wallet,
    this.toWallet,
    this.category,
  });

  final RepeatRow row;
  final WalletRow wallet;
  final WalletRow? toWallet;
  final CategoryRow? category;

  String get id => row.id;
  Money get amount => Money(row.amount);
  Day get next => Day(row.nextDay);

  /// From this day on it waits to be confirmed.
  Day get shownFrom => next.plusDays(-(row.remindDays ?? 0));

  /// The entry it becomes when nothing is changed. What was due earlier gets
  /// the day it was due, what is paid ahead gets [now].
  EntryDraft draft(DateTime now) {
    final due = next.date;
    return EntryDraft(
      kind: row.kind,
      amount: amount,
      walletId: row.walletId,
      toWalletId: row.toWalletId,
      categoryId: row.categoryId,
      note: row.note,
      happenedAt: next.number < Day.of(now).number
          ? DateTime(due.year, due.month, due.day, now.hour, now.minute)
          : now,
    );
  }
}

/// Everything the user fills in for something that comes back.
@immutable
class RepeatDraft {
  const RepeatDraft({
    required this.kind,
    required this.amount,
    required this.walletId,
    required this.rhythm,
    required this.next,
    this.toWalletId,
    this.categoryId,
    this.note = '',
    this.remindDays,
  });

  final EntryKind kind;
  final Money amount;
  final String walletId;
  final String? toWalletId;
  final String? categoryId;
  final String note;
  final Rhythm rhythm;
  final Day next;

  /// Null for no reminder.
  final int? remindDays;
}

/// Something bought in instalments, or a loan, with the wallet it is paid
/// from.
@immutable
class Plan {
  Plan({required this.row, required this.wallet, this.category});

  final PlanRow row;
  final WalletRow wallet;
  final CategoryRow? category;

  String get id => row.id;
  bool get isLoan => row.kind.isLoan;
  Money get price => Money(row.price);
  Money get down => Money(row.down);

  /// What was borrowed at the start.
  Money get borrowed => Money(row.price - row.down);

  Terms get terms => Terms(
    principal: Money(row.principal),
    months: row.months,
    interest: row.interest,
    rate: row.rate,
    payment: switch (row.payment) {
      final p? => Money(p),
      null => null,
    },
  );

  /// The pieces of the terms that hold now, paid ones included.
  late final List<Piece> pieces = schedule(terms, first: row.fromPiece);

  /// The terms it had before it was paid extra or off, oldest first. Plans
  /// changed before these were kept have none, see [knownFrom].
  late final List<Era> eras = Era.tryDecode(row.earlier);

  /// The first piece whose terms are known. Pieces before it were paid on
  /// terms that were not kept.
  int get knownFrom => eras.isEmpty ? row.fromPiece : eras.first.from;

  /// The terms of [era], with the rate the plan always had.
  Terms termsOf(Era era) => Terms(
    principal: era.principal,
    months: era.months,
    interest: row.interest,
    rate: row.rate,
    payment: era.payment,
  );

  /// The pieces paid on the terms of [era].
  List<Piece> paidOn(Era era) => [
    for (final p in schedule(termsOf(era), first: era.from))
      if (p.number < era.until) p,
  ];

  /// Whether all that was left was paid at once.
  bool get paidOff => row.months == 0;

  /// How many pieces there were before it was paid off. Null when that is
  /// not known, or it was not paid off.
  int? get countBefore {
    final e = eras.lastOrNull;
    if (e == null || !paidOff) return null;
    final pieces = schedule(termsOf(e), first: e.from).length;
    return pieces == 0 ? null : e.from - 1 + pieces;
  }

  /// How many pieces there are in all.
  int get count => row.fromPiece - 1 + pieces.length;

  /// Whether it changed since the contract, by paying extra or everything.
  bool get changed => rebased(row);

  /// The piece that is due next. Null once everything is paid.
  Piece? get next => pieces.where((p) => p.number == row.done + 1).firstOrNull;

  bool get finished => next == null;

  /// The day piece [number] is due.
  Day dayOf(int number) => (row.interest.yearly ? Rhythm.year : Rhythm.month)
      .nth(Day(row.firstDay), number - 1);

  /// What is still borrowed, without the interest still to come.
  Money get left => switch (next) {
    final p? => p.left + p.principal,
    null => Money.zero,
  };

  /// What the pieces still to come add up to.
  Money get leftToPay => Money(
    pieces
        .where((p) => p.number > row.done)
        .fold(0, (sum, p) => sum + p.payment.satang),
  );

  /// When the next piece is due. Null once everything is paid.
  Day? get nextDay => switch (next) {
    final p? => dayOf(p.number),
    null => null,
  };

  /// From this day on the next piece waits to be confirmed.
  Day? get shownFrom => switch (next) {
    final p? => dayOf(p.number).plusDays(-(row.remindDays ?? 0)),
    null => null,
  };

  /// How much of what was borrowed is paid back, from 0 to 1.
  double get paidBack =>
      borrowed.isZero ? 1 : 1 - left.satang / borrowed.satang;

  /// Whether part of what is left can be paid early. A flat rate does not get
  /// cheaper for it.
  bool get takesExtra => row.interest != Interest.flat;

  /// Whether paying extra can make it end sooner. The Student Loan Fund's
  /// pieces keep their years and become smaller.
  bool get endsSooner => !row.interest.yearly;

  /// The terms after paying [extra] off what is still borrowed: the pieces
  /// stay as big and end sooner, or with [keepMonths] they become smaller.
  /// Null when that is not possible: on a flat rate, or for all that is left.
  Terms? afterExtra(Money extra, {required bool keepMonths}) {
    final rest = left - extra;
    if (next == null ||
        extra.satang <= 0 ||
        rest.satang <= 0 ||
        !takesExtra ||
        (!keepMonths && !endsSooner)) {
      return null;
    }
    if (keepMonths) {
      return Terms(
        principal: rest,
        months: count - row.done,
        interest: row.interest,
        rate: row.rate,
      );
    }
    final payment = pieces.first.payment;
    final shorter = schedule(
      Terms(
        principal: rest,
        // As many as it takes: never more than before.
        months: (rest.satang + payment.satang - 1) ~/ payment.satang,
        interest: row.interest,
        rate: row.rate,
        payment: payment,
      ),
    );
    return Terms(
      principal: rest,
      months: shorter.length,
      interest: row.interest,
      rate: row.rate,
      payment: payment,
    );
  }

  /// The entries the next piece becomes. What was due earlier gets the day it
  /// was due, what is paid ahead gets [now].
  List<EntryDraft> drafts(
    DateTime now, {
    required String note,
    required String interestNote,
  }) {
    final piece = next!;
    final due = dayOf(piece.number).date;
    return payment(
      piece.payment,
      walletId: row.walletId,
      at: Day.of(due).number < Day.of(now).number
          ? DateTime(due.year, due.month, due.day, now.hour, now.minute)
          : now,
      note: note,
      interest: piece.interest,
      interestNote: interestNote,
    );
  }

  /// The entries a payment of [amount] becomes. For something bought it is
  /// all spending. For a loan only [interest] of it is: the rest pays back
  /// what was borrowed, which is neither spending nor income.
  List<EntryDraft> payment(
    Money amount, {
    required String walletId,
    required DateTime at,
    required String note,
    Money interest = Money.zero,
    String? interestNote,
  }) {
    EntryDraft part(EntryKind kind, Money amount, String note) => EntryDraft(
      kind: kind,
      amount: amount,
      walletId: walletId,
      categoryId: kind == EntryKind.expense ? row.categoryId : null,
      note: note,
      planId: row.id,
      happenedAt: at,
    );
    if (!isLoan) return [part(EntryKind.expense, amount, note)];
    final spent = interest.satang > amount.satang ? amount : interest;
    return [
      if (spent.satang < amount.satang)
        part(EntryKind.debtOut, amount - spent, note),
      if (spent.satang > 0)
        part(EntryKind.expense, spent, interestNote ?? note),
    ];
  }
}

/// Terms a plan had until it was paid extra or off: pieces [from] up to
/// [until] were paid on them, then [paid] on [day] gave it new terms.
@immutable
class Era {
  const Era({
    required this.from,
    required this.until,
    required this.principal,
    required this.months,
    required this.paid,
    required this.day,
    this.payment,
  });

  final int from;
  final int until;
  final Money principal;
  final int months;
  final Money? payment;
  final Money paid;
  final Day day;

  Map<String, Object?> toJson() => {
    'from': from,
    'until': until,
    'principal': principal.satang,
    'months': months,
    'payment': payment?.satang,
    'paid': paid.satang,
    'day': day.number,
  };

  /// The eras in [json], as [toJson] wrote them: each one starts where the
  /// one before ended. Throws a [FormatException] when it is anything else.
  static List<Era> decode(Object? json) {
    if (json is! List<Object?>) throw const FormatException('not a list');
    final eras = [
      for (final e in json)
        switch (e) {
          {
            'from': final int from,
            'until': final int until,
            'principal': final int principal,
            'months': final int months,
            'payment': final int? payment,
            'paid': final int paid,
            'day': final int day,
          }
              when from >= 1 &&
                  until >= from &&
                  principal > 0 &&
                  months > 0 &&
                  months <= 600 &&
                  (payment == null || payment > 0) &&
                  paid > 0 &&
                  day >= 19000101 &&
                  day <= 29991231 &&
                  Day.of(Day(day).date) == Day(day) =>
            Era(
              from: from,
              until: until,
              principal: Money(principal),
              months: months,
              payment: payment == null ? null : Money(payment),
              paid: Money(paid),
              day: Day(day),
            ),
          _ => throw const FormatException('not an era'),
        },
    ];
    for (var i = 1; i < eras.length; i++) {
      if (eras[i].from != eras[i - 1].until) {
        throw const FormatException('eras that do not follow each other');
      }
    }
    return eras;
  }

  /// The eras in [text], or none when it cannot be read.
  static List<Era> tryDecode(String text) {
    try {
      return decode(jsonDecode(text));
    } on FormatException {
      return const [];
    }
  }
}

/// Everything the user fills in for a plan.
@immutable
class PlanDraft {
  const PlanDraft({
    required this.name,
    required this.walletId,
    required this.price,
    required this.terms,
    required this.firstDay,
    this.kind = PlanKind.purchase,
    this.categoryId,
    this.down = Money.zero,
    this.done = 0,
    this.remindDays,
  });

  final PlanKind kind;
  final String name;
  final String walletId;
  final String? categoryId;
  final Money price;
  final Money down;

  /// What is borrowed is the price less the down payment.
  final Terms terms;
  final Day firstDay;

  /// How many pieces were paid before it was written down.
  final int done;
  final int? remindDays;
}

/// Whether [row] was paid extra or off, which gives it new terms. Before the
/// first piece that keeps [PlanRow.fromPiece] at 1, but no longer what the
/// contract borrowed.
bool rebased(PlanRow row) =>
    row.fromPiece > 1 || row.principal != row.price - row.down;

/// What a change to a plan did, so that it can be taken back.
typedef PlanUndo = ({PlanRow before, List<String> entryIds});

/// How many entries there are, and what they add up to.
typedef Sum = ({int count, Money income, Money expense});

typedef CategoryTotal = ({CategoryRow? category, Money total});

/// What money between the user and a person did.
enum PersonMove {
  lend,
  borrow,

  /// They paid back what they owed.
  gotBack,

  /// The user paid back what they owed.
  payBack;

  EntryKind get kind =>
      this == lend || this == payBack ? EntryKind.debtOut : EntryKind.debtIn;

  bool get back => this == gotBack || this == payBack;
}

/// Someone money was lent to or borrowed from, and how it stands.
@immutable
class Person {
  const Person(this.row, this.owed, this.lastDay, [this.lastWalletId]);

  final PersonRow row;

  /// Above zero when they owe the user, below zero when the user owes them.
  final Money owed;

  /// The day money last went between them. Null when it never did.
  final Day? lastDay;

  /// The wallet that money went through then.
  final String? lastWalletId;

  String get id => row.id;
  bool get settled => owed.isZero;

  /// What [move] still has to pay back. Zero when it pays nothing back.
  Money owedBack(PersonMove move) => switch (move) {
    PersonMove.gotBack when owed.satang > 0 => owed,
    PersonMove.payBack when owed.isNegative => -owed,
    _ => Money.zero,
  };

  /// The entries for [amount] of [move]. What is paid back beyond what was
  /// owed is interest: income when it comes in, spending when it goes out.
  List<EntryDraft> drafts(
    PersonMove move,
    Money amount, {
    required String walletId,
    required DateTime at,
    required String note,
    required String interestNote,
    String? interestCategoryId,
  }) {
    final owed = owedBack(move);
    final debt = move.back && owed.satang > 0 && amount.satang > owed.satang
        ? owed
        : amount;
    final interest = amount - debt;
    return [
      if (debt.satang > 0)
        EntryDraft(
          kind: move.kind,
          amount: debt,
          walletId: walletId,
          note: note,
          personId: id,
          happenedAt: at,
        ),
      if (interest.satang > 0)
        EntryDraft(
          kind: move == PersonMove.gotBack
              ? EntryKind.income
              : EntryKind.expense,
          amount: interest,
          walletId: walletId,
          categoryId: interestCategoryId,
          note: interestNote,
          personId: id,
          happenedAt: at,
        ),
    ];
  }
}

/// Something the user owns, and what they say it is worth.
@immutable
class Asset {
  const Asset(this.row);

  final AssetRow row;

  String get id => row.id;
  Money get value => Money(row.value);
  Day get valuedDay => Day(row.valuedDay);
}

/// Everything the user fills in for a goal.
@immutable
class GoalDraft {
  const GoalDraft({
    required this.kind,
    required this.name,
    required this.icon,
    required this.target,
    this.saved = Money.zero,
    this.walletId,
    this.due,
  });

  final GoalKind kind;
  final String name;
  final String icon;
  final Money target;

  /// Set aside by hand. Left out when there is a [walletId].
  final Money saved;
  final String? walletId;
  final Day? due;
}

/// Reads and writes the user's money. Everything that is watched updates by
/// itself after a write.
class Ledger {
  Ledger(this.db, {DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  final AppDatabase db;
  final DateTime Function() _now;

  static const _uuid = Uuid();

  // ---------------------------------------------------------------- wallets

  /// All wallets in the user's order, hidden ones included.
  Stream<List<Wallet>> watchWallets() => _wallets().watch();

  Selectable<Wallet> _wallets() => db
      .customSelect(
        '''
        SELECT w.*, w.opening
          + COALESCE((SELECT SUM(CASE WHEN e.kind IN ('income', 'correctionUp', 'debtIn') THEN e.amount ELSE -e.amount END)
                      FROM entries e WHERE e.wallet_id = w.id AND e.deleted_at IS NULL), 0)
          + COALESCE((SELECT SUM(e.amount)
                      FROM entries e WHERE e.to_wallet_id = w.id AND e.deleted_at IS NULL), 0)
          AS balance
        FROM wallets w WHERE w.deleted_at IS NULL
        ORDER BY w.position, w.created_at
        ''',
        readsFrom: {db.wallets, db.entries},
      )
      .map((r) => Wallet(db.wallets.map(r.data), Money(r.read('balance'))));

  Future<String> addWallet({
    required String name,
    required WalletType type,
    Money opening = Money.zero,
    CardTerms terms = noTerms,
    WalletBrand? brand,
  }) async {
    final id = _uuid.v7();
    final now = _now();
    await db.transaction(() async {
      final last = await db
          .customSelect('SELECT COALESCE(MAX(position), -1) AS p FROM wallets')
          .getSingle();
      await db
          .into(db.wallets)
          .insert(
            WalletsCompanion.insert(
              id: id,
              name: Value(name),
              type: type,
              brand: Value(brand),
              opening: Value(opening.satang),
              position: last.read<int>('p') + 1,
              creditLimit: Value(terms.limit?.satang),
              statementDay: Value(terms.statementDay),
              dueDay: Value(terms.dueDay),
              remindDays: Value(terms.remindDays),
              createdAt: now,
              updatedAt: now,
            ),
          );
    });
    return id;
  }

  /// Makes the wallets the user has at the very first start, all or none.
  /// [cash] is what is in the ready-made one, which goes when it is null.
  Future<void> startWith({
    required Money? cash,
    List<({String name, WalletType type, Money opening, WalletBrand? brand})>
        wallets =
        const [],
  }) => db.transaction(() async {
    for (final w in wallets) {
      await addWallet(
        name: w.name,
        type: w.type,
        opening: w.opening,
        brand: w.brand,
      );
    }
    if (cash == null) {
      await deleteWallet(seedWallet);
    } else {
      await changeWallet(seedWallet, opening: cash);
    }
  });

  /// The last bill of every credit card whose days are known.
  Stream<List<CardBill>> watchCardBills(Day today) => db
      .customSelect(
        '''
        SELECT w.id, w.opening, w.statement_day, w.due_day, e.day,
          SUM(CASE WHEN e.to_wallet_id = w.id OR e.kind IN ('income', 'correctionUp', 'debtIn')
              THEN e.amount ELSE 0 END) AS came,
          SUM(CASE WHEN e.to_wallet_id = w.id OR e.kind IN ('income', 'correctionUp', 'debtIn')
              THEN 0 ELSE e.amount END) AS went,
          SUM(CASE WHEN e.to_wallet_id = w.id THEN e.amount ELSE 0 END) AS paid
        FROM wallets w
        LEFT JOIN entries e ON e.deleted_at IS NULL
          AND (e.wallet_id = w.id OR e.to_wallet_id = w.id)
        WHERE w.deleted_at IS NULL AND w.type = 'credit'
          AND w.statement_day IS NOT NULL AND w.due_day IS NOT NULL
        GROUP BY w.id, e.day
        ORDER BY w.position, w.created_at, w.id
        ''',
        readsFrom: {db.wallets, db.entries},
      )
      .watch()
      .map((rows) {
        final cards = <String, List<QueryRow>>{};
        for (final r in rows) {
          (cards[r.read<String>('id')] ??= []).add(r);
        }
        return [
          for (final MapEntry(key: id, value: days) in cards.entries)
            _bill(id, days, today),
        ];
      });

  static CardBill _bill(String id, List<QueryRow> days, Day today) {
    final statementDay = days.first.read<int>('statement_day');
    final statement = lastStatement(statementDay, today);
    var then = days.first.read<int>('opening');
    var now = then;
    var paid = 0;
    for (final r in days) {
      final day = r.read<int?>('day');
      if (day == null || day > today.number) continue;
      final change = r.read<int>('came') - r.read<int>('went');
      now += change;
      if (day <= statement.number) {
        then += change;
      } else {
        paid += r.read<int>('paid');
      }
    }
    return CardBill(
      walletId: id,
      statement: statement,
      due: dueAfter(
        statement,
        statementDay: statementDay,
        dueDay: days.first.read('due_day'),
      ),
      billed: Money(then < 0 ? -then : 0),
      paid: Money(paid),
      owed: Money(now < 0 ? -now : 0),
    );
  }

  /// Leaves out what is null. [name] replaces a translated name for good,
  /// [terms] all that was known about a card.
  Future<void> changeWallet(
    String id, {
    String? name,
    WalletType? type,
    Money? opening,
    bool? hidden,
    CardTerms? terms,
    Value<WalletBrand?> brand = const Value.absent(),
  }) => (db.update(db.wallets)..where((w) => w.id.equals(id))).write(
    WalletsCompanion(
      name: Value.absentIfNull(name),
      type: Value.absentIfNull(type),
      brand: brand,
      opening: Value.absentIfNull(opening?.satang),
      hidden: Value.absentIfNull(hidden),
      creditLimit: terms == null
          ? const Value.absent()
          : Value(terms.limit?.satang),
      statementDay: terms == null
          ? const Value.absent()
          : Value(terms.statementDay),
      dueDay: terms == null ? const Value.absent() : Value(terms.dueDay),
      remindDays: terms == null
          ? const Value.absent()
          : Value(terms.remindDays),
      updatedAt: Value(_now()),
    ),
  );

  /// How many entries, recurring entries and plans a wallet is in.
  Future<int> walletUses(String id) async {
    final row = await db
        .customSelect(
          '''
          SELECT (SELECT COUNT(*) FROM entries WHERE deleted_at IS NULL
                  AND (wallet_id = ?1 OR to_wallet_id = ?1))
               + (SELECT COUNT(*) FROM repeats WHERE deleted_at IS NULL
                  AND (wallet_id = ?1 OR to_wallet_id = ?1))
               + (SELECT COUNT(*) FROM plans WHERE deleted_at IS NULL
                  AND wallet_id = ?1) AS uses
          ''',
          variables: [Variable(id)],
        )
        .getSingle();
    return row.read('uses');
  }

  /// Transfers between two wallets, recurring ones included.
  Future<int> transfersBetween(String a, String b) async {
    final row = await db
        .customSelect(
          '''
          SELECT COUNT(*) AS n FROM (
            SELECT wallet_id, to_wallet_id FROM entries WHERE deleted_at IS NULL
            UNION ALL
            SELECT wallet_id, to_wallet_id FROM repeats WHERE deleted_at IS NULL
          ) WHERE (wallet_id = ?1 AND to_wallet_id = ?2)
               OR (wallet_id = ?2 AND to_wallet_id = ?1)
          ''',
          variables: [Variable(a), Variable(b)],
        )
        .getSingle();
    return row.read('n');
  }

  /// Deletes a wallet that nothing is in, money it started with included.
  /// False, and nothing happens, when something is, or when it is the last
  /// one in use.
  Future<bool> deleteWallet(String id) => db.transaction(() async {
    if (await walletUses(id) > 0) return false;
    final all = await _wallets().get();
    if (all.any((w) => w.id == id && w.row.opening != 0)) return false;
    if (!_othersInUse(all, id)) return false;
    await _leaveToGoal(id, Money.zero);
    await _setWalletDeleted(id, _now());
    return true;
  });

  static bool _othersInUse(List<Wallet> all, String id) =>
      all.any((w) => w.id != id && !w.row.hidden);

  /// False, and nothing happens, when it is the last one in use.
  Future<bool> setWalletHidden(String id, {required bool hidden}) =>
      db.transaction(() async {
        if (hidden && !_othersInUse(await _wallets().get(), id)) return false;
        await changeWallet(id, hidden: hidden);
        return true;
      });

  Future<void> restoreWallet(String id) => _setWalletDeleted(id, null);

  Future<void> _setWalletDeleted(String id, DateTime? at) =>
      (db.update(db.wallets)..where((w) => w.id.equals(id))).write(
        WalletsCompanion(deletedAt: Value(at), updatedAt: Value(_now())),
      );

  /// Moves everything in [from] to [into] and deletes [from]. The two
  /// balances add up. Transfers between the two went nowhere then, so they
  /// are deleted.
  Future<WalletMerge> mergeWallet(String from, String into) =>
      db.transaction(() async {
        final all = await _wallets().get();
        if (from == into ||
            !all.any((w) => w.id == from) ||
            !all.any((w) => w.id == into && !w.row.hidden)) {
          throw StateError('these wallets cannot become one');
        }
        Future<List<String>> ids(String table, String where) async => [
          for (final row
              in await db
                  .customSelect(
                    'SELECT id FROM $table WHERE deleted_at IS NULL AND $where',
                    variables: [Variable(from), Variable(into)],
                  )
                  .get())
            row.read('id'),
        ];
        const both =
            '((wallet_id = ?1 AND to_wallet_id = ?2)'
            ' OR (wallet_id = ?2 AND to_wallet_id = ?1))';
        const out = 'wallet_id = ?1 AND to_wallet_id IS NOT ?2';
        const incoming = 'to_wallet_id = ?1 AND wallet_id <> ?2';
        final done = WalletMerge._(
          from: from,
          into: into,
          opening: all.firstWhere((w) => w.id == from).row.opening,
          out: await ids('entries', out),
          incoming: await ids('entries', incoming),
          between: await ids('entries', both),
          repeatsOut: await ids('repeats', out),
          repeatsIn: await ids('repeats', incoming),
          repeatsBetween: await ids('repeats', both),
          plans: await ids('plans', 'wallet_id = ?1 AND ?2 IS NOT NULL'),
        );
        final now = _now();
        await _leaveToGoal(from, all.firstWhere((w) => w.id == from).balance);
        await _moveWallet(done, from, into, deletedAt: now);
        await _addToOpening(into, done.opening);
        await _setWalletDeleted(from, now);
        return done;
      });

  /// Writes down [saved] as set aside by hand for the open goal that a wallet
  /// counts for, see `goalsOf`. That keeps its progress when the wallet goes
  /// away. The goal stays with the wallet, so it follows it again when it comes
  /// back.
  Future<void> _leaveToGoal(String wallet, Money saved) async {
    final goal =
        await (_goals()
              ..where((g) => g.walletId.equals(wallet) & g.doneDay.isNull())
              ..limit(1))
            .getSingleOrNull();
    if (goal == null) return;
    await (db.update(db.goals)..where((g) => g.id.equals(goal.id))).write(
      GoalsCompanion(
        saved: Value(saved.isNegative ? 0 : saved.satang),
        updatedAt: Value(_now()),
      ),
    );
  }

  /// Takes back [mergeWallet]. What was moved on or changed since then stays
  /// as it is.
  Future<void> unmergeWallet(WalletMerge done) => db.transaction(() async {
    final all = await _wallets().get();
    if (all.any((w) => w.id == done.from) ||
        !all.any((w) => w.id == done.into)) {
      return;
    }
    await _setWalletDeleted(done.from, null);
    await _moveWallet(done, done.into, done.from, deletedAt: null);
    await _addToOpening(done.into, -done.opening);
    // It is in the wallet again, so it is not kept beside it as well.
    await _leaveToGoal(done.from, Money.zero);
  });

  Future<void> _moveWallet(
    WalletMerge m,
    String old,
    String to, {
    required DateTime? deletedAt,
  }) async {
    final wallet = Value(to);
    final at = Value(_now());
    final gone = Value(deletedAt);
    await _inParts(m.out, (part) async {
      await (db.update(db.entries)
            ..where((e) => e.id.isIn(part) & e.walletId.equals(old)))
          .write(EntriesCompanion(walletId: wallet, updatedAt: at));
    });
    await _inParts(m.incoming, (part) async {
      await (db.update(db.entries)
            ..where((e) => e.id.isIn(part) & e.toWalletId.equals(old)))
          .write(EntriesCompanion(toWalletId: wallet, updatedAt: at));
    });
    await _inParts(m.between, (part) async {
      await (db.update(db.entries)..where((e) => e.id.isIn(part))).write(
        EntriesCompanion(deletedAt: gone, updatedAt: at),
      );
    });
    await (db.update(db.repeats)
          ..where((r) => r.id.isIn(m.repeatsOut) & r.walletId.equals(old)))
        .write(RepeatsCompanion(walletId: wallet, updatedAt: at));
    await (db.update(db.repeats)
          ..where((r) => r.id.isIn(m.repeatsIn) & r.toWalletId.equals(old)))
        .write(RepeatsCompanion(toWalletId: wallet, updatedAt: at));
    await (db.update(db.repeats)..where((r) => r.id.isIn(m.repeatsBetween)))
        .write(RepeatsCompanion(deletedAt: gone, updatedAt: at));
    await (db.update(db.plans)
          ..where((p) => p.id.isIn(m.plans) & p.walletId.equals(old)))
        .write(PlansCompanion(walletId: wallet, updatedAt: at));
  }

  Future<void> _addToOpening(String id, int satang) => db.customUpdate(
    'UPDATE wallets SET opening = opening + ?1 WHERE id = ?2',
    variables: [Variable(satang), Variable(id)],
    updates: {db.wallets},
  );

  // ------------------------------------------------------------- categories

  /// All categories in the user's order, hidden ones included.
  Stream<List<CategoryRow>> watchCategories() => _categories().watch();

  SimpleSelectStatement<$CategoriesTable, CategoryRow> _categories() =>
      db.select(db.categories)
        ..where((c) => c.deletedAt.isNull())
        ..orderBy([
          (c) => OrderingTerm(expression: c.position),
          (c) => OrderingTerm(expression: c.createdAt),
        ]);

  Future<String> addCategory({
    required String name,
    required EntryKind kind,
    required String icon,
    TaxKind? tax,
  }) async {
    final id = _uuid.v7();
    final now = _now();
    await db.transaction(() async {
      final last = await db
          .customSelect(
            'SELECT COALESCE(MAX(position), -1) AS p FROM categories',
          )
          .getSingle();
      await db
          .into(db.categories)
          .insert(
            CategoriesCompanion.insert(
              id: id,
              name: Value(name),
              kind: kind,
              icon: icon,
              position: last.read<int>('p') + 1,
              tax: Value(tax),
              createdAt: now,
              updatedAt: now,
            ),
          );
    });
    return id;
  }

  /// Puts the categories of one kind in the order of [ids]. Those that are not
  /// among them come after.
  Future<void> arrangeCategories(EntryKind kind, List<String> ids) =>
      db.transaction(() async {
        final all = [
          for (final c in await _categories().get())
            if (c.kind == kind) c,
        ];
        final now = _now();
        final order = [
          ...ids,
          for (final c in all)
            if (!ids.contains(c.id)) c.id,
        ];
        final old = {for (final c in all) c.id: c.position};
        await db.batch((b) {
          for (final (i, id) in order.indexed) {
            if (old[id] == i) continue;
            b.update(
              db.categories,
              CategoriesCompanion(position: Value(i), updatedAt: Value(now)),
              where: (c) => c.id.equals(id) & c.kind.equalsValue(kind),
            );
          }
        });
      });

  /// What is left out stays as it is. [tax] is wrapped, because a category can
  /// also stop counting for tax.
  Future<void> changeCategory(
    String id, {
    String? name,
    String? icon,
    bool? hidden,
    ({TaxKind? kind})? tax,
  }) => (db.update(db.categories)..where((c) => c.id.equals(id))).write(
    CategoriesCompanion(
      name: Value.absentIfNull(name),
      icon: Value.absentIfNull(icon),
      hidden: Value.absentIfNull(hidden),
      tax: tax == null ? const Value.absent() : Value(tax.kind),
      updatedAt: Value(_now()),
    ),
  );

  /// How many entries, recurring entries and plans a category has, and
  /// whether there is a budget for it.
  Future<({int entries, bool budget})> categoryUses(String id) async {
    final row = await db
        .customSelect(
          '''
          SELECT (SELECT COUNT(*) FROM entries
                  WHERE deleted_at IS NULL AND category_id = ?1)
               + (SELECT COUNT(*) FROM repeats
                  WHERE deleted_at IS NULL AND category_id = ?1)
               + (SELECT COUNT(*) FROM plans
                  WHERE deleted_at IS NULL AND category_id = ?1) AS entries,
            EXISTS (SELECT 1 FROM budgets
                    WHERE deleted_at IS NULL AND category_id = ?1) AS budget
          ''',
          variables: [Variable(id)],
        )
        .getSingle();
    return (
      entries: row.read<int>('entries'),
      budget: row.read<bool>('budget'),
    );
  }

  /// Deletes a category and its budget. What is in it moves to [into], which
  /// may be null for no category.
  Future<CategoryMerge> mergeCategory(String from, String? into) =>
      db.transaction(() async {
        Future<List<String>> ids(String table) async => [
          for (final row
              in await db
                  .customSelect(
                    'SELECT id FROM $table'
                    ' WHERE deleted_at IS NULL AND category_id = ?1',
                    variables: [Variable(from)],
                  )
                  .get())
            row.read('id'),
        ];
        final all = await _categories().get();
        final category = all.where((c) => c.id == from).firstOrNull;
        if (category == null ||
            from == into ||
            (into != null &&
                !all.any((c) => c.id == into && c.kind == category.kind))) {
          throw StateError('these categories cannot become one');
        }
        final done = CategoryMerge._(
          from: from,
          into: into,
          kind: category.kind,
          entries: await ids('entries'),
          repeats: await ids('repeats'),
          // Plans are always spending.
          plans: category.kind == EntryKind.expense
              ? await ids('plans')
              : const [],
          budget: (await ids('budgets')).isNotEmpty,
        );
        await _moveCategory(done, from, into, deletedAt: _now());
        return done;
      });

  /// Takes back [mergeCategory]. What was changed since then stays as it is.
  Future<void> unmergeCategory(CategoryMerge done) => db.transaction(() async {
    final all = await _categories().get();
    if (all.any((c) => c.id == done.from)) return;
    await _moveCategory(done, done.into, done.from, deletedAt: null);
  });

  Future<void> _moveCategory(
    CategoryMerge m,
    String? old,
    String? to, {
    required DateTime? deletedAt,
  }) async {
    final category = Value(to);
    final gone = Value(deletedAt);
    final at = Value(_now());
    await _inParts(
      m.entries,
      (part) =>
          (db.update(db.entries)..where(
                (e) =>
                    e.id.isIn(part) &
                    e.categoryId.equalsNullable(old) &
                    e.kind.equalsValue(m.kind),
              ))
              .write(EntriesCompanion(categoryId: category, updatedAt: at)),
    );
    await _inParts(
      m.repeats,
      (part) =>
          (db.update(db.repeats)..where(
                (r) =>
                    r.id.isIn(part) &
                    r.categoryId.equalsNullable(old) &
                    r.kind.equalsValue(m.kind),
              ))
              .write(RepeatsCompanion(categoryId: category, updatedAt: at)),
    );
    await _inParts(
      m.plans,
      (part) =>
          (db.update(db.plans)..where(
                (p) => p.id.isIn(part) & p.categoryId.equalsNullable(old),
              ))
              .write(PlansCompanion(categoryId: category, updatedAt: at)),
    );
    if (m.budget) {
      await (db.update(db.budgets)..where((b) => b.id.equals(m.from))).write(
        BudgetsCompanion(deletedAt: gone, updatedAt: at),
      );
    }
    await (db.update(db.categories)..where((c) => c.id.equals(m.from))).write(
      CategoriesCompanion(deletedAt: gone, updatedAt: at),
    );
  }

  // ---------------------------------------------------------------- entries

  Future<String> addEntry(EntryDraft draft) =>
      draft.attachments.isEmpty && draft.slipId == null
      ? _addEntry(draft)
      : db.transaction(() async {
          final id = await _addEntry(draft);
          await addAttachments(id, draft.attachments);
          if (draft.slipId case final slip?) {
            await _fileSlip(slip, id, draft.slipReference);
          }
          return id;
        });

  Future<String> _addEntry(EntryDraft draft) async {
    final id = _uuid.v7();
    await db
        .into(db.entries)
        .insert(
          _columns(draft).copyWith(
            id: Value(id),
            planId: Value(draft.planId),
            personId: Value(draft.personId),
            createdAt: Value(_now()),
          ),
        );
    return id;
  }

  /// Writes down the difference between what is [actual]ly in a wallet and its
  /// balance. Null when there is none.
  Future<({String id, Money change})?> correctBalance(
    String walletId,
    Money actual,
  ) => db.transaction(() async {
    final wallets = await _wallets().get();
    final change = actual - wallets.firstWhere((w) => w.id == walletId).balance;
    if (change.isZero) return null;
    final id = await addEntry(
      EntryDraft(
        kind: change.isNegative
            ? EntryKind.correctionDown
            : EntryKind.correctionUp,
        amount: change.abs,
        walletId: walletId,
        happenedAt: _now(),
      ),
    );
    return (id: id, change: change);
  });

  /// Saves them all or none. Returns their ids, in the same order. What they
  /// have in common is pictured with the first. [slipId] and [slipReference]
  /// as in [EntryDraft].
  Future<List<String>> addEntries(
    List<EntryDraft> drafts, {
    List<NewAttachment> attachments = const [],
    String? slipId,
    SlipReference? slipReference,
  }) => db.transaction(() async {
    final ids = [for (final d in drafts) await addEntry(d)];
    if (ids.isNotEmpty) await addAttachments(ids.first, attachments);
    if (slipId != null && ids.isNotEmpty) {
      await _fileSlip(slipId, ids.first, slipReference);
    }
    return ids;
  });

  Future<void> changeEntry(String id, EntryDraft draft) => (db.update(
    db.entries,
  )..where((e) => e.id.equals(id))).write(_columns(draft));

  Future<void> deleteEntry(String id) => _setDeleted(id, _now());

  Future<void> restoreEntry(String id) => _setDeleted(id, null);

  /// Deletes several at once. Returns those that were still there, which is
  /// what [restoreEntries] has to bring back.
  Future<List<String>> deleteEntries(Iterable<String> ids) =>
      db.transaction(() async {
        final now = _now();
        final gone = <String>[];
        await _inParts(ids.toList(), (part) async {
          final rows =
              await (db.update(db.entries)
                    ..where((e) => e.id.isIn(part) & e.deletedAt.isNull()))
                  .writeReturning(
                    EntriesCompanion(
                      deletedAt: Value(now),
                      updatedAt: Value(now),
                    ),
                  );
          gone.addAll(rows.map((e) => e.id));
        });
        return gone;
      });

  Future<void> restoreEntries(List<String> ids) => db.transaction(
    () => _inParts(
      ids,
      (part) => (db.update(db.entries)..where((e) => e.id.isIn(part))).write(
        EntriesCompanion(
          deletedAt: const Value(null),
          updatedAt: Value(_now()),
        ),
      ),
    ),
  );

  /// SQLite takes only so many values in one question.
  static Future<void> _inParts(
    List<String> ids,
    Future<void> Function(List<String> part) run,
  ) async {
    for (var i = 0; i < ids.length; i += 5000) {
      await run(ids.skip(i).take(5000).toList());
    }
  }

  /// Every entry that fits, however many there are.
  Future<Set<String>> entryIds(EntryFilter filter) async {
    final id = db.entries.id;
    final query = db.selectOnly(db.entries)
      ..addColumns([id])
      ..where(_matches(db.entries, filter));
    return {for (final row in await query.get()) row.read(id)!};
  }

  Future<void> _setDeleted(String id, DateTime? at) =>
      (db.update(db.entries)..where((e) => e.id.equals(id))).write(
        EntriesCompanion(deletedAt: Value(at), updatedAt: Value(_now())),
      );

  EntriesCompanion _columns(EntryDraft d) {
    final transfer = d.kind == EntryKind.transfer;
    return EntriesCompanion(
      kind: Value(d.kind),
      amount: Value(d.amount.satang),
      walletId: Value(d.walletId),
      toWalletId: Value(transfer ? d.toWalletId : null),
      categoryId: Value(transfer ? null : d.categoryId),
      note: Value(d.note.trim()),
      happenedAt: Value(d.happenedAt),
      day: Value((d.day ?? Day.of(d.happenedAt)).number),
      tax: Value(d.tax),
      withheld: Value(
        d.kind == EntryKind.income && !(d.withheld?.isZero ?? true)
            ? d.withheld!.satang
            : null,
      ),
      updatedAt: Value(_now()),
    );
  }

  Expression<bool> _matches($EntriesTable e, EntryFilter f) => Expression.and([
    e.deletedAt.isNull(),
    e.day.isBetweenValues(f.range.from.number, f.range.to.number),
    if (f.kind case final kind?) e.kind.equalsValue(kind),
    if (f.walletId case final id?)
      e.walletId.equals(id) | e.toWalletId.equals(id),
    if (f.categoryId case final id?) e.categoryId.equals(id),
    if (f.personId case final id?) e.personId.equals(id),
    if (f.withSlip) _hasSlip(e),
    for (final word in f.words) _fits(e, word),
  ]);

  Expression<bool> _fits($EntriesTable e, SearchWord word) => Expression.or([
    // Not LIKE, where % and _ in what the user typed would mean something.
    FunctionCallExpression<int>('instr', [
      e.note.lower(),
      Variable(_lower(word.text)),
    ]).isBiggerThanValue(0),
    if (word.amounts case (:final from, :final to))
      e.amount.isBetweenValues(from.satang, to.satang),
    if (word.reference case final text?) e.id.isInQuery(_withReference(text)),
    if (word.categoryIds.isNotEmpty) e.categoryId.isIn(word.categoryIds),
    if (word.walletIds.isNotEmpty) ...[
      e.walletId.isIn(word.walletIds),
      e.toWalletId.isIn(word.walletIds),
    ],
    if (word.kinds.isNotEmpty) e.kind.isInValues(word.kinds),
  ]);

  /// Whether one of its pictures is a payment slip.
  Expression<bool> _hasSlip($EntriesTable e) => existsQuery(
    db.select(db.attachments)..where(
      (a) =>
          a.entryId.equalsExp(e.id) &
          a.deletedAt.isNull() &
          // Not every slip has a reference.
          (a.reference.isNotNull() |
              a.file.isInQuery(
                db.selectOnly(db.slips)..addColumns([db.slips.file]),
              )),
    ),
  );

  /// The entries with a slip that has [text] in its reference, as it is shown.
  BaseSelectStatement<Object?> _withReference(String text) {
    final a = db.attachments;
    return db.selectOnly(a)
      ..addColumns([a.entryId])
      ..where(
        a.deletedAt.isNull() &
            FunctionCallExpression<int>('instr', [
              FunctionCallExpression<String>('replace', [
                a.reference,
                const Constant(SlipReference.bill),
                const Constant(''),
              ]).lower(),
              Variable(_lower(text)),
            ]).isBiggerThanValue(0),
      );
  }

  /// Small letters the way SQLite makes them: only A to Z.
  static String _lower(String text) =>
      text.replaceAllMapped(RegExp('[A-Z]+'), (m) => m[0]!.toLowerCase());

  /// The category that the last entry of [kind] with this [note] has. Null
  /// when there is none, or when it is hidden by now.
  Future<String?> categoryForNote(String note, EntryKind kind) async {
    final text = note.trim();
    if (text.isEmpty) return null;
    final e = db.entries;
    final c = db.categories;
    final row =
        await (db.select(e).join([innerJoin(c, c.id.equalsExp(e.categoryId))])
              ..where(
                e.deletedAt.isNull() &
                    e.kind.equalsValue(kind) &
                    e.note.lower().equals(_lower(text)),
              )
              ..orderBy([
                OrderingTerm.desc(e.day),
                OrderingTerm.desc(e.happenedAt),
                OrderingTerm.desc(e.id),
              ])
              ..limit(1))
            .getSingleOrNull();
    final category = row?.readTable(c);
    return category == null || category.hidden || category.deletedAt != null
        ? null
        : category.id;
  }

  /// Newest first, at most [limit]. Or those with the largest amounts first.
  /// [taxed] takes only those that may count for tax.
  Stream<List<Entry>> watchEntries(
    EntryFilter filter, {
    required int limit,
    bool largest = false,
    bool taxed = false,
  }) => _entriesWhere(
    taxed
        ? _matches(db.entries, filter) &
              (db.entries.tax.isNotNull() | db.categories.tax.isNotNull())
        : _matches(db.entries, filter),
    limit: limit,
    largest: largest,
  ).watch();

  Selectable<Entry> _entriesWhere(
    Expression<bool> where, {
    required int limit,
    bool largest = false,
  }) {
    final from = db.alias(db.wallets, 'f');
    final to = db.alias(db.wallets, 't');
    final attached = existsQuery(
      db.select(db.attachments)..where(
        (a) => a.entryId.equalsExp(db.entries.id) & a.deletedAt.isNull(),
      ),
    );
    final slip = _hasSlip(db.entries);
    final query =
        db.select(db.entries).join([
            innerJoin(from, from.id.equalsExp(db.entries.walletId)),
            leftOuterJoin(to, to.id.equalsExp(db.entries.toWalletId)),
            leftOuterJoin(
              db.categories,
              db.categories.id.equalsExp(db.entries.categoryId),
            ),
          ])
          ..where(where)
          ..orderBy([
            if (largest) OrderingTerm.desc(db.entries.amount),
            OrderingTerm.desc(db.entries.day),
            OrderingTerm.desc(db.entries.happenedAt),
            OrderingTerm.desc(db.entries.id),
          ])
          ..limit(limit)
          ..addColumns([attached, slip]);
    return query.map(
      (r) => Entry(
        row: r.readTable(db.entries),
        wallet: r.readTable(from),
        toWallet: r.readTableOrNull(to),
        category: r.readTableOrNull(db.categories),
        attached: r.read(attached) ?? false,
        slip: r.read(slip) ?? false,
      ),
    );
  }

  /// Income and expense per day. Days without either are left out.
  Stream<Map<Day, Totals>> watchDays(EntryFilter filter) {
    final e = db.entries;
    final income = e.amount.sum(filter: e.kind.equalsValue(EntryKind.income));
    final expense = e.amount.sum(filter: e.kind.equalsValue(EntryKind.expense));
    final query = db.selectOnly(e)
      ..addColumns([e.day, income, expense])
      ..where(_matches(e, filter))
      ..groupBy([e.day]);
    return query.watch().map(
      (rows) => {
        for (final r in rows)
          Day(r.read(e.day)!): (
            income: Money(r.read(income) ?? 0),
            expense: Money(r.read(expense) ?? 0),
          ),
      },
    );
  }

  /// Income and expense of every month that has either, the oldest first.
  Stream<Map<Month, Totals>> watchMonths() => db
      .customSelect(
        '''
        SELECT day / 100 AS month,
          SUM(CASE kind WHEN 'income' THEN amount ELSE 0 END) AS income,
          SUM(CASE kind WHEN 'expense' THEN amount ELSE 0 END) AS expense
        FROM entries
        WHERE deleted_at IS NULL AND kind IN ('income', 'expense')
        GROUP BY month ORDER BY month
        ''',
        readsFrom: {db.entries},
      )
      .watch()
      .map(
        (rows) => {
          for (final r in rows)
            Month(r.read<int>('month')): (
              income: Money(r.read<int>('income')),
              expense: Money(r.read<int>('expense')),
            ),
        },
      );

  /// Everything that fits, however many there are.
  Stream<Sum> watchSum(EntryFilter filter) {
    final e = db.entries;
    final count = e.id.count();
    final income = e.amount.sum(filter: e.kind.equalsValue(EntryKind.income));
    final expense = e.amount.sum(filter: e.kind.equalsValue(EntryKind.expense));
    final query = db.selectOnly(e)
      ..addColumns([count, income, expense])
      ..where(_matches(e, filter));
    return query.watchSingle().map(
      (r) => (
        count: r.read(count) ?? 0,
        income: Money(r.read(income) ?? 0),
        expense: Money(r.read(expense) ?? 0),
      ),
    );
  }

  /// Everything that came into a wallet and left it, transfers and loan money
  /// included. Corrections are not: no money moved.
  Stream<({Money came, Money went})> watchFlow(String id, DayRange range) => db
      .customSelect(
        '''
        SELECT
          SUM(CASE WHEN to_wallet_id = ?1 OR kind IN ('income', 'debtIn')
              THEN amount ELSE 0 END) AS came,
          SUM(CASE WHEN wallet_id = ?1 AND kind IN ('expense', 'transfer', 'debtOut')
              THEN amount ELSE 0 END) AS went
        FROM entries
        WHERE deleted_at IS NULL AND (wallet_id = ?1 OR to_wallet_id = ?1)
          AND day BETWEEN ?2 AND ?3
        ''',
        variables: [
          Variable(id),
          Variable(range.from.number),
          Variable(range.to.number),
        ],
        readsFrom: {db.entries},
      )
      .watchSingle()
      .map(
        (r) => (
          came: Money(r.read<int?>('came') ?? 0),
          went: Money(r.read<int?>('went') ?? 0),
        ),
      );

  /// Income and expense added up over a whole period.
  Stream<Totals> watchTotals(DayRange range) =>
      watchSum(EntryFilter(range: range))
          .map((sum) => (income: sum.income, expense: sum.expense));

  /// How much went to each category, largest first. Null is "no category".
  Stream<List<CategoryTotal>> watchCategoryTotals(
    EntryKind kind,
    DayRange range,
  ) {
    final e = db.entries;
    final total = e.amount.sum();
    final query =
        db.select(e).join([
            leftOuterJoin(
              db.categories,
              db.categories.id.equalsExp(e.categoryId),
            ),
          ])
          ..addColumns([total])
          ..where(_matches(e, EntryFilter(kind: kind, range: range)))
          ..groupBy([e.categoryId])
          ..orderBy([OrderingTerm.desc(total)]);
    return query.watch().map(
      (rows) => [
        for (final r in rows)
          (
            category: r.readTableOrNull(db.categories),
            total: Money(r.read(total) ?? 0),
          ),
      ],
    );
  }

  // ---------------------------------------------------------------- budgets

  /// Every budget with what was spent in [month], the one for everything
  /// first, the others in the order of their categories.
  Stream<List<Budget>> watchBudgets(DayRange month) => db
      .customSelect(
        '''
        SELECT c.*, b.amount AS budget_limit,
          COALESCE((SELECT SUM(e.amount) FROM entries e
                    WHERE e.deleted_at IS NULL AND e.kind = 'expense'
                      AND e.day BETWEEN ?1 AND ?2
                      AND (b.category_id IS NULL OR e.category_id = b.category_id)), 0)
          AS budget_spent
        FROM budgets b LEFT JOIN categories c ON c.id = b.category_id
        WHERE b.deleted_at IS NULL
        ORDER BY b.category_id IS NOT NULL, c.position, c.created_at
        ''',
        variables: [Variable(month.from.number), Variable(month.to.number)],
        readsFrom: {db.budgets, db.categories, db.entries},
      )
      .watch()
      .map(
        (rows) => [
          for (final r in rows)
            Budget(
              category: r.data['id'] == null ? null : db.categories.map(r.data),
              limit: Money(r.read('budget_limit')),
              spent: Money(r.read('budget_spent')),
            ),
        ],
      );

  /// Null as [categoryId] is the budget for everything. Null as [limit]
  /// removes it.
  Future<void> setBudget(String? categoryId, Money? limit) async {
    final id = categoryId ?? 'all';
    final now = _now();
    if (limit == null) {
      await (db.update(db.budgets)..where((b) => b.id.equals(id))).write(
        BudgetsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
      return;
    }
    await db
        .into(db.budgets)
        .insert(
          BudgetsCompanion.insert(
            id: id,
            categoryId: Value(categoryId),
            amount: limit.satang,
            createdAt: now,
            updatedAt: now,
          ),
          onConflict: DoUpdate(
            (_) => BudgetsCompanion(
              amount: Value(limit.satang),
              updatedAt: Value(now),
              deletedAt: const Value(null),
            ),
          ),
        );
  }

  // ---------------------------------------------------------------- repeats

  /// Everything that comes back, what is due first on top.
  Stream<List<Repeat>> watchRepeats() {
    final from = db.alias(db.wallets, 'f');
    final to = db.alias(db.wallets, 't');
    final r = db.repeats;
    final query =
        db.select(r).join([
            innerJoin(from, from.id.equalsExp(r.walletId)),
            leftOuterJoin(to, to.id.equalsExp(r.toWalletId)),
            leftOuterJoin(
              db.categories,
              db.categories.id.equalsExp(r.categoryId),
            ),
          ])
          ..where(r.deletedAt.isNull())
          ..orderBy([
            OrderingTerm.asc(r.nextDay),
            OrderingTerm.asc(r.createdAt),
            OrderingTerm.asc(r.id),
          ]);
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          Repeat(
            row: row.readTable(r),
            wallet: row.readTable(from),
            toWallet: row.readTableOrNull(to),
            category: row.readTableOrNull(db.categories),
          ),
      ],
    );
  }

  Future<String> addRepeat(RepeatDraft draft) async {
    final id = _uuid.v7();
    await db
        .into(db.repeats)
        .insert(
          _repeatColumns(draft).copyWith(
            id: Value(id),
            firstDay: Value(draft.next.number),
            createdAt: Value(_now()),
          ),
        );
    return id;
  }

  /// Keeps counting from the same first day, unless the days themselves are
  /// changed.
  Future<void> changeRepeat(RepeatRow old, RepeatDraft draft) {
    final same = draft.next.number == old.nextDay && draft.rhythm == old.rhythm;
    return (db.update(db.repeats)..where((r) => r.id.equals(old.id))).write(
      _repeatColumns(draft).copyWith(
        firstDay: same ? const Value.absent() : Value(draft.next.number),
      ),
    );
  }

  RepeatsCompanion _repeatColumns(RepeatDraft d) {
    final transfer = d.kind == EntryKind.transfer;
    return RepeatsCompanion(
      kind: Value(d.kind),
      amount: Value(d.amount.satang),
      walletId: Value(d.walletId),
      toWalletId: Value(transfer ? d.toWalletId : null),
      categoryId: Value(transfer ? null : d.categoryId),
      note: Value(d.note.trim()),
      rhythm: Value(d.rhythm),
      nextDay: Value(d.next.number),
      remindDays: Value(d.remindDays),
      updatedAt: Value(_now()),
    );
  }

  Future<void> deleteRepeat(String id) => _setRepeatDeleted(id, _now());

  Future<void> restoreRepeat(String id) => _setRepeatDeleted(id, null);

  Future<void> _setRepeatDeleted(String id, DateTime? at) =>
      (db.update(db.repeats)..where((r) => r.id.equals(id))).write(
        RepeatsCompanion(deletedAt: Value(at), updatedAt: Value(_now())),
      );

  /// Adds the entry and moves on to the next day, or does neither. Null when
  /// this day was already dealt with, such as by a second tap.
  Future<String?> confirmRepeat(Repeat repeat, EntryDraft draft) =>
      db.transaction(
        () async => await skipRepeat(repeat) ? addEntry(draft) : null,
      );

  /// Moves on to the next day without an entry. False when this day was
  /// already dealt with.
  Future<bool> skipRepeat(Repeat repeat) async {
    final row = repeat.row;
    final changed =
        await (db.update(db.repeats)..where(
              (r) =>
                  r.id.equals(row.id) &
                  r.nextDay.equals(row.nextDay) &
                  r.deletedAt.isNull(),
            ))
            .write(
              RepeatsCompanion(
                nextDay: Value(
                  row.rhythm.after(Day(row.firstDay), repeat.next).number,
                ),
                updatedAt: Value(_now()),
              ),
            );
    return changed > 0;
  }

  /// Takes back [confirmRepeat] or [skipRepeat]: it waits again for the day
  /// it was on.
  Future<void> reopenRepeat(Repeat repeat, {String? entryId}) => db.transaction(
    () async {
      if (entryId != null) await deleteEntry(entryId);
      await (db.update(db.repeats)..where((r) => r.id.equals(repeat.id))).write(
        RepeatsCompanion(
          firstDay: Value(repeat.row.firstDay),
          nextDay: Value(repeat.row.nextDay),
          updatedAt: Value(_now()),
        ),
      );
    },
  );

  // ------------------------------------------------------------------ plans

  /// All plans, those with something left to pay first, then the newest.
  Stream<List<Plan>> watchPlans() {
    final p = db.plans;
    final query =
        db.select(p).join([
            innerJoin(db.wallets, db.wallets.id.equalsExp(p.walletId)),
            leftOuterJoin(
              db.categories,
              db.categories.id.equalsExp(p.categoryId),
            ),
          ])
          ..where(p.deletedAt.isNull())
          ..orderBy([OrderingTerm.desc(p.createdAt), OrderingTerm.asc(p.id)]);
    return query.watch().map((rows) {
      final plans = [
        for (final row in rows)
          Plan(
            row: row.readTable(p),
            wallet: row.readTable(db.wallets),
            category: row.readTableOrNull(db.categories),
          ),
      ];
      // Stable, so the newest stay first within both.
      return [
        ...plans.where((p) => !p.finished),
        ...plans.where((p) => p.finished),
      ];
    });
  }

  /// Saves a new plan. A down payment from [downFrom] is spending today. A
  /// loan that came into [receivedInto] is there from today, neither as
  /// income nor as spending.
  Future<String> addPlan(
    PlanDraft draft, {
    String? downFrom,
    String? receivedInto,
  }) => db.transaction(() async {
    final id = _uuid.v7();
    final now = _now();
    await db
        .into(db.plans)
        .insert(
          _planColumns(draft).copyWith(
            id: Value(id),
            done: Value(draft.done),
            createdAt: Value(now),
          ),
        );
    if (downFrom != null && !draft.down.isZero) {
      await addEntry(
        EntryDraft(
          kind: EntryKind.expense,
          amount: draft.down,
          walletId: downFrom,
          categoryId: draft.categoryId,
          note: draft.name.trim(),
          planId: id,
          happenedAt: now,
        ),
      );
    }
    if (receivedInto != null && draft.kind.isLoan) {
      await addEntry(
        EntryDraft(
          kind: EntryKind.debtIn,
          amount: draft.price,
          walletId: receivedInto,
          note: draft.name.trim(),
          planId: id,
          happenedAt: now,
        ),
      );
    }
    return id;
  });

  /// Writes the terms again from the first piece. Once a plan was paid extra
  /// or off, only its name, category, wallet and reminder change.
  Future<void> changePlan(PlanRow old, PlanDraft draft) {
    final columns = _planColumns(draft);
    return (db.update(db.plans)..where((p) => p.id.equals(old.id))).write(
      rebased(old)
          ? PlansCompanion(
              kind: columns.kind,
              name: columns.name,
              walletId: columns.walletId,
              categoryId: columns.categoryId,
              remindDays: columns.remindDays,
              updatedAt: columns.updatedAt,
            )
          : columns.copyWith(done: Value(draft.done)),
    );
  }

  PlansCompanion _planColumns(PlanDraft d) => PlansCompanion(
    kind: Value(d.kind),
    name: Value(d.name.trim()),
    walletId: Value(d.walletId),
    categoryId: Value(d.categoryId),
    price: Value(d.price.satang),
    down: Value(d.down.satang),
    interest: Value(d.terms.interest),
    rate: Value(d.terms.rate),
    firstDay: Value(d.firstDay.number),
    fromPiece: const Value(1),
    principal: Value(d.terms.principal.satang),
    months: Value(d.terms.months),
    payment: Value(d.terms.payment?.satang),
    remindDays: Value(d.remindDays),
    updatedAt: Value(_now()),
  );

  Future<void> deletePlan(String id) => _setPlanDeleted(id, _now());

  Future<void> restorePlan(String id) => _setPlanDeleted(id, null);

  Future<void> _setPlanDeleted(String id, DateTime? at) =>
      (db.update(db.plans)..where((p) => p.id.equals(id))).write(
        PlansCompanion(deletedAt: Value(at), updatedAt: Value(_now())),
      );

  /// Writes down the next piece as [drafts], see [Plan.drafts]. Null when it
  /// was already, such as by a second tap.
  Future<PlanUndo?> payPiece(Plan plan, List<EntryDraft> drafts) =>
      _changePlan(plan, PlansCompanion(done: Value(plan.row.done + 1)), drafts);

  /// Pays extra off what is still borrowed: all of [drafts] together, see
  /// [Plan.payment]. The pieces stay as big and end sooner, or with
  /// [keepMonths] they become smaller. Paying all that is left is [payOff].
  Future<PlanUndo?> payExtra(
    Plan plan,
    List<EntryDraft> drafts, {
    required bool keepMonths,
  }) {
    final extra = drafts.fold(Money.zero, (sum, d) => sum + d.amount);
    final terms = plan.afterExtra(extra, keepMonths: keepMonths);
    if (terms == null) {
      throw StateError('only part of a 0% or reducing plan can be paid extra');
    }
    return _changePlan(plan, _rebase(plan, terms, drafts), drafts);
  }

  /// Pays everything that is left with [drafts], which can be less than the
  /// pieces still to come when the lender takes interest off.
  Future<PlanUndo?> payOff(Plan plan, List<EntryDraft> drafts) {
    if (plan.finished || drafts.every((d) => d.amount.isZero)) {
      throw StateError('only a plan with pieces left can be paid off');
    }
    return _changePlan(
      plan,
      _rebase(plan, const Terms(principal: Money.zero, months: 0), drafts),
      drafts,
    );
  }

  /// New [terms] from the next piece on. The old ones are kept with what
  /// [drafts] paid, so the pieces paid on them still show.
  PlansCompanion _rebase(Plan plan, Terms terms, List<EntryDraft> drafts) {
    final row = plan.row;
    final paid = Era(
      from: row.fromPiece,
      until: row.done + 1,
      principal: Money(row.principal),
      months: row.months,
      payment: plan.terms.payment,
      paid: drafts.fold(Money.zero, (sum, d) => sum + d.amount),
      day:
          drafts.firstOrNull?.day ??
          Day.of(drafts.firstOrNull?.happenedAt ?? _now()),
    );
    return PlansCompanion(
      fromPiece: Value(row.done + 1),
      principal: Value(terms.principal.satang),
      months: Value(terms.months),
      payment: Value(terms.payment?.satang),
      earlier: Value(
        jsonEncode([
          for (final e in [...plan.eras, paid]) e.toJson(),
        ]),
      ),
    );
  }

  /// Changes the plan only if it is still as it was, and adds the entries.
  Future<PlanUndo?> _changePlan(
    Plan plan,
    PlansCompanion change,
    List<EntryDraft> drafts,
  ) => db.transaction(() async {
    final before = plan.row;
    final changed =
        await (db.update(db.plans)..where(
              (p) =>
                  p.id.equals(before.id) &
                  p.done.equals(before.done) &
                  p.fromPiece.equals(before.fromPiece) &
                  p.principal.equals(before.principal) &
                  p.deletedAt.isNull(),
            ))
            .write(change.copyWith(updatedAt: Value(_now())));
    if (changed == 0) return null;
    final entryIds = [
      for (final draft in drafts)
        await addEntry(
          EntryDraft(
            kind: draft.kind,
            amount: draft.amount,
            walletId: draft.walletId,
            categoryId: draft.categoryId,
            note: draft.note,
            planId: before.id,
            happenedAt: draft.happenedAt,
            day: draft.day,
          ),
        ),
    ];
    return (before: before, entryIds: entryIds);
  });

  /// Takes back [payPiece], [payExtra] or [payOff].
  Future<void> undoPlan(PlanUndo done) => db.transaction(() async {
    for (final id in done.entryIds) {
      await deleteEntry(id);
    }
    final b = done.before;
    await (db.update(db.plans)..where((p) => p.id.equals(b.id))).write(
      PlansCompanion(
        done: Value(b.done),
        fromPiece: Value(b.fromPiece),
        principal: Value(b.principal),
        months: Value(b.months),
        payment: Value(b.payment),
        earlier: Value(b.earlier),
        updatedAt: Value(_now()),
      ),
    );
  });

  // ----------------------------------------------------------------- people

  /// Everyone, those who owe or are owed first, then the newest.
  Stream<List<Person>> watchPeople() => db
      .customSelect(
        '''
        SELECT p.*,
          p.opening + COALESCE(SUM(CASE e.kind
            WHEN 'debtOut' THEN e.amount
            WHEN 'debtIn' THEN -e.amount
            ELSE 0 END), 0) AS owed,
          MAX(e.day) AS last_day,
          (SELECT l.wallet_id FROM entries l
            WHERE l.person_id = p.id AND l.deleted_at IS NULL
            ORDER BY l.day DESC, l.happened_at DESC, l.id DESC
            LIMIT 1) AS last_wallet
        FROM people p
        LEFT JOIN entries e ON e.person_id = p.id AND e.deleted_at IS NULL
        WHERE p.deleted_at IS NULL
        GROUP BY p.id
        ORDER BY p.created_at DESC, p.id DESC
        ''',
        readsFrom: {db.people, db.entries},
      )
      .watch()
      .map((rows) {
        final people = [
          for (final r in rows)
            Person(db.people.map(r.data), Money(r.read<int>('owed')), switch (r
                .readNullable<int>('last_day')) {
              final day? => Day(day),
              null => null,
            }, r.readNullable<String>('last_wallet')),
        ];
        // Stable, so the newest stay first within both.
        return [
          ...people.where((p) => !p.settled),
          ...people.where((p) => p.settled),
        ];
      });

  /// [opening] is what was owed before: above zero when they owe the user.
  Future<String> addPerson(String name, {Money opening = Money.zero}) async {
    final id = _uuid.v7();
    final now = _now();
    await db
        .into(db.people)
        .insert(
          PeopleCompanion.insert(
            id: id,
            name: name.trim(),
            opening: Value(opening.satang),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  Future<void> changePerson(String id, String name, {required Money opening}) =>
      (db.update(db.people)..where((p) => p.id.equals(id))).write(
        PeopleCompanion(
          name: Value(name.trim()),
          opening: Value(opening.satang),
          updatedAt: Value(_now()),
        ),
      );

  /// What went between them stays: it is money that moved.
  Future<void> deletePerson(String id) => _setPersonDeleted(id, _now());

  Future<void> restorePerson(String id) => _setPersonDeleted(id, null);

  Future<void> _setPersonDeleted(String id, DateTime? at) =>
      (db.update(db.people)..where((p) => p.id.equals(id))).write(
        PeopleCompanion(deletedAt: Value(at), updatedAt: Value(_now())),
      );

  // ----------------------------------------------------------------- assets

  /// Everything the user owns, what is worth the most first.
  Stream<List<Asset>> watchAssets() =>
      (db.select(db.assets)
            ..where((a) => a.deletedAt.isNull())
            ..orderBy([
              (a) => OrderingTerm.desc(a.value),
              (a) => OrderingTerm.asc(a.id),
            ]))
          .map(Asset.new)
          .watch();

  Future<String> addAsset(
    String name, {
    required AssetKind kind,
    required Money value,
  }) async {
    final id = _uuid.v7();
    final now = _now();
    await db
        .into(db.assets)
        .insert(
          AssetsCompanion.insert(
            id: id,
            kind: kind,
            name: name.trim(),
            value: value.satang,
            valuedDay: Day.of(now).number,
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  /// A new value counts from today. The old one keeps its day.
  Future<void> changeAsset(
    AssetRow old,
    String name, {
    required AssetKind kind,
    required Money value,
  }) {
    final now = _now();
    return (db.update(db.assets)..where((a) => a.id.equals(old.id))).write(
      AssetsCompanion(
        kind: Value(kind),
        name: Value(name.trim()),
        value: Value(value.satang),
        valuedDay: value.satang == old.value
            ? const Value.absent()
            : Value(Day.of(now).number),
        updatedAt: Value(now),
      ),
    );
  }

  Future<void> deleteAsset(String id) => _setAssetDeleted(id, _now());

  Future<void> restoreAsset(String id) => _setAssetDeleted(id, null);

  Future<void> _setAssetDeleted(String id, DateTime? at) =>
      (db.update(db.assets)..where((a) => a.id.equals(id))).write(
        AssetsCompanion(deletedAt: Value(at), updatedAt: Value(_now())),
      );

  // ------------------------------------------------------------------ goals

  /// Every goal, what is due first on top, then the oldest.
  Stream<List<GoalRow>> watchGoals() => _goals().watch();

  SimpleSelectStatement<$GoalsTable, GoalRow> _goals() => db.select(db.goals)
    ..where((g) => g.deletedAt.isNull())
    ..orderBy([
      (g) => OrderingTerm(expression: g.dueDay, nulls: NullsOrder.last),
      (g) => OrderingTerm.asc(g.createdAt),
      // Several can be written down within a second.
      (_) => OrderingTerm.asc(db.goals.rowId),
    ]);

  Future<String> addGoal(GoalDraft draft) async {
    final id = _uuid.v7();
    final now = _now();
    await db
        .into(db.goals)
        .insert(
          _goalColumns(draft).copyWith(id: Value(id), createdAt: Value(now)),
        );
    return id;
  }

  Future<void> changeGoal(String id, GoalDraft draft) => (db.update(
    db.goals,
  )..where((g) => g.id.equals(id))).write(_goalColumns(draft));

  GoalsCompanion _goalColumns(GoalDraft d) => GoalsCompanion(
    kind: Value(d.kind),
    name: Value(d.name.trim()),
    icon: Value(d.icon),
    target: Value(d.target.satang),
    saved: Value(d.walletId == null ? d.saved.satang : 0),
    walletId: Value(d.walletId),
    dueDay: Value(d.due?.number),
    updatedAt: Value(_now()),
  );

  /// Sets more aside for a goal, or less when [change] is below zero, but
  /// never less than nothing. Gives back how much it really changed.
  Future<Money> setAside(String id, Money change) => db.transaction(() async {
    final goal = await (db.select(
      db.goals,
    )..where((g) => g.id.equals(id))).getSingle();
    final sum = goal.saved + change.satang;
    final saved = sum < 0 ? 0 : sum;
    await (db.update(db.goals)..where((g) => g.id.equals(id))).write(
      GoalsCompanion(saved: Value(saved), updatedAt: Value(_now())),
    );
    return Money(saved - goal.saved);
  });

  /// What was set aside for it is free again.
  Future<void> finishGoal(String id) => _setGoalDone(id, Day.of(_now()));

  Future<void> reopenGoal(String id) => _setGoalDone(id, null);

  Future<void> _setGoalDone(String id, Day? day) =>
      (db.update(db.goals)..where((g) => g.id.equals(id))).write(
        GoalsCompanion(doneDay: Value(day?.number), updatedAt: Value(_now())),
      );

  /// Writes down what a wish cost, and finishes it.
  Future<String> buyGoal(String id, EntryDraft draft) =>
      db.transaction(() async {
        await finishGoal(id);
        return addEntry(draft);
      });

  /// Takes back [buyGoal].
  Future<void> unbuyGoal(String id, String entryId) => db.transaction(() async {
    await deleteEntry(entryId);
    await reopenGoal(id);
  });

  Future<void> deleteGoal(String id) => _setGoalDeleted(id, _now());

  Future<void> restoreGoal(String id) => _setGoalDeleted(id, null);

  Future<void> _setGoalDeleted(String id, DateTime? at) =>
      (db.update(db.goals)..where((g) => g.id.equals(id))).write(
        GoalsCompanion(deletedAt: Value(at), updatedAt: Value(_now())),
      );

  // ------------------------------------------------------------------- list

  /// What is on the list, the newest first. Ticked things are still on it.
  Stream<List<ItemRow>> watchItems() =>
      (db.select(db.listItems)
            ..where((i) => i.deletedAt.isNull())
            ..orderBy([
              (i) => OrderingTerm.desc(i.createdAt),
              // Several can be written down within a second.
              (_) => OrderingTerm.desc(db.listItems.rowId),
            ]))
          .watch();

  Future<String> addItem(String name, {Money? price}) async {
    final id = _uuid.v7();
    final now = _now();
    await db
        .into(db.listItems)
        .insert(
          ListItemsCompanion.insert(
            id: id,
            name: name.trim(),
            price: Value(price?.satang),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  Future<void> changeItem(String id, String name, {Money? price}) =>
      _writeItems(
        [id],
        ListItemsCompanion(
          name: Value(name.trim()),
          price: Value(price?.satang),
        ),
      );

  Future<void> tickItem(String id, {required bool ticked}) => _writeItems([
    id,
  ], ListItemsCompanion(tickedAt: Value(ticked ? _now() : null)));

  Future<void> deleteItems(List<String> ids) =>
      _writeItems(ids, ListItemsCompanion(deletedAt: Value(_now())));

  Future<void> restoreItems(List<String> ids) =>
      _writeItems(ids, const ListItemsCompanion(deletedAt: Value(null)));

  Future<void> _writeItems(List<String> ids, ListItemsCompanion change) =>
      (db.update(db.listItems)..where((i) => i.id.isIn(ids))).write(
        change.copyWith(updatedAt: Value(_now())),
      );

  /// Adds one entry for everything in [ids] and takes it off the list, or
  /// does neither.
  Future<String> buyItems(List<String> ids, EntryDraft draft) =>
      db.transaction(() async {
        await deleteItems(ids);
        return addEntry(draft);
      });

  /// Takes back [buyItems].
  Future<void> unbuyItems(List<String> ids, String entryId) =>
      db.transaction(() async {
        await deleteEntry(entryId);
        await restoreItems(ids);
      });

  // ------------------------------------------------------------ attachments

  /// The pictures of one entry, in the order they were added.
  Stream<List<AttachmentRow>> watchAttachments(String entryId) =>
      (db.select(db.attachments)
            ..where((a) => a.entryId.equals(entryId) & a.deletedAt.isNull())
            ..orderBy([(a) => OrderingTerm.asc(a.rowId)]))
          .watch();

  Future<void> addAttachments(String entryId, List<NewAttachment> added) =>
      db.transaction(() async {
        for (final a in added) {
          final now = _now();
          await db
              .into(db.attachments)
              .insert(
                AttachmentsCompanion.insert(
                  id: _uuid.v7(),
                  entryId: entryId,
                  file: a.file,
                  hash: a.hash,
                  createdAt: now,
                  updatedAt: now,
                ),
              );
        }
      });

  Future<void> deleteAttachment(String id) => _setAttachmentDeleted(id, _now());

  Future<void> restoreAttachment(String id) => _setAttachmentDeleted(id, null);

  Future<void> _setAttachmentDeleted(String id, DateTime? at) =>
      (db.update(db.attachments)..where((a) => a.id.equals(id))).write(
        AttachmentsCompanion(deletedAt: Value(at), updatedAt: Value(_now())),
      );

  // ------------------------------------------------------------------ slips

  /// The slips that wait, oldest first.
  Stream<List<SlipRow>> watchSlips() =>
      (db.select(db.slips)
            ..where((s) => s.deletedAt.isNull())
            ..orderBy([(s) => OrderingTerm.asc(s.rowId)]))
          .watch();

  /// Lets a slip wait, unless the same picture is waiting already. Returns the
  /// one that waits.
  Future<SlipRow> addSlip(NewSlip slip) => db.transaction(() async {
    final same = await (db.select(
      db.slips,
    )..where((s) => s.hash.equals(slip.hash) & s.deletedAt.isNull())).get();
    if (same.isNotEmpty) return same.first;
    final now = _now();
    return db
        .into(db.slips)
        .insertReturning(
          SlipsCompanion.insert(
            id: _uuid.v7(),
            file: slip.file,
            hash: slip.hash,
            name: Value(slip.name),
            savedAt: Value(slip.savedAt),
            createdAt: now,
            updatedAt: now,
          ),
        );
  });

  Future<void> deleteSlip(String id) => _setSlipDeleted(id, _now());

  /// What the picture [file] was called when it came as a slip. Null when it
  /// did not, or that is not known any more.
  Future<String?> slipName(String file) async {
    final rows =
        await (db.select(db.slips)
              ..where((s) => s.file.equals(file))
              ..limit(1))
            .get();
    return rows.firstOrNull?.name;
  }

  /// Takes a slip out of those that wait, because [entryId] is made from it.
  /// Fails when it does not wait any more, or it would count twice.
  Future<void> _fileSlip(
    String id,
    String entryId,
    SlipReference? reference,
  ) async {
    final now = _now();
    final filed =
        await (db.update(
          db.slips,
        )..where((s) => s.id.equals(id) & s.deletedAt.isNull())).writeReturning(
          SlipsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
        );
    if (filed.isEmpty) throw StateError('This slip does not wait any more');
    if (reference == null) return;
    await (db.update(db.attachments)..where(
          (a) => a.entryId.equals(entryId) & a.file.equals(filed.single.file),
        ))
        .write(AttachmentsCompanion(reference: Value(reference)));
  }

  /// How many attachments [readReferences] is done with. Their rows are only
  /// ever added, and a restored backup starts again.
  static const referencesRead = 'referencesRead';

  /// Finds the references of pictures that did not come as slips, with [read].
  /// Every picture is looked at once.
  Future<void> readReferences(
    Future<SlipReference?> Function(String file) read,
  ) async {
    Future<int> done() async =>
        int.tryParse((await preferences())[referencesRead] ?? '') ?? 0;
    final a = db.attachments;
    while (true) {
      final before = await done();
      final next =
          await (db.select(a).addColumns([a.rowId])
                ..where(a.rowId.isBiggerThanValue(before))
                ..orderBy([OrderingTerm.asc(a.rowId)])
                ..limit(1))
              .getSingleOrNull();
      if (next == null) return;
      final row = next.readTable(a);
      final found = row.reference == null ? await read(row.file) : null;
      await db.transaction(() async {
        // A backup was restored meanwhile: these are others now.
        final still =
            await (db.select(a)..where(
                  (a) =>
                      a.rowId.equals(next.read(a.rowId)!) & a.id.equals(row.id),
                ))
                .get();
        if (still.isEmpty || await done() != before) return;
        if (found != null) {
          await (db.update(
            a,
          )..where((a) => a.id.equals(row.id) & a.reference.isNull())).write(
            AttachmentsCompanion(
              reference: Value(found),
              updatedAt: Value(_now()),
            ),
          );
        }
        await setPreference(referencesRead, '${next.read(a.rowId)}');
      });
    }
  }

  /// The last entry made from the same picture.
  Selectable<Entry> samePicture(String hash) =>
      _pictured((a) => a.hash.equals(hash));

  /// The last entry made from a slip of the same payment.
  Selectable<Entry> samePayment(SlipReference reference) =>
      _pictured((a) => a.reference.equals(reference));

  Selectable<Entry> _pictured(
    Expression<bool> Function($AttachmentsTable) fit,
  ) {
    final a = db.attachments;
    return _last(
      (e) => e.id.isInQuery(
        db.selectOnly(a)
          ..addColumns([a.entryId])
          ..where(a.deletedAt.isNull() & fit(a)),
      ),
    );
  }

  /// How far apart two records of one payment can be. Who writes it down by
  /// hand does that a little later.
  static const _apart = Duration(minutes: 10);

  /// An entry of the same [amount] at about the same time. Not one whose QR
  /// had another [reference].
  Selectable<Entry> similarPayment(
    Money amount,
    DateTime at, {
    SlipReference? reference,
  }) {
    final from = at.subtract(_apart);
    final to = at.add(_apart);
    return _last(
      (e) => Expression.and([
        // Only to find it fast. The day can be that of another time zone.
        e.day.isBetweenValues(
          Day.of(from).plusDays(-1).number,
          Day.of(to).plusDays(1).number,
        ),
        e.amount.equals(amount.satang),
        e.happenedAt.isBetweenValues(from, to),
        e.kind.isInValues(const [
          EntryKind.expense,
          EntryKind.income,
          EntryKind.transfer,
        ]),
        if (reference?.exact ?? false)
          notExistsQuery(
            db.select(db.attachments)..where(
              (a) =>
                  a.entryId.equalsExp(e.id) &
                  a.deletedAt.isNull() &
                  a.reference.isNotNull() &
                  a.reference.like('${SlipReference.bill}%').not(),
            ),
          ),
      ]),
    );
  }

  /// The last one of the entries that are there and [fit].
  Selectable<Entry> _last(Expression<bool> Function($EntriesTable) fit) =>
      _entriesWhere(db.entries.deletedAt.isNull() & fit(db.entries), limit: 1);

  Future<void> restoreSlip(String id) => _setSlipDeleted(id, null);

  Future<void> _setSlipDeleted(String id, DateTime? at) =>
      (db.update(db.slips)..where((s) => s.id.equals(id))).write(
        SlipsCompanion(deletedAt: Value(at), updatedAt: Value(_now())),
      );

  /// Undoes making [entryIds] from a slip, which then waits again.
  Future<void> unfileSlip(String id, List<String> entryIds) =>
      db.transaction(() async {
        await deleteEntries(entryIds);
        await restoreSlip(id);
      });

  /// The files that are still needed: those of entries and slips that are
  /// there, and those deleted after [since], which may still be taken back.
  Future<Set<String>> neededFiles({required DateTime since}) async {
    final a = db.attachments;
    final e = db.entries;
    final rows =
        await (db.select(a).join([
              innerJoin(e, e.id.equalsExp(a.entryId)),
            ])..where(
              (a.deletedAt.isNull() | a.deletedAt.isBiggerThanValue(since)) &
                  (e.deletedAt.isNull() | e.deletedAt.isBiggerThanValue(since)),
            ))
            .get();
    final slips =
        await (db.select(db.slips)..where(
              (s) =>
                  s.deletedAt.isNull() | s.deletedAt.isBiggerThanValue(since),
            ))
            .get();
    return {
      for (final r in rows) r.readTable(a).file,
      for (final s in slips) s.file,
    };
  }

  // -------------------------------------------------------------------- tax

  /// What is not an entry but counts for the tax of [year], the newest first.
  Stream<List<TaxItemRow>> watchTaxItems(int year) =>
      (db.select(db.taxItems)
            ..where((i) => i.deletedAt.isNull() & i.year.equals(year))
            ..orderBy([
              (i) => OrderingTerm.desc(i.createdAt),
              // Several can be written down within a second.
              (_) => OrderingTerm.desc(db.taxItems.rowId),
            ]))
          .watch();

  Future<String> addTaxItem(TaxItemDraft draft) async {
    final id = _uuid.v7();
    await db
        .into(db.taxItems)
        .insert(
          _taxColumns(draft).copyWith(id: Value(id), createdAt: Value(_now())),
        );
    return id;
  }

  Future<void> changeTaxItem(String id, TaxItemDraft draft) => (db.update(
    db.taxItems,
  )..where((i) => i.id.equals(id))).write(_taxColumns(draft));

  TaxItemsCompanion _taxColumns(TaxItemDraft d) => TaxItemsCompanion(
    kind: Value(d.kind),
    amount: Value(d.amount.satang),
    year: Value(d.year),
    // Income is not taken from itself.
    takenFrom: Value(d.kind.isIncome ? null : d.takenFrom),
    note: Value(d.note.trim()),
    updatedAt: Value(_now()),
  );

  Future<void> deleteTaxItem(String id) => _setTaxItemDeleted(id, _now());

  Future<void> restoreTaxItem(String id) => _setTaxItemDeleted(id, null);

  Future<void> _setTaxItemDeleted(String id, DateTime? at) =>
      (db.update(db.taxItems)..where((i) => i.id.equals(id))).write(
        TaxItemsCompanion(deletedAt: Value(at), updatedAt: Value(_now())),
      );

  /// What the user said about themselves for [year]. Until then it is taken
  /// from the closest other year, and null when there is none.
  Stream<TaxProfile?> watchTaxProfile(int year) =>
      (db.select(db.taxProfiles)
            ..orderBy([
              (p) => OrderingTerm.asc((p.year - Constant(year)).abs()),
              (p) => OrderingTerm.asc(p.year),
            ])
            ..limit(1))
          .watchSingleOrNull()
          .map((row) {
            if (row == null) return null;
            final profile = TaxProfile.decode(row.answers);
            return row.year == year ? profile : profile.forAnotherYear();
          });

  Future<void> setTaxProfile(int year, TaxProfile profile) => db
      .into(db.taxProfiles)
      .insertOnConflictUpdate(
        TaxProfileRow(year: year, answers: profile.encode(), updatedAt: _now()),
      );

  // ------------------------------------------------------------ preferences

  Future<Map<String, String>> preferences() async => {
    for (final p in await db.select(db.preferences).get()) p.key: p.value,
  };

  /// Null forgets the choice.
  Future<void> setPreference(String key, String? value) => value == null
      ? (db.delete(db.preferences)..where((p) => p.key.equals(key))).go()
      : db
            .into(db.preferences)
            .insertOnConflictUpdate(PreferenceRow(key: key, value: value));
}
