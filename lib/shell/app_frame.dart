import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../art/landscape.dart';
import '../art/parrot_stage.dart';
import '../data/day.dart';
import '../data/entry_filter.dart';
import '../data/ledger.dart';
import '../data/wallet_type.dart';
import '../data/worth.dart';
import '../features/backup/backup_tab.dart';
import '../features/budgets/budgets.dart';
import '../features/categories/categories_tab.dart';
import '../features/entry/entry_form.dart';
import '../features/entry/open_entry.dart';
import '../features/entry/quick_add.dart';
import '../features/goals/goals.dart';
import '../features/history/entry_list.dart';
import '../features/history/history_tab.dart';
import '../features/history/search_tab.dart';
import '../features/home/home_tabs.dart';
import '../features/home/scene.dart';
import '../features/list/list.dart';
import '../features/people/people.dart';
import '../features/plans/plans.dart';
import '../features/repeats/reminders.dart';
import '../features/repeats/repeats.dart';
import '../features/settings/general_tab.dart';
import '../features/settings/settings.dart';
import '../features/slips/slips.dart';
import '../features/summary/summary_tab.dart';
import '../features/tax/tax.dart';
import '../features/wallets/wallet_editor.dart';
import '../features/wallets/wallets_tab.dart';
import '../features/worth/worth.dart';
import '../l10n/gen/strings.dart';
import '../money/entry_kind.dart';
import '../money/money.dart';
import '../state/providers.dart';
import '../theme/tokens.dart';
import '../ui/amount.dart';
import '../ui/effects.dart';
import '../ui/names.dart';
import '../ui/press.dart';
import '../ui/tabs.dart';
import '../ui/wheel.dart';

enum Place { home, history, wallets, settings }

/// The four places and the add button between them: a bar at the bottom of a
/// phone, at the side of a tablet, where the entry form also stays open when
/// there is room for it. The parrot lives on top of all of it.
class AppFrame extends ConsumerStatefulWidget {
  const AppFrame({super.key});

  /// Height the dock takes from the bottom of a phone screen.
  static const double dockSpace = 70;

  /// Width it takes from the side of a tablet.
  static const double railSpace = 92;

  /// Width of the entry form beside the page.
  static const double formSpace = 404;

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
    Place.home: (Icons.home_outlined, Icons.home_rounded),
    Place.history: (Icons.receipt_long_outlined, Icons.receipt_long_rounded),
    Place.wallets: (
      Icons.account_balance_wallet_outlined,
      Icons.account_balance_wallet_rounded,
    ),
    Place.settings: (Icons.settings_outlined, Icons.settings_rounded),
  };

  // Where these are among the tabs of Home.
  static const _listTab = 1;
  static const _spendingTab = 2;
  static const _summaryTab = 4;
  static const _budgetsTab = 5;

  // And these among the tabs of Wallets.
  static const _walletsTab = 0;
  static const _debtsTab = 2;
  static const _goalsTab = 3;
  static const _worthTab = 4;

  /// What the parrot says next when it is tapped.
  int _remark = 0;

  late final Reminders _reminders;
  late final QuickAdd _quickAdd;
  late final SlipIntake _slips;

  @override
  void initState() {
    super.initState();
    _reminders = ref.read(remindersProvider)
      ..onOpened(() => _go(Place.home, 0));
    _quickAdd = ref.read(quickAddProvider)..onTapped(_takeTap);
    _slips = ref.read(slipIntakeProvider);
    ref.listenManual(
      settingsProvider.select((s) => s.locale?.languageCode),
      (_, code) => _quickAdd.setLanguage(code).ignore(),
      fireImmediately: true,
    );
    if (ref.read(settingsProvider).started) {
      _takeTap();
      WidgetsBinding.instance.addPostFrameCallback((_) => _showSlips());
      return;
    }
    // The very first time, start with an entry: that is what the app is for.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      ref.read(settingsProvider.notifier).setStarted().ignore();
      final kind = await _quickAdd.take() ?? EntryKind.expense;
      if (mounted) _openEntry(kind: kind);
      // On top, when the app was started with one.
      _showSlips();
    });
  }

  /// From now on, slips that come in are shown.
  void _showSlips() {
    if (!mounted) return;
    _slips.onFresh((first) => showSlips(context, first: first));
  }

  @override
  void dispose() {
    _reminders.onOpened(null);
    _quickAdd.onTapped(null);
    _slips.onFresh(null);
    super.dispose();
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

  /// Opens what was tapped on the home screen of the device.
  Future<void> _takeTap() async {
    final kind = await _quickAdd.take();
    if (kind == null || !mounted) return;
    final inFront = ModalRoute.of(context)?.isCurrent ?? true;
    if (EntryForm.turn(ref, kind)) {
      // The form beside the page is also there while it cannot be seen.
      if (inFront && !_formBeside) _go(Place.home);
    } else if (inFront) {
      _openEntry(kind: kind);
    } else {
      // Something else is open. It is still there afterwards.
      showEntryPanel(context, kind: kind);
    }
  }

  String _sayNext(Strings s) {
    final today = ref.read(todayProvider);
    // What it says is about amounts, so it talks of other things then.
    final open = !AmountsHidden.of(context);
    String amount(Money m) => '฿${m.abs.digits}';
    final day = ref.read(totalsProvider(Period.day.around(today))).value;
    final month = ref.read(totalsProvider(Period.month.around(today))).value;
    final last = ref
        .read(entriesProvider((filter: const EntryFilter(), limit: 6)))
        .value
        ?.firstOrNull;
    final lines = [
      if (last == null) s.sayHello,
      if (day != null && open)
        day.expense.isZero
            ? s.sayNothingToday
            : s.sayToday(amount(day.expense)),
      if (last != null && open)
        s.sayLast(s.entryTitle(last), amount(last.amount)),
      if (month != null && !month.expense.isZero && open)
        s.sayMonth(amount(month.expense)),
      s.sayMove,
      s.sayHold,
      s.sayPick,
      if (DayPart.at(DateTime.now().hour) == DayPart.night) s.sayNight,
    ];
    return lines[_remark++ % lines.length];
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
        final year = ref.watch(todayProvider).date.year;
        return [
          PlaceTab(
            label: s.tabOverview,
            builder: (_) => OverviewTab(
              onSpending: () => _go(Place.home, _spendingTab),
              onMonth: () => _go(Place.home, _summaryTab),
              onWorth: () => _go(Place.wallets, _worthTab),
              onHistory: () => _go(Place.history, 0),
              onBudgets: () => _go(Place.home, _budgetsTab),
              onList: () => _go(Place.home, _listTab),
              onGoals: () => _go(Place.wallets, _goalsTab),
            ),
          ),
          PlaceTab(label: s.list, builder: (_) => const ListTab()),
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
          PlaceTab(label: s.summary, builder: (_) => const SummaryTab()),
          PlaceTab(label: s.budgets, builder: (_) => const BudgetsTab()),
          PlaceTab(label: s.recurring, builder: (_) => const RepeatsTab()),
          PlaceTab(
            label: s.tabTax,
            // The return for last year is due in spring.
            subs: [s.yearName(year), s.yearName(year - 1)],
            builder: (i) => TaxTab(year: year - i),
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
              builder: (i) =>
                  HistoryTab(kind: kind, range: periods[i].around(today)),
              beside: (i) => HistoryFilterButton(
                kind: kind,
                range: periods[i].around(today),
              ),
            ),
          PlaceTab(
            label: s.search,
            icon: Icons.search_rounded,
            builder: (_) => const SearchTab(),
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
          PlaceTab(
            label: s.tabDebts,
            subs: [s.tabPlans, s.tabLoans, s.tabPeople],
            builder: (i) =>
                i == 2 ? const PeopleTab() : PlansTab(loans: i == 1),
          ),
          PlaceTab(
            label: s.tabGoals,
            subs: [s.tabSavingGoals, s.tabWishes],
            builder: (i) => GoalsTab(wishes: i == 1),
          ),
          PlaceTab(
            label: s.worth,
            builder: (_) => Builder(
              builder: (context) => WorthTab(
                onPart: (part) {
                  final (tab, sub) = switch (part) {
                    WorthPart.wallets ||
                    WorthPart.overdrawn => (_walletsTab, s.tabAll),
                    WorthPart.hiddenWallets ||
                    WorthPart.hiddenOwed => (_walletsTab, s.hiddenWallets),
                    WorthPart.cards => (
                      _walletsTab,
                      s.walletTypeName(WalletType.credit),
                    ),
                    WorthPart.plans => (_debtsTab, s.tabPlans),
                    WorthPart.loans => (_debtsTab, s.tabLoans),
                    WorthPart.lent ||
                    WorthPart.borrowed => (_debtsTab, s.tabPeople),
                    WorthPart.things => (_worthTab, ''),
                  };
                  PlaceTabs.open(context, tab, sub: sub);
                },
              ),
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
    // An entry being changed beside the page is let go when its wallet is
    // deleted, or saving would put it into another one.
    ref.listen(allWalletsProvider, (_, now) {
      final wallets = now.value;
      final row = _form.entry?.row;
      if (wallets == null || row == null) return;
      bool gone(String? id) => id != null && !wallets.any((w) => w.id == id);
      if (gone(row.walletId) || gone(row.toWalletId)) setState(_clearForm);
    });

    final names = {
      Place.home: s.navHome,
      Place.history: s.navHistory,
      Place.wallets: s.navWallets,
      Place.settings: s.navSettings,
    };
    Widget item(Place p) => Expanded(
      child: Perch(
        name: p.name,
        fixed: true,
        side: rail ? PerchSide.right : PerchSide.top,
        size: rail ? 74 : 54,
        child: _DockItem(
          icon: p == _place ? _icons[p]!.$2 : _icons[p]!.$1,
          label: names[p]!,
          selected: p == _place,
          onTap: () => _go(p),
        ),
      ),
    );
    final add = WheelButton(
      label: s.addEntry,
      direction: rail ? AxisDirection.right : AxisDirection.up,
      onTap: _openEntry,
      actions: [
        WheelAction(
          picture: 'investment',
          label: s.wheelSpending,
          onChosen: () => _go(Place.home, _spendingTab),
        ),
        WheelAction(
          picture: 'payments',
          label: s.income,
          onChosen: () => _openEntry(kind: EntryKind.income),
        ),
        WheelAction(picture: 'bag', label: s.expense, onChosen: _openEntry),
        WheelAction(
          picture: 'receipt',
          label: s.slip,
          onChosen: () => _slips.pick(s).ignore(),
        ),
        WheelAction(
          picture: 'transfer',
          label: s.transfer,
          onChosen: () => _openEntry(kind: EntryKind.transfer),
        ),
        WheelAction(
          picture: 'wallet',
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

    final page = NotificationListener<ScrollNotification>(
      onNotification: (_) {
        ref.read(parrotStageProvider).moved();
        return false;
      },
      child: AnimatedSwitcher(
        duration: Effects.span(context, Motion.move),
        switchInCurve: Motion.curve,
        transitionBuilder: slideIn,
        child: KeyedSubtree(
          key: ValueKey(_place),
          child: PlaceTabs(
            tabs: _tabs(s),
            index: _tab[_place]!,
            onChanged: (i) => setState(() => _tab[_place] = i),
          ),
        ),
      ),
    );

    final dock = ColoredBox(
      color: context.colors.surface,
      child: rail
          ? Padding(
              padding: EdgeInsets.only(
                left: media.padding.left,
                top: media.padding.top,
                bottom: media.padding.bottom,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 520),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Column(children: dockItems),
                      add,
                    ],
                  ),
                ),
              ),
            )
          : Padding(
              padding: EdgeInsets.only(
                left: Space.s + media.padding.left,
                right: Space.s + media.padding.right,
                bottom: media.padding.bottom,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Row(children: dockItems),
                  add,
                ],
              ),
            ),
    );

    final Widget body;
    if (rail) {
      body = Row(
        children: [
          SizedBox(width: AppFrame.railSpace + media.padding.left, child: dock),
          Expanded(child: page),
          if (_twoPane)
            Offstage(
              offstage: !beside,
              child: Container(
                width: AppFrame.formSpace + media.padding.right,
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(color: context.colors.border, width: 2),
                  ),
                ),
                child: SafeArea(
                  left: false,
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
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
        ],
      );
    } else {
      body = Column(
        children: [
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeBottom: true,
              child: page,
            ),
          ),
          SizedBox(
            height: AppFrame.dockSpace + media.padding.bottom,
            child: dock,
          ),
        ],
      );
    }
    return EntryPlace(
      open: _openEntry,
      onDeleted: (ids) {
        if (ids.contains(_form.entry?.row.id)) setState(_clearForm);
      },
      child: ReminderKeeper(
        child: Scaffold(
          // The keyboard only ever belongs to a form, which makes room for it
          // by itself.
          resizeToAvoidBottomInset: false,
          body: Listener(
            onPointerDown: (e) =>
                ref.read(parrotStageProvider).touched(e.position),
            child: Stack(
              children: [
                Positioned.fill(child: body),
                Positioned.fill(
                  child: ParrotLayer(
                    homes: [
                      if (_place == Place.home) HomeScene.branch,
                      if (_place == Place.history) EntryList.perch,
                      _place.name,
                    ],
                    page: EdgeInsets.only(
                      top: media.padding.top + 52,
                      left: rail ? AppFrame.railSpace + media.padding.left : 0,
                      right: beside
                          ? AppFrame.formSpace + media.padding.right
                          : 0,
                      bottom: rail
                          ? 0
                          : AppFrame.dockSpace + media.padding.bottom,
                    ),
                    drowsy: DayPart.at(DateTime.now().hour) == DayPart.night,
                    remark: () => _sayNext(s),
                  ),
                ),
              ],
            ),
          ),
        ),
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
    final c = context.colors;
    final color = selected ? c.text : c.textSoft;
    return Press(
      style: PressStyle.marks,
      selected: selected,
      onTap: onTap,
      child: SizedBox.expand(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: Effects.span(context, Motion.quick),
              curve: Motion.curve,
              width: 52,
              height: 30,
              decoration: BoxDecoration(
                color: selected
                    ? c.coralSoft
                    : c.coralSoft.withValues(alpha: 0),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(
                icon,
                size: 22,
                color: selected ? c.coralStrong : color,
              ),
            ),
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
    );
  }
}
