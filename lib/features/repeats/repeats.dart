import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/pictures.dart';
import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/amount_row.dart';
import '../../ui/card.dart';
import '../../ui/empty.dart';
import '../../ui/names.dart';
import '../../ui/page_list.dart';
import '../../ui/panel.dart';
import '../../ui/press.dart';
import '../../ui/toast.dart';
import '../entry/entry_form.dart';
import 'confirm.dart';
import 'reminders.dart';
import 'repeat_editor.dart';

/// Everything that comes back, as a card of its own. Tapping changes it.
class RepeatsTab extends ConsumerWidget {
  const RepeatsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final repeats = ref.watch(repeatsProvider).value;
    if (repeats == null) return const SizedBox.shrink();
    final today = ref.watch(todayProvider);
    final silent =
        repeats.any((r) => r.row.remindDays != null) &&
        ref.watch(remindersAllowedProvider).value == false;
    return CardPage(
      wide: [
        if (silent) const _RemindersOff(),
        if (repeats.isEmpty)
          FlatCard(
            child: Empty(
              title: s.recurringEmptyTitle,
              body: s.recurringEmptyBody,
            ),
          ),
      ],
      cards: [
        for (final r in repeats)
          FlatCard(
            onTap: () => showRepeatEditor(context, repeat: r),
            padding: const EdgeInsets.symmetric(
              horizontal: Space.m,
              vertical: Space.s,
            ),
            child: AmountRow(
              mark: Art(repeatPicture(r), size: 42, tinted: true),
              title: s.repeatTitle(r),
              detail: '${s.rhythm(r.row.rhythm)}, ${s.dayName(r.next, today)}',
              amount: Amount(r.amount, kind: r.row.kind),
            ),
          ),
        AddCard(label: s.addRecurring, onTap: () => showRepeatEditor(context)),
      ],
    );
  }
}

/// Reminders are set, but Android does not show them.
class _RemindersOff extends ConsumerWidget {
  const _RemindersOff();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    return FlatCard(
      onTap: () => askForReminders(context, ref),
      child: Row(
        children: [
          Icon(
            Icons.notifications_off_outlined,
            size: 30,
            color: context.colors.coral,
          ),
          const SizedBox(width: Space.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.remindersOff, style: context.type.titleMedium),
                Text(s.remindersOffBody, style: context.type.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Lets Android ask. After a no, it points to the place to change that.
Future<void> askForReminders(BuildContext context, WidgetRef ref) async {
  final s = Strings.of(context);
  final reminders = ref.read(remindersProvider);
  if (await ref.read(remindersAllowedProvider.notifier).ask()) return;
  showToast(
    s.remindersOff,
    action: s.openSettings,
    onAction: reminders.openSettings,
  );
}

/// What waits to be confirmed. One tap on the button writes it down as it is,
/// tapping the line opens it, to change the amount or the day first.
class DueCard extends ConsumerWidget {
  const DueCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final c = context.colors;
    final today = ref.watch(todayProvider);
    return FlatCard(
      title: s.due,
      child: Column(
        children: [
          for (final r in ref.watch(dueProvider))
            Row(
              key: ValueKey(r.id),
              children: [
                Expanded(
                  child: Press(
                    onTap: () => _open(context, r),
                    style: PressStyle.marks,
                    radius: Corner.s,
                    child: AmountRow(
                      mark: Art(repeatPicture(r), size: 42, tinted: true),
                      title: s.repeatTitle(r),
                      detail:
                          '${s.dayName(r.next, today)}, ${s.repeatWallets(r)}',
                      amount: Amount(r.amount, kind: r.row.kind),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Tooltip(
                  message: s.confirm,
                  excludeFromSemantics: true,
                  child: Press(
                    label: '${s.confirm}: ${s.repeatTitle(r)}',
                    color: c.coralSoft,
                    radius: 22,
                    onTap: () =>
                        confirmRepeat(context, ref, r, r.draft(DateTime.now())),
                    child: SizedBox.square(
                      dimension: 44,
                      child: Icon(
                        Icons.check_rounded,
                        size: 24,
                        color: c.coralStrong,
                      ),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  void _open(BuildContext context, Repeat repeat) => showPanel<void>(
    context,
    (context) => EntryForm(
      repeat: repeat,
      onClose: () => Navigator.pop(context),
      onDone: () => Navigator.pop(context),
    ),
  );
}
