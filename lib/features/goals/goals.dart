import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/pictures.dart';
import '../../data/day.dart';
import '../../data/goal.dart';
import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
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
import '../home/home_cards.dart';
import '../home/scene.dart';
import 'goal_editor.dart';
import 'goal_move.dart';

/// What to save for, or with [wishes] what to buy one day.
class GoalsTab extends ConsumerWidget {
  const GoalsTab({super.key, this.wishes = false});

  final bool wishes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final all = ref.watch(goalsProvider);
    if (all == null) return const SizedBox.shrink();
    final goals = [
      for (final g in all)
        if (g.isWish == wishes) g,
    ];
    final open = [
      for (final g in goals)
        if (!g.done) g,
    ];
    return CardPage(
      wide: [
        if (goals.isEmpty)
          FlatCard(
            child: wishes
                ? Empty(
                    picture: 'gift',
                    title: s.wishesEmptyTitle,
                    body: s.wishesEmptyBody,
                  )
                : Empty(
                    picture: 'savings',
                    title: s.goalsEmptyTitle,
                    body: s.goalsEmptyBody,
                  ),
          )
        else if (open.isNotEmpty)
          FlatCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  // One may have shrunk to fit.
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Figure(
                        label: s.goalsSaved,
                        money: open.fold(Money.zero, (sum, g) => sum + g.saved),
                      ),
                    ),
                    const SizedBox(width: Space.m),
                    Expanded(
                      child: Figure(
                        label: s.goalsLeft,
                        money: open.fold(Money.zero, (sum, g) => sum + g.left),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Space.s),
                const NotSetAside(),
              ],
            ),
          ),
      ],
      cards: [
        for (final g in goals)
          _GoalHold(
            key: ValueKey(g.id),
            goal: g,
            child: FlatCard(
              onTap: () => showGoal(context, g.id),
              child: GoalLine(g),
            ),
          ),
        AddCard(
          label: wishes ? s.addWish : s.addGoal,
          onTap: () => showGoalEditor(context, wish: wishes),
        ),
      ],
    );
  }
}

/// How much of the money in the wallets is for no goal.
class NotSetAside extends ConsumerWidget {
  const NotSetAside({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final free = ref.watch(notSetAsideProvider);
    return Text(
      free.isNegative
          ? s.goalsOver(baht(context, -free))
          : s.goalsFree(baht(context, free)),
      style: context.type.bodySmall,
    );
  }
}

/// One goal: what is saved for it, how far that is and when it is due.
class GoalLine extends ConsumerWidget {
  const GoalLine(this.goal, {super.key});

  final Goal goal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final small = context.type.bodySmall;
    return MergeSemantics(
      child: Row(
        children: [
          Art(goal.row.icon, size: 42, tinted: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        goal.row.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.titleMedium,
                      ),
                    ),
                    if (!goal.done) ...[
                      const SizedBox(width: Space.s),
                      Text(
                        s.percent(goal.percent / 100),
                        style: context.type.titleMedium,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                ProgressLine(
                  goal.done ? 1 : goal.share,
                  color: goal.done || goal.reached ? Dye.leaf : Dye.sky,
                ),
                const SizedBox(height: Space.xs),
                Text(
                  goal.done
                      ? doneText(s, goal, ref.watch(todayProvider))
                      : s.goalOf(
                          baht(context, goal.saved),
                          baht(context, goal.target),
                        ),
                  style: small,
                ),
                if (_planText(context, ref, goal) case final text?)
                  Text(text, style: small),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String doneText(Strings s, Goal goal, Day today) {
  final day = s.dateName(Day(goal.row.doneDay!), today);
  return goal.isWish ? s.wishBought(day) : s.goalDone(day);
}

/// When it is due, and what that takes each month. Null without a day.
String? _planText(BuildContext context, WidgetRef ref, Goal goal) {
  final s = Strings.of(context);
  final today = ref.watch(todayProvider);
  if (goal.done) return null;
  if (goal.reached) return s.goalReached;
  final due = goal.due;
  if (due == null) return null;
  final day = s.dateName(due, today);
  return switch (goal.monthly(today)) {
    final month? => s.goalMonthly(baht(context, month), day),
    null => s.goalWanted(day),
  };
}

/// What can be done with [goal], apart from changing or deleting it: what is
/// most likely first. Pictures from `lib/art/pictures.dart`.
List<({String picture, String label, VoidCallback onChosen})> _actions(
  BuildContext context,
  WidgetRef ref,
  Goal goal,
) {
  final s = Strings.of(context);
  if (goal.done) {
    return [
      (
        picture: 'untick',
        label: s.goalReopen,
        onChosen: () => _reopen(s, ref.read(ledgerProvider), goal),
      ),
    ];
  }
  final wallet = goal.wallet;
  return [
    if (wallet == null)
      (
        picture: 'payExtra',
        label: s.goalPutIn,
        onChosen: () => showGoalMove(context, goal, out: false),
      )
    // Money can only come from another wallet.
    else if (ref.watch(walletsProvider).any((w) => w.id != wallet.id))
      (
        picture: 'transfer',
        label: s.goalPutIn,
        onChosen: () => _openForm(context, goal, EntryKind.transfer),
      ),
    if (wallet == null && !goal.saved.isZero)
      (
        picture: 'undo',
        label: s.goalTakeOut,
        onChosen: () => showGoalMove(context, goal, out: true),
      ),
    goal.isWish
        ? (
            picture: 'bag',
            label: s.wishBuy,
            onChosen: () => _openForm(context, goal, EntryKind.expense),
          )
        : (
            picture: 'tick',
            label: s.goalFinish,
            onChosen: () => _finish(s, ref.read(ledgerProvider), goal),
          ),
  ];
}

void _openForm(BuildContext context, Goal goal, EntryKind kind) =>
    showPanel<void>(
      context,
      (context) => EntryForm(
        kind: kind,
        goal: goal,
        onClose: () => Navigator.pop(context),
        onDone: () => Navigator.pop(context),
      ),
    );

Future<void> _finish(Strings s, Ledger ledger, Goal goal) async {
  try {
    await ledger.finishGoal(goal.id);
  } on Object {
    return showToast(s.saveFailed);
  }
  showToast(
    s.goalFinished,
    action: s.undo,
    onAction: () => ledger.reopenGoal(goal.id),
  );
}

Future<void> _reopen(Strings s, Ledger ledger, Goal goal) async {
  try {
    await ledger.reopenGoal(goal.id);
  } on Object {
    showToast(s.saveFailed);
  }
}

/// Deletes a goal, with a way back. No money moves. False when that could not
/// be saved.
Future<bool> removeGoal(BuildContext context, WidgetRef ref, Goal goal) async {
  final s = Strings.of(context);
  final ledger = ref.read(ledgerProvider);
  try {
    await ledger.deleteGoal(goal.id);
  } on Object {
    showToast(s.saveFailed);
    return false;
  }
  showToast(
    goal.isWish ? s.wishRemoved : s.goalRemoved,
    action: s.undo,
    onAction: () => ledger.restoreGoal(goal.id),
  );
  return true;
}

/// Opens a wheel with what can be done with a goal when [child] is held.
class _GoalHold extends ConsumerWidget {
  const _GoalHold({super.key, required this.goal, required this.child});

  final Goal goal;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    return WheelHold(
      title: goal.row.name,
      picture: goal.row.icon,
      actions: [
        WheelAction(
          picture: 'edit',
          label: s.editItem,
          onChosen: () => showGoalEditor(context, goal: goal),
        ),
        for (final a in _actions(context, ref, goal))
          WheelAction(picture: a.picture, label: a.label, onChosen: a.onChosen),
        WheelAction(
          picture: 'bin',
          label: s.delete,
          onChosen: () => removeGoal(context, ref, goal),
        ),
      ],
      child: child,
    );
  }
}

void showGoal(BuildContext context, String id) =>
    showPanel<void>(context, (_) => GoalPage(id: id), maxHeight: 560);

/// One goal, and everything that can be done with it.
class GoalPage extends ConsumerWidget {
  const GoalPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    // Once it is deleted, so is its page.
    ref.listen(goalsProvider, (_, now) {
      final route = ModalRoute.of(context);
      if (now?.every((g) => g.id != id) ?? false) {
        if (route != null && route.isActive) {
          Navigator.of(context).removeRoute(route);
        }
      }
    });
    final goal = ref.watch(goalsProvider)?.where((g) => g.id == id).firstOrNull;
    if (goal == null) return const SizedBox.shrink();
    final small = context.type.bodySmall;
    final wallet = goal.wallet;
    return Column(
      children: [
        PanelHeader(
          title: goal.row.name,
          onClose: () => Navigator.pop(context),
          actions: [
            RoundButton(
              label: goal.isWish ? s.editWish : s.editGoal,
              onTap: () => showGoalEditor(context, goal: goal),
              icon: Icons.edit_outlined,
            ),
          ],
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: Space.s),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.m),
                child: FlatCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Art(goal.row.icon, size: 56, tinted: true),
                          const SizedBox(width: Space.m),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  goal.done
                                      ? doneText(
                                          s,
                                          goal,
                                          ref.watch(todayProvider),
                                        )
                                      : s.goalsSaved,
                                  style: small,
                                ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: CountedAmount(
                                    goal.done ? goal.target : goal.saved,
                                    style: context.type.headlineMedium,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (!goal.done) ...[
                        const SizedBox(height: 12),
                        ProgressLine(
                          goal.share,
                          color: goal.reached ? Dye.leaf : Dye.sky,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          goal.reached
                              ? s.goalTarget(baht(context, goal.target))
                              : s.goalToGo(
                                  baht(context, goal.left),
                                  baht(context, goal.target),
                                ),
                          style: small,
                        ),
                        if (_planText(context, ref, goal) case final text?)
                          Text(text, style: small),
                        const SizedBox(height: Space.s),
                        Text(
                          wallet == null
                              ? s.goalByHand
                              : s.goalInWallet(s.wallet(wallet.row)),
                          style: small,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Space.s),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.m),
                child: Wrap(
                  spacing: Space.s,
                  runSpacing: Space.s,
                  children: [
                    for (final a in _actions(context, ref, goal))
                      ChoiceTile(
                        picture: a.picture,
                        label: a.label,
                        onTap: a.onChosen,
                      ),
                    if (wallet != null && !goal.done)
                      ChoiceTile(
                        picture: walletPicture(wallet.row),
                        label: s.goalOpenWallet,
                        onTap: () => openWallet(context, wallet.id),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The open goals on the home page, what is due first on top.
class GoalsCard extends ConsumerWidget {
  const GoalsCard({super.key, this.onTap});

  static const _most = 3;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = [
      for (final g in ref.watch(goalsProvider) ?? const <Goal>[])
        if (!g.done) g,
    ];
    return FlatCard(
      title: Strings.of(context).tabGoals,
      trailing: Press(
        onTap: onTap,
        style: PressStyle.marks,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            Strings.of(context).seeAll,
            style: context.type.labelLarge!.copyWith(
              color: context.colors.coralStrong,
            ),
          ),
        ),
      ),
      child: Column(
        children: [
          for (final g in open.take(_most))
            Press(
              key: ValueKey(g.id),
              onTap: () => showGoal(context, g.id),
              style: PressStyle.marks,
              radius: Corner.s,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.s),
                child: GoalLine(g),
              ),
            ),
        ],
      ),
    );
  }
}
