import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/data/database.dart';
import 'package:jodjang/data/entry_filter.dart';
import 'package:jodjang/data/ledger.dart';
import 'package:jodjang/features/attachments/attachment_files.dart';
import 'package:jodjang/money/entry_kind.dart';
import 'package:jodjang/money/money.dart';

class _Files extends AttachmentFiles {
  const _Files(this.at);

  final Directory at;

  @override
  Future<Directory?> folder() async => at;
}

void main() {
  late Ledger ledger;
  late DateTime now;

  setUp(() {
    now = DateTime.now();
    ledger = Ledger(AppDatabase(NativeDatabase.memory()), clock: () => now);
  });
  tearDown(() => ledger.db.close());

  EntryDraft draft([List<String> files = const []]) => EntryDraft(
    kind: EntryKind.expense,
    amount: const Money.baht(35),
    walletId: 'seed-cash',
    happenedAt: now,
    attachments: [for (final f in files) (file: f, hash: 'hash of $f')],
  );
  Future<List<String>> filesOf(String id) async => [
    for (final a in await ledger.watchAttachments(id).first) a.file,
  ];

  test('pictures are saved with their entry, in their order', () async {
    final names = [for (var i = 0; i < 10; i++) '${9 - i}.webp'];
    final id = await ledger.addEntry(draft(names));
    expect(await filesOf(id), names);
    await ledger.addAttachments(id, [(file: 'last.webp', hash: 'x')]);
    expect(await filesOf(id), [...names, 'last.webp']);
    await ledger.changeEntry(id, draft());
    expect(await filesOf(id), hasLength(11));
  });

  test('a list knows which entries have pictures', () async {
    Future<List<bool>> attached() async => [
      for (final e
          in await ledger.watchEntries(const EntryFilter(), limit: 9).first)
        e.attached,
    ];
    final id = await ledger.addEntry(draft(['a']));
    await ledger.addEntry(draft());
    expect(await attached(), [false, true]);
    final row = (await ledger.watchAttachments(id).first).single;
    await ledger.deleteAttachment(row.id);
    expect(await attached(), [false, false]);
    expect(await filesOf(id), isEmpty);
    await ledger.restoreAttachment(row.id);
    expect(await attached(), [false, true]);
  });

  test('a list hears of a new picture', () async {
    final id = await ledger.addEntry(draft());
    final seen = ledger
        .watchEntries(const EntryFilter(), limit: 9)
        .map((l) => l.single.attached);
    final done = expectLater(seen, emitsInOrder([false, true]));
    await pumpEventQueue();
    await ledger.addAttachments(id, [(file: 'a', hash: 'x')]);
    await done;
  });

  test('what several entries share is pictured with the first', () async {
    final ids = await ledger.addEntries(
      [draft(), draft()],
      attachments: [(file: 'a', hash: 'x')],
    );
    expect(await filesOf(ids.first), ['a']);
    expect(await filesOf(ids.last), isEmpty);
  });

  test('tidying up removes only what nothing needs', () async {
    final folder = await Directory.systemTemp.createTemp('attachments');
    addTearDown(() => folder.delete(recursive: true));
    final start = now;
    Future<void> file(String name, {int days = 30}) async {
      final f = File('${folder.path}/$name');
      await f.writeAsString(name);
      await f.setLastModified(start.subtract(Duration(days: days)));
    }

    for (final name in [
      'kept',
      'taken off',
      'just taken off',
      'of a deleted entry',
      'of a just deleted entry',
      'never saved',
      'half.webp.part',
    ]) {
      await file(name);
    }
    await file('not saved yet', days: 0);

    now = start.subtract(const Duration(days: 9));
    final id = await ledger.addEntry(
      draft(['kept', 'taken off', 'just taken off']),
    );
    final gone = await ledger.addEntry(draft(['of a deleted entry']));
    final going = await ledger.addEntry(draft(['of a just deleted entry']));
    final rows = await ledger.watchAttachments(id).first;
    await ledger.deleteAttachment(rows[1].id);
    await ledger.deleteEntry(gone);
    now = start;
    await ledger.deleteAttachment(rows[2].id);
    await ledger.deleteEntry(going);

    await _Files(folder).tidy(ledger);
    expect(
      {for (final f in folder.listSync()) f.uri.pathSegments.last},
      {'kept', 'just taken off', 'of a just deleted entry', 'not saved yet'},
    );
  });

  test('files are found and moved in, also over the same ones', () async {
    final temp = await Directory.systemTemp.createTemp('attachments');
    addTearDown(() => temp.delete(recursive: true));
    final from = await Directory('${temp.path}/from').create();
    final files = _Files(Directory('${temp.path}/not there yet'));
    expect(await files.among({'a', 'b'}), isEmpty);
    await File('${from.path}/a').writeAsString('first');
    await files.take(from, {'a'});
    await File('${from.path}/a').writeAsString('second');
    await files.take(from, {'a'});
    final file = File('${files.at.path}/a');
    await file.setLastModified(DateTime(2020));
    expect(await files.among({'a', 'b'}), {'a'});
    // Tidying up must not take it before it is used.
    await files.tidy(ledger);
    expect(file.existsSync(), isTrue);
    expect(File('${files.at.path}/a').readAsStringSync(), 'second');
    expect(from.listSync(), isEmpty);
    await expectLater(
      files.take(from, {'b'}),
      throwsA(isA<FileSystemException>()),
    );
  });

  group('a slip', () {
    NewSlip slip(String name) => (
      file: '$name.webp',
      hash: name,
      name: '$name.png',
      savedAt: DateTime(2026, 12, 20, 9, 30),
    );
    Future<List<String>> waiting() async => [
      for (final s in await ledger.watchSlips().first) s.hash,
    ];

    test('waits once, until there is an entry from it', () async {
      final a = (await ledger.addSlip(slip('a'))).id;
      final b = (await ledger.addSlip(slip('b'))).id;
      expect((await ledger.addSlip(slip('a'))).id, a);
      expect(await waiting(), ['a', 'b']);
      final id = await ledger.addEntry(
        EntryDraft(
          kind: EntryKind.expense,
          amount: const Money.baht(35),
          walletId: 'seed-cash',
          happenedAt: now,
          attachments: [(file: 'a.webp', hash: 'a')],
          slipId: a,
        ),
      );
      expect(await waiting(), ['b']);
      await ledger.unfileSlip(a, [id]);
      expect(await waiting(), ['a', 'b']);
      expect(
        await ledger.watchEntries(const EntryFilter(), limit: 9).first,
        isEmpty,
      );
      final ids = await ledger.addEntries([draft(), draft()], slipId: b);
      expect(ids, hasLength(2));
      expect(await waiting(), ['a']);
      // Not again, and nothing is left of the try.
      await expectLater(
        ledger.addEntries([draft()], slipId: b),
        throwsStateError,
      );
      expect(
        await ledger.watchEntries(const EntryFilter(), limit: 9).first,
        hasLength(2),
      );
    });

    test('keeps its file while it waits or may come back', () async {
      final start = now;
      now = start.subtract(const Duration(days: 9));
      await ledger.addSlip(slip('waiting'));
      await ledger.deleteSlip((await ledger.addSlip(slip('gone'))).id);
      now = start;
      await ledger.deleteSlip((await ledger.addSlip(slip('just gone'))).id);
      expect(
        await ledger.neededFiles(since: start.subtract(AttachmentFiles.grace)),
        {'waiting.webp', 'just gone.webp'},
      );
    });
  });

  test('tidying up without a folder is no problem', () async {
    await const AttachmentFiles().tidy(ledger);
    await _Files(Directory('/nowhere/at all')).tidy(ledger);
  });
}
