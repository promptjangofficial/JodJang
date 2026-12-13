import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/day.dart';
import '../data/ledger.dart';
import '../data/wallet_type.dart';
import '../features/backup/backup_tab.dart';
import '../features/categories/categories_tab.dart';
import '../features/entry/entry_form.dart';
import '../features/entry/open_entry.dart';
import '../features/history/entry_list.dart';
import '../features/home/home_tabs.dart';
import '../features/settings/general_tab.dart';
import '../features/settings/settings.dart';
import '../features/wallets/wallet_editor.dart';
import '../features/wallets/wallets_tab.dart';
import '../l10n/gen/strings.dart';
import '../money/entry_kind.dart';
import '../state/providers.dart';
import '../theme/tokens.dart';
import '../ui/card.dart';
import '../ui/glass.dart';
import '../ui/names.dart';
import '../ui/tabs.dart';
import 'wheel.dart';

enum Place { home, history, wallets, settings }

/// The four places and the add button between them. A floating dock on a
/// phone, the same dock standing at the side on a tablet, where the entry form
/// also stays open when there is room for it.
class AppFrame extends ConsumerStatefulWidget {
  const AppFrame({super.key});

  /// Height the dock takes from the bottom of a phone screen.
  static const double dockSpace = 76;

  @override
  ConsumerState<AppFrame> createState() => _AppFrameState();
}

class _AppFrameState extends ConsumerState<AppFrame> {
  Place _place = Place.home;

  /// The open tab in each place.
  final _tab = {for (final p in Place.values) p: 0};

  /// What the form beside the page is for. A new number starts it afresh.
  ({int number, EntryKind kind, Entry? entry}) _form = (
    number: 0,
    kind: EntryKind.expense,
    entry: null,
  );

  static const _icons = {
    Place.home: (Icons.layers_outlined, Icons.layers),
    Place.history: (Icons.notes_rounded, Icons.notes_rounded),
    Place.wallets: (
      Icons.account_balance_wallet_outlined,
      Icons.account_balance_wallet,
    ),
    Place.settings: (Icons.tune_rounded, Icons.tune_rounded),
  };

  @override
  void initState() {
    super.initState();
    if (ref.read(settingsProvider).started) return;
    // The very first time, start with an entry: that is what the app is for.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(settingsProvider.notifier).setStarted();
      if (!_twoPane) showEntryPanel(context);
    });
  }

  bool get _twoPane =>
      MediaQuery.sizeOf(context).width >= Breakpoints.twoPane &&
      MediaQuery.sizeOf(context).height >= 480;

  bool get _formBeside =>
      _twoPane && (_place == Place.home || _place == Place.history);

  void _go(Place place, [int? tab]) => setState(() {
    _place = place;
    if (tab != null) _tab[place] = tab;
    // A half-typed new entry is kept, but an entry being changed could be
    // changed or deleted elsewhere meanwhile.
    if (!_formBeside && _form.entry != null) _clearForm();
  });

  void _clearForm() =>
      _form = (number: _form.number + 1, kind: EntryKind.expense, entry: null);

  void _openEntry({EntryKind kind = EntryKind.expense, Entry? entry}) {
    if (!_twoPane) return showEntryPanel(context, kind: kind, entry: entry);
    setState(() {
      if (!_formBeside) _place = Place.home;
      _form = (number: _form.number + 1, kind: kind, entry: entry);
    });
  }

  List<PlaceTab> _tabs(Strings s) {
    const periods = [Period.week, Period.month, Period.year, Period.all];
    final periodNames = [
      s.periodWeek,
      s.periodMonth,
      s.periodYear,
      s.periodAll,
    ];
    switch (_place) {
      case Place.home:
        return [
          PlaceTab(
            label: s.tabOverview,
            builder: (_) => OverviewTab(
              onWallets: () => _go(Place.wallets, 0),
              onSpending: () => _go(Place.home, 1),
              onHistory: () => _go(Place.history, 0),
            ),
          ),
          for (final (label, kind) in [
            (s.tabSpending, EntryKind.expense),
            (s.tabIncome, EntryKind.income),
          ])
            PlaceTab(
              label: label,
              subs: periodNames,
              firstSub: 1,
              builder: (i) => ReportTab(kind: kind, period: periods[i]),
            ),
        ];
      case Place.history:
        final today = ref.watch(todayProvider);
        return [
          for (final (label, kind) in [
            (s.tabAll, null),
            (s.tabSpending, EntryKind.expense),
            (s.tabIncome, EntryKind.income),
            (s.tabTransfers, EntryKind.transfer),
          ])
            PlaceTab(
              label: label,
              subs: periodNames,
              firstSub: 1,
              builder: (i) => EntryList(
                filter: (
                  kind: kind,
                  walletId: null,
                  range: periods[i].around(today),
                ),
              ),
            ),
        ];
      case Place.wallets:
        final all = ref.watch(allWalletsProvider).value ?? const <Wallet>[];
        final types = [
          for (final t in WalletType.values)
            if (all.any((w) => w.row.type == t && !w.row.hidden)) t,
        ];
        final hidden = all.any((w) => w.row.hidden);
        return [
          PlaceTab(
            label: s.wallets,
            subs: [
              s.tabAll,
              for (final t in types) s.walletTypeName(t),
              if (hidden) s.hiddenWallets,
            ],
            builder: (i) => WalletsTab(
              type: i == 0 || i > types.length ? null : types[i - 1],
              hidden: i > types.length,
            ),
          ),
          PlaceTab(
            label: s.tabCategories,
            subs: [s.expense, s.income],
            builder: (i) => CategoriesTab(
              kind: i == 0 ? EntryKind.expense : EntryKind.income,
            ),
          ),
        ];
      case Place.settings:
        return [
          PlaceTab(label: s.tabGeneral, builder: (_) => const GeneralTab()),
          PlaceTab(label: s.tabBackup, builder: (_) => const BackupTab()),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final media = MediaQuery.of(context);
    final rail = media.size.width >= Breakpoints.rail;
    final beside = _formBeside;

    final names = {
      Place.home: s.navHome,
      Place.history: s.navHistory,
      Place.wallets: s.navWallets,
      Place.settings: s.navSettings,
    };
    Widget item(Place p) => Expanded(
      child: _DockItem(
        icon: p == _place ? _icons[p]!.$2 : _icons[p]!.$1,
        label: names[p]!,
        selected: p == _place,
        onTap: () => _go(p),
      ),
    );
    final add = WheelButton(
      label: s.addEntry,
      direction: rail ? AxisDirection.right : AxisDirection.up,
      onTap: _openEntry,
      actions: [
        WheelAction(
          icon: Icons.pie_chart_outline_rounded,
          label: s.wheelSpending,
          onChosen: () => _go(Place.home, 1),
        ),
        WheelAction(
          icon: Icons.south_west_rounded,
          label: s.income,
          onChosen: () => _openEntry(kind: EntryKind.income),
        ),
        WheelAction(
          icon: Icons.north_east_rounded,
          label: s.expense,
          onChosen: _openEntry,
        ),
        WheelAction(
          icon: Icons.swap_horiz_rounded,
          label: s.transfer,
          onChosen: () => _openEntry(kind: EntryKind.transfer),
        ),
        WheelAction(
          icon: Icons.account_balance_wallet_outlined,
          label: s.wheelWallet,
          onChosen: () => showWalletEditor(context),
        ),
      ],
    );
    final dockItems = [
      item(Place.home),
      item(Place.history),
      const SizedBox.square(dimension: WheelButton.size + Space.m),
      item(Place.wallets),
      item(Place.settings),
    ];

    final page = AnimatedSwitcher(
      duration: media.disableAnimations ? Duration.zero : Motion.quick,
      child: KeyedSubtree(
        key: ValueKey(_place),
        child: PlaceTabs(
          tabs: _tabs(s),
          index: _tab[_place]!,
          onChanged: (i) => setState(() => _tab[_place] = i),
        ),
      ),
    );

    final Widget body;
    if (rail) {
      final height = (media.size.height - media.padding.vertical - Space.l)
          .clamp(0.0, 460.0);
      body = Row(
        children: [
          SizedBox(
            width: 84 + media.padding.left,
            child: SafeArea(
              right: false,
              child: Padding(
                padding: const EdgeInsets.only(left: Space.s),
                child: Center(
                  child: SizedBox(
                    height: height,
                    width: 76,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned.fill(
                          child: Glass(
                            radius: 34,
                            child: Column(children: dockItems),
                          ),
                        ),
                        add,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(child: page),
          if (_twoPane)
            Offstage(
              offstage: !beside,
              child: SafeArea(
                left: false,
                child: Container(
                  width: 400,
                  padding: EdgeInsets.fromLTRB(
                    0,
                    Space.s,
                    Space.m,
                    Space.m +
                        (media.viewInsets.bottom - media.padding.bottom).clamp(
                          0,
                          double.infinity,
                        ),
                  ),
                  child: OnyxCard(
                    padding: EdgeInsets.zero,
                    child: MediaQuery.removePadding(
                      context: context,
                      removeTop: true,
                      removeBottom: true,
                      child: EntryForm(
                        key: ValueKey(_form.number),
                        kind: _form.kind,
                        entry: _form.entry,
                        onClose: _form.entry == null ? null : _openEntry,
                        onDone: _form.entry == null ? null : _openEntry,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    } else {
      const height = AppFrame.dockSpace - Space.s;
      body = Stack(
        children: [
          // Pages scroll under the dock but can be scrolled clear of it.
          Positioned.fill(
            child: MediaQuery(
              data: media.copyWith(
                padding: media.padding.copyWith(
                  bottom: media.padding.bottom + AppFrame.dockSpace,
                ),
              ),
              child: page,
            ),
          ),
          Positioned(
            left: Space.m,
            right: Space.m,
            bottom: media.padding.bottom + Space.s,
            height: height,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: Glass(
                    radius: height / 2,
                    child: Row(children: dockItems),
                  ),
                ),
                add,
              ],
            ),
          ),
        ],
      );
    }
    return EntryPlace(
      open: _openEntry,
      child: Scaffold(
        // The keyboard only ever belongs to a form, which makes room for it
        // by itself.
        resizeToAvoidBottomInset: false,
        body: body,
      ),
    );
  }
}

class _DockItem extends StatelessWidget {
  const _DockItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? context.colors.light : context.colors.textSoft;
    return Semantics(
      selected: selected,
      button: true,
      child: InkResponse(
        onTap: onTap,
        radius: 40,
        child: SizedBox.expand(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 22, color: color),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: MediaQuery.textScalerOf(context)
                    .clamp(maxScaleFactor: 1.2),
                style: context.type.labelMedium!.copyWith(color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
