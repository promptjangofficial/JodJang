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
import '../../ui/amount.dart';
import '../../ui/chip.dart';
import '../../ui/empty.dart';
import '../../ui/names.dart';
import '../../ui/page_list.dart';
import '../../ui/panel.dart';
import '../../ui/press.dart';
import 'entry_list.dart';
import 'search.dart';

/// Finds entries by any word that can be read on them, and by date, wallet
/// and category. Without a search it shows everything.
class SearchTab extends ConsumerStatefulWidget {
  const SearchTab({super.key});

  @override
  ConsumerState<SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends ConsumerState<SearchTab> {
  late final _text = TextEditingController(text: ref.read(searchProvider).text);

  SearchNotifier get _change => ref.read(searchProvider.notifier);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pickDates(DayRange shown) async {
    final today = ref.read(todayProvider);
    final s = Strings.of(context);
    final picked = await _choose<DayRange?>(s.csvDate, 320, [
      (
        title: null,
        choices: [
          for (final period in [
            Period.all,
            Period.week,
            Period.month,
            Period.year,
          ])
            (
              label: s.rangeName(period.around(today), today),
              picture: null,
              value: period.around(today),
            ),
          (label: s.chooseDates, picture: null, value: null),
        ],
      ),
    ], chosen: shown);
    if (picked == null || !mounted) return;
    if (picked.value case final range?) return _change.setRange(range);
    final days = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(today.date.year + 1, 12, 31),
      initialDateRange: shown == allDays
          ? null
          : DateTimeRange(start: shown.from.date, end: shown.to.date),
    );
    if (days == null) return;
    _change.setRange((from: Day.of(days.start), to: Day.of(days.end)));
  }

  Future<void> _pickWallet(List<Wallet> wallets, String? shown) async {
    final s = Strings.of(context);
    final picked = await _choose<String?>(s.csvWallet, 420, [
      (
        title: null,
        choices: [
          (label: s.tabAll, picture: null, value: null),
          for (final w in wallets)
            (
              label: s.wallet(w.row),
              picture: walletPicture(w.row.type),
              value: w.id,
            ),
        ],
      ),
    ], chosen: shown);
    if (picked != null) _change.setWallet(picked.value);
  }

  Future<void> _pickCategory(List<CategoryRow> all, String? shown) async {
    final s = Strings.of(context);
    final picked = await _choose<String?>(s.csvCategory, 700, [
      (title: null, choices: [(label: s.tabAll, picture: null, value: null)]),
      for (final kind in [EntryKind.expense, EntryKind.income])
        (
          title: s.kind(kind),
          choices: [
            for (final c in all)
              if (c.kind == kind)
                (label: s.category(c), picture: c.icon, value: c.id),
          ],
        ),
    ], chosen: shown);
    if (picked != null) _change.setCategory(picked.value);
  }

  /// Opens a panel to choose one thing from. Null when it was closed without
  /// choosing.
  Future<({T value})?> _choose<T>(
    String title,
    double height,
    List<_Group<T>> groups, {
    required T chosen,
  }) => showPanel<({T value})>(
    context,
    (_) => _Choices<T>(title: title, groups: groups, chosen: chosen),
    maxHeight: height,
  );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.colors;
    final search = ref.watch(searchProvider);
    final wallets = ref.watch(allWalletsProvider).value ?? const <Wallet>[];
    final categories =
        ref.watch(allCategoriesProvider).value ?? const <CategoryRow>[];
    final wallet = wallets.where((w) => w.id == search.walletId).firstOrNull;
    final category = categories
        .where((c) => c.id == search.categoryId)
        .firstOrNull;
    final filter = search.filter(s, wallets: wallets, categories: categories);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.m, 12, Space.m, Space.s),
          child: TextField(
            controller: _text,
            onChanged: _change.setText,
            // The field itself, not its scope, or it would be given the keyboard
            // again when a panel closes.
            onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: s.searchHint,
              hintMaxLines: 1,
              isDense: true,
              prefixIcon: Icon(
                Icons.search_rounded,
                size: 22,
                color: c.textSoft,
              ),
              suffixIcon: search.text.isEmpty
                  ? null
                  : Press(
                      label: s.clearSearch,
                      onTap: () {
                        _text.clear();
                        _change.setText('');
                      },
                      child: Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: c.textSoft,
                      ),
                    ),
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: ChipLine(
            children: [
              ChoiceTile(
                icon: Icons.calendar_today_rounded,
                label: search.range == allDays
                    ? s.csvDate
                    : s.rangeName(search.range, ref.watch(todayProvider)),
                selected: search.range != allDays,
                onTap: () => _pickDates(search.range),
              ),
              ChoiceTile(
                icon: Icons.account_balance_wallet_outlined,
                picture: wallet == null ? null : walletPicture(wallet.row.type),
                label: wallet == null ? s.csvWallet : s.wallet(wallet.row),
                selected: wallet != null,
                onTap: () => _pickWallet(wallets, search.walletId),
              ),
              ChoiceTile(
                icon: Icons.category_outlined,
                picture: category?.icon,
                label: category == null ? s.csvCategory : s.category(category),
                selected: category != null,
                onTap: () => _pickCategory(categories, search.categoryId),
              ),
              if (search.hasFilters)
                ChoiceTile(
                  icon: Icons.close_rounded,
                  label: s.clearFilters,
                  onTap: _change.clearFilters,
                ),
            ],
          ),
        ),
        if (!search.isEmpty) _Found(filter),
        const SizedBox(height: Space.xs),
        Expanded(
          child: EntryList(
            filter: filter,
            empty: search.isEmpty
                ? null
                : Empty(title: s.nothingFoundTitle, body: s.nothingFoundBody),
          ),
        ),
      ],
    );
  }
}

/// How many entries fit, and what they add up to.
class _Found extends ConsumerStatefulWidget {
  const _Found(this.filter);

  final EntryFilter filter;

  @override
  ConsumerState<_Found> createState() => _FoundState();
}

class _FoundState extends ConsumerState<_Found> {
  /// Stays until the next one is known.
  Sum? _sum;

  @override
  Widget build(BuildContext context) {
    _sum = ref.watch(sumProvider(widget.filter)).value ?? _sum;
    final sum = _sum;
    final style = context.type.titleMedium;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.l, 12, Space.l, 0),
      child: Row(
        children: [
          Text(
            sum == null ? '' : Strings.of(context).entryCount(sum.count),
            style: context.type.bodyMedium!.copyWith(
              color: context.colors.textSoft,
            ),
          ),
          const SizedBox(width: Space.m),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Row(
                children: [
                  if (sum != null && !sum.income.isZero)
                    Amount(sum.income, kind: EntryKind.income, style: style),
                  if (sum != null && !sum.income.isZero && !sum.expense.isZero)
                    const SizedBox(width: Space.m),
                  if (sum != null && !sum.expense.isZero)
                    Amount(sum.expense, kind: EntryKind.expense, style: style),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

typedef _Group<T> = ({
  String? title,
  List<({String label, String? picture, T value})> choices,
});

/// A panel with things to choose one from. Closes with what was tapped.
class _Choices<T> extends StatelessWidget {
  const _Choices({
    required this.title,
    required this.groups,
    required this.chosen,
  });

  final String title;
  final List<_Group<T>> groups;
  final T chosen;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      PanelHeader(title: title, onClose: () => Navigator.pop(context)),
      Expanded(
        child: SingleChildScrollView(
          padding: pageInsets(context) + const EdgeInsets.only(top: Space.s),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final group in groups) ...[
                if (group.title case final title?)
                  Padding(
                    padding: const EdgeInsets.only(
                      top: Space.l,
                      bottom: Space.s,
                    ),
                    child: Text(title, style: context.type.titleMedium),
                  ),
                Wrap(
                  spacing: Space.s,
                  runSpacing: Space.s,
                  children: [
                    for (final choice in group.choices)
                      ChoiceTile(
                        label: choice.label,
                        picture: choice.picture,
                        selected: choice.value == chosen,
                        onTap: () =>
                            Navigator.pop(context, (value: choice.value)),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    ],
  );
}
