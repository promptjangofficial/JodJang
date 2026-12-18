import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../data/ledger.dart';
import '../../data/tax.dart';
import '../../data/tax_kind.dart';
import '../../l10n/gen/strings.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount_field.dart';
import '../../ui/chip.dart';
import '../../ui/choose.dart';
import '../../ui/names.dart';
import '../../ui/panel.dart';
import '../../ui/save_bar.dart';
import '../../ui/toast.dart';
import 'tax.dart';

/// The kinds that can be used in [year], to choose one from.
List<ChoiceGroup<TaxKind?>> taxChoices(
  Strings s, {
  required int year,
  bool incomes = true,
  bool deductions = true,
}) {
  ({String label, String? picture, TaxKind? value}) choice(TaxKind k) =>
      (label: s.taxKind(k), picture: taxPicture(k), value: k);
  return [
    if (incomes)
      (
        title: s.taxIncome,
        choices: [for (final k in TaxKind.incomes) choice(k)],
      ),
    if (deductions)
      (
        title: s.taxDeductions,
        choices: [
          for (final k in TaxKind.deductions)
            if (taxLimit(k, year) != null) choice(k),
        ],
      ),
  ];
}

/// Writes down something for the tax of [year] that is no entry, or changes
/// [item].
Future<void> showTaxEditor(
  BuildContext context, {
  required int year,
  TaxKind? kind,
  TaxItemRow? item,
}) => showPanel<void>(
  context,
  (_) => TaxEditor(year: year, kind: kind, item: item),
);

class TaxEditor extends ConsumerStatefulWidget {
  const TaxEditor({super.key, required this.year, this.kind, this.item});

  final int year;

  /// What to start with.
  final TaxKind? kind;

  /// Null makes a new one.
  final TaxItemRow? item;

  @override
  ConsumerState<TaxEditor> createState() => _TaxEditorState();
}

class _TaxEditorState extends ConsumerState<TaxEditor> {
  late TaxKind _kind = widget.item?.kind ?? widget.kind ?? TaxKind.withheld;

  /// Most of what is written down here is on the pay slip.
  late TaxKind? _from = widget.item == null
      ? TaxKind.salary
      : widget.item!.takenFrom;
  late final _amount = TextEditingController(
    text: switch (widget.item) {
      final item? => Money(item.amount).digits.replaceAll(',', ''),
      null => null,
    },
  );
  late final _note = TextEditingController(text: widget.item?.note);
  bool _saving = false;

  /// What may have been taken off before the money arrived.
  static const _offPay = {
    TaxKind.withheld,
    TaxKind.social,
    TaxKind.providentFund,
    TaxKind.stateFund,
  };

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Money get _amountNow => Money.tryParse(_amount.text) ?? Money.zero;

  Future<void> _save() async {
    if (_saving) return;
    _saving = true;
    final s = Strings.of(context);
    final ledger = ref.read(ledgerProvider);
    final draft = TaxItemDraft(
      kind: _kind,
      amount: _amountNow,
      year: widget.year,
      takenFrom: _offPay.contains(_kind) ? _from : null,
      note: _note.text,
    );
    try {
      if (widget.item case final old?) {
        await ledger.changeTaxItem(old.id, draft);
      } else {
        await ledger.addTaxItem(draft);
      }
      if (mounted) Navigator.pop(context);
    } on Object {
      _saving = false;
      showToast(s.saveFailed);
    }
  }

  Future<void> _remove(TaxItemRow item) async {
    if (_saving) return;
    _saving = true;
    if (!await removeTaxItem(context, ref, item)) {
      _saving = false;
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _chooseKind(Strings s) async {
    final picked = await choose<TaxKind?>(
      context,
      s.taxItemKind,
      [
        (
          title: null,
          choices: [
            (
              label: s.taxWithheld,
              picture: taxPicture(TaxKind.withheld),
              value: TaxKind.withheld,
            ),
          ],
        ),
        ...taxChoices(s, year: widget.year),
      ],
      height: 760,
      chosen: (value: _kind),
    );
    if (picked?.value case final kind? when mounted) {
      setState(() => _kind = kind);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final soft = context.type.bodySmall;
    final old = widget.item;
    final notes = [
      ?taxLimitText(context, _kind, widget.year),
      ?s.taxHint(_kind),
    ];
    Widget inset(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.m),
      child: child,
    );
    return Column(
      children: [
        PanelHeader(
          title: old == null ? s.taxAdd : s.taxEdit,
          onClose: () => Navigator.pop(context),
          actions: [
            if (old != null)
              RoundButton(
                label: s.delete,
                onTap: () => _remove(old),
                icon: Icons.delete_outline_rounded,
              ),
          ],
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: Space.s),
            children: [
              inset(Text(s.taxYearName(s.yearName(widget.year)), style: soft)),
              const SizedBox(height: Space.s),
              inset(
                Align(
                  alignment: Alignment.centerLeft,
                  child: ChoiceTile(
                    picture: taxPicture(_kind),
                    label: s.taxKind(_kind),
                    onTap: () => _chooseKind(s),
                  ),
                ),
              ),
              if (notes.isNotEmpty) ...[
                const SizedBox(height: Space.s),
                inset(Text(notes.join('\n'), style: soft)),
              ],
              const SizedBox(height: Space.m),
              inset(
                AmountField(
                  controller: _amount,
                  autofocus: old == null,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              if (_offPay.contains(_kind)) ...[
                const SizedBox(height: Space.m),
                inset(Text(s.taxTakenFrom, style: soft)),
                const SizedBox(height: Space.xs),
                ChipLine(
                  children: [
                    // Income added by hand often has it in it already.
                    ChoiceTile(
                      label: s.taxTakenFromNone,
                      selected: _from == null,
                      onTap: () => setState(() => _from = null),
                    ),
                    for (final k in TaxKind.incomes)
                      ChoiceTile(
                        label: s.taxKind(k),
                        selected: k == _from,
                        onTap: () => setState(() => _from = k),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: Space.m),
              inset(Text(s.taxItemNote, style: soft)),
              const SizedBox(height: Space.xs),
              inset(
                TextField(
                  controller: _note,
                  maxLength: 100,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(counterText: ''),
                ),
              ),
            ],
          ),
        ),
        SaveBar(onSave: _amountNow.satang > 0 ? _save : null),
      ],
    );
  }
}
