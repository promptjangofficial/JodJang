import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/pictures.dart';
import '../../data/tax.dart';
import '../../data/tax_estimate.dart';
import '../../l10n/gen/strings.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/card.dart';
import '../../ui/names.dart';
import '../../ui/page_list.dart';
import '../../ui/panel.dart';
import 'tax_profile_editor.dart';

/// What is still to pay or comes back, in words.
String taxDueLabel(Strings s, TaxEstimate e) => switch (e.due) {
  final due when due.isZero => s.taxNothing,
  final due when due.isNegative => s.taxBack,
  _ => s.taxToPay,
};

/// The result for a year. Tapping shows how it came about.
class TaxEstimateCard extends StatelessWidget {
  const TaxEstimateCard(this.estimate, {super.key, required this.year});

  final TaxEstimate estimate;
  final int year;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final small = context.type.bodySmall;
    final paid = estimate.withheld + estimate.halfYear;
    return FlatCard(
      title: s.taxEstimate(s.yearName(year)),
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: context.colors.textSoft,
        semanticLabel: s.taxSeeSteps,
      ),
      onTap: () => showTaxEstimate(context, year),
      child: Row(
        children: [
          const Art('tax', size: 56, tinted: true),
          const SizedBox(width: Space.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(taxDueLabel(s, estimate), style: small),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Amount(
                    estimate.due.abs,
                    style: context.type.headlineMedium,
                  ),
                ),
                if (!paid.isZero)
                  Text(
                    s.taxOfWhich(
                      baht(context, estimate.tax),
                      baht(context, paid),
                    ),
                    style: small,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

void showTaxEstimate(BuildContext context, int year) =>
    showPanel<void>(context, (_) => TaxEstimatePage(year: year));

/// The tax of a year from the income down, in the order of the return.
class TaxEstimatePage extends ConsumerWidget {
  const TaxEstimatePage({super.key, required this.year});

  final int year;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final small = context.type.bodySmall;
    final e = ref.watch(taxEstimateProvider(year));
    const gap = SizedBox(height: Space.m);

    List<Widget> body(TaxEstimate e) => [
      FlatCard(
        title: s.taxIncome,
        child: _Rows([
          for (final i in e.incomes)
            _Row(s.taxKind(i.kind), i.amount, note: i.kind.section),
          if (!e.funds.isZero) _Row(s.taxFundsOff, -e.funds),
          if (!e.senior.isZero) _Row(s.taxSeniorOff, -e.senior),
        ]),
      ),
      gap,
      if (e.expenses.isNotEmpty) ...[
        FlatCard(
          title: s.taxExpenses,
          child: _Rows([
            for (final x in e.expenses)
              _Row(
                x.kinds.map(s.taxKind).join(' + '),
                -x.amount,
                note: s.taxExpense(x.kinds.first, x.expense),
              ),
            _Row(s.taxLeft, e.afterExpenses, strong: true),
          ]),
        ),
        gap,
      ],
      FlatCard(
        title: s.taxDeductions,
        child: _Rows([
          for (final a in e.allowances)
            _Row(
              a.person == null ? s.taxKind(a.kind!) : s.taxPerson(a.person!),
              -a.amount,
            ),
          if (!e.donationDouble.isZero)
            _Row(s.taxDonationDouble, -e.donationDouble),
          if (!e.donation.isZero) _Row(s.taxDonation, -e.donation),
          _Row(s.taxNet, e.net, strong: true),
        ]),
      ),
      gap,
      FlatCard(
        title: s.taxSteps,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s.taxStepsBody, style: small),
            const SizedBox(height: Space.s),
            for (final step in e.steps) _Step(step),
            _Row(s.taxTotal, e.byNet, strong: true),
          ],
        ),
      ),
      gap,
      if (!e.byIncome.isZero) ...[
        FlatCard(
          title: s.taxOtherWay,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s.taxOtherWayBody(baht(context, e.otherIncome)),
                style: small,
              ),
              _Row(s.taxTotal, e.byIncome, strong: e.usesByIncome),
              Text(
                e.usesByIncome
                    ? s.taxOtherCounts
                    : e.byIncome.satang <= TaxEstimate.byIncomeFree.satang
                    ? s.taxOtherSmall('฿${TaxEstimate.byIncomeFree.digits}')
                    : s.taxOtherLess,
                style: small,
              ),
            ],
          ),
        ),
        gap,
      ],
      FlatCard(
        title: s.taxResult,
        child: _Rows([
          _Row(s.taxTotal, e.tax),
          if (!e.withheld.isZero) _Row(s.taxWithheld, -e.withheld),
          if (!e.halfYear.isZero) _Row(s.taxHalfYear, -e.halfYear),
          _Row(taxDueLabel(s, e), e.due.abs, strong: true),
        ]),
      ),
      gap,
      for (final text in [
        e.mustFile ? s.taxMustFile : s.taxNeedNotFile,
        if (e.leftOut.isNotEmpty)
          s.taxLeftOut(e.leftOut.map(s.taxKind).join(', ')),
        if (year > taxRulesYear) s.taxRulesOld(s.yearName(year)),
        s.taxOnlyEstimate,
      ])
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.xs, 0, Space.xs, Space.s),
          child: Text(text, style: small),
        ),
    ];

    return Column(
      children: [
        PanelHeader(
          title: s.taxHow,
          onClose: () => Navigator.pop(context),
          actions: [
            RoundButton(
              label: s.taxAbout,
              onTap: () => showTaxProfile(context, year),
              icon: Icons.tune_rounded,
            ),
          ],
        ),
        Expanded(
          child: ListView(
            padding: pageInsets(context),
            children: [
              if (e != null) ...body(e) else Text(s.taxNoIncome, style: small),
            ],
          ),
        ),
      ],
    );
  }
}

class _Rows extends StatelessWidget {
  const _Rows(this.rows);

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
}

/// One line of the sum. [strong] for what comes out of the ones above.
class _Row extends StatelessWidget {
  const _Row(this.label, this.money, {this.note, this.strong = false});

  final String label;
  final Money money;
  final String? note;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: strong ? type.titleMedium : type.bodyMedium),
                if (note case final note?) Text(note, style: type.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: Space.s),
          _Fit(
            child: Amount(
              money,
              style: strong ? type.titleLarge : type.titleMedium,
            ),
          ),
        ],
      ),
    );
  }
}

/// An amount never takes more than about half of the line.
class _Fit extends StatelessWidget {
  const _Fit({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 170),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: child,
    ),
  );
}

/// How full a step is, its rate, and the tax from it.
class _Step extends StatelessWidget {
  const _Step(this.step);

  final TaxStep step;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final small = context.type.bodySmall;
    final to = step.to;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                step.percent == 0 ? s.taxFree : s.percent(step.percent / 100),
                style: context.type.titleMedium,
              ),
            ),
          ),
          const SizedBox(width: Space.s),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ProgressLine(
                  to == null ? 1 : step.amount.satang / (to - step.from).satang,
                  color: Dye.sky,
                ),
                const SizedBox(height: Space.xs),
                // The steps are the law, not money of the user.
                Text(
                  to == null
                      ? s.taxStepAbove('฿${step.from.digits}')
                      : step.from.isZero
                      ? s.taxUpTo('฿${to.digits}')
                      : s.taxStepRange('฿${step.from.digits}', '฿${to.digits}'),
                  style: small,
                ),
              ],
            ),
          ),
          const SizedBox(width: Space.s),
          // As wide on every step, so that the lines can be compared.
          SizedBox(
            width: 88,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Amount(step.tax),
            ),
          ),
        ],
      ),
    );
  }
}
