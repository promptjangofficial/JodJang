import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings/settings.dart';
import 'device_lock.dart';

/// Whether the app is locked right now. It is when it starts and when the
/// user comes back after a while, if they turned the lock on.
final lockProvider = NotifierProvider<LockNotifier, bool>(LockNotifier.new);

/// The time. Tests move it along.
final clockProvider = Provider<DateTime Function()>((_) => DateTime.now);

class LockNotifier extends Notifier<bool> {
  /// Long enough to look something up in another app, or to pick a file.
  static const grace = Duration(minutes: 1);

  DateTime? _left;
  bool _asking = false;

  @override
  bool build() {
    final on = ref.read(settingsProvider).lock;
    if (on) _cover(true);
    return on;
  }

  /// Whether Android is asking right now.
  bool get asking => _asking;

  /// The app went out of sight.
  void left() => _left ??= ref.read(clockProvider)();

  /// The app is about to be seen again. Closes it even while Android is still
  /// asking, so that nothing is seen before the answer is here.
  void back() {
    final left = _left;
    _left = null;
    if (left == null || !ref.read(settingsProvider).lock) return;
    final away = ref.read(clockProvider)().difference(left);
    // Below zero the clock was changed meanwhile.
    if (away >= grace || away.isNegative) state = true;
  }

  Future<LockAnswer> _ask(String title) async {
    if (_asking) return LockAnswer.no;
    _asking = true;
    LockAnswer answer;
    try {
      answer = await ref.read(deviceLockProvider).ask(title);
    } on Object {
      answer = LockAnswer.no;
    }
    _asking = false;
    // With the screen lock gone there is nothing left to ask for, and shutting
    // the user out of their own data would be worse.
    if (answer != LockAnswer.no) {
      _left = null;
      state = false;
    }
    return answer;
  }

  /// Opens the app again, unless the user could not unlock the device.
  Future<void> unlock(String title) => _ask(title);

  /// Turns the lock on or off. Both have to be confirmed: on, to be sure that
  /// it works, and off, because the app may be in other hands.
  Future<LockAnswer> turn({required bool on, required String title}) async {
    final answer = await _ask(title);
    if (answer == LockAnswer.yes || (answer == LockAnswer.none && !on)) {
      await ref.read(settingsProvider.notifier).setLock(on);
      _cover(on);
    }
    return answer;
  }

  void _cover(bool on) =>
      ref.read(deviceLockProvider).cover(on: on).catchError((Object _) {});
}

/// Keeps every page from being closed while the app is locked. A back gesture
/// goes to all who want it, so being asked first is not enough.
class LockedPages extends NavigatorObserver implements PopEntry<Object?> {
  @override
  final ValueNotifier<bool> canPopNotifier = ValueNotifier(true);

  @override
  void onPopInvoked(bool didPop) {}

  @override
  void onPopInvokedWithResult(bool didPop, Object? result) {}

  void _add(Route<dynamic>? route) {
    if (route is ModalRoute) route.registerPopEntry(this);
  }

  void _drop(Route<dynamic>? route) {
    if (route is ModalRoute) route.unregisterPopEntry(this);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _add(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _drop(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _drop(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _drop(oldRoute);
    _add(newRoute);
  }
}

final lockedPagesProvider = Provider<LockedPages>((ref) {
  final pages = LockedPages();
  ref
    ..listen(
      lockProvider,
      (_, locked) => pages.canPopNotifier.value = !locked,
      fireImmediately: true,
    )
    ..onDispose(pages.canPopNotifier.dispose);
  return pages;
});

/// Tells the lock when the app comes and goes, and keeps the back button from
/// reaching what is behind it. Has to be above the app: whoever is there
/// first is asked first.
class LockWatch extends ConsumerStatefulWidget {
  const LockWatch({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<LockWatch> createState() => _LockWatchState();
}

class _LockWatchState extends ConsumerState<LockWatch>
    with WidgetsBindingObserver {
  AppLifecycleState? _was;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  static bool _outOfSight(AppLifecycleState? state) => switch (state) {
    AppLifecycleState.hidden ||
    AppLifecycleState.paused ||
    AppLifecycleState.detached => true,
    _ => false,
  };

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final lock = ref.read(lockProvider.notifier);
    if (_outOfSight(state) && !_outOfSight(_was)) lock.left();
    if (!_outOfSight(state) && _outOfSight(_was)) lock.back();
    _was = state;
  }

  bool get _locked => ref.read(lockProvider);

  @override
  Future<bool> didPopRoute() async {
    if (_locked) SystemNavigator.pop().ignore();
    return _locked;
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) => _locked;

  @override
  void handleCommitBackGesture() {
    if (_locked) SystemNavigator.pop().ignore();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
