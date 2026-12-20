import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/pictures.dart';
import '../../data/backup.dart';
import '../../data/day.dart';
import '../../l10n/gen/strings.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/card.dart';
import '../../ui/names.dart';
import '../../ui/page_list.dart';
import '../../ui/toast.dart';
import '../attachments/attachment_files.dart';
import 'files.dart';

class BackupTab extends ConsumerStatefulWidget {
  const BackupTab({super.key});

  @override
  ConsumerState<BackupTab> createState() => _BackupTabState();
}

class _BackupTabState extends ConsumerState<BackupTab> {
  bool _busy = false;

  /// One thing at a time, so a file is never written while it is replaced.
  Future<void> _run(Future<void> Function(Strings s) work) async {
    if (_busy) return;
    final s = Strings.of(context);
    setState(() => _busy = true);
    try {
      await work(s);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save(Strings s, Future<bool> Function() save) async {
    try {
      if (await save()) showToast(s.fileSaved);
    } on Object {
      showToast(s.fileFailed);
    }
  }

  /// Today as 2026-12-13, for file names.
  String get _date {
    final d = Day.of(DateTime.now()).number.toString();
    return '${d.substring(0, 4)}-${d.substring(4, 6)}-${d.substring(6)}';
  }

  Future<void> _saveBackup(Strings s) {
    final db = ref.read(ledgerProvider).db;
    final attachments = ref.read(attachmentFilesProvider);
    return _save(s, () async {
      final backup = await Backup.write(db);
      return Files.saveBackup(
        name: 'jodjang-backup-$_date.zip',
        data: backup.data,
        folder: await attachments.folder(),
        files: backup.files,
      );
    });
  }

  Future<void> _saveCsv(Strings s) {
    final db = ref.read(ledgerProvider).db;
    return _save(
      s,
      () async => Files.save(
        name: 'jodjang-$_date.csv',
        type: 'text/csv',
        bytes: await writeCsv(
          db,
          header: [
            s.csvDate,
            s.csvTime,
            s.walletType,
            s.csvAmount,
            s.csvWallet,
            s.toWallet,
            s.csvCategory,
            s.note,
          ],
          kind: s.kind,
          wallet: s.wallet,
          category: s.category,
        ),
      ),
    );
  }

  Future<void> _restore(Strings s) async {
    final db = ref.read(ledgerProvider).db;
    final attachments = ref.read(attachmentFilesProvider);
    OpenedBackup? opened;
    try {
      opened = await Files.openBackup();
      if (opened == null) return;
      final backup = Backup.read(opened.data);
      final inside = backup.files.intersection(opened.files);
      final outside = backup.files.difference(inside);
      // What the file lacks may still be on this device.
      final missing = outside.difference(await attachments.among(outside));
      final pictures = backup.files.length - missing.length;
      if (!mounted) return;
      final sure = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(s.restoreTitle),
          content: Text(
            [
              if (pictures == 0)
                s.restoreBody(backup.entryCount, backup.walletCount)
              else
                s.restoreBodyPictures(
                  backup.entryCount,
                  backup.walletCount,
                  pictures,
                ),
              if (missing.isNotEmpty) s.restoreMissing(missing.length),
            ].join('\n\n'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(s.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(
                foregroundColor: context.colors.expense,
              ),
              child: Text(s.restoreConfirm),
            ),
          ],
        ),
      );
      if (sure != true) return;
      await attachments.take(opened.folder, inside);
      await backup.restoreTo(db, missing: missing);
      showToast(s.restored);
    } on BackupTooNew {
      showToast(s.restoreTooNew);
    } on PlatformException catch (e) {
      showToast(e.code == 'space' ? s.restoreNoRoom : s.restoreNotBackup);
    } on FileSystemException {
      showToast(s.restoreNoRoom);
    } on Object {
      showToast(s.restoreNotBackup);
    } finally {
      opened?.folder.delete(recursive: true).ignore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    Widget card(
      String picture,
      String title,
      String body,
      Future<void> Function(Strings) work,
    ) => FlatCard(
      onTap: _busy ? null : () => _run(work),
      child: Row(
        children: [
          Art(picture, size: 52, tinted: true),
          const SizedBox(width: Space.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.type.titleMedium),
                const SizedBox(height: 2),
                Text(body, style: context.type.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
    return CardPage(
      cards: [
        card('savings', s.backupSave, s.backupSaveBody, _saveBackup),
        card('undo', s.backupRestore, s.backupRestoreBody, _restore),
        card('receipt', s.csvSave, s.csvSaveBody, _saveCsv),
      ],
    );
  }
}
