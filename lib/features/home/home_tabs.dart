import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/day.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../state/providers.dart';
import '../../ui/card.dart';
import '../../ui/page_list.dart';
import '../budgets/budgets.dart';
import '../goals/goals.dart';
import '../list/list.dart';
import '../repeats/repeats.dart';
import '../wallets/card_bills.dart';
import '../worth/worth.dart';
import 'home_cards.dart';
import 'scene.dart';

/// The cards on the home page. The page is drawn from a list of these, so
/// re-ordering only has to change the list.
enum HomeCard {
  scene,
  due,
  bills,
  month,
  worth,
  list,
  budgets,
  goals,
  spending,
  latest,
}

class OverviewTab extends ConsumerWidget {
  const OverviewTab({
    super.key,
    required this.onSpending,
    required this.onMonth,
    required this.onWorth,
    required this.onHistory,
    required this.onBudgets,
    required this.onList,
    required this.onGoals,
    this.cards = HomeCard.values,
  });

  final VoidCallback onSpending;
  final VoidCallback onMonth;
  final VoidCallback onWorth;
  final VoidCallback onHistory;
  final VoidCallback onBudgets;
  final VoidCallback onList;
  final VoidCallback onGoals;
  final List<HomeCard> cards;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = Period.month.around(ref.watch(todayProvider));
    return CardPage(
      wide: [if (cards.contains(HomeCard.scene)) const HomeScene()],
      cards: [
        for (final card in cards)
          ?switch (card) {
            HomeCard.scene => null,
            HomeCard.due =>
              ref.watch(dueProvider).isEmpty &&
                      ref.watch(duePlansProvider).isEmpty
                  ? null
                  : const DueCard(),
            HomeCard.bills =>
              ref.watch(openBillsProvider).isEmpty ? null : const BillsCard(),
            HomeCard.month => MonthCard(onTap: onMonth),
            HomeCard.worth =>
              ref.watch(worthProvider)?.beyondWallets ?? false
                  ? WorthCard(onTap: onWorth)
                  : null,
            HomeCard.list =>
              ref.watch(itemsProvider).value?.isNotEmpty ?? false
                  ? ListCard(onTap: onList)
                  : null,
            HomeCard.budgets =>
              ref.watch(budgetsProvider).value?.isNotEmpty ?? false
                  ? BudgetsCard(onTap: onBudgets)
                  : null,
            HomeCard.goals =>
              ref.watch(goalsProvider)?.any((g) => !g.done) ?? false
                  ? GoalsCard(onTap: onGoals)
                  : null,
            HomeCard.spending => CategoriesCard(
              title: Strings.of(context).topSpending,
              kind: EntryKind.expense,
              range: month,
              limit: 4,
              onTap: onSpending,
            ),
            HomeCard.latest => LatestCard(onTap: onHistory),
          },
      ],
    );
  }
}

/// Where the money went or came from in one period.
class ReportTab extends ConsumerWidget {
  const ReportTab({super.key, required this.kind, required this.period});

  final EntryKind kind;
  final Period period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final range = period.around(ref.watch(todayProvider));
    final totals = ref.watch(totalsProvider(range)).value ?? noTotals;
    return CardPage(
      wide: [
        FlatCard(
          child: Row(
            // One may have shrunk to fit.
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Figure(label: s.spent, money: totals.expense),
              ),
              Expanded(
                child: Figure(label: s.earned, money: totals.income),
              ),
              Expanded(
                child: Figure(
                  label: s.left,
                  money: totals.income - totals.expense,
                ),
              ),
            ],
          ),
        ),
        CategoriesCard(kind: kind, range: range),
      ],
      cards: const [],
    );
  }
}
