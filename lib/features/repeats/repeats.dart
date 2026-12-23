import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/pictures.dart';
import '../../data/day.dart';
import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/amount_row.dart';
import '../../ui/card.dart';
import '../../ui/chip.dart';
import '../../ui/empty.dart';
import '../../ui/names.dart';
import '../../ui/page_list.dart';
import '../../ui/panel.dart';
import '../../ui/press.dart';
import '../../ui/toast.dart';
import '../../ui/wheel.dart';
import '../entry/entry_form.dart';
import '../plans/plans.dart';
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
              picture: 'repeat',
              title: s.recurringEmptyTitle,
              body: s.recurringEmptyBody,
            ),
          ),
      ],
      cards: [
        for (final r in repeats)
          _RepeatHold(
            key: ValueKey(r.id),
            repeat: r,
            child: FlatCard(
              onTap: () => showRepeatEditor(context, repeat: r),
              padding: const EdgeInsets.symmetric(
                horizontal: Space.m,
                vertical: Space.s,
              ),
              child: AmountRow(
                mark: Art(repeatPicture(r), size: 42, tinted: true),
                title: s.repeatTitle(r),
                detail:
                    '${s.rhythm(r.row.rhythm)}, ${s.dayName(r.next, today)}',
                amount: Amount(r.amount, kind: r.row.kind),
              ),
            ),
          ),
        AddCard(label: s.addRecurring, onTap: () => showRepeatEditor(context)),
      ],
    );
  }
}

/// Opens a wheel with what can be done with something that comes back when
/// [child] is held.
class _RepeatHold extends ConsumerWidget {
  const _RepeatHold({super.key, required this.repeat, required this.child});

  final Repeat repeat;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    return WheelHold(
      title: s.repeatTitle(repeat),
      picture: repeatPicture(repeat),
      actions: [
        WheelAction(
          picture: 'edit',
          label: s.editItem,
          onChosen: () => showRepeatEditor(context, repeat: repeat),
        ),
        WheelAction(
          picture: 'skip',
          label: s.skip,
          onChosen: () => skipRepeat(context, ref, repeat),
        ),
        WheelAction(
          picture: 'bin',
          label: s.delete,
          onChosen: () => removeRepeat(context, ref, repeat.id),
        ),
      ],
      child: child,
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

/// How many days ahead to remind, or not at all.
class RemindPicker extends StatelessWidget {
  const RemindPicker({super.key, required this.days, required this.onChanged});

  final int? days;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ChipLine(
      children: [
        for (final choice in const [0, 1, 3, 7, null])
          ChoiceTile(
            label: switch (choice) {
              null => s.remindNever,
              0 => s.remindSameDay,
              final days => s.remindBefore(days),
            },
            selected: choice == days,
            onTap: () => onChanged(choice),
          ),
      ],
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
    final today = ref.watch(todayProvider);
    final rows = <(Day, Widget)>[
      for (final r in ref.watch(dueProvider))
        (
          r.next,
          _DueRow(
            key: ValueKey(r.id),
            hold: (child) => _RepeatHold(repeat: r, child: child),
            onOpen: () => _open(context, r),
            row: AmountRow(
              beforeButton: true,
              mark: Art(repeatPicture(r), size: 42, tinted: true),
              title: s.repeatTitle(r),
              detail: '${s.dayName(r.next, today)}, ${s.repeatWallets(r)}',
              amount: Amount(r.amount, kind: r.row.kind),
            ),
            label: s.repeatTitle(r),
            onConfirm: () =>
                confirmRepeat(context, ref, r, r.draft(DateTime.now())),
          ),
        ),
      for (final p in ref.watch(duePlansProvider))
        if (p.next case final piece?)
          (
            p.nextDay!,
            _DueRow(
              key: ValueKey(p.id),
              hold: (child) => PlanHold(plan: p, child: child),
              onOpen: () => showPlan(context, p.id),
              row: AmountRow(
                beforeButton: true,
                mark: Art(planPicture(p), size: 42, tinted: true),
                title: s.planPiece(p.row.name, piece.number, p.count),
                detail:
                    '${s.dayName(p.nextDay!, today)}, ${s.wallet(p.wallet)}',
                amount: Amount(
                  piece.payment,
                  kind: p.isLoan ? EntryKind.debtOut : EntryKind.expense,
                ),
              ),
              label: s.planPiece(p.row.name, piece.number, p.count),
              onConfirm: () => payPiece(context, ref, p),
            ),
          ),
    ]..sort((a, b) => a.$1.number.compareTo(b.$1.number));
    return FlatCard(
      title: s.due,
      child: Column(children: [for (final (_, row) in rows) row]),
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

/// One line of the due card: tapping it opens what it is about, the button
/// writes it down as it is.
class _DueRow extends StatelessWidget {
  const _DueRow({
    super.key,
    required this.hold,
    required this.onOpen,
    required this.row,
    required this.label,
    required this.onConfirm,
  });

  final Widget Function(Widget child) hold;
  final VoidCallback onOpen;
  final AmountRow row;
  final String label;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.colors;
    return Row(
      children: [
        Expanded(
          child: hold(
            Press(
              onTap: onOpen,
              style: PressStyle.marks,
              radius: Corner.s,
              child: row,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Tooltip(
          message: s.confirm,
          excludeFromSemantics: true,
          child: Press(
            label: '${s.confirm}: $label',
            color: c.coralSoft,
            radius: 22,
            onTap: onConfirm,
            child: SizedBox.square(
              dimension: 44,
              child: Icon(Icons.check_rounded, size: 24, color: c.coralStrong),
            ),
          ),
        ),
      ],
    );
  }
}
