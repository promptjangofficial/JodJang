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

/// More of them, which came with version 20 of the database. The less common
/// ones are hidden until the user wants them. The names are those of the
/// language files, to leave out what the user has already made.
const newerSeeds = [
  (
    kind: EntryKind.expense,
    key: 'delivery',
    icon: 'delivery',
    hidden: false,
    names: ('Delivery', 'เดลิเวอรี'),
  ),
  (
    kind: EntryKind.expense,
    key: 'snacks',
    icon: 'dessert',
    hidden: false,
    names: ('Snacks', 'ขนม'),
  ),
  (
    kind: EntryKind.expense,
    key: 'rent',
    icon: 'key',
    hidden: false,
    names: ('Rent', 'ค่าเช่า'),
  ),
  (
    kind: EntryKind.expense,
    key: 'clothes',
    icon: 'clothes',
    hidden: false,
    names: ('Clothes', 'เสื้อผ้า'),
  ),
  (
    kind: EntryKind.expense,
    key: 'insurance',
    icon: 'insurance',
    hidden: false,
    names: ('Insurance', 'ประกัน'),
  ),
  (
    kind: EntryKind.expense,
    key: 'taxi',
    icon: 'taxi',
    hidden: true,
    names: ('Taxi', 'แท็กซี่'),
  ),
  (
    kind: EntryKind.expense,
    key: 'vehicle',
    icon: 'garage',
    hidden: true,
    names: ('Vehicle care', 'ดูแลรถ'),
  ),
  (
    kind: EntryKind.expense,
    key: 'water',
    icon: 'water',
    hidden: true,
    names: ('Water', 'ค่าน้ำ'),
  ),
  (
    kind: EntryKind.expense,
    key: 'internet',
    icon: 'internet',
    hidden: true,
    names: ('Internet', 'เน็ตบ้าน'),
  ),
  (
    kind: EntryKind.expense,
    key: 'household',
    icon: 'cleaning',
    hidden: true,
    names: ('Household', 'ของใช้ในบ้าน'),
  ),
  (
    kind: EntryKind.expense,
    key: 'medicine',
    icon: 'medicine',
    hidden: true,
    names: ('Medicine', 'ยา'),
  ),
  (
    kind: EntryKind.expense,
    key: 'sport',
    icon: 'sport',
    hidden: true,
    names: ('Sport', 'กีฬา'),
  ),
  (
    kind: EntryKind.expense,
    key: 'children',
    icon: 'baby',
    hidden: true,
    names: ('Children', 'ลูก'),
  ),
  (
    kind: EntryKind.expense,
    key: 'merit',
    icon: 'temple',
    hidden: true,
    names: ('Merit, donations', 'ทำบุญ บริจาค'),
  ),
  (
    kind: EntryKind.expense,
    key: 'occasions',
    icon: 'party',
    hidden: true,
    names: ('Occasions', 'งานสังคม'),
  ),
  (
    kind: EntryKind.expense,
    key: 'lottery',
    icon: 'lottery',
    hidden: true,
    names: ('Lottery', 'หวย'),
  ),
  (
    kind: EntryKind.income,
    key: 'allowance',
    icon: 'family',
    hidden: false,
    names: ('From family', 'เงินจากที่บ้าน'),
  ),
  (
    kind: EntryKind.income,
    key: 'overtime',
    icon: 'coins',
    hidden: false,
    names: ('Overtime', 'โอที'),
  ),
  (
    kind: EntryKind.income,
    key: 'dividends',
    icon: 'plant',
    hidden: true,
    names: ('Dividends', 'เงินปันผล'),
  ),
  (
    kind: EntryKind.income,
    key: 'rental',
    icon: 'home',
    hidden: true,
    names: ('Rent received', 'ค่าเช่ารับ'),
  ),
  (
    kind: EntryKind.income,
    key: 'support',
    icon: 'flag',
    hidden: true,
    names: ('State support', 'เงินจากรัฐ'),
  ),
  (
    kind: EntryKind.income,
    key: 'cashback',
    icon: 'cashback',
    hidden: true,
    names: ('Cashback', 'แคชแบ็ก'),
  ),
];

/// What some of them count as for tax. Interest and sold things are left out:
/// most of those are not taxed, or were already. So are donations, which only
/// count when they went through e-Donation, and insurance, which can be of
/// any kind.
const seedTax = {
  'salary': TaxKind.salary,
  'bonus': TaxKind.salary,
  'freelance': TaxKind.work,
  'business': TaxKind.business,
  'overtime': TaxKind.salary,
  'dividends': TaxKind.dividends,
  'rental': TaxKind.rent,
};

/// Those of [newerSeeds] to add for someone who has the categories [old].
/// The same name may be there as spending and as income.
Iterable<
  ({
    EntryKind kind,
    String key,
    String icon,
    bool hidden,
    (String, String) names,
  })
>
newerSeedsBeside(Iterable<(EntryKind, String?)> old) {
  String plain(String name) => name.trim().toLowerCase();
  final used = {
    for (final (kind, name) in old)
      if (name != null) (kind, plain(name)),
  };
  return newerSeeds.where(
    (c) =>
        !used.contains((c.kind, plain(c.names.$1))) &&
        !used.contains((c.kind, plain(c.names.$2))),
  );
}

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
      final all = [
        for (final (key, icon) in list) (key: key, icon: icon, hidden: false),
        for (final c in newerSeeds)
          if (c.kind == kind) (key: c.key, icon: c.icon, hidden: c.hidden),
      ];
      // "Other" stays the last one.
      all.add(all.removeAt(list.length - 1));
      for (final (i, c) in all.indexed) {
        b.insert(
          db.categories,
          CategoriesCompanion.insert(
            id: 'seed-${c.key}',
            seedKey: Value(c.key),
            kind: kind,
            icon: c.icon,
            position: i,
            hidden: Value(c.hidden),
            tax: Value(seedTax[c.key]),
            createdAt: now,
            updatedAt: now,
          ),
        );
      }
    }
  });
}
