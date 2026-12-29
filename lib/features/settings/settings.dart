import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/slip_source.dart';
import '../../state/providers.dart';
import '../backup/auto_backup.dart';
import '../home/home_layout.dart';

/// Choices about the app itself, saved with the rest of the data. Anything
/// not chosen yet has a default here.
@immutable
class Settings {
  const Settings([this.saved = const {}]);

  final Map<String, String> saved;

  static const _language = 'language';
  static const _theme = 'theme';
  static const _effects = 'effects';
  static const _started = 'started';
  static const _lastWallet = 'lastWallet';
  static const _lock = 'lock';
  static const _hideAmounts = 'hideAmounts';
  static const _home = 'home';
  static const _slipWallet = 'slipWallet.';
  static const _backupEvery = 'backupEvery';
  static const _backupFolder = 'backupFolder';
  static const _backupFolderName = 'backupFolderName';
  static const _backupId = 'backupId';
  static const _backupLast = 'backupLast';
  static const _backupFailed = 'backupFailed';

  /// Null follows the device.
  Locale? get locale => switch (saved[_language]) {
    final code? => Locale(code),
    null => null,
  };
  ThemeMode get theme => switch (saved[_theme]) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  /// Whether things may move.
  bool get fullEffects => saved[_effects] != 'light';

  /// Whether the setup of the first start is done.
  bool get started => saved[_started] == 'yes';

  /// The wallet of the last new entry, offered first for the next one.
  String? get lastWallet => saved[_lastWallet];

  /// The wallet that the last slip from [source] was paid from. It may be gone
  /// by now.
  String? slipWallet(SlipSource source) => saved['$_slipWallet${source.key}'];

  /// Whether the app asks for the screen lock of the device.
  bool get lock => saved[_lock] == 'yes';

  /// Whether dots stand in for every amount.
  bool get hideAmounts => saved[_hideAmounts] == 'yes';

  /// The order of the home page, for [HomeLayout].
  String? get home => saved[_home];

  /// Stays when they are turned off, see [BackupPlan.id].
  String? get backupId => saved[_backupId];

  /// The backups the app makes by itself. Null for none.
  BackupPlan? get backup {
    final every = BackupEvery.values.asNameMap()[saved[_backupEvery]];
    final folder = saved[_backupFolder];
    final id = backupId;
    if (every == null || folder == null || id == null) return null;
    final last = int.tryParse(saved[_backupLast] ?? '');
    return BackupPlan(
      every: every,
      folder: folder,
      folderName: saved[_backupFolderName] ?? '',
      id: id,
      last: last == null ? null : DateTime.fromMillisecondsSinceEpoch(last),
      failed: saved[_backupFailed] == 'yes',
    );
  }
}

/// What was saved when the app opened. Handed in from main.
final savedSettingsProvider = Provider<Settings>((_) => const Settings());

final settingsProvider = NotifierProvider<SettingsNotifier, Settings>(
  SettingsNotifier.new,
);

final homeLayoutProvider = Provider<HomeLayout>(
  (ref) => HomeLayout.decode(ref.watch(settingsProvider.select((s) => s.home))),
);

class SettingsNotifier extends Notifier<Settings> {
  @override
  Settings build() => ref.read(savedSettingsProvider);

  Future<void> setLocale(Locale? locale) =>
      _set(Settings._language, locale?.languageCode);

  Future<void> setTheme(ThemeMode mode) =>
      _set(Settings._theme, mode == ThemeMode.system ? null : mode.name);

  Future<void> setFullEffects(bool full) =>
      _set(Settings._effects, full ? null : 'light');

  /// Ends the setup of the first start once [work] is written: both or
  /// neither, so that it can be tried again.
  Future<void> finishSetup(Future<void> Function() work) async {
    final ledger = ref.read(ledgerProvider);
    await ledger.db.transaction(() async {
      await work();
      await ledger.setPreference(Settings._started, 'yes');
    });
    state = Settings({...state.saved, Settings._started: 'yes'});
  }

  Future<void> setLastWallet(String id) => _set(Settings._lastWallet, id);

  /// Remembers where a slip was paid from. Returns what takes that back, or
  /// null when nothing changed.
  VoidCallback? rememberSlipWallet(SlipSource? source, String id) {
    if (source == null) return null;
    final before = state.slipWallet(source);
    if (before == id) return null;
    final key = '${Settings._slipWallet}${source.key}';
    _set(key, id).ignore();
    return () {
      // Not what a later slip said.
      if (state.slipWallet(source) == id) _set(key, before).ignore();
    };
  }

  Future<void> setLock(bool on) => _set(Settings._lock, on ? 'yes' : null);

  Future<void> setHideAmounts(bool hide) =>
      _set(Settings._hideAmounts, hide ? 'yes' : null);

  Future<void> setHomeLayout(HomeLayout layout) =>
      _set(Settings._home, layout.encode());

  Future<void> setBackup(BackupPlan plan) => _setAll({
    Settings._backupEvery: plan.every.name,
    Settings._backupFolder: plan.folder,
    Settings._backupFolderName: plan.folderName,
    Settings._backupId: plan.id,
    Settings._backupLast: null,
    Settings._backupFailed: null,
  });

  /// Null for never. The folder is forgotten then, but not the id: the files
  /// are still those of this app when it is turned on again.
  Future<void> setBackupEvery(BackupEvery? every) => _setAll({
    Settings._backupEvery: every?.name,
    if (every == null) ...{
      Settings._backupFolder: null,
      Settings._backupFolderName: null,
      Settings._backupLast: null,
      Settings._backupFailed: null,
    },
  });

  /// [made] is when one was saved. Null when that did not work.
  Future<void> backupTried(DateTime? made) => _setAll({
    if (made != null) Settings._backupLast: '${made.millisecondsSinceEpoch}',
    Settings._backupFailed: made == null ? 'yes' : null,
  });

  Future<void> _set(String key, String? value) => _setAll({key: value});

  Future<void> _setAll(Map<String, String?> values) async {
    state = Settings({
      for (final MapEntry(key: k, value: v) in state.saved.entries)
        if (!values.containsKey(k)) k: v,
      for (final MapEntry(key: k, value: v) in values.entries) k: ?v,
    });
    final ledger = ref.read(ledgerProvider);
    // All or none, also when Android closes the app.
    await ledger.db.transaction(() async {
      for (final MapEntry(key: k, value: v) in values.entries) {
        await ledger.setPreference(k, v);
      }
    });
  }
}
