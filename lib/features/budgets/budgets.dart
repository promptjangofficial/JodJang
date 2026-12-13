import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/pictures.dart';
import '../../data/database.dart';
import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/card.dart';
import '../../ui/choose.dart';
import '../../ui/empty.dart';
import '../../ui/names.dart';
import '../../ui/page_list.dart';
import 'budget_editor.dart';

/// Every budget of this month as a card of its own. Tapping changes it.
class BudgetsTab extends ConsumerWidget {
  const BudgetsTab({super.key});

  /// What is spent on first, then how much: only what has no budget yet.
  Future<void> _add(
    BuildContext context,
    List<Budget> budgets,
    List<CategoryRow> categories,
  ) async {
    final s = Strings.of(context);
    final taken = {for (final b in budgets) b.category?.id};
    final free = [
      for (final c in categories)
        if (!taken.contains(c.id)) c,
    ];
    final picked = await choose<CategoryRow?>(context, s.addBudget, [
      if (!taken.contains(null))
        (
          title: null,
          choices: [
            (label: s.budgetAll, picture: allSpendingPicture, value: null),
          ],
        ),
      if (free.isNotEmpty)
        (
          title: s.tabCategories,
          choices: [
            for (final c in free)
              (label: s.category(c), picture: c.icon, value: c),
          ],
        ),
    ], height: 620);
    if (picked == null || !context.mounted) return;
    showBudgetEditor(context, category: picked.value);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final budgets = ref.watch(budgetsProvider).value;
    // Watched here, so they are there by the time one is to be chosen.
    final categories = ref.watch(categoriesProvider(EntryKind.expense));
    if (budgets == null) return const SizedBox.shrink();
    return CardPage(
      wide: [
        if (budgets.isEmpty)
          FlatCard(
            child: Empty(title: s.budgetsEmptyTitle, body: s.budgetsEmptyBody),
          ),
      ],
      cards: [
        for (final b in budgets)
          FlatCard(
            onTap: () =>
                showBudgetEditor(context, category: b.category, limit: b.limit),
            child: BudgetLine(b),
          ),
        FlatCard(
          onTap: () => _add(context, budgets, categories),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 42,
                child: Icon(
                  Icons.add_rounded,
                  color: context.colors.coral,
                  size: 30,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(s.addBudget, style: context.type.titleMedium),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The budgets on the home page: the one for everything and those closest to
/// their end.
class BudgetsCard extends ConsumerWidget {
  const BudgetsCard({super.key, this.onTap});

  static const _most = 4;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final budgets = [...?ref.watch(budgetsProvider).value];
    double used(Budget b) =>
        b.category == null ? double.infinity : b.spent.satang / b.limit.satang;
    budgets.sort((a, b) => used(b).compareTo(used(a)));
    return FlatCard(
      title: Strings.of(context).budgets,
      onTap: onTap,
      child: Column(
        children: [
          for (final (i, b) in budgets.take(_most).indexed)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? Space.xs : Space.m),
              child: BudgetLine(b),
            ),
        ],
      ),
    );
  }
}

/// One budget: what is left of it and how much is used. It only says how
/// things are, so going over looks the same as staying under.
class BudgetLine extends StatelessWidget {
  const BudgetLine(this.budget, {super.key});

  final Budget budget;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final left = budget.left;
    final amount = '฿${left.abs.digits}';
    Widget whole(String text, TextStyle style, Alignment at) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: at,
      child: Text(text, maxLines: 1, softWrap: false, style: style),
    );
    return MergeSemantics(
      child: Row(
        children: [
          Art(
            budget.category?.icon ?? allSpendingPicture,
            size: 42,
            tinted: true,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          budgetName(s, budget.category),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.type.titleMedium,
                        ),
                      ),
                      const SizedBox(width: Space.s),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: box.maxWidth * 0.5,
                        ),
                        child: whole(
                          left.isNegative
                              ? s.budgetOver(amount)
                              : s.budgetLeft(amount),
                          context.type.titleMedium!,
                          Alignment.centerRight,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ProgressLine(
                    budget.spent.satang / budget.limit.satang,
                    color: Dye.sky,
                  ),
                  const SizedBox(height: Space.xs),
                  whole(
                    s.budgetUsed(
                      '฿${budget.spent.digits}',
                      '฿${budget.limit.digits}',
                    ),
                    context.type.bodySmall!,
                    Alignment.centerLeft,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
