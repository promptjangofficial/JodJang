import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/parrot_stage.dart';
import '../../art/pictures.dart';
import '../../data/day.dart';
import '../../data/installment.dart';
import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../money/money.dart';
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
import '../home/scene.dart';
import 'pay_plan.dart';
import 'plan_editor.dart';

String planPicture(Plan p) =>
    p.isLoan ? loanPicture(p.row.kind) : p.category?.icon ?? 'bag';

/// Pictures from `lib/art/pictures.dart`.
String loanPicture(PlanKind kind) => switch (kind) {
  PlanKind.purchase => 'bag',
  PlanKind.personal => 'cash',
  PlanKind.vehicle => 'car',
  PlanKind.student => 'school',
  PlanKind.home => 'home',
  PlanKind.other => 'loan',
};

/// Everything bought in instalments, or with [loans] every loan, each as a
/// card of its own. Tapping one opens it.
class PlansTab extends ConsumerWidget {
  const PlansTab({super.key, this.loans = false});

  final bool loans;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final plans = ref
        .watch(plansProvider)
        .value
        ?.where((p) => p.isLoan == loans)
        .toList();
    if (plans == null) return const SizedBox.shrink();
    return CardPage(
      wide: [
        if (plans.isEmpty)
          FlatCard(
            child: loans
                ? Empty(
                    picture: 'loan',
                    title: s.loansEmptyTitle,
                    body: s.loansEmptyBody,
                  )
                : Empty(
                    picture: 'phone',
                    title: s.plansEmptyTitle,
                    body: s.plansEmptyBody,
                  ),
          ),
      ],
      cards: [
        for (final p in plans)
          PlanHold(
            key: ValueKey(p.id),
            plan: p,
            child: FlatCard(
              onTap: () => showPlan(context, p.id),
              child: PlanSummary(p),
            ),
          ),
        AddCard(
          label: loans ? s.addLoan : s.addPlan,
          onTap: () => showPlanEditor(context, loan: loans),
        ),
      ],
    );
  }
}

/// A plan in a few lines: what it is, how far it got and what comes next.
class PlanSummary extends ConsumerWidget {
  const PlanSummary(this.plan, {super.key});

  final Plan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final today = ref.watch(todayProvider);
    final next = plan.next;
    final count = plan.count;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AmountRow(
          mark: Art(planPicture(plan), size: 42, tinted: true),
          title: plan.row.name,
          detail: next == null
              ? s.planPaidOff
              : '${s.planProgress(plan.row.done, count)}, '
                    // Goes to the next line in one piece.
                    '${s.dayName(plan.dayOf(next.number), today).replaceAll(' ', '\u00a0')}',
          detailLines: 2,
          amount: Amount(next?.payment ?? Money.zero),
        ),
        const SizedBox(height: Space.s),
        ProgressLine(
          progressOf(plan),
          color: next == null ? Dye.leaf : Dye.sky,
        ),
      ],
    );
  }
}

/// How far a plan got: the pieces paid, or of a loan the principal.
double progressOf(Plan plan) => plan.isLoan
    ? plan.paidBack
    : plan.count == 0
    ? 1
    : plan.row.done / plan.count;

/// Opens a wheel with what can be done with a plan when [child] is held.
class PlanHold extends ConsumerWidget {
  const PlanHold({super.key, required this.plan, required this.child});

  final Plan plan;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final open = !plan.finished;
    return WheelHold(
      title: plan.row.name,
      picture: planPicture(plan),
      actions: [
        WheelAction(
          picture: 'edit',
          label: s.editItem,
          onChosen: () => showPlanEditor(context, plan: plan),
        ),
        if (open && plan.takesExtra)
          WheelAction(
            picture: 'payExtra',
            label: s.planPayExtra,
            onChosen: () => showPayPlan(context, plan, all: false),
          ),
        if (open)
          WheelAction(
            picture: 'payOff',
            label: s.planPayOff,
            onChosen: () => showPayPlan(context, plan, all: true),
          ),
        WheelAction(
          picture: 'bin',
          label: s.delete,
          onChosen: () => removePlan(context, ref, plan),
        ),
      ],
      child: child,
    );
  }
}

/// Writes down the next piece as it is. False when it could not be saved.
Future<bool> payPiece(BuildContext context, WidgetRef ref, Plan plan) async {
  final s = Strings.of(context);
  final piece = plan.next;
  if (piece == null) return true;
  final ledger = ref.read(ledgerProvider);
  final stage = ParrotStage.maybeOf(context);
  final note = s.planPiece(plan.row.name, piece.number, plan.count);
  final drafts = plan.drafts(
    DateTime.now(),
    note: note,
    interestNote: s.interestOf(note),
  );
  final amount = baht(context, piece.payment);
  final PlanUndo? done;
  try {
    done = await ledger.payPiece(plan, drafts);
  } on Object {
    showToast(s.saveFailed);
    return false;
  }
  // A second tap: the first one did it already.
  if (done == null) return true;
  stage?.carry(from: plan.row.walletId, to: null);
  showToast(
    '${s.saved}  $amount',
    action: s.undo,
    onAction: () => ledger.undoPlan(done!),
  );
  return true;
}

/// Deletes a plan, with a way back. What was paid stays. False when that
/// could not be saved.
Future<bool> removePlan(BuildContext context, WidgetRef ref, Plan plan) async {
  final s = Strings.of(context);
  final ledger = ref.read(ledgerProvider);
  final id = plan.id;
  try {
    await ledger.deletePlan(id);
  } on Object {
    showToast(s.saveFailed);
    return false;
  }
  showToast(
    plan.isLoan ? s.loanRemoved : s.planRemoved,
    action: s.undo,
    onAction: () => ledger.restorePlan(id),
  );
  return true;
}

void showPlan(BuildContext context, String id) =>
    showPanel<void>(context, (_) => PlanPage(id: id));

/// One plan: what is left, what it cost, and every piece.
class PlanPage extends ConsumerWidget {
  const PlanPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    // Once it is deleted, so is its page.
    ref.listen(plansProvider, (_, now) {
      final route = ModalRoute.of(context);
      if (now.value?.every((p) => p.id != id) ?? false) {
        if (route != null && route.isActive) {
          Navigator.of(context).removeRoute(route);
        }
      }
    });
    final plan = ref
        .watch(plansProvider)
        .value
        ?.where((p) => p.id == id)
        .firstOrNull;
    if (plan == null) return const SizedBox.shrink();
    final today = ref.watch(todayProvider);
    final small = context.type.bodySmall;
    final next = plan.next;
    final interest = plan.pieces.fold(Money.zero, (sum, p) => sum + p.interest);
    final before = plan.countBefore;
    final progress = [
      if (!plan.paidOff)
        s.planProgress(plan.row.done, plan.count)
      else if (before != null)
        s.planPaidOffEarly(plan.row.done, before),
      if (plan.isLoan && next != null)
        s.loanPaidBack((plan.paidBack * 100).floor()),
      if (next != null)
        s.reminderBody(
          baht(context, next.payment),
          s.dateName(plan.dayOf(next.number), today),
        ),
    ];
    // Every piece in order, with what was paid extra or off where it was.
    final rows = <Widget>[
      if (plan.knownFrom > 1)
        _EarlierRow(label: s.planEarlierPaid(plan.knownFrom - 1)),
      for (final (i, era) in plan.eras.indexed) ...[
        for (final piece in plan.paidOn(era))
          _PieceRow(plan: plan, piece: piece, paid: true),
        _PaidRow(
          picture: i == plan.eras.length - 1 && plan.paidOff
              ? 'payOff'
              : 'payExtra',
          label: i == plan.eras.length - 1 && plan.paidOff
              ? s.planRestPaid
              : s.planExtraPaid,
          day: era.day,
          amount: era.paid,
        ),
      ],
      for (final piece in plan.pieces)
        _PieceRow(
          plan: plan,
          piece: piece,
          paid: piece.number <= plan.row.done,
        ),
    ];
    final head = <Widget>[
      FlatCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (next == null)
              Text(s.planPaidOff, style: context.type.titleMedium)
            else ...[
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          plan.isLoan ? s.loanLeft : s.planLeft,
                          style: small,
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: CountedAmount(
                            plan.left,
                            style: context.type.headlineMedium,
                          ),
                        ),
                        Text(
                          s.planLeftToPay(baht(context, plan.leftToPay)),
                          style: small,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: Space.m),
                  _PayButton(plan),
                ],
              ),
            ],
            const SizedBox(height: Space.m),
            ProgressLine(
              progressOf(plan),
              color: next == null ? Dye.leaf : Dye.sky,
            ),
            if (progress.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(progress.join(', '), style: small),
            ],
            const SizedBox(height: Space.s),
            Text(
              plan.isLoan
                  ? s.loanBorrowed(baht(context, plan.borrowed))
                  : s.planBorrowed(
                      baht(context, plan.price),
                      baht(context, plan.down),
                      baht(context, plan.borrowed),
                    ),
              style: small,
            ),
            if (!interest.isZero && !plan.changed) ...[
              const SizedBox(height: 2),
              Text(
                '${s.planInterestTotal(baht(context, interest))}, '
                '${s.planEffective(ratePercent(effectiveRate(plan.terms)))}',
                style: small,
              ),
            ],
          ],
        ),
      ),
      if (next != null)
        ChipLine(
          edge: 0,
          children: [
            if (plan.takesExtra)
              ChoiceTile(
                picture: 'payExtra',
                label: s.planPayExtra,
                onTap: () => showPayPlan(context, plan, all: false),
              ),
            ChoiceTile(
              picture: 'payOff',
              label: s.planPayOff,
              onTap: () => showPayPlan(context, plan, all: true),
            ),
          ],
        ),
      if (rows.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: Space.s),
          child: Text(s.planPieces, style: context.type.titleMedium),
        ),
    ];
    return Column(
      children: [
        PanelHeader(
          title: plan.row.name,
          onClose: () => Navigator.pop(context),
          actions: [
            RoundButton(
              label: plan.isLoan ? s.editLoan : s.editPlan,
              onTap: () => showPlanEditor(context, plan: plan),
              icon: Icons.edit_outlined,
            ),
          ],
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(
              Space.m,
              Space.s,
              Space.m,
              Space.l,
            ),
            itemCount: head.length + rows.length,
            itemBuilder: (context, i) => i < head.length
                ? Padding(
                    padding: const EdgeInsets.only(bottom: Space.s),
                    child: head[i],
                  )
                : rows[i - head.length],
          ),
        ),
      ],
    );
  }
}

/// One piece of a plan, ticked once it is paid.
class _PieceRow extends ConsumerWidget {
  const _PieceRow({
    required this.plan,
    required this.piece,
    required this.paid,
  });

  final Plan plan;
  final Piece piece;
  final bool paid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final c = context.colors;
    return _Row(
      mark: paid
          ? Icon(Icons.check_rounded, color: c.textSoft)
          : Text('${piece.number}', style: context.type.titleSmall),
      title: s.dateName(plan.dayOf(piece.number), ref.watch(todayProvider)),
      detail: piece.interest.isZero
          ? null
          : s.pieceInterest(baht(context, piece.interest)),
      amount: piece.payment,
      paid: paid,
    );
  }
}

/// What was paid extra or off between the pieces.
class _PaidRow extends ConsumerWidget {
  const _PaidRow({
    required this.picture,
    required this.label,
    required this.day,
    required this.amount,
  });

  final String picture;
  final String label;
  final Day day;
  final Money amount;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _Row(
    mark: Art(picture, size: 24),
    title: label,
    detail: Strings.of(context).dateName(day, ref.watch(todayProvider)),
    amount: amount,
    paid: true,
  );
}

/// Pieces paid on terms that were not kept.
class _EarlierRow extends StatelessWidget {
  const _EarlierRow({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => _Row(
    mark: Icon(Icons.check_rounded, color: context.colors.textSoft),
    title: label,
    paid: true,
  );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.mark,
    required this.title,
    required this.paid,
    this.detail,
    this.amount,
  });

  final Widget mark;
  final String title;
  final String? detail;
  final Money? amount;
  final bool paid;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final amount = this.amount;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.xs),
      child: Row(
        children: [
          SizedBox(width: 40, child: mark),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.type.bodyMedium),
                if (detail case final detail?)
                  Text(detail, style: context.type.bodySmall),
              ],
            ),
          ),
          if (amount != null) ...[
            const SizedBox(width: Space.m),
            Amount(
              amount,
              style: paid
                  ? context.type.titleSmall!.copyWith(color: c.textSoft)
                  : context.type.titleSmall,
            ),
          ],
        ],
      ),
    );
  }
}

/// A rate as people say it: `14.45`.
String ratePercent(int rate) {
  final hundredths = (rate + 50) ~/ 100;
  final whole = hundredths ~/ 100;
  final part = hundredths % 100;
  if (part == 0) return '$whole';
  return '$whole.${part.toString().padLeft(2, '0').replaceFirst(RegExp(r'0$'), '')}';
}

class _PayButton extends ConsumerWidget {
  const _PayButton(this.plan);

  final Plan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final c = context.colors;
    return Press(
      onTap: () => payPiece(context, ref, plan),
      label: '${s.payBill}: ${plan.row.name}',
      color: c.coralSoft,
      radius: 22,
      child: Container(
        height: 44,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: Space.m),
        child: Text(
          s.payBill,
          textScaler: MediaQuery.textScalerOf(context)
              .clamp(maxScaleFactor: 1.3),
          style: context.type.labelLarge!.copyWith(color: c.coralStrong),
        ),
      ),
    );
  }
}
