import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/pictures.dart';
import '../../data/database.dart';
import '../../data/day.dart';
import '../../data/entry_filter.dart';
import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/amount_field.dart';
import '../../ui/chip.dart';
import '../../ui/names.dart';
import '../../ui/panel.dart';
import '../../ui/save_bar.dart';
import '../../ui/toast.dart';

/// Stands for all spending together, where a category has its own picture.
const allSpendingPicture = 'wallet';

String budgetName(Strings s, CategoryRow? category) =>
    category == null ? s.budgetAll : s.category(category);

/// Asks for the limit. Without a [category] it is for all spending. [limit]
/// is what it was, or null for a new budget.
void showBudgetEditor(
  BuildContext context, {
  required CategoryRow? category,
  Money? limit,
}) => showPanel<void>(
  context,
  (_) => BudgetEditor(category: category, limit: limit),
  maxHeight: 420,
);

/// Removes a budget, with a way back. False when that could not be saved.
Future<bool> removeBudget(
  Strings s,
  Ledger ledger,
  String? categoryId,
  Money limit,
) async {
  try {
    await ledger.setBudget(categoryId, null);
  } on Object {
    showToast(s.saveFailed);
    return false;
  }
  showToast(
    s.budgetRemoved,
    action: s.undo,
    onAction: () => ledger.setBudget(categoryId, limit),
  );
  return true;
}

class BudgetEditor extends ConsumerStatefulWidget {
  const BudgetEditor({super.key, required this.category, this.limit});

  final CategoryRow? category;
  final Money? limit;

  @override
  ConsumerState<BudgetEditor> createState() => _BudgetEditorState();
}

class _BudgetEditorState extends ConsumerState<BudgetEditor> {
  late final _amount = TextEditingController(text: widget.limit?.digits);
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _close(
    Future<bool> Function(Strings s, Ledger ledger) work,
  ) async {
    if (_saving) return;
    _saving = true;
    final done = await work(Strings.of(context), ref.read(ledgerProvider));
    _saving = false;
    if (done && mounted) Navigator.pop(context);
  }

  Future<bool> _save(Strings s, Ledger ledger) async {
    try {
      await ledger.setBudget(widget.category?.id, Money.tryParse(_amount.text));
      return true;
    } on Object {
      showToast(s.saveFailed);
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final soft = context.type.bodySmall;
    final limit = Money.tryParse(_amount.text) ?? Money.zero;
    final firstOfMonth = Period.month.around(ref.watch(todayProvider)).from;
    final lastMonth = ref
        .watch(
          sumProvider(
            EntryFilter(
              kind: EntryKind.expense,
              categoryId: widget.category?.id,
              range: Period.month.around(firstOfMonth.plusDays(-1)),
            ),
          ),
        )
        .value;
    return Column(
      children: [
        PanelHeader(
          title: widget.limit == null ? s.addBudget : s.editBudget,
          onClose: () => Navigator.pop(context),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(Space.m),
            children: [
              Row(
                children: [
                  Art(
                    widget.category?.icon ?? allSpendingPicture,
                    size: 52,
                    tinted: true,
                  ),
                  const SizedBox(width: Space.m),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          budgetName(s, widget.category),
                          style: context.type.titleMedium,
                        ),
                        Text(
                          lastMonth == null
                              ? ''
                              : s.budgetLastMonth(
                                  baht(context, lastMonth.expense),
                                ),
                          style: soft,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Space.m),
              Text(s.budgetAmount, style: soft),
              const SizedBox(height: Space.xs),
              AmountField(
                controller: _amount,
                autofocus: true,
                onChanged: (_) => setState(() {}),
              ),
              if (widget.limit != null) ...[
                const SizedBox(height: Space.m),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ChoiceTile(
                    icon: Icons.delete_outline_rounded,
                    label: s.removeBudget,
                    onTap: () => _close(
                      (s, ledger) => removeBudget(
                        s,
                        ledger,
                        widget.category?.id,
                        widget.limit!,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        SaveBar(onSave: limit.isZero ? null : () => _close(_save)),
      ],
    );
  }
}
