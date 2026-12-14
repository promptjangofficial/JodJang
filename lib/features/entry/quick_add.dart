import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../money/entry_kind.dart';

/// The widget on the home screen, which opens the app to add an entry. Does
/// nothing here, which is what tests need.
class QuickAdd {
  const QuickAdd();

  /// What was tapped and not taken yet, also when that started the app.
  Future<EntryKind?> take() async => null;

  /// [then] is called when something is tapped while the app is open.
  void onTapped(VoidCallback? then) {}

  /// The language of its words. Null follows the device.
  Future<void> setLanguage(String? code) async {}

  /// Whether the app may offer to put it on the home screen.
  Future<bool> canPlace() async => true;

  /// Android asks the user where it should go. Some devices want a permission
  /// for it, and do nothing at all once that was refused.
  Future<void> place() async {}

  /// How many of them are on the home screen.
  Future<int> count() async => 0;
}

/// The other half is AddWidget.kt.
class AndroidQuickAdd extends QuickAdd {
  const AndroidQuickAdd();

  static const _channel = MethodChannel('jodjang/add');

  @override
  Future<EntryKind?> take() async =>
      switch (await _channel.invokeMethod<String>('take')) {
        'expense' => EntryKind.expense,
        'income' => EntryKind.income,
        'transfer' => EntryKind.transfer,
        _ => null,
      };

  @override
  void onTapped(VoidCallback? then) =>
      _channel.setMethodCallHandler(then == null ? null : (_) async => then());

  @override
  Future<void> setLanguage(String? code) =>
      _channel.invokeMethod('language', {'code': code});

  @override
  Future<bool> canPlace() async =>
      await _channel.invokeMethod<bool>('canPlace') ?? false;

  @override
  Future<void> place() => _channel.invokeMethod('place');

  @override
  Future<int> count() async => await _channel.invokeMethod<int>('count') ?? 0;
}

final quickAddProvider = Provider<QuickAdd>((_) => const QuickAdd());

final canPlaceProvider = FutureProvider<bool>(
  (ref) => ref.watch(quickAddProvider).canPlace(),
);
