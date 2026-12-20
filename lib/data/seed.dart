import 'package:drift/drift.dart';

import '../money/entry_kind.dart';
import 'database.dart';
import 'tax_kind.dart';
import 'wallet_type.dart';

/// Ready-made categories: key and icon. The names are in the language files.
const seedExpense = [
  ('food', 'food'),
  ('drinks', 'cafe'),
  ('groceries', 'basket'),
  ('transport', 'train'),
  ('fuel', 'fuel'),
  ('shopping', 'bag'),
  ('bills', 'bolt'),
  ('home', 'home'),
  ('phone', 'phone'),
  ('health', 'health'),
  ('fun', 'game'),
  ('subscriptions', 'repeat'),
  ('beauty', 'spa'),
  ('education', 'school'),
  ('family', 'family'),
  ('pets', 'pet'),
  ('travel', 'flight'),
  ('gifts', 'gift'),
  ('fees', 'receipt'),
  ('other', 'other'),
];

const seedIncome = [
  ('salary', 'payments'),
  ('freelance', 'work'),
  ('business', 'store'),
  ('selling', 'sell'),
  ('bonus', 'star'),
  ('interest', 'percent'),
  ('received', 'gift'),
  ('refund', 'undo'),
  ('otherIncome', 'other'),
];

/// What some of them count as for tax. Interest and sold things are left out:
/// most of those are not taxed, or were already.
const seedTax = {
  'salary': TaxKind.salary,
  'bonus': TaxKind.salary,
  'freelance': TaxKind.work,
  'business': TaxKind.business,
};

/// The id of the ready-made cash wallet.
const seedWallet = 'seed-cash';

/// What a new database starts with: a cash wallet, so the first entry can be
/// made right away, and the ready-made categories. Ids are fixed, so the same
/// ready-made records match up between devices.
Future<void> seed(AppDatabase db) async {
  final now = DateTime.now();
  await db.batch((b) {
    b.insert(
      db.wallets,
      WalletsCompanion.insert(
        id: seedWallet,
        seedKey: const Value('cash'),
        type: WalletType.cash,
        position: 0,
        createdAt: now,
        updatedAt: now,
      ),
    );
    for (final (kind, list) in [
      (EntryKind.expense, seedExpense),
      (EntryKind.income, seedIncome),
    ]) {
      for (final (i, (key, icon)) in list.indexed) {
        b.insert(
          db.categories,
          CategoriesCompanion.insert(
            id: 'seed-$key',
            seedKey: Value(key),
            kind: kind,
            icon: icon,
            position: i,
            tax: Value(seedTax[key]),
            createdAt: now,
            updatedAt: now,
          ),
        );
      }
    }
  });
}
