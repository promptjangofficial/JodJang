import 'dart:math' as math;

import 'package:drift/drift.dart';

import '../money/entry_kind.dart';
import 'asset_kind.dart';
import 'goal_kind.dart';
import 'installment.dart';
import 'rhythm.dart';
import 'schema_versions.dart';
import 'seed.dart';
import 'tax_kind.dart';
import 'wallet_brand.dart';
import 'wallet_type.dart';

part 'database.g.dart';

/// What every record has. Ids are made on the device and records are marked as
/// deleted instead of removed, so undo works now and syncing can work later.
mixin Record on Table {
  TextColumn get id => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('WalletRow')
class Wallets extends Table with Record {
  /// Null while a ready-made wallet still has its translated name.
  TextColumn get name => text().nullable()();

  /// Which ready-made wallet this is, for its translated name.
  TextColumn get seedKey => text().nullable()();
  TextColumn get type => textEnum<WalletType>()();

  /// The bank or app it belongs to, for its icon.
  TextColumn get brand => textEnum<WalletBrand>().nullable()();

  /// What was in it before the first entry, in satang. Negative when owed.
  IntColumn get opening => integer().withDefault(const Constant(0))();
  IntColumn get position => integer()();
  BoolColumn get hidden => boolean().withDefault(const Constant(false))();

  /// For a credit card: the most that can be owed, in satang.
  IntColumn get creditLimit => integer().nullable()();

  /// For a credit card: the day of the month its bill is made up, and the one
  /// it has to be paid by. 31 is the last day of a shorter month.
  IntColumn get statementDay => integer().nullable()();
  IntColumn get dueDay => integer().nullable()();

  /// How many days before that to remind. Null for never.
  IntColumn get remindDays => integer().nullable()();

  /// Only a wallet that nothing points to any more can be deleted.
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

@DataClassName('CategoryRow')
class Categories extends Table with Record {
  TextColumn get name => text().nullable()();
  TextColumn get seedKey => text().nullable()();

  /// Expense or income. Transfers have no category.
  TextColumn get kind => textEnum<EntryKind>()();
  TextColumn get icon => text()();
  IntColumn get position => integer()();
  BoolColumn get hidden => boolean().withDefault(const Constant(false))();

  /// What its entries count as for tax, unless they say so themselves.
  TextColumn get tax => textEnum<TaxKind>().nullable()();

  /// Only a category that nothing points to any more can be deleted.
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

@DataClassName('EntryRow')
@TableIndex(name: 'entries_by_day', columns: {#day, #happenedAt, #id})
@TableIndex(name: 'entries_by_wallet', columns: {#walletId})
@TableIndex(name: 'entries_by_to_wallet', columns: {#toWalletId})
@TableIndex(name: 'entries_by_person', columns: {#personId})
class Entries extends Table with Record {
  TextColumn get kind => textEnum<EntryKind>()();

  /// Satang, always above zero. [kind] says which way it went.
  IntColumn get amount => integer()();
  TextColumn get walletId => text().references(Wallets, #id)();

  /// Where a transfer went. Null for everything else.
  TextColumn get toWalletId => text().nullable().references(Wallets, #id)();
  TextColumn get categoryId => text().nullable().references(Categories, #id)();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get happenedAt => dateTime()();

  /// The local day of [happenedAt], as yyyymmdd.
  IntColumn get day => integer()();

  /// The plan this paid for: its down payment, a piece or more.
  TextColumn get planId => text().nullable().references(Plans, #id)();

  /// The person this was lent to or borrowed from, or who paid it back.
  TextColumn get personId => text().nullable().references(People, #id)();

  /// What this counts as for tax. Null for what its category says.
  TextColumn get tax => textEnum<TaxKind>().nullable()();

  /// For income: satang of tax that was taken off before it arrived, on top
  /// of [amount].
  IntColumn get withheld => integer().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  List<String> get customConstraints => [
    'CHECK (amount > 0)',
    "CHECK ((kind = 'transfer') = (to_wallet_id IS NOT NULL))",
    'CHECK (to_wallet_id IS NULL OR to_wallet_id <> wallet_id)',
    "CHECK (kind <> 'transfer' OR category_id IS NULL)",
  ];
}

/// A picture kept with an entry, such as a slip or a receipt. The picture is a
/// file of its own in the storage of the app; this only says whose it is.
@DataClassName('AttachmentRow')
@TableIndex(name: 'attachments_by_entry', columns: {#entryId})
class Attachments extends Table with Record {
  TextColumn get entryId => text().references(Entries, #id)();

  /// The name of the file, without a folder.
  TextColumn get file => text()();

  /// SHA-256 of the picture as it was picked, before it was made smaller. The
  /// same picture has the same one again.
  TextColumn get hash => text()();

  /// For a slip: the `SlipReference` of its payment, if it has one.
  TextColumn get reference => text().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  List<String> get customConstraints => ["CHECK (file <> '')"];
}

/// A payment slip that was shared with the app and waits to become an entry.
/// It is deleted once it has.
@DataClassName('SlipRow')
class Slips extends Table with Record {
  /// The picture, kept like one of [Attachments].
  TextColumn get file => text()();
  TextColumn get hash => text()();

  /// What the picture was called, and when it was made. Both help to read it.
  TextColumn get name => text().nullable()();
  DateTimeColumn get savedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  List<String> get customConstraints => ["CHECK (file <> '')"];
}

/// How much the user wants to spend in a month. At most one for each category
/// and one for everything, so the id is that of the category, or `all`.
@DataClassName('BudgetRow')
class Budgets extends Table with Record {
  /// Null for all spending together.
  TextColumn get categoryId => text().nullable().references(Categories, #id)();

  /// Satang.
  IntColumn get amount => integer()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  List<String> get customConstraints => ['CHECK (amount > 0)'];
}

/// An entry that comes back, such as rent or a salary. It never adds anything
/// by itself: the user confirms it each time.
@DataClassName('RepeatRow')
class Repeats extends Table with Record {
  TextColumn get kind => textEnum<EntryKind>()();

  /// Satang, what it usually is.
  IntColumn get amount => integer()();
  TextColumn get walletId => text().references(Wallets, #id)();
  TextColumn get toWalletId => text().nullable().references(Wallets, #id)();
  TextColumn get categoryId => text().nullable().references(Categories, #id)();
  TextColumn get note => text().withDefault(const Constant(''))();
  TextColumn get rhythm => textEnum<Rhythm>()();

  /// The day all others are counted from, as yyyymmdd.
  IntColumn get firstDay => integer()();

  /// The earliest day that is neither confirmed nor skipped yet.
  IntColumn get nextDay => integer()();

  /// How many days ahead to remind. Null for never.
  IntColumn get remindDays => integer().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  List<String> get customConstraints => [
    'CHECK (amount > 0)',
    "CHECK ((kind = 'transfer') = (to_wallet_id IS NOT NULL))",
    'CHECK (to_wallet_id IS NULL OR to_wallet_id <> wallet_id)',
    "CHECK (kind <> 'transfer' OR category_id IS NULL)",
    'CHECK (next_day >= first_day)',
  ];
}

/// Something bought in instalments, or a loan. For something bought only what
/// is paid is spending: the down payment on the day, then every piece once
/// the user confirms it. For a loan only the interest of a piece is spending:
/// what was borrowed and what pays it back is neither income nor spending.
/// What is still owed is worked out from the terms, which hold from piece
/// [fromPiece] on. Paying extra or everything at once gives new terms from
/// the next piece, so the pieces keep their numbers and days.
@DataClassName('PlanRow')
class Plans extends Table with Record {
  TextColumn get kind =>
      textEnum<PlanKind>().withDefault(const Constant('purchase'))();

  /// What was bought, or what the loan is called.
  TextColumn get name => text()();

  /// What the pieces are, or for a loan what its interest is.
  TextColumn get categoryId => text().nullable().references(Categories, #id)();

  /// Where the pieces are paid from. On a credit card the bank bills them.
  TextColumn get walletId => text().references(Wallets, #id)();

  /// Satang: the cash price, and what was paid of it at once. For a loan the
  /// price is what was borrowed, and there is no down payment.
  IntColumn get price => integer()();
  IntColumn get down => integer().withDefault(const Constant(0))();
  TextColumn get interest => textEnum<Interest>()();

  /// Millionths a year, see [ratePerCent].
  IntColumn get rate => integer().withDefault(const Constant(0))();

  /// The day the first piece is due, as yyyymmdd. The others follow monthly,
  /// or yearly for [Interest.yearly].
  IntColumn get firstDay => integer()();

  /// How many pieces are paid.
  IntColumn get done => integer().withDefault(const Constant(0))();

  /// The terms from this piece on. No more pieces once [months] is 0.
  IntColumn get fromPiece => integer().withDefault(const Constant(1))();
  IntColumn get principal => integer()();
  IntColumn get months => integer()();

  /// Satang, what every piece is in the contract. Null to work it out.
  IntColumn get payment => integer().nullable()();

  /// The terms that held before [fromPiece], oldest first, as JSON: see
  /// `Era` in ledger.dart. Kept so that the pieces paid on them still show.
  TextColumn get earlier => text().withDefault(const Constant('[]'))();

  /// How many days ahead to remind. Null for never.
  IntColumn get remindDays => integer().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  List<String> get customConstraints => [
    "CHECK (name <> '')",
    'CHECK (price > 0)',
    'CHECK (down >= 0 AND down < price)',
    'CHECK (rate >= 0)',
    'CHECK (done >= 0)',
    'CHECK (from_piece >= 1)',
    'CHECK (principal >= 0)',
    'CHECK (months >= 0)',
    'CHECK (payment IS NULL OR payment > 0)',
  ];
}

/// Someone money was lent to or borrowed from. What they owe is [opening]
/// and the money that went between them since: what was lent or paid back
/// to them is a debtOut entry, what came from them a debtIn.
@DataClassName('PersonRow')
class People extends Table with Record {
  TextColumn get name => text()();

  /// Satang owed before the first entry: above zero when they owe the user,
  /// below when the user owes them.
  IntColumn get opening => integer().withDefault(const Constant(0))();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  List<String> get customConstraints => ["CHECK (name <> '')"];
}

/// Something the user owns that is no money in a wallet, such as a house. It
/// only counts in what they are worth.
@DataClassName('AssetRow')
class Assets extends Table with Record {
  TextColumn get kind => textEnum<AssetKind>()();
  TextColumn get name => text()();

  /// Satang, what the user says it is worth.
  IntColumn get value => integer()();

  /// The day they said so, as yyyymmdd.
  IntColumn get valuedDay => integer()();

  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  List<String> get customConstraints => [
    "CHECK (name <> '')",
    'CHECK (value > 0)',
  ];
}

/// Something to save for. What is set aside stays in the wallets it is in, so
/// no balance ever changes with it.
@DataClassName('GoalRow')
class Goals extends Table with Record {
  TextColumn get kind => textEnum<GoalKind>()();
  TextColumn get name => text()();

  /// A key of `lib/art/pictures.dart`.
  TextColumn get icon => text()();

  /// Satang, how much is needed.
  IntColumn get target => integer()();

  /// Satang set aside by hand. Not used while [walletId] is a wallet that is
  /// still there. When that one is deleted, what was in it is kept here.
  IntColumn get saved => integer().withDefault(const Constant(0))();

  /// The wallet kept for this: everything in it counts. Null for none.
  TextColumn get walletId => text().nullable().references(Wallets, #id)();

  /// The day it should be reached by, as yyyymmdd. Null for any time.
  IntColumn get dueDay => integer().nullable()();

  /// The day it was bought or finished, as yyyymmdd. Null while it is open.
  IntColumn get doneDay => integer().nullable()();

  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  List<String> get customConstraints => [
    "CHECK (name <> '')",
    'CHECK (target > 0)',
    'CHECK (saved >= 0)',
  ];
}

/// Something for the tax of a year that is no entry: it never reached a
/// wallet, or it was before the app.
@DataClassName('TaxItemRow')
class TaxItems extends Table with Record {
  TextColumn get kind => textEnum<TaxKind>()();

  /// Satang.
  IntColumn get amount => integer()();

  /// The calendar year.
  IntColumn get year => integer()();

  /// The income it was taken from before that arrived, which was more by this
  /// much. Null when it was not taken from any.
  TextColumn get takenFrom => textEnum<TaxKind>().nullable()();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  List<String> get customConstraints => ['CHECK (amount > 0)'];
}

/// What the user said about themselves for the tax of a year.
@DataClassName('TaxProfileRow')
class TaxProfiles extends Table {
  /// The calendar year.
  IntColumn get year => integer()();

  /// A `TaxProfile` as JSON: nothing is ever looked up by what is in it.
  TextColumn get answers => text()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {year};
}

/// Something to buy or to remember. What was bought becomes one entry, and
/// then leaves the list.
@DataClassName('ItemRow')
class ListItems extends Table with Record {
  TextColumn get name => text()();

  /// Satang, when it is known.
  IntColumn get price => integer().nullable()();
  DateTimeColumn get tickedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  List<String> get customConstraints => [
    "CHECK (name <> '')",
    'CHECK (price IS NULL OR price > 0)',
  ];
}

/// Choices about the app itself.
@DataClassName('PreferenceRow')
class Preferences extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

@DriftDatabase(
  tables: [
    Wallets,
    Categories,
    Entries,
    Attachments,
    Slips,
    Budgets,
    Repeats,
    ListItems,
    Preferences,
    Plans,
    People,
    Assets,
    Goals,
    TaxItems,
    TaxProfiles,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 20;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await seed(this);
    },
    // Each step uses the tables as they were in that version. After a change
    // to a table run `tool/schema`, then add the step here.
    onUpgrade: stepByStep(
      from1To2: (m, schema) => m.createTable(schema.budgets),
      from2To3: (m, schema) => m.createTable(schema.repeats),
      from3To4: (m, schema) => m.createTable(schema.listItems),
      from4To5: (m, schema) =>
          m.addColumn(schema.wallets, schema.wallets.deletedAt),
      from5To6: (m, schema) =>
          m.addColumn(schema.categories, schema.categories.deletedAt),
      from6To7: (m, schema) async {
        await m.addColumn(schema.wallets, schema.wallets.creditLimit);
        await m.addColumn(schema.wallets, schema.wallets.statementDay);
        await m.addColumn(schema.wallets, schema.wallets.dueDay);
        await m.addColumn(schema.wallets, schema.wallets.remindDays);
      },
      from7To8: (m, schema) async {
        await m.createTable(schema.plans);
        await m.addColumn(schema.entries, schema.entries.planId);
      },
      from8To9: (m, schema) => m.addColumn(schema.plans, schema.plans.kind),
      from9To10: (m, schema) => m.addColumn(schema.plans, schema.plans.earlier),
      from10To11: (m, schema) async {
        await m.createTable(schema.people);
        await m.addColumn(schema.entries, schema.entries.personId);
        await m.createIndex(schema.entriesByPerson);
      },
      from11To12: (m, schema) => m.createTable(schema.assets),
      from12To13: (m, schema) => m.createTable(schema.goals),
      from13To14: (m, schema) async {
        await m.createTable(schema.taxItems);
        await m.addColumn(schema.entries, schema.entries.tax);
        await m.addColumn(schema.entries, schema.entries.withheld);
        await m.addColumn(schema.categories, schema.categories.tax);
        for (final MapEntry(:key, :value) in seedTax.entries) {
          await customStatement(
            'UPDATE categories SET tax = ? WHERE seed_key = ?',
            [value.name, key],
          );
        }
      },
      from14To15: (m, schema) => m.createTable(schema.taxProfiles),
      from15To16: (m, schema) async {
        await m.createTable(schema.attachments);
        await m.createIndex(schema.attachmentsByEntry);
      },
      from16To17: (m, schema) => m.createTable(schema.slips),
      from17To18: (m, schema) =>
          m.addColumn(schema.attachments, schema.attachments.reference),
      from18To19: (m, schema) async {
        await m.addColumn(schema.wallets, schema.wallets.brand);
        for (final brand in WalletBrand.values) {
          await customStatement(
            'UPDATE wallets SET brand = ? WHERE name IN (?, ?)',
            [brand.name, brand.title, brand.also ?? brand.title],
          );
        }
      },
      // No table changed, but there are more ready-made categories.
      from19To20: (m, schema) async {
        final old = await customSelect(
          'SELECT kind, name, position FROM categories '
          'WHERE deleted_at IS NULL',
        ).get();
        var position = old.fold(
          -1,
          (last, c) => math.max(last, c.read<int>('position')),
        );
        final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        final used = [
          for (final c in old)
            (
              EntryKind.values.byName(c.read<String>('kind')),
              c.read<String?>('name'),
            ),
        ];
        for (final c in newerSeedsBeside(used)) {
          await customStatement(
            'INSERT OR IGNORE INTO categories (id, seed_key, kind, icon, '
            'position, hidden, tax, created_at, updated_at) '
            'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
            [
              'seed-${c.key}',
              c.key,
              c.kind.name,
              c.icon,
              ++position,
              c.hidden ? 1 : 0,
              seedTax[c.key]?.name,
              now,
              now,
            ],
          );
        }
      },
    ),
    beforeOpen: (_) => customStatement('PRAGMA foreign_keys = ON'),
  );
}
