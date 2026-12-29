import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../data/day.dart';
import '../../data/entry_filter.dart';
import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/chip.dart';
import '../../ui/empty.dart';
import '../../ui/names.dart';
import '../../ui/panel.dart';
import '../../ui/press.dart';
import '../../ui/save_bar.dart';
import 'entry_list.dart';
import 'found.dart';

/// What the lists in History are limited to.
typedef HistoryChoice = ({String? walletId, String? categoryId, bool withSlip});

/// Kept while the app runs, for all of its tabs.
final historyChoiceProvider =
    NotifierProvider<HistoryChoiceNotifier, HistoryChoice>(
      HistoryChoiceNotifier.new,
    );

class HistoryChoiceNotifier extends Notifier<HistoryChoice> {
  static const HistoryChoice _any = (
    walletId: null,
    categoryId: null,
    withSlip: false,
  );

  @override
  HistoryChoice build() => _any;

  void setWallet(String? id) => state = (
    walletId: id,
    categoryId: state.categoryId,
    withSlip: state.withSlip,
  );

  void setCategory(String? id) => state = (
    walletId: state.walletId,
    categoryId: id,
    withSlip: state.withSlip,
  );

  void setWithSlip(bool on) => state = (
    walletId: state.walletId,
    categoryId: state.categoryId,
    withSlip: on,
  );

  void clear() => state = _any;
}

typedef _Choice = ({Wallet? wallet, CategoryRow? category, bool withSlip});

/// What of the choice counts in a tab: a category of spending means nothing
/// among income, and a wallet may have been deleted since.
_Choice _choiceFor(WidgetRef ref, EntryKind? kind) {
  final choice = ref.watch(historyChoiceProvider);
  final wallets = ref.watch(allWalletsProvider).value ?? const <Wallet>[];
  final categories =
      ref.watch(allCategoriesProvider).value ?? const <CategoryRow>[];
  return (
    wallet: wallets.where((w) => w.id == choice.walletId).firstOrNull,
    category: categories
        .where(
          (c) => c.id == choice.categoryId && (kind == null || c.kind == kind),
        )
        .firstOrNull,
    withSlip: choice.withSlip,
  );
}

EntryFilter _filter(EntryKind? kind, DayRange range, _Choice choice) =>
    EntryFilter(
      kind: kind,
      range: range,
      walletId: choice.wallet?.id,
      categoryId: choice.category?.id,
      withSlip: choice.withSlip,
    );

void _showFilter(BuildContext context, EntryKind? kind, DayRange range) =>
    showPanel<void>(context, (_) => _FilterPanel(kind, range), maxHeight: 640);

/// The entries of one kind in one stretch of time. While a filter is on, it
/// is shown above them, with what they add up to.
class HistoryTab extends ConsumerWidget {
  const HistoryTab({super.key, required this.kind, required this.range});

  /// Null for all of them.
  final EntryKind? kind;
  final DayRange range;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final choice = _choiceFor(ref, kind);
    final (:wallet, :category, :withSlip) = choice;
    final filter = _filter(kind, range, choice);
    final on = wallet != null || category != null || withSlip;
    return Column(
      children: [
        if (on) ...[
          const SizedBox(height: Space.xs),
          Align(
            alignment: Alignment.centerLeft,
            child: ChipLine(
              children: [
                if (wallet != null)
                  ChoiceTile(
                    picture: walletPicture(wallet.row),
                    label: s.wallet(wallet.row),
                    selected: true,
                    onTap: () => _showFilter(context, kind, range),
                  ),
                if (category != null)
                  ChoiceTile(
                    picture: category.icon,
                    label: s.category(category),
                    selected: true,
                    onTap: () => _showFilter(context, kind, range),
                  ),
                if (withSlip)
                  ChoiceTile(
                    icon: Icons.receipt_long_rounded,
                    label: s.withSlip,
                    selected: true,
                    onTap: () => _showFilter(context, kind, range),
                  ),
                ChoiceTile(
                  icon: Icons.close_rounded,
                  label: s.clearFilters,
                  onTap: ref.read(historyChoiceProvider.notifier).clear,
                ),
              ],
            ),
          ),
          FoundLine(filter),
          const SizedBox(height: Space.xs),
        ],
        Expanded(
          // The same list with and without a filter.
          key: const ValueKey('list'),
          child: EntryList(
            filter: filter,
            empty: on
                ? Empty(title: s.nothingFoundTitle, body: s.nothingFoundBody)
                : null,
          ),
        ),
      ],
    );
  }
}

/// Opens the filter. Filled while one is on.
class HistoryFilterButton extends ConsumerWidget {
  const HistoryFilterButton({
    super.key,
    required this.kind,
    required this.range,
  });

  final EntryKind? kind;
  final DayRange range;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final c = context.colors;
    final (:wallet, :category, :withSlip) = _choiceFor(ref, kind);
    final on = wallet != null || category != null || withSlip;
    return Tooltip(
      message: s.filter,
      excludeFromSemantics: true,
      child: Press(
        label: s.filter,
        style: PressStyle.wave,
        selected: on,
        color: on ? c.main : c.surface,
        radius: 18,
        onTap: () => _showFilter(context, kind, range),
        child: SizedBox(
          width: 46,
          height: 36,
          child: Icon(
            Icons.tune_rounded,
            size: 20,
            color: on ? AppColors.night.text : c.textSoft,
          ),
        ),
      ),
    );
  }
}

class _FilterPanel extends ConsumerWidget {
  const _FilterPanel(this.kind, this.range);

  final EntryKind? kind;
  final DayRange range;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final choice = _choiceFor(ref, kind);
    final change = ref.read(historyChoiceProvider.notifier);
    final wallets = ref.watch(allWalletsProvider).value ?? const <Wallet>[];
    final categories =
        ref.watch(allCategoriesProvider).value ?? const <CategoryRow>[];
    final count = ref
        .watch(sumProvider(_filter(kind, range, choice)))
        .value
        ?.count;

    Widget group(String title, List<Widget> choices) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: context.type.titleMedium),
        const SizedBox(height: Space.s),
        Wrap(spacing: Space.s, runSpacing: Space.s, children: choices),
        const SizedBox(height: Space.l),
      ],
    );

    return Column(
      children: [
        PanelHeader(title: s.filter, onClose: () => Navigator.pop(context)),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(Space.m),
            children: [
              group(s.csvWallet, [
                ChoiceTile(
                  label: s.tabAll,
                  selected: choice.wallet == null,
                  onTap: () => change.setWallet(null),
                ),
                for (final w in wallets)
                  ChoiceTile(
                    picture: walletPicture(w.row),
                    label: s.wallet(w.row),
                    selected: w.id == choice.wallet?.id,
                    onTap: () => change.setWallet(w.id),
                  ),
              ]),
              group(s.slip, [
                ChoiceTile(
                  label: s.tabAll,
                  selected: !choice.withSlip,
                  onTap: () => change.setWithSlip(false),
                ),
                ChoiceTile(
                  icon: Icons.receipt_long_rounded,
                  label: s.withSlip,
                  selected: choice.withSlip,
                  onTap: () => change.setWithSlip(true),
                ),
              ]),
              for (final k in [EntryKind.expense, EntryKind.income])
                if (kind == null || kind == k)
                  group(
                    kind == null
                        ? '${s.csvCategory}: ${s.kind(k)}'
                        : s.csvCategory,
                    [
                      if (k == kind || k == EntryKind.expense)
                        ChoiceTile(
                          label: s.tabAll,
                          selected: choice.category == null,
                          onTap: () => change.setCategory(null),
                        ),
                      for (final c in categories)
                        if (c.kind == k)
                          ChoiceTile(
                            picture: c.icon,
                            label: s.category(c),
                            selected: c.id == choice.category?.id,
                            onTap: () => change.setCategory(c.id),
                          ),
                    ],
                  ),
            ],
          ),
        ),
        SaveBar(
          label: count == null ? s.show : s.showEntries(count),
          onSave: () => Navigator.pop(context),
        ),
      ],
    );
  }
}
