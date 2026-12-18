import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/goal.dart';
import '../../l10n/gen/strings.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/amount_field.dart';
import '../../ui/chip.dart';
import '../../ui/panel.dart';
import '../../ui/save_bar.dart';
import '../../ui/toast.dart';
import 'goals.dart';

/// Sets money aside for [goal], or takes some of it [out] again. It stays in
/// the wallets it is in.
void showGoalMove(BuildContext context, Goal goal, {required bool out}) =>
    showPanel<void>(
      context,
      (_) => GoalMoveForm(goal: goal, out: out),
      maxHeight: 480,
    );

class GoalMoveForm extends ConsumerStatefulWidget {
  const GoalMoveForm({super.key, required this.goal, required this.out});

  final Goal goal;
  final bool out;

  @override
  ConsumerState<GoalMoveForm> createState() => _GoalMoveFormState();
}

class _GoalMoveFormState extends ConsumerState<GoalMoveForm> {
  final _amount = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save(Money amount) async {
    if (_saving) return;
    _saving = true;
    final s = Strings.of(context);
    final ledger = ref.read(ledgerProvider);
    final id = widget.goal.id;
    final Money changed;
    try {
      changed = await ledger.setAside(id, widget.out ? -amount : amount);
    } on Object {
      _saving = false;
      showToast(s.saveFailed);
      return;
    }
    if (!mounted) return;
    Navigator.pop(context);
    showToast(
      '${s.saved}  ${baht(context, changed.abs)}',
      action: s.undo,
      onAction: () => ledger.setAside(id, -changed),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final small = context.type.bodySmall;
    final goal = widget.goal;
    final out = widget.out;
    final amount = Money.tryParse(_amount.text) ?? Money.zero;
    final month = goal.monthly(ref.watch(todayProvider));
    Widget inset(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.m),
      child: child,
    );
    return Column(
      children: [
        PanelHeader(
          title: out ? s.goalTakeOut : s.goalPutIn,
          onClose: () => Navigator.pop(context),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: Space.s),
            children: [
              inset(Text(goal.row.name, style: context.type.titleMedium)),
              inset(
                Text(
                  s.goalOf(
                    baht(context, goal.saved),
                    baht(context, goal.target),
                  ),
                  style: small,
                ),
              ),
              const SizedBox(height: Space.s),
              inset(
                AmountField(
                  controller: _amount,
                  autofocus: true,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(height: Space.s),
              ChipLine(
                children: [
                  for (final (label, sum) in [
                    if (out)
                      (s.goalAll, goal.saved)
                    else ...[
                      if (month != null && month.satang < goal.left.satang)
                        (s.goalThisMonth, month),
                      if (!goal.reached) (s.goalTheRest, goal.left),
                    ],
                  ])
                    ChoiceTile(
                      label: '$label  ${baht(context, sum)}',
                      selected: amount == sum,
                      onTap: () => setState(
                        () => _amount.text = sum.digits.replaceAll(',', ''),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: Space.m),
              inset(Text(s.goalByHand, style: small)),
              if (!out) ...[
                const SizedBox(height: Space.xs),
                inset(const NotSetAside()),
              ],
            ],
          ),
        ),
        SaveBar(onSave: amount.satang > 0 ? () => _save(amount) : null),
      ],
    );
  }
}
