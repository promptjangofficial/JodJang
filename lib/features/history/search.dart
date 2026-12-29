import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../data/day.dart';
import '../../data/entry_filter.dart';
import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../ui/names.dart';

/// What the user is looking for. Kept while the app runs, so a look at
/// another page does not lose it, but never saved.
@immutable
class Search {
  const Search({
    this.text = '',
    this.range = allDays,
    this.walletId,
    this.categoryId,
    this.withSlip = false,
  });

  final String text;
  final DayRange range;
  final String? walletId;
  final String? categoryId;
  final bool withSlip;

  bool get isEmpty => text.trim().isEmpty && !hasFilters;

  bool get hasFilters =>
      range != allDays || walletId != null || categoryId != null || withSlip;

  /// Without a wallet or category that was deleted since it was chosen.
  Search known(List<Wallet> wallets, List<CategoryRow> categories) => Search(
    text: text,
    range: range,
    walletId: wallets.any((w) => w.id == walletId) ? walletId : null,
    categoryId: categories.any((c) => c.id == categoryId) ? categoryId : null,
    withSlip: withSlip,
  );

  /// The same thing for the database. Words are also looked up in the names of
  /// categories and wallets, as they are shown in the language of [s].
  EntryFilter filter(
    Strings s, {
    required List<Wallet> wallets,
    required List<CategoryRow> categories,
  }) => EntryFilter(
    range: range,
    walletId: walletId,
    categoryId: categoryId,
    withSlip: withSlip,
    words: [
      for (final word in text.trim().split(RegExp(r'\s+')))
        if (word.isNotEmpty)
          () {
            bool fits(String name) =>
                name.toLowerCase().contains(word.toLowerCase());
            return SearchWord(
              word,
              categoryIds: {
                for (final c in categories)
                  if (fits(s.category(c))) c.id,
              },
              walletIds: {
                for (final w in wallets)
                  if (fits(s.wallet(w.row))) w.id,
              },
              kinds: {
                if (fits(s.transfer)) EntryKind.transfer,
                if (fits(s.correction)) ...[
                  EntryKind.correctionUp,
                  EntryKind.correctionDown,
                ],
                if (fits(s.loanMoneyIn)) EntryKind.debtIn,
                if (fits(s.loanMoneyOut)) EntryKind.debtOut,
              },
            );
          }(),
    ],
  );
}

final searchProvider = NotifierProvider<SearchNotifier, Search>(
  SearchNotifier.new,
);

class SearchNotifier extends Notifier<Search> {
  @override
  Search build() => const Search();

  void setText(String text) => _set(text: text);

  void setRange(DayRange range) => _set(range: range);

  void setWallet(String? id) => _set(walletId: () => id);

  void setCategory(String? id) => _set(categoryId: () => id);

  void setWithSlip(bool on) => _set(withSlip: on);

  void clearFilters() => state = Search(text: state.text);

  void _set({
    String? text,
    DayRange? range,
    String? Function()? walletId,
    String? Function()? categoryId,
    bool? withSlip,
  }) => state = Search(
    text: text ?? state.text,
    range: range ?? state.range,
    walletId: walletId == null ? state.walletId : walletId(),
    categoryId: categoryId == null ? state.categoryId : categoryId(),
    withSlip: withSlip ?? state.withSlip,
  );
}
