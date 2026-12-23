import 'package:flutter/material.dart';

import '../../art/pictures.dart';
import '../../data/database.dart';
import '../../data/tax.dart';
import '../../data/tax_kind.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../money/money.dart';
import '../../theme/tokens.dart';
import '../../ui/amount_field.dart';
import '../../ui/chip.dart';
import '../../ui/names.dart';
import '../../ui/page_list.dart';
import '../../ui/panel.dart';
import '../../ui/press.dart';
import '../../ui/save_bar.dart';
import 'tax.dart';

/// What an entry says about tax itself: what it counts as, or null for what
/// its category says, and what was taken off before it arrived.
typedef TaxTag = ({TaxKind? kind, Money? withheld});

/// Opens [TaxTagForm] and shows whether the entry counts for tax.
class TaxButton extends StatelessWidget {
  const TaxButton({super.key, required this.counts, required this.onTap});

  final bool counts;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final label = Strings.of(context).taxTag;
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Press(
        label: label,
        selected: counts,
        style: PressStyle.wave,
        color: counts ? c.main : c.surface,
        radius: 22,
        onTap: onTap,
        child: const SizedBox.square(
          dimension: 44,
          child: Center(child: Art('tax', size: 30, tinted: true)),
        ),
      ),
    );
  }
}

/// Asks what an entry counts as for tax. Null when nothing was chosen.
Future<TaxTag?> showTaxTag(
  BuildContext context, {
  required EntryKind kind,
  required int year,
  required CategoryRow? category,
  required TaxTag tag,
}) => showPanel<TaxTag>(
  context,
  (_) => TaxTagForm(kind: kind, year: year, category: category, tag: tag),
);

class TaxTagForm extends StatefulWidget {
  const TaxTagForm({
    super.key,
    required this.kind,
    required this.year,
    required this.category,
    required this.tag,
  });

  final EntryKind kind;
  final int year;
  final CategoryRow? category;
  final TaxTag tag;

  @override
  State<TaxTagForm> createState() => _TaxTagFormState();
}

class _TaxTagFormState extends State<TaxTagForm> {
  late TaxKind? _own = widget.tag.kind;
  late final _withheld = TextEditingController(
    text: widget.tag.withheld?.digits.replaceAll(',', ''),
  );

  @override
  void dispose() {
    _withheld.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final soft = context.type.bodySmall;
    final income = widget.kind == EntryKind.income;
    final fromCategory = taxKindFor(widget.kind, null, widget.category);
    final now = taxKindFor(widget.kind, _own, widget.category);
    final kinds = income
        ? TaxKind.incomes
        : [
            for (final k in TaxKind.deductions)
              if (taxLimit(k, widget.year) != null || k == _own) k,
          ];
    final notes = now == null
        ? const <String>[]
        : [?taxLimitText(context, now, widget.year), ?s.taxHint(now)];
    Widget choice(TaxKind? kind, String label, [String? picture]) => ChoiceTile(
      picture: picture,
      label: label,
      // Without a category that counts, both mean the same.
      selected:
          _own == kind ||
          (kind == null && fromCategory == null && _own == TaxKind.none),
      onTap: () => setState(() => _own = kind),
    );
    return LayoutBuilder(
      builder: (context, box) => Column(
        children: [
          PanelHeader(title: s.taxTag, onClose: () => Navigator.pop(context)),
          Expanded(
            child: ListView(
              padding: pageInsets(context),
              children: [
                Wrap(
                  spacing: Space.s,
                  runSpacing: Space.s,
                  children: [
                    choice(
                      null,
                      fromCategory == null
                          ? s.taxNone
                          : s.taxAsCategory(s.taxKind(fromCategory)),
                    ),
                    if (fromCategory != null) choice(TaxKind.none, s.taxNone),
                  ],
                ),
                // Above the choices: it must not be missed below a long list.
                if (income && now != null) ...[
                  const SizedBox(height: Space.m),
                  Text(s.taxTagWithheld, style: soft),
                  const SizedBox(height: Space.xs),
                  AmountField(controller: _withheld),
                  const SizedBox(height: Space.xs),
                  Text(s.taxTagWithheldNote, style: soft),
                ],
                const SizedBox(height: Space.m),
                Wrap(
                  spacing: Space.s,
                  runSpacing: Space.s,
                  children: [
                    for (final k in kinds)
                      choice(k, s.taxKind(k), taxPicture(k)),
                  ],
                ),
              ],
            ),
          ),
          // In sight whichever was chosen, and out of the way of the keyboard.
          if (notes.isNotEmpty && box.maxHeight > 560)
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, 0),
              child: Text(
                notes.join('\n'),
                maxLines: 6,
                overflow: TextOverflow.ellipsis,
                style: soft,
              ),
            ),
          SaveBar(
            onSave: () {
              final taken = Money.tryParse(_withheld.text) ?? Money.zero;
              Navigator.pop<TaxTag>(context, (
                kind: _own,
                withheld: now == null || taken.isZero ? null : taken,
              ));
            },
          ),
        ],
      ),
    );
  }
}
