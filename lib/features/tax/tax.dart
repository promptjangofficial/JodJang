import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/pictures.dart';
import '../../data/backup.dart';
import '../../data/database.dart';
import '../../data/day.dart';
import '../../data/tax.dart';
import '../../data/tax_kind.dart';
import '../../l10n/gen/strings.dart';
import '../../money/money.dart';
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
import '../backup/files.dart';
import '../history/entry_list.dart';
import '../home/home_cards.dart';
import 'tax_editor.dart';
import 'tax_estimate_page.dart';
import 'tax_profile_editor.dart';

/// Income and deductions of one tax year, next to the most that counts, and
/// the tax that comes to.
class TaxTab extends ConsumerWidget {
  const TaxTab({super.key, required this.year});

  /// The calendar year.
  final int year;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final tax = ref.watch(taxProvider(year));
    if (tax == null) return const SizedBox.shrink();
    final estimate = ref.watch(taxEstimateProvider(year));
    final asked = ref.watch(taxProfileProvider(year)).value != null;
    final small = context.type.bodySmall;
    return CardPage(
      wide: [
        if (estimate != null) TaxEstimateCard(estimate, year: year),
        FlatCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                // One may have shrunk to fit.
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Figure(label: s.taxEarned, money: tax.income),
                  ),
                  const SizedBox(width: Space.m),
                  Expanded(
                    child: Figure(label: s.taxWithheld, money: tax.withheld),
                  ),
                ],
              ),
              const SizedBox(height: Space.s),
              Text(
                year > taxRulesYear
                    ? s.taxRulesOld(s.yearName(year))
                    : s.taxRulesOf,
                style: small,
              ),
            ],
          ),
        ),
      ],
      cards: [
        FlatCard(
          title: s.taxIncome,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (tax.incomes.isEmpty) Text(s.taxNoIncome, style: small),
              for (final l in tax.incomes)
                _Line(
                  year: year,
                  kind: l.kind,
                  child: AmountRow(
                    mark: Art(taxPicture(l.kind), size: 42, tinted: true),
                    title: s.taxKind(l.kind),
                    detail: l.kind.section,
                    amount: Amount(l.total),
                  ),
                ),
              if (!tax.withheld.isZero)
                _Line(
                  year: year,
                  kind: TaxKind.withheld,
                  child: AmountRow(
                    mark: Art(
                      taxPicture(TaxKind.withheld),
                      size: 42,
                      tinted: true,
                    ),
                    title: s.taxWithheld,
                    amount: Amount(tax.withheld),
                  ),
                ),
            ],
          ),
        ),
        FlatCard(
          title: s.taxDeductions,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (tax.deductions.isEmpty) Text(s.taxNoDeductions, style: small),
              for (final l in tax.deductions)
                _Line(
                  year: year,
                  kind: l.kind,
                  child: _DeductionLine(line: l, year: year),
                ),
              const SizedBox(height: Space.s),
              Text(s.taxFamily, style: small),
            ],
          ),
        ),
        _LinkCard(
          picture: 'family',
          title: s.taxAbout,
          body: asked ? s.taxAboutBody : s.taxAboutFirst,
          onTap: () => showTaxProfile(context, year),
        ),
        AddCard(
          label: s.taxAdd,
          detail: s.taxAddBody,
          onTap: () => showTaxEditor(context, year: year),
        ),
        if (!tax.isEmpty)
          _LinkCard(
            picture: 'receipt',
            title: s.taxExport,
            body: s.taxExportBody,
            onTap: () => _export(context, tax),
          ),
      ],
    );
  }
}

/// Something to open or do, with a picture and a line about it.
class _LinkCard extends StatelessWidget {
  const _LinkCard({
    required this.picture,
    required this.title,
    required this.body,
    required this.onTap,
  });

  final String picture;
  final String title;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FlatCard(
    onTap: onTap,
    child: Row(
      children: [
        Art(picture, size: 42, tinted: true),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.type.titleMedium),
              Text(body, style: context.type.bodySmall),
            ],
          ),
        ),
      ],
    ),
  );
}

Future<void> _export(BuildContext context, TaxYear tax) async {
  final s = Strings.of(context);
  try {
    final saved = await Files.save(
      name: 'jodjang-tax-${s.yearName(tax.year)}.csv',
      type: 'text/csv',
      bytes: writeTaxCsv(tax, (
        totals: [s.csvKind, s.csvTotal, s.csvLimit, s.csvCounts],
        details: [
          s.csvDate,
          s.csvKind,
          s.csvAmount,
          s.taxWithheld,
          s.taxTakenFrom,
          s.note,
        ],
        withheld: s.taxWithheld,
        byHand: s.taxByHand,
        kind: s.taxKind,
        title: s.entryTitle,
      )),
    );
    if (saved) showToast(s.fileSaved);
  } on Object {
    showToast(s.fileFailed);
  }
}

/// One line of a card, which opens everything that makes it up.
class _Line extends StatelessWidget {
  const _Line({required this.year, required this.kind, required this.child});

  final int year;
  final TaxKind kind;
  final Widget child;

  @override
  Widget build(BuildContext context) => Press(
    style: PressStyle.marks,
    radius: Corner.s,
    onTap: () => showTaxKind(context, kind, year),
    child: child,
  );
}

/// What was paid, and how much of the limit that is.
class _DeductionLine extends StatelessWidget {
  const _DeductionLine({required this.line, required this.year});

  final TaxLine line;
  final int year;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final small = context.type.bodySmall;
    final limit = line.limit;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Art(taxPicture(line.kind), size: 42, tinted: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  s.taxKind(line.kind),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.titleMedium,
                ),
                if (limit != null && !limit.isZero) ...[
                  const SizedBox(height: 6),
                  ProgressLine(
                    line.total.satang / limit.satang,
                    color: Dye.sky,
                  ),
                  const SizedBox(height: Space.xs),
                ],
                Text(
                  limit == null || limit.isZero
                      ? baht(context, line.total)
                      : s.taxOf(
                          baht(context, line.total),
                          baht(context, limit),
                        ),
                  style: small,
                ),
                if (_countsText(context, line, year) case final text?)
                  Text(text, style: small),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Only when not everything counts.
String? _countsText(BuildContext context, TaxLine line, int year) {
  final s = Strings.of(context);
  if (line.kind.isDeduction && taxLimit(line.kind, year) == null) {
    return s.taxNotThisYear(s.yearName(year));
  }
  final counts = line.counts;
  return counts == null || counts == line.total
      ? null
      : s.taxCounts(baht(context, counts));
}

/// The rule for the limit of [kind] in words. Null when there is none.
String? taxLimitText(BuildContext context, TaxKind kind, int year) {
  final s = Strings.of(context);
  if (!kind.isDeduction) return null;
  final rule = taxLimit(kind, year);
  if (rule == null) return s.taxNotThisYear(s.yearName(year));
  final most = rule.most;
  if (most == null) return null;
  // A rule, not money of the user: it stays when amounts are hidden.
  final amount = '฿${most.digits}';
  if (rule.ofIncome case final p?) {
    return s.taxUpToIncome(amount, s.percent(p / 100));
  }
  if (rule.ofWages case final p?) {
    return s.taxUpToWages(amount, s.percent(p / 100));
  }
  return s.taxUpTo(amount);
}

void showTaxKind(BuildContext context, TaxKind kind, int year) =>
    showPanel<void>(
      context,
      (_) => TaxKindPage(kind: kind, year: year),
      maxHeight: 620,
    );

/// Everything that makes up one kind of income or deduction in a year.
class TaxKindPage extends ConsumerWidget {
  const TaxKindPage({super.key, required this.kind, required this.year});

  final TaxKind kind;
  final int year;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final tax = ref.watch(taxProvider(year));
    if (tax == null) return const SizedBox.shrink();
    final small = context.type.bodySmall;
    final withheld = kind == TaxKind.withheld;
    final line = tax.line(kind);
    final total = withheld ? tax.withheld : line?.total ?? Money.zero;
    final entries = withheld ? tax.withheldEntries : line?.entries ?? const [];
    final items = withheld ? tax.withheldItems : line?.items ?? const [];
    final group = TaxGroup.of(kind);
    final today = ref.watch(todayProvider);
    final notes = [
      ?taxLimitText(context, kind, year),
      ?switch (group) {
        TaxGroup.insurance => s.taxGroupInsurance('฿${group!.most.digits}'),
        TaxGroup.retirement => s.taxGroupRetirement('฿${group!.most.digits}'),
        null => null,
      },
      ?s.taxHint(kind),
    ];
    return Column(
      children: [
        PanelHeader(
          title: s.taxKind(kind),
          onClose: () => Navigator.pop(context),
          actions: [
            RoundButton(
              label: s.taxAdd,
              onTap: () => showTaxEditor(context, year: year, kind: kind),
              icon: Icons.add_rounded,
            ),
          ],
        ),
        Expanded(
          child: ListView(
            padding: pageInsets(context),
            children: [
              FlatCard(
                child: Row(
                  children: [
                    Art(taxPicture(kind), size: 56, tinted: true),
                    const SizedBox(width: Space.m),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.taxYearName(s.yearName(year)), style: small),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Amount(
                              total,
                              style: context.type.headlineMedium,
                            ),
                          ),
                          if (line != null)
                            if (_countsText(context, line, year)
                                case final text?)
                              Text(text, style: small),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (notes.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Space.xs,
                    Space.s,
                    Space.xs,
                    Space.xs,
                  ),
                  child: Text(notes.join('\n'), style: small),
                ),
              const SizedBox(height: Space.s),
              for (final i in items)
                Press(
                  style: PressStyle.marks,
                  radius: Corner.s,
                  onTap: () => showTaxEditor(context, year: year, item: i),
                  child: AmountRow(
                    mark: Art(taxPicture(i.kind), size: 42, tinted: true),
                    title: i.note.isEmpty ? s.taxKind(i.kind) : i.note,
                    detail: i.note.isEmpty
                        ? s.taxByHand
                        : '${s.taxKind(i.kind)}, ${s.taxByHand}',
                    amount: Amount(Money(i.amount)),
                  ),
                ),
              for (final e in entries) ...[
                if (withheld)
                  AmountRow(
                    mark: Art(entryPicture(e), size: 42, tinted: true),
                    title: s.entryTitle(e),
                    detail: s.dayName(Day(e.row.day), today),
                    amount: Amount(Money(e.row.withheld!)),
                  )
                else
                  EntryRowTile(
                    e,
                    day: switch (e.row.withheld) {
                      final taken? when kind.isIncome =>
                        '${s.dayName(Day(e.row.day), today)}, '
                            '${s.taxWithheld} ${baht(context, Money(taken))}',
                      _ => s.dayName(Day(e.row.day), today),
                    },
                  ),
              ],
              if (items.isEmpty && entries.isEmpty)
                Empty(title: s.taxKind(kind), body: s.taxAddBody),
            ],
          ),
        ),
      ],
    );
  }
}

/// Deletes what was added by hand, with a way back. False when that could not
/// be saved.
Future<bool> removeTaxItem(
  BuildContext context,
  WidgetRef ref,
  TaxItemRow item,
) async {
  final s = Strings.of(context);
  final ledger = ref.read(ledgerProvider);
  try {
    await ledger.deleteTaxItem(item.id);
  } on Object {
    showToast(s.saveFailed);
    return false;
  }
  showToast(
    s.taxItemRemoved,
    action: s.undo,
    onAction: () => ledger.restoreTaxItem(item.id),
  );
  return true;
}
