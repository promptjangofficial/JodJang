import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/tax.dart';
import '../../data/tax_kind.dart';
import '../../data/tax_profile.dart';
import '../../l10n/gen/strings.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount_field.dart';
import '../../ui/card.dart';
import '../../ui/chip.dart';
import '../../ui/names.dart';
import '../../ui/page_list.dart';
import '../../ui/panel.dart';
import '../../ui/save_bar.dart';
import '../../ui/switch_card.dart';
import '../../ui/toast.dart';

void showTaxProfile(BuildContext context, int year) =>
    showPanel<void>(context, (_) => TaxProfileEditor(year: year));

/// Asks what the tax depends on and no entry can tell. Expenses are only asked
/// for income there is.
class TaxProfileEditor extends ConsumerStatefulWidget {
  const TaxProfileEditor({super.key, required this.year});

  final int year;

  @override
  ConsumerState<TaxProfileEditor> createState() => _TaxProfileEditorState();
}

class _TaxProfileEditorState extends ConsumerState<TaxProfileEditor> {
  late final TaxProfile _was =
      ref.read(taxProfileProvider(widget.year)).value ?? const TaxProfile();
  late final List<TaxKind> _kinds = [
    for (final l
        in ref.read(taxProvider(widget.year))?.incomes ?? const <TaxLine>[])
      l.kind,
  ];
  late bool _senior = _was.senior;
  late bool _spouse = _was.spouse;
  late int _children = _was.children;
  late int _later = _was.laterChildren;
  late int _parents = _was.parents;
  late int _disabled = _was.disabled;
  late bool _interest = _was.interest;
  late final _spouseLife = _field(_was.spouseLife);
  late final _halfYear = _field(_was.halfYear);

  /// The share chosen for each kind. Null for what was really spent.
  late final Map<TaxKind, int?> _shares = {
    for (final k in TaxKind.incomes)
      if (_was.expenseOf(k) case final e?) k: e.percent,
  };
  late final Map<TaxKind, TextEditingController> _real = {
    for (final k in _shares.keys)
      k: _field(_was.expenses[k]?.actual ?? Money.zero),
  };
  bool _saving = false;

  static TextEditingController _field(Money money) => TextEditingController(
    text: money.isZero ? null : money.digits.replaceAll(',', ''),
  );

  @override
  void dispose() {
    _spouseLife.dispose();
    _halfYear.dispose();
    for (final c in _real.values) {
      c.dispose();
    }
    super.dispose();
  }

  static Money _read(TextEditingController c) =>
      Money.tryParse(c.text) ?? Money.zero;

  Future<void> _save() async {
    if (_saving) return;
    _saving = true;
    final s = Strings.of(context);
    try {
      await ref
          .read(ledgerProvider)
          .setTaxProfile(
            widget.year,
            TaxProfile(
              senior: _senior,
              spouse: _spouse,
              spouseLife: _spouse ? _read(_spouseLife) : Money.zero,
              children: _children,
              laterChildren: _later,
              parents: _parents,
              disabled: _disabled,
              interest: _interest,
              halfYear: _read(_halfYear),
              expenses: {
                for (final MapEntry(key: kind, value: share) in _shares.entries)
                  if (share == null)
                    kind: TaxExpense.real(_read(_real[kind]!))
                  else if (share != TaxExpense.sharesOf(kind).first)
                    kind: TaxExpense.share(share),
              },
            ),
          );
      if (mounted) Navigator.pop(context);
    } on Object {
      _saving = false;
      showToast(s.saveFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final small = context.type.bodySmall;
    const gap = SizedBox(height: Space.s);

    Widget amount(String title, String? body, TextEditingController c) =>
        FlatCard(
          title: title,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (body != null) ...[Text(body, style: small), gap],
              _OnCard(child: AmountField(controller: c)),
            ],
          ),
        );

    return Column(
      children: [
        PanelHeader(title: s.taxAbout, onClose: () => Navigator.pop(context)),
        Expanded(
          child: ListView(
            padding: pageInsets(context),
            children: [
              Text(s.taxYearName(s.yearName(widget.year)), style: small),
              gap,
              for (final kind in _kinds)
                if (_shares.containsKey(kind) &&
                    kind != TaxKind.salary &&
                    kind != TaxKind.work) ...[
                  _ExpenseCard(
                    kind: kind,
                    share: _shares[kind],
                    real: _real[kind]!,
                    onShare: (share) => setState(() => _shares[kind] = share),
                  ),
                  gap,
                ],
              if (_kinds.contains(TaxKind.interest)) ...[
                SwitchCard(
                  title: s.taxInterestIn,
                  body: s.taxInterestInBody,
                  on: _interest,
                  onChanged: (on) => setState(() => _interest = on),
                ),
                gap,
              ],
              SwitchCard(
                title: s.taxSenior,
                body: s.taxSeniorBody,
                on: _senior,
                onChanged: (on) => setState(() => _senior = on),
              ),
              gap,
              SwitchCard(
                title: s.taxSpouse,
                body: s.taxSpouseBody,
                on: _spouse,
                onChanged: (on) => setState(() {
                  _spouse = on;
                  if (!on && _parents > 2) _parents = 2;
                }),
              ),
              gap,
              if (_spouse) ...[
                amount(s.taxSpouseLife, s.taxUpTo('฿10,000'), _spouseLife),
                gap,
              ],
              _CountCard(
                title: s.taxChildren,
                body: s.taxChildrenBody,
                count: _children,
                most: TaxProfile.mostPeople,
                onChanged: (n) => setState(() {
                  _children = n;
                  if (_later > n) _later = n;
                }),
              ),
              gap,
              if (_children > 0) ...[
                _CountCard(
                  title: s.taxLaterChildren,
                  body: s.taxLaterChildrenBody,
                  count: _later,
                  most: _children,
                  onChanged: (n) => setState(() => _later = n),
                ),
                gap,
              ],
              _CountCard(
                title: s.taxParents,
                body: s.taxParentsBody,
                count: _parents,
                // Without a husband or wife only the user's own.
                most: _spouse ? TaxProfile.mostParents : 2,
                onChanged: (n) => setState(() => _parents = n),
              ),
              gap,
              _CountCard(
                title: s.taxDisabled,
                body: s.taxDisabledBody,
                count: _disabled,
                most: TaxProfile.mostPeople,
                onChanged: (n) => setState(() => _disabled = n),
              ),
              gap,
              amount(s.taxHalfYear, s.taxHalfYearBody, _halfYear),
            ],
          ),
        ),
        SaveBar(onSave: _save),
      ],
    );
  }
}

/// Which share is taken off one kind of income, or what was really spent.
class _ExpenseCard extends StatelessWidget {
  const _ExpenseCard({
    required this.kind,
    required this.share,
    required this.real,
    required this.onShare,
  });

  final TaxKind kind;
  final int? share;
  final TextEditingController real;
  final ValueChanged<int?> onShare;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final small = context.type.bodySmall;
    Widget choice(int? value, String label) => ChoiceTile(
      label: label,
      color: context.colors.bg,
      selected: share == value,
      onTap: () => onShare(value),
    );
    return FlatCard(
      title: s.taxExpensesOf(s.taxKind(kind)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: Space.s,
            runSpacing: Space.s,
            children: [
              for (final p in TaxExpense.sharesOf(kind))
                choice(p, s.taxExpense(kind, TaxExpense.share(p))),
              choice(null, s.taxReal),
            ],
          ),
          if (share == null) ...[
            const SizedBox(height: Space.s),
            _OnCard(child: AmountField(controller: real)),
            const SizedBox(height: Space.xs),
            Text(s.taxRealBody, style: small),
          ],
          if (kind == TaxKind.business) ...[
            const SizedBox(height: Space.s),
            Text(s.taxBusinessBody, style: small),
          ],
        ],
      ),
    );
  }
}

/// A number of people, with a button on either side.
class _CountCard extends StatelessWidget {
  const _CountCard({
    required this.title,
    required this.body,
    required this.count,
    required this.most,
    required this.onChanged,
  });

  final String title;
  final String body;
  final int count;
  final int most;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return FlatCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.type.titleMedium),
                Text(body, style: context.type.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: Space.s),
          RoundButton(
            label: s.taxLess(title),
            onTap: () => onChanged(count > 0 ? count - 1 : 0),
            icon: Icons.remove_rounded,
            color: context.colors.bg,
          ),
          SizedBox(
            width: 36,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('$count', style: context.type.titleLarge),
            ),
          ),
          RoundButton(
            label: s.taxMore(title),
            onTap: () => onChanged(count < most ? count + 1 : most),
            icon: Icons.add_rounded,
            color: context.colors.bg,
          ),
        ],
      ),
    );
  }
}

/// A field on a card has the colour of the page, or it could not be seen.
class _OnCard extends StatelessWidget {
  const _OnCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          fillColor: context.colors.bg,
        ),
      ),
      child: child,
    );
  }
}
