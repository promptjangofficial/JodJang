import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/slip_source.dart';
import '../../state/providers.dart';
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

  Future<void> _set(String key, String? value) {
    state = Settings({
      for (final MapEntry(key: k, value: v) in state.saved.entries)
        if (k != key) k: v,
      key: ?value,
    });
    return ref.read(ledgerProvider).setPreference(key, value);
  }
}
