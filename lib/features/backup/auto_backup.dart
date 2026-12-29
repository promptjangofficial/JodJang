import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/pictures.dart';
import '../../data/backup.dart';
import '../../data/day.dart';
import '../../l10n/gen/strings.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/card.dart';
import '../../ui/chip.dart';
import '../../ui/names.dart';
import '../../ui/toast.dart';
import '../attachments/attachment_files.dart';
import '../settings/settings.dart';
import 'files.dart';

/// How often the app makes a backup by itself. Saved by name.
enum BackupEvery {
  day(1),
  week(7),
  month(30);

  const BackupEvery(this.days);

  final int days;
}

/// What the user chose for it, and how the last one went.
@immutable
class BackupPlan {
  const BackupPlan({
    required this.every,
    required this.folder,
    required this.folderName,
    required this.id,
    this.last,
    this.failed = false,
  });

  final BackupEvery every;

  /// Android's address of it.
  final String folder;
  final String folderName;

  /// In the name of every file, so that this app only ever removes its own:
  /// another device may use the same folder.
  final String id;
  final DateTime? last;

  /// Whether the last try did not work.
  final bool failed;

  /// How many are kept.
  static const keep = 5;

  /// Whether the next one should be there by [day], or was [late] days ago.
  bool due(Day day, {int late = 0}) {
    final last = this.last;
    if (last == null) return true;
    final made = Day.of(last);
    // The clock may have been set back since.
    return made.number > day.number ||
        made.plusDays(every.days + late).number <= day.number;
  }
}

/// Makes the backups. True while it is at it.
final autoBackupProvider = NotifierProvider<AutoBackup, bool>(AutoBackup.new);

class AutoBackup extends Notifier<bool> {
  Future<bool>? _work;

  @override
  bool build() => false;

  Future<void>? _turn;
  int _held = 0;

  /// Does [work] while no backup is made. One that is asked for waits, and
  /// none is made because it is due: a picker on screen also counts as leaving
  /// the app, and what is about to be replaced must not push out a good one.
  Future<T> hold<T>(Future<T> Function() work) async {
    final before = _turn;
    final done = Completer<void>();
    _turn = done.future;
    _held++;
    try {
      await before;
      return await work();
    } finally {
      _held--;
      done.complete();
    }
  }

  /// Makes one if it is due, or was [late] days ago.
  void runIfDue({int late = 0}) {
    if (_held > 0) return;
    final plan = ref.read(settingsProvider).backup;
    if (plan?.due(Day.of(DateTime.now()), late: late) ?? false) run().ignore();
  }

  /// Makes one now. False when that did not work, or nothing is set up.
  Future<bool> run() => _work ??= hold(_run).whenComplete(() {
    _work = null;
    if (ref.mounted) state = false;
  });

  Future<bool> _run() async {
    final plan = ref.read(settingsProvider).backup;
    if (plan == null) return false;
    state = true;
    final settings = ref.read(settingsProvider.notifier);
    final attachments = ref.read(attachmentFilesProvider);
    final now = DateTime.now();
    var good = false;
    try {
      final backup = await Backup.write(ref.read(ledgerProvider).db);
      await Files.saveInto(
        plan.folder,
        id: plan.id,
        time: _fileTime(now),
        keep: BackupPlan.keep,
        data: backup.data,
        folder: await attachments.folder(),
        files: backup.files,
      );
      good = true;
    } on Object {
      // Said on the home page until one works.
    }
    // Another folder may have been picked, or none any more.
    if (ref.mounted &&
        ref.read(settingsProvider).backup?.folder == plan.folder) {
      await settings.backupTried(good ? now : null);
    }
    return good;
  }

  /// Lets the user pick the folder, then makes the first one, which shows that
  /// it works. False when they backed out or it did not.
  Future<bool> start(BackupEvery every) async {
    final bool picked;
    try {
      picked = await hold(() async {
        final folder = await Files.pickFolder();
        if (folder == null) return false;
        final before = ref.read(settingsProvider).backup?.folder;
        await ref
            .read(settingsProvider.notifier)
            .setBackup(
              BackupPlan(
                every: every,
                folder: folder.uri,
                folderName: folder.name,
                id: ref.read(settingsProvider).backupId ?? _newId(),
              ),
            );
        if (before != null && before != folder.uri) {
          Files.releaseFolder(before).ignore();
        }
        return true;
      });
    } on Object {
      return false;
    }
    return !picked || await run();
  }

  /// Makes no more. The files stay where they are.
  Future<void> stop() => hold(() async {
    final folder = ref.read(settingsProvider).backup?.folder;
    await ref.read(settingsProvider.notifier).setBackupEvery(null);
    if (folder != null) Files.releaseFolder(folder).ignore();
  });

  static String _newId() =>
      Random.secure().nextInt(1 << 24).toRadixString(16).padLeft(6, '0');
}

/// [at] as 2026-12-13, for names of files.
String fileDate(DateTime at) {
  final d = Day.of(at).number.toString();
  return '${d.substring(0, 4)}-${d.substring(4, 6)}-${d.substring(6)}';
}

/// [at] as 2026-12-13-184205.
String _fileTime(DateTime at) {
  final time = [
    at.hour,
    at.minute,
    at.second,
  ].map((n) => '$n'.padLeft(2, '0')).join();
  return '${fileDate(at)}-$time';
}

/// Makes a backup that is due when the user leaves the app: everything is
/// written down then, and nothing on screen has to wait. Android can stop that
/// at any time, so one that is a day late is made while the app is open.
class BackupWatch extends ConsumerStatefulWidget {
  const BackupWatch({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<BackupWatch> createState() => _BackupWatchState();
}

class _BackupWatchState extends ConsumerState<BackupWatch> {
  late final AppLifecycleListener _life;
  Timer? _late;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      onHide: () {
        _late?.cancel();
        ref.read(autoBackupProvider.notifier).runIfDue();
      },
      onShow: _wait,
    );
    _wait();
  }

  /// Not at once, so that it slows no start down.
  void _wait() {
    _late?.cancel();
    if (ref.read(settingsProvider).backup == null) return;
    _late = Timer(
      const Duration(seconds: 20),
      () => ref.read(autoBackupProvider.notifier).runIfDue(late: 1),
    );
  }

  @override
  void dispose() {
    _late?.cancel();
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// How often, where to, and how the last one went.
class AutoBackupCard extends ConsumerWidget {
  const AutoBackupCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final c = context.colors;
    final small = context.type.bodySmall;
    final plan = ref.watch(settingsProvider.select((s) => s.backup));
    final busy = ref.watch(autoBackupProvider);
    final maker = ref.read(autoBackupProvider.notifier);
    Future<void> start(BackupEvery every) async {
      if (!await maker.start(every)) showToast(s.fileFailed);
    }

    final last = plan?.last;
    return FlatCard(
      title: s.autoBackup,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.autoBackupBody(BackupPlan.keep), style: small),
          const SizedBox(height: Space.m),
          Wrap(
            spacing: Space.s,
            runSpacing: Space.s,
            children: [
              for (final (label, every) in [
                (s.never, null),
                (s.everyDay, BackupEvery.day),
                (s.everyWeek, BackupEvery.week),
                (s.everyMonth, BackupEvery.month),
              ])
                ChoiceTile(
                  label: label,
                  color: c.bg,
                  selected: plan?.every == every,
                  onTap: () {
                    if (every == plan?.every) return;
                    if (every == null) {
                      maker.stop().ignore();
                    } else if (plan == null) {
                      start(every).ignore();
                    } else {
                      ref
                          .read(settingsProvider.notifier)
                          .setBackupEvery(every)
                          .ignore();
                    }
                  },
                ),
            ],
          ),
          if (plan != null) ...[
            const SizedBox(height: Space.m),
            Semantics(
              liveRegion: true,
              child: Text(
                [
                  if (busy) s.backupBusy else if (plan.failed) s.backupFailed,
                  if (last != null)
                    s.backupLast(
                      '${s.dayName(Day.of(last), ref.watch(todayProvider))} '
                      '${s.clock(last)}',
                    ),
                ].join(' '),
                style: plan.failed && !busy
                    ? small!.copyWith(color: c.expense)
                    : small,
              ),
            ),
            const SizedBox(height: Space.s),
            Wrap(
              spacing: Space.s,
              runSpacing: Space.s,
              children: [
                ChoiceTile(
                  icon: Icons.folder_outlined,
                  label: plan.folderName.isEmpty
                      ? s.backupFolder
                      : plan.folderName,
                  color: c.bg,
                  onTap: () => start(plan.every),
                ),
                ChoiceTile(
                  icon: Icons.save_outlined,
                  label: s.backupNow,
                  color: c.bg,
                  onTap: () async =>
                      showToast(await maker.run() ? s.fileSaved : s.fileFailed),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// On the home page as long as the last backup did not work.
class BackupFailedCard extends ConsumerWidget {
  const BackupFailedCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    return FlatCard(
      onTap: () async {
        final maker = ref.read(autoBackupProvider.notifier);
        final plan = ref.read(settingsProvider).backup;
        // The folder may only have been away for a while.
        if (plan == null || await maker.run()) return;
        if (!await maker.start(plan.every)) showToast(s.fileFailed);
      },
      child: Row(
        children: [
          const Art('savings', size: 52, tinted: true),
          const SizedBox(width: Space.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.backupFailed, style: context.type.titleMedium),
                const SizedBox(height: 2),
                Text(s.backupFailedBody, style: context.type.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
