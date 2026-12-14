import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:uuid/uuid.dart';

import '../money/entry_kind.dart';
import '../money/money.dart';
import 'card_bill.dart';
import 'database.dart';
import 'day.dart';
import 'entry_filter.dart';
import 'rhythm.dart';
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
  });

  final EntryRow row;
  final WalletRow wallet;
  final WalletRow? toWallet;
  final CategoryRow? category;

  Money get amount => Money(row.amount);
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
  });

  final EntryKind kind;
  final Money amount;
  final String walletId;
  final String? toWalletId;
  final String? categoryId;
  final String note;

  /// Local time.
  final DateTime happenedAt;

  /// Leave out to use the day of [happenedAt]. An entry that is only being
  /// corrected keeps the day it had, even in another time zone.
  final Day? day;
}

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
    required this.budget,
  });

  final String from;
  final String? into;
  final EntryKind kind;
  final List<String> entries;
  final List<String> repeats;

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

/// How many entries there are, and what they add up to.
typedef Sum = ({int count, Money income, Money expense});

typedef CategoryTotal = ({CategoryRow? category, Money total});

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
          + COALESCE((SELECT SUM(CASE WHEN e.kind IN ('income', 'correctionUp') THEN e.amount ELSE -e.amount END)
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

  /// The last bill of every credit card whose days are known.
  Stream<List<CardBill>> watchCardBills(Day today) => db
      .customSelect(
        '''
        SELECT w.id, w.opening, w.statement_day, w.due_day, e.day,
          SUM(CASE WHEN e.to_wallet_id = w.id OR e.kind IN ('income', 'correctionUp')
              THEN e.amount ELSE 0 END) AS came,
          SUM(CASE WHEN e.to_wallet_id = w.id OR e.kind IN ('income', 'correctionUp')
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
  }) => (db.update(db.wallets)..where((w) => w.id.equals(id))).write(
    WalletsCompanion(
      name: Value.absentIfNull(name),
      type: Value.absentIfNull(type),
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

  /// How many entries and recurring entries a wallet is in.
  Future<int> walletUses(String id) async {
    final row = await db
        .customSelect(
          '''
          SELECT (SELECT COUNT(*) FROM entries WHERE deleted_at IS NULL
                  AND (wallet_id = ?1 OR to_wallet_id = ?1))
               + (SELECT COUNT(*) FROM repeats WHERE deleted_at IS NULL
                  AND (wallet_id = ?1 OR to_wallet_id = ?1)) AS uses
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
        );
        final now = _now();
        await _moveWallet(done, from, into, deletedAt: now);
        await _addToOpening(into, done.opening);
        await _setWalletDeleted(from, now);
        return done;
      });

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
              createdAt: now,
              updatedAt: now,
            ),
          );
    });
    return id;
  }

  Future<void> changeCategory(
    String id, {
    String? name,
    String? icon,
    bool? hidden,
  }) => (db.update(db.categories)..where((c) => c.id.equals(id))).write(
    CategoriesCompanion(
      name: Value.absentIfNull(name),
      icon: Value.absentIfNull(icon),
      hidden: Value.absentIfNull(hidden),
      updatedAt: Value(_now()),
    ),
  );

  /// How many entries and recurring entries a category has, and whether there
  /// is a budget for it.
  Future<({int entries, bool budget})> categoryUses(String id) async {
    final row = await db
        .customSelect(
          '''
          SELECT (SELECT COUNT(*) FROM entries
                  WHERE deleted_at IS NULL AND category_id = ?1)
               + (SELECT COUNT(*) FROM repeats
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

  Future<String> addEntry(EntryDraft draft) async {
    final id = _uuid.v7();
    await db
        .into(db.entries)
        .insert(
          _columns(draft).copyWith(id: Value(id), createdAt: Value(_now())),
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
    if (word.categoryIds.isNotEmpty) e.categoryId.isIn(word.categoryIds),
    if (word.walletIds.isNotEmpty) ...[
      e.walletId.isIn(word.walletIds),
      e.toWalletId.isIn(word.walletIds),
    ],
    if (word.kinds.isNotEmpty) e.kind.isInValues(word.kinds),
  ]);

  /// Small letters the way SQLite makes them: only A to Z.
  static String _lower(String text) =>
      text.replaceAllMapped(RegExp('[A-Z]+'), (m) => m[0]!.toLowerCase());

  /// Newest first, at most [limit]. Or those with the largest amounts first.
  Stream<List<Entry>> watchEntries(
    EntryFilter filter, {
    required int limit,
    bool largest = false,
  }) {
    final from = db.alias(db.wallets, 'f');
    final to = db.alias(db.wallets, 't');
    final query =
        db.select(db.entries).join([
            innerJoin(from, from.id.equalsExp(db.entries.walletId)),
            leftOuterJoin(to, to.id.equalsExp(db.entries.toWalletId)),
            leftOuterJoin(
              db.categories,
              db.categories.id.equalsExp(db.entries.categoryId),
            ),
          ])
          ..where(_matches(db.entries, filter))
          ..orderBy([
            if (largest) OrderingTerm.desc(db.entries.amount),
            OrderingTerm.desc(db.entries.day),
            OrderingTerm.desc(db.entries.happenedAt),
            OrderingTerm.desc(db.entries.id),
          ])
          ..limit(limit);
    return query.watch().map(
      (rows) => [
        for (final r in rows)
          Entry(
            row: r.readTable(db.entries),
            wallet: r.readTable(from),
            toWallet: r.readTableOrNull(to),
            category: r.readTableOrNull(db.categories),
          ),
      ],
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
