import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';

import '../money/entry_kind.dart';
import '../money/money.dart';
import 'asset_kind.dart';
import 'database.dart';
import 'day.dart';
import 'entry_filter.dart';
import 'goal_kind.dart';
import 'installment.dart';
import 'ledger.dart';
import 'rhythm.dart';
import 'seed.dart';
import 'tax.dart';
import 'tax_kind.dart';
import 'tax_profile.dart';
import 'wallet_brand.dart';
import 'wallet_type.dart';

/// The file is not a backup, or something in it is missing or damaged.
class NotABackup implements Exception {
  const NotABackup();
}

/// The file was made by a newer version of the app.
class BackupTooNew implements Exception {
  const BackupTooNew();
}

/// The contents of a backup file, read and checked but not yet in use.
class Backup {
  Backup._(
    this._wallets,
    this._categories,
    this._entries,
    this._budgets,
    this._repeats,
    this._items,
    this._plans,
    this._people,
    this._assets,
    this._goals,
    this._taxItems,
    this._taxProfiles,
    this._attachments,
    this._slips,
  );

  final List<WalletRow> _wallets;
  final List<CategoryRow> _categories;
  final List<EntryRow> _entries;
  final List<BudgetRow> _budgets;
  final List<RepeatRow> _repeats;
  final List<ItemRow> _items;
  final List<PlanRow> _plans;
  final List<PersonRow> _people;
  final List<AssetRow> _assets;
  final List<GoalRow> _goals;
  final List<TaxItemRow> _taxItems;
  final List<TaxProfileRow> _taxProfiles;
  final List<AttachmentRow> _attachments;
  final List<SlipRow> _slips;

  static const _app = 'jodjang';

  /// What the app was called before. Its backups can still be restored.
  static const _oldApp = 'onyx';

  /// Goes up when a file can have something that older versions do not know.
  /// 2 brought balance corrections, 3 budgets, 4 what
  /// comes back, 5 the list, 6 the days and limit of credit cards, 7 plans,
  /// 8 loans and entries for debts, 9 the terms plans had before, 10 people,
  /// 11 things the user owns, 12 goals, 13 what counts for tax,
  /// 14 what the user said about themselves for it, 15 pictures,
  /// 16 slips that wait, 18 the bank or app of a wallet, 19 the ready-made
  /// categories of [newerSeeds].
  static const _version = 19;

  int get walletCount => _wallets.length;
  int get entryCount => _entries.length;

  /// The files of the pictures that belong to it.
  Set<String> get files => {
    for (final a in _attachments) a.file,
    for (final s in _slips) s.file,
  };

  /// Everything the user has entered. Deleted entries are left out. Of the
  /// pictures it only says which files they are: those have to be kept with it.
  static Future<({Uint8List data, List<String> files})> write(
    AppDatabase db,
  ) => db.transaction(() async {
    final wallets = await (db.select(
      db.wallets,
    )..where((w) => w.deletedAt.isNull())).get();
    final categories = await (db.select(
      db.categories,
    )..where((c) => c.deletedAt.isNull())).get();
    final entries = await (db.select(
      db.entries,
    )..where((e) => e.deletedAt.isNull())).get();
    final budgets = await (db.select(
      db.budgets,
    )..where((b) => b.deletedAt.isNull())).get();
    final repeats = await (db.select(
      db.repeats,
    )..where((r) => r.deletedAt.isNull())).get();
    final items = await (db.select(
      db.listItems,
    )..where((i) => i.deletedAt.isNull())).get();
    final plans = await (db.select(
      db.plans,
    )..where((p) => p.deletedAt.isNull())).get();
    final people = await (db.select(
      db.people,
    )..where((p) => p.deletedAt.isNull())).get();
    final assets = await (db.select(
      db.assets,
    )..where((a) => a.deletedAt.isNull())).get();
    final goals = await (db.select(
      db.goals,
    )..where((g) => g.deletedAt.isNull())).get();
    final taxItems = await (db.select(
      db.taxItems,
    )..where((i) => i.deletedAt.isNull())).get();
    final taxProfiles = await db.select(db.taxProfiles).get();
    final entryIds = {for (final e in entries) e.id};
    final attachments = [
      for (final a
          in await (db.select(db.attachments)
                ..where((a) => a.deletedAt.isNull())
                ..orderBy([(a) => OrderingTerm.asc(a.rowId)]))
              .get())
        if (entryIds.contains(a.entryId)) a,
    ];
    final slips =
        await (db.select(db.slips)
              ..where((s) => s.deletedAt.isNull())
              ..orderBy([(s) => OrderingTerm.asc(s.rowId)]))
            .get();
    final walletIds = {for (final w in wallets) w.id};
    // What was paid for a deleted plan is still money that went out, and the
    // same for a person.
    final planIds = {for (final p in plans) p.id};
    final personIds = {for (final p in people) p.id};
    final text = const JsonEncoder.withIndent(' ').convert({
      'app': _app,
      'version': _version,
      'madeAt': DateTime.now().toUtc().toIso8601String(),
      'wallets': [
        for (final w in wallets)
          {
            'id': w.id,
            'name': w.name,
            'seedKey': w.seedKey,
            'type': w.type.name,
            'brand': w.brand?.name,
            'opening': w.opening,
            'position': w.position,
            'hidden': w.hidden,
            'creditLimit': w.creditLimit,
            'statementDay': w.statementDay,
            'dueDay': w.dueDay,
            'remindDays': w.remindDays,
            ..._times(w.createdAt, w.updatedAt),
          },
      ],
      'categories': [
        for (final c in categories)
          {
            'id': c.id,
            'name': c.name,
            'seedKey': c.seedKey,
            'kind': c.kind.name,
            'icon': c.icon,
            'position': c.position,
            'hidden': c.hidden,
            'tax': c.tax?.name,
            ..._times(c.createdAt, c.updatedAt),
          },
      ],
      'entries': [
        for (final e in entries)
          {
            'id': e.id,
            'kind': e.kind.name,
            'amount': e.amount,
            'walletId': e.walletId,
            'toWalletId': e.toWalletId,
            'categoryId': e.categoryId,
            'note': e.note,
            'happenedAt': e.happenedAt.millisecondsSinceEpoch,
            'day': e.day,
            'planId': planIds.contains(e.planId) ? e.planId : null,
            'personId': personIds.contains(e.personId) ? e.personId : null,
            'tax': e.tax?.name,
            'withheld': e.withheld,
            ..._times(e.createdAt, e.updatedAt),
          },
      ],
      'budgets': [
        for (final b in budgets)
          {
            'id': b.id,
            'categoryId': b.categoryId,
            'amount': b.amount,
            ..._times(b.createdAt, b.updatedAt),
          },
      ],
      'repeats': [
        for (final r in repeats)
          {
            'id': r.id,
            'kind': r.kind.name,
            'amount': r.amount,
            'walletId': r.walletId,
            'toWalletId': r.toWalletId,
            'categoryId': r.categoryId,
            'note': r.note,
            'rhythm': r.rhythm.name,
            'firstDay': r.firstDay,
            'nextDay': r.nextDay,
            'remindDays': r.remindDays,
            ..._times(r.createdAt, r.updatedAt),
          },
      ],
      'items': [
        for (final i in items)
          {
            'id': i.id,
            'name': i.name,
            'price': i.price,
            'tickedAt': i.tickedAt?.millisecondsSinceEpoch,
            ..._times(i.createdAt, i.updatedAt),
          },
      ],
      'plans': [
        for (final p in plans)
          {
            'id': p.id,
            'kind': p.kind.name,
            'name': p.name,
            'categoryId': p.categoryId,
            'walletId': p.walletId,
            'price': p.price,
            'down': p.down,
            'interest': p.interest.name,
            'rate': p.rate,
            'firstDay': p.firstDay,
            'done': p.done,
            'fromPiece': p.fromPiece,
            'principal': p.principal,
            'months': p.months,
            'payment': p.payment,
            'earlier': [for (final e in Era.tryDecode(p.earlier)) e.toJson()],
            'remindDays': p.remindDays,
            ..._times(p.createdAt, p.updatedAt),
          },
      ],
      'people': [
        for (final p in people)
          {
            'id': p.id,
            'name': p.name,
            'opening': p.opening,
            ..._times(p.createdAt, p.updatedAt),
          },
      ],
      'assets': [
        for (final a in assets)
          {
            'id': a.id,
            'kind': a.kind.name,
            'name': a.name,
            'value': a.value,
            'valuedDay': a.valuedDay,
            ..._times(a.createdAt, a.updatedAt),
          },
      ],
      'goals': [
        for (final g in goals)
          {
            'id': g.id,
            'kind': g.kind.name,
            'name': g.name,
            'icon': g.icon,
            'target': g.target,
            'saved': g.saved,
            // A deleted wallet left what was in it as set aside by hand.
            'walletId': walletIds.contains(g.walletId) ? g.walletId : null,
            'dueDay': g.dueDay,
            'doneDay': g.doneDay,
            ..._times(g.createdAt, g.updatedAt),
          },
      ],
      'taxItems': [
        for (final i in taxItems)
          {
            'id': i.id,
            'kind': i.kind.name,
            'amount': i.amount,
            'year': i.year,
            'takenFrom': i.takenFrom?.name,
            'note': i.note,
            ..._times(i.createdAt, i.updatedAt),
          },
      ],
      'taxProfiles': [
        for (final p in taxProfiles)
          {
            'year': p.year,
            'answers': p.answers,
            'updatedAt': p.updatedAt.millisecondsSinceEpoch,
          },
      ],
      'attachments': [
        for (final a in attachments)
          {
            'id': a.id,
            'entryId': a.entryId,
            'file': a.file,
            'hash': a.hash,
            'reference': a.reference,
            ..._times(a.createdAt, a.updatedAt),
          },
      ],
      'slips': [
        for (final s in slips)
          {
            'id': s.id,
            'file': s.file,
            'hash': s.hash,
            'name': s.name,
            'savedAt': s.savedAt?.millisecondsSinceEpoch,
            ..._times(s.createdAt, s.updatedAt),
          },
      ],
    });
    return (
      data: utf8.encode(text),
      files: {
        for (final a in attachments) a.file,
        for (final s in slips) s.file,
      }.toList(),
    );
  });

  static Map<String, int> _times(DateTime created, DateTime updated) => {
    'createdAt': created.millisecondsSinceEpoch,
    'updatedAt': updated.millisecondsSinceEpoch,
  };

  static Backup read(List<int> bytes) {
    try {
      final file = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
      if (file['app'] != _app && file['app'] != _oldApp) {
        throw const NotABackup();
      }
      final version = file['version']! as int;
      if (version > _version) throw const BackupTooNew();
      List<T> list<T>(String name, T Function(Map<String, Object?>) read) => [
        for (final item in file[name]! as List<Object?>)
          read(item! as Map<String, Object?>),
      ];
      final categories = list(
        'categories',
        (m) => CategoryRow(
          id: m['id']! as String,
          name: m['name'] as String?,
          seedKey: m['seedKey'] as String?,
          kind: EntryKind.values.byName(m['kind']! as String),
          icon: m['icon']! as String,
          position: m['position']! as int,
          hidden: m['hidden']! as bool,
          tax: version < 13 ? seedTax[m['seedKey']] : _taxKind(m['tax']),
          createdAt: _time(m['createdAt']),
          updatedAt: _time(m['updatedAt']),
        ),
      );
      return Backup._(
        list(
          'wallets',
          (m) => WalletRow(
            id: m['id']! as String,
            name: m['name'] as String?,
            seedKey: m['seedKey'] as String?,
            type: WalletType.values.byName(m['type']! as String),
            brand: version < 18
                ? WalletBrand.named(m['name'] as String?)
                : _brand(m['brand']),
            opening: m['opening']! as int,
            position: m['position']! as int,
            hidden: m['hidden']! as bool,
            creditLimit: _within(m['creditLimit'], 1),
            statementDay: _within(m['statementDay'], 1, 31),
            dueDay: _within(m['dueDay'], 1, 31),
            remindDays: _within(m['remindDays'], 0, 31),
            createdAt: _time(m['createdAt']),
            updatedAt: _time(m['updatedAt']),
          ),
        ),
        version < 19 ? _withNewer(categories) : categories,
        list(
          'entries',
          (m) => EntryRow(
            id: m['id']! as String,
            kind: EntryKind.values.byName(m['kind']! as String),
            amount: m['amount']! as int,
            walletId: m['walletId']! as String,
            toWalletId: m['toWalletId'] as String?,
            categoryId: m['categoryId'] as String?,
            note: m['note']! as String,
            happenedAt: _time(m['happenedAt']),
            day: m['day']! as int,
            planId: m['planId'] as String?,
            personId: version < 10 ? null : m['personId'] as String?,
            tax: _taxKind(m['tax']),
            withheld: _within(m['withheld'], 1),
            createdAt: _time(m['createdAt']),
            updatedAt: _time(m['updatedAt']),
          ),
        ),
        version < 3
            ? const []
            : list(
                'budgets',
                (m) => BudgetRow(
                  id: m['id']! as String,
                  categoryId: m['categoryId'] as String?,
                  amount: m['amount']! as int,
                  createdAt: _time(m['createdAt']),
                  updatedAt: _time(m['updatedAt']),
                ),
              ),
        version < 4
            ? const []
            : list(
                'repeats',
                (m) => RepeatRow(
                  id: m['id']! as String,
                  kind: EntryKind.values.byName(m['kind']! as String),
                  amount: m['amount']! as int,
                  walletId: m['walletId']! as String,
                  toWalletId: m['toWalletId'] as String?,
                  categoryId: m['categoryId'] as String?,
                  note: m['note']! as String,
                  rhythm: Rhythm.values.byName(m['rhythm']! as String),
                  firstDay: m['firstDay']! as int,
                  nextDay: m['nextDay']! as int,
                  remindDays: m['remindDays'] as int?,
                  createdAt: _time(m['createdAt']),
                  updatedAt: _time(m['updatedAt']),
                ),
              ),
        version < 5
            ? const []
            : list(
                'items',
                (m) => ItemRow(
                  id: m['id']! as String,
                  name: m['name']! as String,
                  price: m['price'] as int?,
                  tickedAt: m['tickedAt'] == null ? null : _time(m['tickedAt']),
                  createdAt: _time(m['createdAt']),
                  updatedAt: _time(m['updatedAt']),
                ),
              ),
        version < 7
            ? const []
            : list(
                'plans',
                (m) => PlanRow(
                  id: m['id']! as String,
                  kind: version < 8
                      ? PlanKind.purchase
                      : PlanKind.values.byName(m['kind']! as String),
                  name: m['name']! as String,
                  categoryId: m['categoryId'] as String?,
                  walletId: m['walletId']! as String,
                  price: m['price']! as int,
                  down: m['down']! as int,
                  interest: Interest.values.byName(m['interest']! as String),
                  rate: m['rate']! as int,
                  firstDay: m['firstDay']! as int,
                  done: m['done']! as int,
                  fromPiece: m['fromPiece']! as int,
                  principal: m['principal']! as int,
                  months: m['months']! as int,
                  payment: m['payment'] as int?,
                  earlier: version < 9
                      ? '[]'
                      : _earlier(m['earlier'], m['fromPiece']! as int),
                  remindDays: _within(m['remindDays'], 0, 31),
                  createdAt: _time(m['createdAt']),
                  updatedAt: _time(m['updatedAt']),
                ),
              ),
        version < 10
            ? const []
            : list(
                'people',
                (m) => PersonRow(
                  id: m['id']! as String,
                  name: switch (m['name']! as String) {
                    final name when name.trim().isNotEmpty => name,
                    _ => throw const NotABackup(),
                  },
                  opening: m['opening']! as int,
                  createdAt: _time(m['createdAt']),
                  updatedAt: _time(m['updatedAt']),
                ),
              ),
        version < 11
            ? const []
            : list(
                'assets',
                (m) => AssetRow(
                  id: m['id']! as String,
                  kind: AssetKind.values.byName(m['kind']! as String),
                  name: switch (m['name']! as String) {
                    final name when name.trim().isNotEmpty => name,
                    _ => throw const NotABackup(),
                  },
                  value: _within(m['value'], 1)!,
                  valuedDay: _day(m['valuedDay'])!,
                  createdAt: _time(m['createdAt']),
                  updatedAt: _time(m['updatedAt']),
                ),
              ),
        version < 12
            ? const []
            : list(
                'goals',
                (m) => GoalRow(
                  id: m['id']! as String,
                  kind: GoalKind.values.byName(m['kind']! as String),
                  name: switch (m['name']! as String) {
                    final name when name.trim().isNotEmpty => name,
                    _ => throw const NotABackup(),
                  },
                  icon: m['icon']! as String,
                  target: _within(m['target'], 1)!,
                  saved: _within(m['saved'], 0)!,
                  walletId: m['walletId'] as String?,
                  dueDay: _day(m['dueDay']),
                  doneDay: _day(m['doneDay']),
                  createdAt: _time(m['createdAt']),
                  updatedAt: _time(m['updatedAt']),
                ),
              ),
        version < 13
            ? const []
            : list(
                'taxItems',
                (m) => TaxItemRow(
                  id: m['id']! as String,
                  kind: _taxKind(m['kind'])!,
                  amount: _within(m['amount'], 1)!,
                  year: _within(m['year'], 1900, 2999)!,
                  takenFrom: _taxKind(m['takenFrom']),
                  note: m['note']! as String,
                  createdAt: _time(m['createdAt']),
                  updatedAt: _time(m['updatedAt']),
                ),
              ),
        version < 14
            ? const []
            : list(
                'taxProfiles',
                (m) => TaxProfileRow(
                  year: _within(m['year'], 1900, 2999)!,
                  // Reading it refuses what cannot be.
                  answers: TaxProfile.decode(m['answers']! as String).encode(),
                  updatedAt: _time(m['updatedAt']),
                ),
              ),
        version < 15
            ? const []
            : list(
                'attachments',
                (m) => AttachmentRow(
                  id: m['id']! as String,
                  entryId: m['entryId']! as String,
                  file: _picture(m['file']),
                  hash: m['hash']! as String,
                  reference: m['reference'] as String?,
                  createdAt: _time(m['createdAt']),
                  updatedAt: _time(m['updatedAt']),
                ),
              ),
        version < 16
            ? const []
            : list(
                'slips',
                (m) => SlipRow(
                  id: m['id']! as String,
                  file: _picture(m['file']),
                  hash: m['hash']! as String,
                  name: m['name'] as String?,
                  savedAt: m['savedAt'] == null ? null : _time(m['savedAt']),
                  createdAt: _time(m['createdAt']),
                  updatedAt: _time(m['updatedAt']),
                ),
              ),
      );
    } on BackupTooNew {
      rethrow;
    } on Object {
      // Wrong types, missing fields and unknown names all end up here.
      throw const NotABackup();
    }
  }

  /// The names the app gives to pictures. Nothing that leads out of a folder.
  static final _file = RegExp(r'^[0-9A-Za-z-]+\.webp$');

  static String _picture(Object? file) => _file.hasMatch(file! as String)
      ? file as String
      : throw const NotABackup();

  /// The terms a plan had before, which end where its terms now begin.
  static String _earlier(Object? json, int fromPiece) {
    final eras = Era.decode(json);
    if (eras.isNotEmpty && eras.last.until != fromPiece) {
      throw const FormatException('terms that do not end where these begin');
    }
    return jsonEncode([for (final e in eras) e.toJson()]);
  }

  /// A file from before the newer ready-made categories cannot say that the
  /// user deleted them, so they come with it, as they do with an upgrade.
  static List<CategoryRow> _withNewer(List<CategoryRow> old) {
    final now = DateTime.now();
    final last = old.fold(-1, (last, c) => math.max(last, c.position));
    final ids = {for (final c in old) c.id};
    final newer = newerSeedsBeside([for (final c in old) (c.kind, c.name)])
        .where((c) => !ids.contains('seed-${c.key}'));
    return [
      ...old,
      for (final (i, c) in newer.indexed)
        CategoryRow(
          id: 'seed-${c.key}',
          seedKey: c.key,
          kind: c.kind,
          icon: c.icon,
          position: last + 1 + i,
          hidden: c.hidden,
          tax: seedTax[c.key],
          createdAt: now,
          updatedAt: now,
        ),
    ];
  }

  static WalletBrand? _brand(Object? name) =>
      name == null ? null : WalletBrand.values.byName(name as String);

  static TaxKind? _taxKind(Object? name) =>
      name == null ? null : TaxKind.values.byName(name as String);

  /// A day that exists, as yyyymmdd.
  static int? _day(Object? number) {
    final n = _within(number, 19000101, 29991231);
    if (n != null && Day.of(Day(n).date) != Day(n)) throw const NotABackup();
    return n;
  }

  static int? _within(Object? number, int least, [int? most]) {
    final n = number as int?;
    if (n != null && (n < least || (most != null && n > most))) {
      throw const NotABackup();
    }
    return n;
  }

  static DateTime _time(Object? ms) =>
      DateTime.fromMillisecondsSinceEpoch(ms! as int);

  /// Replaces what is in [db], without the pictures whose files are [missing].
  /// When anything does not fit, nothing changes and [NotABackup] is thrown.
  Future<void> restoreTo(
    AppDatabase db, {
    Set<String> missing = const {},
  }) async {
    if (_wallets.isEmpty) throw const NotABackup();
    try {
      await db.transaction(() async {
        await db.delete(db.attachments).go();
        await (db.delete(
          db.preferences,
        )..where((p) => p.key.equals(Ledger.referencesRead))).go();
        await db.delete(db.slips).go();
        await db.delete(db.entries).go();
        await db.delete(db.plans).go();
        await db.delete(db.people).go();
        await db.delete(db.assets).go();
        await db.delete(db.goals).go();
        await db.delete(db.taxItems).go();
        await db.delete(db.taxProfiles).go();
        await db.delete(db.budgets).go();
        await db.delete(db.repeats).go();
        await db.delete(db.listItems).go();
        await db.delete(db.categories).go();
        await db.delete(db.wallets).go();
        await db.batch((b) {
          b.insertAll(db.wallets, _wallets);
          b.insertAll(db.categories, _categories);
          b.insertAll(db.plans, _plans);
          b.insertAll(db.people, _people);
          b.insertAll(db.assets, _assets);
          b.insertAll(db.goals, _goals);
          b.insertAll(db.taxItems, _taxItems);
          b.insertAll(db.taxProfiles, _taxProfiles);
          b.insertAll(db.entries, _entries);
          b.insertAll(db.attachments, [
            for (final a in _attachments)
              if (!missing.contains(a.file)) a,
          ]);
          b.insertAll(db.slips, [
            for (final s in _slips)
              if (!missing.contains(s.file)) s,
          ]);
          b.insertAll(db.budgets, _budgets);
          b.insertAll(db.repeats, _repeats);
          b.insertAll(db.listItems, _items);
        });
      });
    } on Object {
      throw const NotABackup();
    }
  }
}

/// All entries as a table, oldest first. [header] and the functions give the
/// words in the language of the app.
Future<Uint8List> writeCsv(
  AppDatabase db, {
  required List<String> header,
  required String Function(EntryKind) kind,
  required String Function(WalletRow) wallet,
  required String Function(CategoryRow) category,
}) async {
  final entries = await Ledger(db)
      .watchEntries(const EntryFilter(), limit: -1)
      .first;
  String two(int n) => n.toString().padLeft(2, '0');
  final out = StringBuffer('﻿')..write('${header.map(_cell).join(',')}\r\n');
  for (final e in entries.reversed) {
    final at = e.row.happenedAt;
    final day = Day(e.row.day).date;
    out.write(
      '${['${day.year}-${two(day.month)}-${two(day.day)}', '${two(at.hour)}:${two(at.minute)}', _cell(kind(e.row.kind)), _plain(e.amount), _cell(wallet(e.wallet)), _cell(e.toWallet == null ? '' : wallet(e.toWallet!)), _cell(e.category == null ? '' : category(e.category!)), _cell(e.row.note)].join(',')}\r\n',
    );
  }
  return utf8.encode(out.toString());
}

/// The words the tax file needs, in the language of the app.
typedef TaxWords = ({
  List<String> totals,
  List<String> details,
  String withheld,
  String byHand,
  String Function(TaxKind) kind,
  String Function(Entry) title,
});

/// What counts for the tax of a year as a table: first the total of every
/// kind, then everything that makes them up, oldest first.
Uint8List writeTaxCsv(TaxYear tax, TaxWords words) {
  final out = StringBuffer('\ufeff');
  void row(List<String> cells) => out.write('${cells.join(',')}\r\n');
  row([for (final w in words.totals) _cell(w)]);
  for (final l in [...tax.incomes, ...tax.deductions]) {
    row([
      _cell(words.kind(l.kind)),
      _plain(l.total),
      if (l.limit case final limit?) _plain(limit) else '',
      if (l.counts case final counts?) _plain(counts) else '',
    ]);
  }
  row([_cell(words.withheld), _plain(tax.withheld), '', '']);
  row([]);
  row([for (final w in words.details) _cell(w)]);
  for (final l in [...tax.incomes, ...tax.deductions]) {
    for (final e in l.entries.reversed) {
      final n = e.row.day.toString();
      row([
        '${n.substring(0, 4)}-${n.substring(4, 6)}-${n.substring(6)}',
        _cell(words.kind(l.kind)),
        _plain(e.amount),
        if (l.kind.isIncome && e.row.withheld != null)
          _plain(Money(e.row.withheld!))
        else
          '',
        '',
        _cell(words.title(e)),
      ]);
    }
  }
  final items = {
    for (final l in [...tax.incomes, ...tax.deductions])
      for (final i in l.items) i.id: i,
    for (final i in tax.withheldItems) i.id: i,
  };
  for (final i in items.values.toList().reversed) {
    row([
      '${i.year}',
      _cell(words.kind(i.kind)),
      // In the same column as for entries, so that it can be added up.
      if (i.kind == TaxKind.withheld) ...[
        '',
        _plain(Money(i.amount)),
      ] else ...[
        _plain(Money(i.amount)),
        '',
      ],
      if (i.takenFrom case final from?) _cell(words.kind(from)) else '',
      _cell(i.note.isEmpty ? words.byHand : i.note),
    ]);
  }
  return utf8.encode(out.toString());
}

String _plain(Money m) =>
    '${m.satang ~/ 100}.${(m.satang % 100).toString().padLeft(2, '0')}';

/// Quotes what needs it. A spreadsheet would run text that starts like a
/// formula, so that gets a quote mark in front.
String _cell(String text) {
  final safe = RegExp(r'^[=+\-@\t\r]').hasMatch(text) ? "'$text" : text;
  return safe.contains(RegExp('[",\r\n]'))
      ? '"${safe.replaceAll('"', '""')}"'
      : safe;
}
