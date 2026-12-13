import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/day.dart';
import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/amount_row.dart';
import '../../ui/card.dart';
import '../../ui/empty.dart';
import '../../ui/names.dart';
import '../../ui/strata.dart';
import '../history/entry_list.dart';
import '../wallets/wallet_mark.dart';

/// The total, above the stone it is made of: one band per wallet.
class StoneCard extends ConsumerWidget {
  const StoneCard({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) => OnyxCard(
    onTap: onTap,
    padding: const EdgeInsets.fromLTRB(Space.edge, Space.m, Space.edge, 0),
    behind: Padding(
      padding: const EdgeInsets.only(top: 92),
      child: Strata(
        shares: [
          for (final w in ref.watch(bandsProvider)) w.balance.satang.toDouble(),
        ],
      ),
    ),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 248),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            Strings.of(context).allWallets,
            style: context.type.bodyLarge!.copyWith(
              color: context.colors.textSoft,
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Amount(
              ref.watch(totalProvider),
              style: context.type.displayLarge,
            ),
          ),
          const SizedBox(width: double.infinity),
        ],
      ),
    ),
  );
}

/// What came in and went out this month, and how much of it is used up.
class MonthCard extends ConsumerWidget {
  const MonthCard({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final c = context.colors;
    final today = ref.watch(todayProvider);
    final month =
        ref.watch(totalsProvider(Period.month.around(today))).value ?? noTotals;
    final day =
        ref.watch(totalsProvider(Period.day.around(today))).value ?? noTotals;
    final share = month.income.isZero
        ? null
        : month.expense.satang / month.income.satang;
    return OnyxCard(
      title: s.thisMonth,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Figure(label: s.spent, money: month.expense),
              ),
              const SizedBox(width: Space.m),
              Expanded(
                child: Figure(label: s.earned, money: month.income),
              ),
            ],
          ),
          if (share != null) ...[
            const SizedBox(height: 12),
            ProgressLine(share, color: share > 1 ? c.expense : null),
            const SizedBox(height: 6),
            Text(
              s.spentOfEarned(s.percent(share)),
              style: context.type.bodySmall,
            ),
          ],
          const SizedBox(height: 12),
          Figure(label: s.spentToday, money: day.expense),
        ],
      ),
    );
  }
}

/// A small label above an amount.
class Figure extends StatelessWidget {
  const Figure({super.key, required this.label, required this.money});

  final String label;
  final Money money;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: context.type.bodySmall),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Amount(money, style: context.type.titleLarge),
      ),
    ],
  );
}

class WalletsCard extends ConsumerWidget {
  const WalletsCard({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    return OnyxCard(
      title: s.wallets,
      onTap: onTap,
      child: Column(
        children: [
          for (final (i, w) in ref.watch(bandsProvider).indexed)
            AmountRow(
              mark: WalletMark(band: i),
              title: s.wallet(w.row),
              amount: Amount(w.balance),
            ),
        ],
      ),
    );
  }
}

/// Categories with a line as long as their share. [limit] keeps it short on
/// the home page.
class CategoriesCard extends ConsumerWidget {
  const CategoriesCard({
    super.key,
    required this.kind,
    required this.range,
    this.title,
    this.limit,
    this.onTap,
  });

  final EntryKind kind;
  final DayRange range;
  final String? title;
  final int? limit;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final totals =
        ref.watch(categoryTotalsProvider((kind: kind, range: range))).value ??
        const <CategoryTotal>[];
    final all = totals.fold(0, (sum, t) => sum + t.total.satang);
    return OnyxCard(
      title: title,
      onTap: onTap,
      child: totals.isEmpty
          ? Empty(title: s.noEntriesTitle, body: s.noEntriesBody)
          : Column(
              children: [
                for (final t in totals.take(limit ?? totals.length))
                  Padding(
                    padding: const EdgeInsets.only(bottom: Space.s),
                    child: Column(
                      children: [
                        AmountRow(
                          mark: Icon(
                            categoryIcon(t.category),
                            size: 22,
                            color: context.colors.textSoft,
                          ),
                          title: s.category(t.category),
                          detail: limit == null
                              ? s.percent(t.total.satang / all)
                              : null,
                          amount: Amount(t.total),
                        ),
                        ProgressLine(
                          t.total.satang / all,
                          color: context.colors.kind(kind),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

class LatestCard extends ConsumerWidget {
  const LatestCard({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final entries =
        ref
            .watch(
              entriesProvider((
                filter: (kind: null, walletId: null, range: allDays),
                limit: 6,
              )),
            )
            .value ??
        const <Entry>[];
    return OnyxCard(
      title: s.latest,
      trailing: entries.isEmpty
          ? null
          : InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(s.seeAll, style: context.type.labelLarge),
              ),
            ),
      child: entries.isEmpty
          ? Empty(title: s.noEntriesTitle, body: s.noEntriesBody)
          : Column(children: [for (final e in entries) EntryRowTile(e)]),
    );
  }
}
