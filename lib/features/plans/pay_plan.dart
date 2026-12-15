import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/parrot_stage.dart';
import '../../data/installment.dart';
import '../../data/ledger.dart';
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
import '../entry/entry_parts.dart';

/// Pays part of what is still borrowed, or with [all] everything at once.
void showPayPlan(BuildContext context, Plan plan, {required bool all}) =>
    showPanel<void>(context, (_) => PayPlan(plan: plan, all: all));

class PayPlan extends ConsumerStatefulWidget {
  const PayPlan({super.key, required this.plan, required this.all});

  final Plan plan;
  final bool all;

  @override
  ConsumerState<PayPlan> createState() => _PayPlanState();
}

class _PayPlanState extends ConsumerState<PayPlan> {
  late final _amount = TextEditingController(
    text: widget.all
        ? payoff(
            widget.plan.pieces,
            widget.plan.row.done - (widget.plan.row.fromPiece - 1),
            widget.plan.row.interest,
          ).digits.replaceAll(',', '')
        : '',
  );
  late String _wallet = widget.plan.row.walletId;
  late bool _keepMonths = !widget.plan.endsSooner;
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
    final plan = widget.plan;
    final ledger = ref.read(ledgerProvider);
    final stage = ParrotStage.maybeOf(context);
    final note = widget.all
        ? s.planPayOffNote(plan.row.name)
        : s.planExtraNote(plan.row.name);
    // What is paid beyond what is still borrowed is interest. Extra only
    // ever pays off the principal.
    final drafts = plan.payment(
      amount,
      walletId: _wallet,
      at: DateTime.now(),
      note: note,
      interest: widget.all && amount.satang > plan.left.satang
          ? amount - plan.left
          : Money.zero,
      interestNote: s.interestOf(note),
    );
    final PlanUndo? done;
    try {
      done = widget.all
          ? await ledger.payOff(plan, drafts)
          : await ledger.payExtra(plan, drafts, keepMonths: _keepMonths);
    } on Object {
      _saving = false;
      showToast(s.saveFailed);
      return;
    }
    if (!mounted) return;
    Navigator.pop(context);
    if (done == null) return;
    stage?.carry(from: _wallet, to: null);
    showToast(
      '${s.saved}  ${baht(context, amount)}',
      action: s.undo,
      onAction: () => ledger.undoPlan(done!),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final plan = widget.plan;
    final small = context.type.bodySmall;
    final amount = Money.tryParse(_amount.text) ?? Money.zero;
    final wallets = [
      for (final w in ref.watch(allWalletsProvider).value ?? const <Wallet>[])
        if (!w.row.hidden || w.id == _wallet) w,
    ];
    Terms? after(bool keepMonths) =>
        amount.isZero ? null : plan.afterExtra(amount, keepMonths: keepMonths);
    // Numbered as they will be, which the Student Loan Fund's table needs.
    final sooner = schedule(
      after(false) ?? const Terms(principal: Money.zero, months: 0),
      first: plan.row.done + 1,
    );
    final smaller = schedule(
      after(true) ?? const Terms(principal: Money.zero, months: 0),
      first: plan.row.done + 1,
    );
    final everything = !widget.all && amount.satang >= plan.left.satang;
    final ready =
        amount.satang > 0 &&
        (widget.all || (_keepMonths ? smaller : sooner).isNotEmpty);

    Widget label(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.m, Space.xs),
      child: Text(text, style: small),
    );
    Widget inset(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.m),
      child: child,
    );
    return Column(
      children: [
        PanelHeader(
          title: widget.all ? s.payOffTitle : s.planPayExtra,
          onClose: () => Navigator.pop(context),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: Space.s),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                inset(Text(plan.row.name, style: context.type.titleMedium)),
                inset(
                  Text(
                    s.planOwed(baht(context, plan.left)),
                    style: context.type.bodySmall,
                  ),
                ),
                const SizedBox(height: Space.s),
                inset(
                  AmountField(
                    controller: _amount,
                    autofocus: !widget.all,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                if (widget.all) ...[
                  const SizedBox(height: Space.xs),
                  inset(Text(s.payOffEstimate, style: small)),
                ] else if (everything) ...[
                  const SizedBox(height: Space.xs),
                  inset(Text(s.extraAll, style: small)),
                ] else ...[
                  const SizedBox(height: Space.s),
                  ChipLine(
                    children: [
                      for (final (keep, name, pieces) in [
                        if (plan.endsSooner) (false, s.extraSooner, sooner),
                        (true, s.extraSmaller, smaller),
                      ])
                        ChoiceTile(
                          label: pieces.isEmpty
                              ? name
                              : '$name: ${keep ? s.extraSmallerDetail(baht(context, pieces.first.payment)) : s.extraSoonerDetail(pieces.length)}',
                          selected: _keepMonths == keep,
                          onTap: () => setState(() => _keepMonths = keep),
                        ),
                    ],
                  ),
                ],
                label(s.payFrom),
                WalletPicker(
                  wallets: wallets,
                  transfer: false,
                  from: _wallet,
                  to: null,
                  onFrom: (id) => setState(() => _wallet = id),
                  onTo: (_) {},
                ),
              ],
            ),
          ),
        ),
        SaveBar(onSave: ready ? () => _save(amount) : null),
      ],
    );
  }
}
