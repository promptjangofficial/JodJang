import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/data/backup.dart';
import 'package:jodjang/data/database.dart';
import 'package:jodjang/data/day.dart';
import 'package:jodjang/data/entry_filter.dart';
import 'package:jodjang/data/ledger.dart';
import 'package:jodjang/money/entry_kind.dart';
import 'package:jodjang/money/money.dart';

void main() {
  late AppDatabase db;
  late Ledger ledger;
  final noon = DateTime(2026, 12, 15, 12);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    ledger = Ledger(db, clock: () => noon);
  });
  tearDown(() => db.close());

  Future<List<Person>> people() => ledger.watchPeople().first;
  Future<Person> person(String id) async =>
      (await people()).firstWhere((p) => p.id == id);
  Future<Money> cash() async => (await ledger.watchWallets().first)
      .firstWhere((w) => w.id == 'seed-cash')
      .balance;
  Future<List<String>> move(String id, PersonMove move, Money amount) async =>
      ledger.addEntries(
        (await person(id)).drafts(
          move,
          amount,
          walletId: 'seed-cash',
          at: noon,
          note: move.name,
          interestNote: '${move.name}: interest',
          interestCategoryId: 'seed-interest',
        ),
      );
  Future<Sum> sum() => ledger.watchSum(const EntryFilter()).first;

  test('lent, then paid back in parts', () async {
    final ann = await ledger.addPerson('  Ann ');
    expect((await person(ann)).row.name, 'Ann');
    expect((await person(ann)).settled, isTrue);
    expect((await person(ann)).lastDay, isNull);

    await move(ann, PersonMove.lend, const Money.baht(3000));
    expect((await person(ann)).owed, const Money.baht(3000));
    expect(await cash(), const Money.baht(-3000));
    await move(ann, PersonMove.gotBack, const Money.baht(1000));
    await move(ann, PersonMove.gotBack, const Money.baht(500));
    final p = await person(ann);
    expect(p.owed, const Money.baht(1500));
    expect(p.lastDay, Day.of(noon));
    expect(p.lastWalletId, 'seed-cash');
    expect(p.owedBack(PersonMove.gotBack), const Money.baht(1500));
    expect(p.owedBack(PersonMove.payBack), Money.zero);
    expect(await cash(), const Money.baht(-1500));

    // None of it is spending or income.
    final s = await sum();
    expect(s.income, Money.zero);
    expect(s.expense, Money.zero);
  });

  test('borrowed, then paid back', () async {
    final o = await ledger.addPerson('O');
    await move(o, PersonMove.borrow, const Money.baht(500));
    expect((await person(o)).owed, const Money.baht(-500));
    expect(
      (await person(o)).owedBack(PersonMove.payBack),
      const Money.baht(500),
    );
    await move(o, PersonMove.payBack, const Money.baht(500));
    expect((await person(o)).settled, isTrue);
    expect(await cash(), Money.zero);
  });

  test('what is paid back beyond what was owed is interest', () async {
    final ann = await ledger.addPerson('Ann');
    await move(ann, PersonMove.lend, const Money.baht(1000));
    await move(ann, PersonMove.gotBack, const Money.baht(1100));
    expect((await person(ann)).settled, isTrue);
    expect((await sum()).income, const Money.baht(100));
    final interest =
        (await ledger
                .watchEntries(
                  const EntryFilter(kind: EntryKind.income),
                  limit: 9,
                )
                .first)
            .single;
    expect(interest.row.categoryId, 'seed-interest');
    expect(interest.row.personId, ann);
    expect(interest.row.note, 'gotBack: interest');

    final o = await ledger.addPerson('O');
    await move(o, PersonMove.borrow, const Money.baht(1000));
    await move(o, PersonMove.payBack, const Money.baht(1050));
    expect((await person(o)).settled, isTrue);
    expect((await sum()).expense, const Money.baht(50));
  });

  test('lending more or paying back with nothing owed is all debt', () async {
    final ann = await ledger.addPerson('Ann');
    final drafts = (await person(ann)).drafts(
      PersonMove.gotBack,
      const Money.baht(100),
      walletId: 'seed-cash',
      at: noon,
      note: '',
      interestNote: '',
    );
    expect(drafts.single.kind, EntryKind.debtIn);
    expect(drafts.single.amount, const Money.baht(100));
  });

  test('owed from before the app moves no wallet', () async {
    final m = await ledger.addPerson('Mook', opening: const Money.baht(1500));
    expect((await person(m)).owed, const Money.baht(1500));
    expect(await cash(), Money.zero);
    await move(m, PersonMove.gotBack, const Money.baht(1500));
    expect((await person(m)).settled, isTrue);

    await ledger.changePerson(m, 'Mook', opening: const Money.baht(-200));
    expect((await person(m)).owed, const Money.baht(-1700));
  });

  test('those who owe or are owed come first, then the newest', () async {
    final a = await ledger.addPerson('A');
    final b = await ledger.addPerson('B');
    final c = await ledger.addPerson('C', opening: const Money(1));
    expect([for (final p in await people()) p.row.name], ['C', 'B', 'A']);
    await move(a, PersonMove.lend, const Money.baht(1));
    expect([for (final p in await people()) p.row.name], ['C', 'A', 'B']);
    expect(b, isNotEmpty);
    expect(c, isNotEmpty);
  });

  test('a person can be deleted and brought back; the money stays', () async {
    final ann = await ledger.addPerson('Ann');
    await move(ann, PersonMove.lend, const Money.baht(300));
    await ledger.deletePerson(ann);
    expect(await people(), isEmpty);
    expect(await cash(), const Money.baht(-300));
    await ledger.restorePerson(ann);
    expect((await person(ann)).owed, const Money.baht(300));
  });

  test('entries of one person, and undo', () async {
    final ann = await ledger.addPerson('Ann');
    final o = await ledger.addPerson('O');
    final ids = await move(ann, PersonMove.lend, const Money.baht(300));
    await move(o, PersonMove.borrow, const Money.baht(100));
    final mine = await ledger
        .watchEntries(EntryFilter(personId: ann), limit: 9)
        .first;
    expect([for (final e in mine) e.row.id], ids);

    await ledger.deleteEntries(ids);
    expect((await person(ann)).settled, isTrue);
    expect(await cash(), const Money.baht(100));
  });

  test('a backup keeps people and who an entry was with', () async {
    final ann = await ledger.addPerson('Ann', opening: const Money.baht(20));
    await move(ann, PersonMove.lend, const Money.baht(300));
    final gone = await ledger.addPerson('Gone');
    await move(gone, PersonMove.borrow, const Money.baht(50));
    await ledger.deletePerson(gone);

    final bytes = (await Backup.write(db)).data;
    final other = AppDatabase(NativeDatabase.memory());
    addTearDown(other.close);
    await Backup.read(bytes).restoreTo(other);
    final back = await Ledger(other).watchPeople().first;
    expect([for (final p in back) p.row.name], ['Ann']);
    expect(back.single.owed, const Money.baht(320));
    // Money with someone deleted stays, without them.
    final entries = await Ledger(other)
        .watchEntries(const EntryFilter(), limit: 9)
        .first;
    expect(entries, hasLength(2));
    expect(
      entries.where((e) => e.row.personId == null).single.amount,
      const Money.baht(50),
    );

    // An older backup has no people.
    final file = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
    file
      ..['version'] = 9
      ..remove('people');
    for (final e in file['entries']! as List<Object?>) {
      (e! as Map).remove('personId');
    }
    final old = Backup.read(utf8.encode(jsonEncode(file)));
    final third = AppDatabase(NativeDatabase.memory());
    addTearDown(third.close);
    await old.restoreTo(third);
    expect(await Ledger(third).watchPeople().first, isEmpty);

    // Nobody without a name.
    file
      ..['version'] = 10
      ..['people'] = [
        {'id': 'x', 'name': ' ', 'opening': 0, 'createdAt': 1, 'updatedAt': 1},
      ];
    expect(
      () => Backup.read(utf8.encode(jsonEncode(file))),
      throwsA(isA<NotABackup>()),
    );
  });
}
