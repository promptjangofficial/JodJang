import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/data/database.dart';
import 'package:jodjang/data/day.dart';
import 'package:jodjang/data/ledger.dart';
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
}
