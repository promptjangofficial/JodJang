import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/day.dart';
import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../state/providers.dart';
import '../../ui/names.dart';
import '../settings/settings.dart';

/// One notification, in the morning of [day].
@immutable
class Reminder {
  const Reminder({
    required this.tag,
    required this.day,
    required this.title,
    required this.body,
  });

  /// Stays the same as long as it is about the same thing on the same day.
  final String tag;
  final Day day;
  final String title;
  final String body;

  Map<String, Object> toJson() => {
    'tag': tag,
    'day': day.number,
    'title': title,
    'body': body,
  };
}

/// Where reminders go. Does nothing here, which is what tests and the preview
/// with its made-up data need.
class Reminders {
  const Reminders();

  /// Replaces all that were set before.
  Future<void> set(List<Reminder> all, {required String channel}) async {}

  /// Whether Android shows them.
  Future<bool> allowed() async => true;

  /// Asks the user, and tells whether they are allowed now.
  Future<bool> allow() async => true;

  Future<void> openSettings() async {}

  /// [then] is called when one is tapped while the app is open.
  void onOpened(VoidCallback? then) {}
}

/// The other half is Reminders.kt.
class AndroidReminders extends Reminders {
  const AndroidReminders();

  static const _channel = MethodChannel('jodjang/reminders');

  @override
  Future<void> set(List<Reminder> all, {required String channel}) => _channel
      .invokeMethod('set', {'list': jsonEncode(all), 'channel': channel});

  @override
  Future<bool> allowed() async =>
      await _channel.invokeMethod<bool>('allowed') ?? false;

  @override
  Future<bool> allow() async =>
      await _channel.invokeMethod<bool>('allow') ?? false;

  @override
  Future<void> openSettings() => _channel.invokeMethod('settings');

  @override
  void onOpened(VoidCallback? then) =>
      _channel.setMethodCallHandler(then == null ? null : (_) async => then());
}

final remindersProvider = Provider<Reminders>((_) => const Reminders());

/// Looks again when the user comes back, maybe from Android's settings.
final remindersAllowedProvider = AsyncNotifierProvider<RemindersAllowed, bool>(
  RemindersAllowed.new,
);

class RemindersAllowed extends AsyncNotifier<bool> {
  @override
  Future<bool> build() {
    final life = AppLifecycleListener(onResume: ref.invalidateSelf);
    ref.onDispose(life.dispose);
    return ref.watch(remindersProvider).allowed();
  }

  Future<bool> ask() async {
    final yes = await ref.read(remindersProvider).allow();
    state = AsyncData(yes);
    return yes;
  }
}

/// How many reminders are set ahead for each thing, for when the app is not
/// opened for a while.
const _ahead = 8;

/// The reminders for [repeats], worded in the language of the app. Those for
/// days that passed without an answer are still in it, so that they stay on
/// screen. Anyone can read them on a locked device, so without [amounts] they
/// only say what is due.
List<Reminder> remindersFor(
  List<Repeat> repeats,
  Day today,
  Strings s, {
  bool amounts = true,
}) => [
  for (final r in repeats)
    if (r.row.remindDays case final before?)
      for (final day in _daysOf(r, today))
        Reminder(
          tag: '${r.id}/${day.number}',
          day: day.plusDays(-before),
          title: s.repeatTitle(r),
          body: amounts
              ? s.reminderBody('฿${r.amount.digits}', s.dateName(day, today))
              : s.reminderBodyPlain(s.dateName(day, today)),
        ),
];

Iterable<Day> _daysOf(Repeat r, Day today) sync* {
  var ahead = 0;
  for (final day in r.row.rhythm.daysFrom(Day(r.row.firstDay), r.next)) {
    if (day.number > today.number && ++ahead > _ahead) return;
    yield day;
  }
}

/// Hands the reminders to Android whenever they change.
class ReminderKeeper extends ConsumerStatefulWidget {
  const ReminderKeeper({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<ReminderKeeper> createState() => _ReminderKeeperState();
}

class _ReminderKeeperState extends ConsumerState<ReminderKeeper> {
  String? _set;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    if (ref.watch(repeatsProvider).value case final repeats?) {
      final settings = ref.watch(settingsProvider);
      final all = remindersFor(
        repeats,
        ref.watch(todayProvider),
        s,
        amounts: !settings.lock && !settings.hideAmounts,
      );
      final now = jsonEncode(all);
      if (now != _set) {
        _set = now;
        ref.read(remindersProvider).set(all, channel: s.reminders).ignore();
      }
    }
    return widget.child;
  }
}
