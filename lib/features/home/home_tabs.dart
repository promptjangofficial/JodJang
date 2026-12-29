import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/day.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/card.dart';
import '../../ui/page_list.dart';
import '../../ui/press.dart';
import '../backup/auto_backup.dart';
import '../budgets/budgets.dart';
import '../goals/goals.dart';
import '../list/list.dart';
import '../repeats/repeats.dart';
import '../settings/settings.dart';
import '../slips/slips.dart';
import '../wallets/card_bills.dart';
import '../worth/worth.dart';
import 'arrange_home.dart';
import 'home_cards.dart';
import 'home_layout.dart';
import 'scene.dart';

/// The cards of the home page, in the order the user wants.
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
  });

  final VoidCallback onSpending;
  final VoidCallback onMonth;
  final VoidCallback onWorth;
  final VoidCallback onHistory;
  final VoidCallback onBudgets;
  final VoidCallback onList;
  final VoidCallback onGoals;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final month = Period.month.around(ref.watch(todayProvider));
    final cards = ref.watch(homeLayoutProvider).shown;
    return CardPage(
      wide: [
        if (cards.contains(HomeCard.scene)) const HomeScene(),
        if (ref.watch(slipsProvider).value?.isNotEmpty ?? false)
          const SlipsCard(),
        if (ref.watch(
          settingsProvider.select((s) => s.backup?.failed ?? false),
        ))
          const BackupFailedCard(),
      ],
      end: const _ArrangeButton(),
      cards: [
        for (final card in cards)
          // Kept by its key when the order changes.
          if (ValueKey(card) case final key)
            ?switch (card) {
              HomeCard.scene => null,
              HomeCard.due =>
                ref.watch(dueProvider).isEmpty &&
                        ref.watch(duePlansProvider).isEmpty
                    ? null
                    : DueCard(key: key),
              HomeCard.bills =>
                ref.watch(openBillsProvider).isEmpty
                    ? null
                    : BillsCard(key: key),
              HomeCard.month => MonthCard(key: key, onTap: onMonth),
              HomeCard.worth =>
                ref.watch(worthProvider)?.beyondWallets ?? false
                    ? WorthCard(key: key, onTap: onWorth)
                    : null,
              HomeCard.list =>
                ref.watch(itemsProvider).value?.isNotEmpty ?? false
                    ? ListCard(key: key, onTap: onList)
                    : null,
              HomeCard.budgets =>
                ref.watch(budgetsProvider).value?.isNotEmpty ?? false
                    ? BudgetsCard(key: key, onTap: onBudgets)
                    : null,
              HomeCard.goals =>
                ref.watch(goalsProvider)?.any((g) => !g.done) ?? false
                    ? GoalsCard(key: key, onTap: onGoals)
                    : null,
              HomeCard.spending => CategoriesCard(
                key: key,
                title: s.topSpending,
                kind: EntryKind.expense,
                range: month,
                limit: 4,
                onTap: onSpending,
              ),
              HomeCard.latest => LatestCard(key: key, onTap: onHistory),
            },
      ],
    );
  }
}

/// Below the last card, where the wish to change them comes up.
class _ArrangeButton extends StatelessWidget {
  const _ArrangeButton();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: Press(
        style: PressStyle.marks,
        onTap: () => showArrangeHome(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.m,
            vertical: 12,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.swap_vert_rounded, size: 20, color: c.textSoft),
              const SizedBox(width: Space.s),
              Flexible(
                child: Text(
                  Strings.of(context).arrangeHome,
                  style: context.type.labelLarge!.copyWith(color: c.textSoft),
                ),
              ),
            ],
          ),
        ),
      ),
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
              const SizedBox(width: Space.m),
              Expanded(
                child: Figure(label: s.earned, money: totals.income),
              ),
              const SizedBox(width: Space.m),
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
