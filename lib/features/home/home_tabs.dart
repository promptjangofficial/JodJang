import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/day.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../state/providers.dart';
import '../../ui/card.dart';
import '../../ui/page_list.dart';
import 'home_cards.dart';

/// The cards on the home page. The page is drawn from a list of these, so
/// re-ordering only has to change the list.
enum HomeCard { stone, month, wallets, spending, latest }

class OverviewTab extends ConsumerWidget {
  const OverviewTab({
    super.key,
    required this.onWallets,
    required this.onSpending,
    required this.onHistory,
    this.cards = HomeCard.values,
  });

  final VoidCallback onWallets;
  final VoidCallback onSpending;
  final VoidCallback onHistory;
  final List<HomeCard> cards;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = Period.month.around(ref.watch(todayProvider));
    return CardPage(
      wide: [if (cards.contains(HomeCard.stone)) StoneCard(onTap: onWallets)],
      cards: [
        for (final card in cards)
          ?switch (card) {
            HomeCard.stone => null,
            HomeCard.month => MonthCard(onTap: onSpending),
            HomeCard.wallets => WalletsCard(onTap: onWallets),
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
        OnyxCard(
          child: Row(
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
