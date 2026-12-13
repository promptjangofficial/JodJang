import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/backup.dart';
import '../../data/day.dart';
import '../../l10n/gen/strings.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/card.dart';
import '../../ui/names.dart';
import '../../ui/page_list.dart';
import '../../ui/toast.dart';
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

  Future<void> _save(
    Strings s,
    String name,
    String type,
    Future<Uint8List> Function() make,
  ) async {
    try {
      final saved = await Files.save(
        name: name,
        type: type,
        bytes: await make(),
      );
      if (saved) showToast(s.fileSaved);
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
    return _save(
      s,
      'onyx-backup-$_date.json',
      'application/json',
      () => Backup.write(db),
    );
  }

  Future<void> _saveCsv(Strings s) {
    final db = ref.read(ledgerProvider).db;
    return _save(
      s,
      'onyx-$_date.csv',
      'text/csv',
      () => writeCsv(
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
    );
  }

  Future<void> _restore(Strings s) async {
    final db = ref.read(ledgerProvider).db;
    try {
      final bytes = await Files.open();
      if (bytes == null) return;
      final backup = Backup.read(bytes);
      if (!mounted) return;
      final sure = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(s.restoreTitle),
          content: Text(s.restoreBody(backup.entryCount, backup.walletCount)),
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
      await backup.restoreTo(db);
      showToast(s.restored);
    } on BackupTooNew {
      showToast(s.restoreTooNew);
    } on Object {
      showToast(s.restoreNotBackup);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    Widget card(
      IconData icon,
      String title,
      String body,
      Future<void> Function(Strings) work,
    ) => OnyxCard(
      onTap: _busy ? null : () => _run(work),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22),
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
        card(
          Icons.file_download_outlined,
          s.backupSave,
          s.backupSaveBody,
          _saveBackup,
        ),
        card(
          Icons.settings_backup_restore_rounded,
          s.backupRestore,
          s.backupRestoreBody,
          _restore,
        ),
        card(Icons.table_chart_outlined, s.csvSave, s.csvSaveBody, _saveCsv),
      ],
    );
  }
}
