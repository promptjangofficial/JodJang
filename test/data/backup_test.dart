import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/data/backup.dart';
import 'package:jodjang/data/card_bill.dart';
import 'package:jodjang/data/database.dart';
import 'package:jodjang/data/day.dart';
import 'package:jodjang/data/entry_filter.dart';
import 'package:jodjang/data/installment.dart';
import 'package:jodjang/data/ledger.dart';
import 'package:jodjang/data/seed.dart';
import 'package:jodjang/data/slip_reference.dart';
import 'package:jodjang/data/tax_kind.dart';
import 'package:jodjang/data/tax_profile.dart';
import 'package:jodjang/data/wallet_brand.dart';
import 'package:jodjang/data/wallet_type.dart';
import 'package:jodjang/money/entry_kind.dart';
import 'package:jodjang/money/money.dart';
import 'package:jodjang/preview.dart';

void main() {
  late AppDatabase db;
  late Ledger ledger;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    ledger = Ledger(db);
    await fillWithSamples(ledger);
    await ledger.addWallet(
      name: 'KTC',
      type: WalletType.credit,
      terms: (
        limit: const Money.baht(45000),
        statementDay: 17,
        dueDay: 2,
        remindDays: 3,
      ),
    );
    await ledger.changeCategory('seed-selling', tax: (kind: TaxKind.business));
    await ledger.addEntry(
      EntryDraft(
        kind: EntryKind.income,
        amount: const Money.baht(970),
        walletId: 'seed-cash',
        happenedAt: DateTime(2026, 12, 13),
        tax: TaxKind.work,
        withheld: const Money.baht(30),
      ),
    );
    await ledger.setTaxProfile(
      2026,
      const TaxProfile(children: 2, halfYear: Money.baht(50)),
    );
    await ledger.addTaxItem(
      const TaxItemDraft(
        kind: TaxKind.social,
        amount: Money.baht(875),
        year: 2026,
        takenFrom: TaxKind.salary,
        note: 'December',
      ),
    );
  });
  tearDown(() => db.close());

  Future<List<String>> summary(Ledger l) async => [
    for (final w in await l.watchWallets().first)
      '${w.row.name} ${w.balance.satang} ${w.terms}',
    for (final e in await l.watchEntries(const EntryFilter(), limit: 999).first)
      '${e.row.id} ${e.row.day} ${e.row.happenedAt} ${e.row.kind.name} '
          '${e.amount.satang} ${e.category?.seedKey} ${e.row.note}',
    for (final b in await l.watchBudgets(allDays).first)
      '${b.category?.seedKey} ${b.limit.satang} ${b.spent.satang}',
    for (final i in await l.watchItems().first)
      '${i.name} ${i.price} ${i.tickedAt}',
    for (final r in await l.watchRepeats().first)
      '${r.row.rhythm} ${r.row.firstDay} ${r.row.nextDay} ${r.row.remindDays} '
          '${r.amount.satang} ${r.wallet.name} ${r.category?.seedKey} ${r.row.note}',
    for (final p in await l.watchPlans().first)
      '${p.row.name} ${p.wallet.name} ${p.category?.seedKey} ${p.row.price} '
          '${p.row.down} ${p.row.interest} ${p.row.rate} ${p.row.firstDay} '
          '${p.row.done} ${p.left.satang} ${p.leftToPay.satang}',
    for (final a in await l.watchAssets().first) '${a.row}',
    for (final g in await l.watchGoals().first) '$g',
    for (final i in await l.watchTaxItems(2026).first) '$i',
    '${(await l.watchTaxProfile(2026).first)?.encode()}',
    for (final c in await l.watchCategories().first) '${c.seedKey} ${c.tax}',
    for (final e in await l.watchEntries(const EntryFilter(), limit: 999).first)
      if (e.row.tax != null) '${e.row.tax} ${e.row.withheld}',
  ];

  test('a backup brings everything back on another device', () async {
    final bytes = (await Backup.write(db)).data;
    final other = AppDatabase(NativeDatabase.memory());
    addTearDown(other.close);
    await Ledger(other).addEntry(
      EntryDraft(
        kind: EntryKind.expense,
        amount: const Money.baht(1),
        walletId: 'seed-cash',
        happenedAt: DateTime(2026),
        attachments: const [(file: 'a.webp', hash: 'x')],
      ),
    );
    final backup = Backup.read(bytes);
    expect(backup.walletCount, 6);
    await backup.restoreTo(other);
    expect(await summary(Ledger(other)), await summary(ledger));
  });

  group('pictures', () {
    Future<String> entry(List<String> files) => ledger.addEntry(
      EntryDraft(
        kind: EntryKind.expense,
        amount: const Money.baht(35),
        walletId: 'seed-cash',
        happenedAt: DateTime(2026, 12, 20),
        attachments: [for (final f in files) (file: f, hash: 'hash of $f')],
      ),
    );

    test('come back with their entry, in their order', () async {
      final id = await entry(['c.webp', 'a.webp', 'b.webp']);
      final rows = await ledger.watchAttachments(id).first;
      final gone = await entry(['of-a-deleted-entry.webp']);
      await ledger.deleteEntry(gone);
      final taken = await entry(['taken-off.webp']);
      await ledger.deleteAttachment(
        (await ledger.watchAttachments(taken).first).single.id,
      );

      final written = await Backup.write(db);
      expect(written.files, ['c.webp', 'a.webp', 'b.webp']);
      final backup = Backup.read(written.data);
      expect(backup.files, {'c.webp', 'a.webp', 'b.webp'});
      final other = AppDatabase(NativeDatabase.memory());
      addTearDown(other.close);
      await backup.restoreTo(other);
      expect(await Ledger(other).watchAttachments(id).first, rows);

      await backup.restoreTo(db, missing: {'a.webp'});
      expect(
        [for (final a in await ledger.watchAttachments(id).first) a.file],
        ['c.webp', 'b.webp'],
      );
    });

    test('of slips that wait come back too', () async {
      final slip = (
        file: 's.webp',
        hash: 's',
        name: 'slip.png',
        savedAt: DateTime(2026, 12, 20, 9, 30),
      );
      await ledger.addSlip(slip);
      await ledger.deleteSlip(
        (await ledger.addSlip((
          file: 'gone.webp',
          hash: 'gone',
          name: null,
          savedAt: null,
        ))).id,
      );
      await entry(['a.webp']);
      final rows = await ledger.watchSlips().first;
      final written = await Backup.write(db);
      expect(written.files, ['a.webp', 's.webp']);
      final other = AppDatabase(NativeDatabase.memory());
      addTearDown(other.close);
      await Ledger(other).addSlip(slip);
      final backup = Backup.read(written.data);
      await backup.restoreTo(other);
      expect(await Ledger(other).watchSlips().first, rows);
      await backup.restoreTo(other, missing: {'s.webp'});
      expect(await Ledger(other).watchSlips().first, isEmpty);
    });

    test('keep the reference of a slip, which old files do not have', () async {
      final slip = await ledger.addSlip((
        file: 's.webp',
        hash: 's',
        name: null,
        savedAt: null,
      ));
      final id = await ledger.addEntry(
        EntryDraft(
          kind: EntryKind.expense,
          amount: const Money.baht(35),
          walletId: 'seed-cash',
          happenedAt: DateTime(2026, 12, 20),
          attachments: const [(file: 's.webp', hash: 's')],
          slipId: slip.id,
          slipReference: const SlipReference('A1'),
        ),
      );
      Future<String?> reference() async =>
          (await ledger.watchAttachments(id).first).single.reference;
      final data = (await Backup.write(db)).data;
      await Backup.read(data).restoreTo(db);
      expect(await reference(), 'A1');
      final old = jsonDecode(utf8.decode(data)) as Map<String, Object?>
        ..['version'] = 16;
      for (final a in old['attachments']! as List) {
        (a as Map).remove('reference');
      }
      await Backup.read(utf8.encode(jsonEncode(old))).restoreTo(db);
      expect(await reference(), isNull);
    });

    test('wallets keep their bank, and old files get it by name', () async {
      final ledger = Ledger(db);
      final id = await ledger.addWallet(
        name: 'BAAC',
        type: WalletType.savings,
        brand: WalletBrand.gsb,
      );
      Future<WalletBrand?> brand() async => (await ledger.watchWallets().first)
          .firstWhere((w) => w.id == id)
          .row
          .brand;
      final data = (await Backup.write(db)).data;
      await Backup.read(data).restoreTo(db);
      expect(await brand(), WalletBrand.gsb);
      final old = jsonDecode(utf8.decode(data)) as Map<String, Object?>
        ..['version'] = 17;
      for (final w in old['wallets']! as List) {
        (w as Map).remove('brand');
      }
      await Backup.read(utf8.encode(jsonEncode(old))).restoreTo(db);
      expect(await brand(), WalletBrand.baac);
      // The ready-made cash wallet has no name, and is no bank.
      final cash = (await ledger.watchWallets().first).firstWhere(
        (w) => w.id == seedWallet,
      );
      expect(cash.row.name, isNull);
      expect(cash.row.brand, isNull);
    });

    test(
      'old files get the newer categories, new ones only their own',
      () async {
        final ledger = Ledger(db);
        await ledger.mergeCategory('seed-delivery', null);
        Future<Set<String>> ids() async => {
          for (final c in await ledger.watchCategories().first) c.id,
        };
        final data = (await Backup.write(db)).data;
        await Backup.read(data).restoreTo(db);
        expect(await ids(), isNot(contains('seed-delivery')));
        expect(await ids(), contains('seed-rent'));

        final newer = {for (final c in newerSeeds) 'seed-${c.key}'};
        final old = jsonDecode(utf8.decode(data)) as Map<String, Object?>
          ..['version'] = 18;
        (old['categories']! as List).removeWhere(
          (c) => newer.contains((c as Map)['id']),
        );
        await Backup.read(utf8.encode(jsonEncode(old))).restoreTo(db);
        expect(await ids(), containsAll(newer));

        // The same name as income is something else.
        (old['categories']! as List).add({
          ...(old['categories']! as List).first as Map,
          'id': 'mine',
          'seedKey': null,
          'name': 'Rent',
          'kind': 'income',
        });
        await Backup.read(utf8.encode(jsonEncode(old))).restoreTo(db);
        expect(await ids(), containsAll({'mine', 'seed-rent'}));
      },
    );

    test('from before pictures there are none', () async {
      final id = await entry(['a.webp']);
      final file =
          jsonDecode(utf8.decode((await Backup.write(db)).data))
                as Map<String, Object?>
            ..['version'] = 14
            ..remove('attachments')
            ..remove('slips');
      final backup = Backup.read(utf8.encode(jsonEncode(file)));
      expect(backup.files, isEmpty);
      await backup.restoreTo(db);
      expect(await ledger.watchAttachments(id).first, isEmpty);
    });

    test('with a name that leads somewhere else are refused', () async {
      await entry(['a.webp']);
      final text = utf8.decode((await Backup.write(db)).data);
      for (final name in ['../a.webp', 'b/a.webp', 'a.db', '.webp', '']) {
        expect(
          () => Backup.read(utf8.encode(text.replaceFirst('a.webp', name))),
          throwsA(isA<NotABackup>()),
          reason: name,
        );
      }
    });
  });

  test('a backup made under the old name Onyx can be restored', () async {
    final text = utf8.decode((await Backup.write(db)).data);
    final old = text.replaceFirst('"app": "jodjang"', '"app": "onyx"');
    expect(old, isNot(text));
    final other = AppDatabase(NativeDatabase.memory());
    addTearDown(other.close);
    await Backup.read(utf8.encode(old)).restoreTo(other);
    expect(await summary(Ledger(other)), await summary(ledger));
  });

  test('older backups, with fewer things in them, still fit', () async {
    for (final (version, missing) in [
      (2, ['budgets', 'repeats', 'items']),
      (3, ['repeats', 'items']),
      (4, ['items']),
      (5, <String>[]),
    ]) {
      final file = jsonDecode(
        utf8.decode((await Backup.write(db)).data),
      ) as Map<String, Object?>;
      file['version'] = version;
      missing.forEach(file.remove);
      for (final w in file['wallets']! as List<Object?>) {
        for (final key in [
          'creditLimit',
          'statementDay',
          'dueDay',
          'remindDays',
        ]) {
          (w! as Map).remove(key);
        }
      }
      final other = AppDatabase(NativeDatabase.memory());
      addTearDown(other.close);
      await fillWithSamples(Ledger(other));
      await Backup.read(utf8.encode(jsonEncode(file))).restoreTo(other);
      final restored = Ledger(other);
      expect(
        await restored.watchBudgets(allDays).first,
        version == 2 ? isEmpty : isNotEmpty,
      );
      expect(
        await restored.watchRepeats().first,
        version < 4 ? isEmpty : isNotEmpty,
      );
      expect(
        await restored.watchItems().first,
        version < 5 ? isEmpty : isNotEmpty,
      );
      final card = (await restored.watchWallets().first).last;
      expect(card.row.name, 'KTC');
      expect(card.terms, noTerms);
    }
  });

  test('plans in a backup from before loans are things bought', () async {
    final file = jsonDecode(
      utf8.decode((await Backup.write(db)).data),
    ) as Map<String, Object?>;
    expect([
      for (final p in file['plans']! as List<Object?>) (p! as Map)['kind'],
    ], containsAll(['purchase', 'vehicle', 'student']));
    file['version'] = 7;
    for (final p in file['plans']! as List<Object?>) {
      (p! as Map).remove('kind');
    }
    final other = AppDatabase(NativeDatabase.memory());
    addTearDown(other.close);
    await Backup.read(utf8.encode(jsonEncode(file))).restoreTo(other);
    final plans = await Ledger(other).watchPlans().first;
    expect(plans, isNotEmpty);
    expect(plans.every((p) => p.row.kind == PlanKind.purchase), isTrue);
  });

  test('a card with impossible days or limit is refused', () async {
    for (final (key, value) in [
      ('creditLimit', 0),
      ('statementDay', 32),
      ('dueDay', 0),
      ('remindDays', -1),
    ]) {
      final file = jsonDecode(
        utf8.decode((await Backup.write(db)).data),
      ) as Map<String, Object?>;
      ((file['wallets']! as List<Object?>).last! as Map)[key] = value;
      expect(
        () => Backup.read(utf8.encode(jsonEncode(file))),
        throwsA(isA<NotABackup>()),
        reason: key,
      );
    }
  });

  test('files that are not backups are refused', () {
    for (final text in [
      '',
      'hello',
      '[]',
      '{}',
      '{"app":"other","version":1}',
      '{"app":"onyx","version":1,"wallets":[{"id":1}]}',
    ]) {
      expect(
        () => Backup.read(utf8.encode(text)),
        throwsA(isA<NotABackup>()),
        reason: text,
      );
    }
    expect(
      () => Backup.read(utf8.encode('{"app":"onyx","version":99}')),
      throwsA(isA<BackupTooNew>()),
    );
  });

  test('a backup from before things were kept has none', () async {
    final file =
        jsonDecode(utf8.decode((await Backup.write(db)).data))
              as Map<String, Object?>
          ..['version'] = 10
          ..remove('assets')
          ..remove('goals');
    await Backup.read(utf8.encode(jsonEncode(file))).restoreTo(db);
    expect(await ledger.watchAssets().first, isEmpty);
    expect(await ledger.watchGoals().first, isEmpty);
    expect(await ledger.watchPeople().first, isNotEmpty);
  });

  test('a thing without a real name or day is refused', () async {
    for (final (key, value) in [
      ('name', ' '),
      ('valuedDay', 20260231),
      ('kind', 'boat'),
      ('value', 0),
    ]) {
      final file = jsonDecode(
        utf8.decode((await Backup.write(db)).data),
      ) as Map<String, Object?>;
      ((file['assets']! as List<Object?>).first! as Map<String, Object?>)[key] =
          value;
      expect(
        () => Backup.read(utf8.encode(jsonEncode(file))),
        throwsA(isA<NotABackup>()),
        reason: key,
      );
    }
  });

  test('a backup from before tax marks the ready-made categories', () async {
    final file =
        jsonDecode(utf8.decode((await Backup.write(db)).data))
              as Map<String, Object?>
          ..['version'] = 12
          ..remove('taxItems')
          ..remove('taxProfiles');
    for (final c in file['categories']! as List<Object?>) {
      (c! as Map).remove('tax');
    }
    await Backup.read(utf8.encode(jsonEncode(file))).restoreTo(db);
    expect(await ledger.watchTaxItems(2026).first, isEmpty);
    expect(await ledger.watchTaxProfile(2026).first, isNull);
    expect(
      {
        for (final c in await ledger.watchCategories().first)
          if (c.tax != null) c.seedKey: c.tax,
      },
      {
        'salary': TaxKind.salary,
        'bonus': TaxKind.salary,
        'freelance': TaxKind.work,
        'business': TaxKind.business,
        'overtime': TaxKind.salary,
        'dividends': TaxKind.dividends,
        'rental': TaxKind.rent,
      },
    );
  });

  test('a goal keeps what was in a wallet that is deleted', () async {
    final goal = (await ledger.watchGoals().first).firstWhere(
      (g) => g.walletId != null,
    );
    await ledger.mergeWallet(goal.walletId!, 'seed-cash');
    await Backup.read((await Backup.write(db)).data).restoreTo(db);
    final back = (await ledger.watchGoals().first).firstWhere(
      (g) => g.id == goal.id,
    );
    expect(back.walletId, isNull);
    expect(back.saved, const Money.baht(8000).satang);
  });

  test('a damaged backup changes nothing', () async {
    final before = await summary(ledger);
    final file = jsonDecode(
      utf8.decode((await Backup.write(db)).data),
    ) as Map<String, Object?>;
    ((file['entries']! as List<Object?>).last!
            as Map<String, Object?>)['walletId'] =
        'missing';
    final broken = Backup.read(utf8.encode(jsonEncode(file)));
    await expectLater(broken.restoreTo(db), throwsA(isA<NotABackup>()));
    expect(await summary(ledger), before);
  });

  test('the table quotes text and disarms formulas', () async {
    final empty = AppDatabase(NativeDatabase.memory());
    addTearDown(empty.close);
    for (final (i, note) in ['a, "b"', '=1+1', 'ข้าว'].indexed) {
      await Ledger(empty).addEntry(
        EntryDraft(
          kind: EntryKind.expense,
          amount: const Money(123405),
          walletId: 'seed-cash',
          categoryId: 'seed-food',
          note: note,
          happenedAt: DateTime(2026, 12, 13, 9, i),
        ),
      );
    }
    final csv = utf8.decode(
      await writeCsv(
        empty,
        header: ['Date', 'Note'],
        kind: (k) => k.name,
        wallet: (w) => 'Cash',
        category: (c) => 'Food',
      ),
    );
    final lines = csv.split('\r\n');
    expect(lines[0], endsWith('Date,Note'));
    expect(lines[1], '2026-12-13,09:00,expense,1234.05,Cash,,Food,"a, ""b"""');
    expect(lines[2], endsWith(",Food,'=1+1"));
    expect(lines[3], endsWith(',Food,ข้าว'));
  });
}
