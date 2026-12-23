import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/data/database.dart';
import 'package:jodjang/data/day.dart';
import 'package:jodjang/data/entry_filter.dart';
import 'package:jodjang/data/ledger.dart';
import 'package:jodjang/data/tax.dart';
import 'package:jodjang/data/tax_kind.dart';
import 'package:jodjang/data/wallet_brand.dart';
import 'package:jodjang/data/wallet_type.dart';
import 'package:jodjang/money/money.dart';

import '../generated/schema.dart';

void main() {
  late SchemaVerifier verifier;
  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  test('every old version can be upgraded to this one', () async {
    for (final from in GeneratedHelper.versions) {
      final connection = await verifier.startAt(from);
      final db = AppDatabase(connection);
      await verifier.migrateAndValidate(db, db.schemaVersion);
      await db.close();
    }
  });

  test('upgrading from version 1 keeps the data', () async {
    final old = await verifier.schemaAt(1);
    old.rawDatabase
      ..execute(
        'INSERT INTO wallets (id, type, opening, position, created_at, updated_at) '
        "VALUES ('seed-cash', 'cash', 5000, 0, 1, 1)",
      )
      ..execute(
        'INSERT INTO categories (id, seed_key, kind, icon, position, created_at, updated_at) '
        "VALUES ('seed-food', 'food', 'expense', 'food', 0, 1, 1)",
      )
      ..execute(
        'INSERT INTO entries (id, kind, amount, wallet_id, category_id, note, happened_at, day, created_at, updated_at) '
        "VALUES ('e', 'expense', 1250, 'seed-cash', 'seed-food', 'ข้าว', 1, 20261213, 1, 1)",
      )
      ..execute("INSERT INTO preferences VALUES ('language', 'th')");
    final db = AppDatabase(old.newConnection());
    addTearDown(db.close);
    final ledger = Ledger(db);
    expect(
      (await ledger.watchWallets().first).single.balance,
      const Money(3750),
    );
    expect((await ledger.watchWallets().first).single.row.dueDay, isNull);
    expect(await ledger.preferences(), {'language': 'th'});
    await ledger.setBudget('seed-food', const Money.baht(100));
    final budget = (await ledger.watchBudgets(allDays).first).single;
    expect(budget.left, const Money(8750));
  });

  test('version 19 gets more ready-made categories, after its own', () async {
    final old = await verifier.schemaAt(19);
    for (final (i, (id, name, gone)) in [
      ('seed-food', null, null),
      ('mine', ' หวย ', null),
      ('also', 'SNACKS', null),
      ('gone', 'Taxi', 5),
    ].indexed) {
      old.rawDatabase.execute(
        'INSERT INTO categories (id, name, kind, icon, position, created_at, '
        "updated_at, deleted_at) VALUES (?, ?, 'expense', 'food', ?, 1, 1, ?)",
        [id, name, i, gone],
      );
    }
    old.rawDatabase.execute(
      'INSERT INTO categories (id, name, kind, icon, position, created_at, '
      "updated_at) VALUES ('let', 'Rent', 'income', 'food', 4, 1, 1)",
    );
    final db = AppDatabase(old.newConnection());
    addTearDown(db.close);
    final all = await Ledger(db).watchCategories().first;
    final ids = [for (final c in all) c.id];
    expect(ids.take(5), ['seed-food', 'mine', 'also', 'let', 'seed-delivery']);
    // Rent that comes in is not the rent that is paid.
    expect(ids, contains('seed-rent'));
    // What the user has made already is not there twice.
    expect(ids, isNot(contains('seed-lottery')));
    expect(ids, isNot(contains('seed-snacks')));
    expect(ids, contains('seed-taxi'));
    CategoryRow the(String key) => all.firstWhere((c) => c.seedKey == key);
    expect(the('rent').hidden, isFalse);
    expect(the('merit').hidden, isTrue);
    expect(the('merit').tax, isNull);
    expect(the('overtime').tax, TaxKind.salary);
    expect(the('rent').createdAt.year, DateTime.now().year);
    expect({for (final c in all) c.position}, hasLength(all.length));
  });

  test('wallets from version 18 get the icon their name stands for', () async {
    final old = await verifier.schemaAt(18);
    for (final (i, name) in ['BAAC', 'NEXT', 'baac trip', 'ttb'].indexed) {
      old.rawDatabase.execute(
        'INSERT INTO wallets (id, name, type, opening, position, created_at, '
        "updated_at) VALUES (?, ?, 'savings', 0, ?, 1, 1)",
        ['w$i', name, i],
      );
    }
    final db = AppDatabase(old.newConnection());
    addTearDown(db.close);
    final wallets = await Ledger(db).watchWallets().first;
    expect(
      [for (final w in wallets) w.row.brand],
      [WalletBrand.baac, WalletBrand.krungthai, null, WalletBrand.ttb],
    );
    expect(wallets.first.row.type, WalletType.savings);
  });

  test('plans from version 9 have no earlier terms', () async {
    final old = await verifier.schemaAt(9);
    old.rawDatabase
      ..execute(
        'INSERT INTO wallets (id, type, opening, position, created_at, updated_at) '
        "VALUES ('w', 'cash', 0, 0, 1, 1)",
      )
      ..execute(
        'INSERT INTO plans (id, kind, name, wallet_id, price, down, interest, '
        'rate, first_day, done, from_piece, principal, months, created_at, '
        'updated_at) '
        "VALUES ('p', 'purchase', 'TV', 'w', 900000, 0, 'none', 0, 20270105, "
        '1, 2, 800000, 8, 1, 1)',
      );
    final db = AppDatabase(old.newConnection());
    addTearDown(db.close);
    final plan = (await Ledger(db).watchPlans().first).single;
    expect(plan.row.earlier, '[]');
    expect(plan.eras, isEmpty);
    expect(plan.knownFrom, 2);
    expect(plan.next!.number, 2);
  });

  test('entries from version 10 are with nobody', () async {
    final old = await verifier.schemaAt(10);
    old.rawDatabase
      ..execute(
        'INSERT INTO wallets (id, type, opening, position, created_at, updated_at) '
        "VALUES ('w', 'cash', 0, 0, 1, 1)",
      )
      ..execute(
        'INSERT INTO entries (id, kind, amount, wallet_id, note, happened_at, '
        'day, created_at, updated_at) '
        "VALUES ('e', 'debtOut', 500, 'w', '', 1, 20261215, 1, 1)",
      );
    final db = AppDatabase(old.newConnection());
    addTearDown(db.close);
    final ledger = Ledger(db);
    final entry =
        (await ledger.watchEntries(const EntryFilter(), limit: 9).first).single;
    expect(entry.row.personId, isNull);
    expect(await ledger.watchPeople().first, isEmpty);
    await ledger.addPerson('Ann');
    expect(await ledger.watchPeople().first, hasLength(1));
  });

  test('ready-made categories from version 13 count for tax', () async {
    final old = await verifier.schemaAt(13);
    old.rawDatabase
      ..execute(
        'INSERT INTO wallets (id, type, opening, position, created_at, updated_at) '
        "VALUES ('w', 'cash', 0, 0, 1, 1)",
      )
      ..execute(
        'INSERT INTO categories (id, seed_key, kind, icon, position, '
        'created_at, updated_at) '
        "VALUES ('s', 'salary', 'income', 'payments', 0, 1, 1), "
        "('o', 'selling', 'income', 'sell', 1, 1, 1)",
      )
      ..execute(
        'INSERT INTO entries (id, kind, amount, wallet_id, category_id, note, '
        'happened_at, day, created_at, updated_at) '
        "VALUES ('e', 'income', 500, 'w', 's', '', 1, 20261215, 1, 1)",
      );
    final db = AppDatabase(old.newConnection());
    addTearDown(db.close);
    final ledger = Ledger(db);
    final entry =
        (await ledger
                .watchEntries(const EntryFilter(), limit: 9, taxed: true)
                .first)
            .single;
    expect(taxKindOf(entry), TaxKind.salary);
    expect(entry.row.withheld, isNull);
    final categories = await ledger.watchCategories().first;
    expect(categories.last.tax, isNull);
    expect(await ledger.watchTaxItems(2026).first, isEmpty);
  });
}
