import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/parrot.dart';
import '../../art/parrot_stage.dart';
import '../../art/pictures.dart';
import '../../data/database.dart';
import '../../data/day.dart';
import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/chip.dart';
import '../../ui/effects.dart';
import '../../ui/empty.dart';
import '../../ui/names.dart';
import '../../ui/panel.dart';
import '../../ui/press.dart';
import '../../ui/toast.dart';
import '../settings/settings.dart';
import '../wallets/wallet_editor.dart';
import 'amount_input.dart';
import 'keypad.dart';

/// Everything about one entry. Opens as a page on a phone and stays open
/// beside the page on a wide screen.
class EntryForm extends ConsumerStatefulWidget {
  const EntryForm({
    super.key,
    this.kind = EntryKind.expense,
    this.entry,
    this.onClose,
    this.onDone,
  });

  final EntryKind kind;

  /// The entry to change. Null makes a new one.
  final Entry? entry;

  /// Shows a close button.
  final VoidCallback? onClose;

  /// After saving or deleting.
  final VoidCallback? onDone;

  @override
  ConsumerState<EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends ConsumerState<EntryForm> {
  late EntryKind _kind;
  late AmountInput _amount;
  late final _note = TextEditingController(text: widget.entry?.row.note);

  /// Keeps the note field, and with it the keyboard, when the form changes
  /// its layout to make room for that keyboard.
  final _noteField = GlobalKey();
  String? _wallet;
  String? _toWallet;
  String? _category;

  /// Only when the user picked a day. Until then a new entry is made now and
  /// an existing one keeps its time.
  DateTime? _when;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    _kind = e?.row.kind ?? widget.kind;
    _amount = e == null ? const AmountInput() : AmountInput.of(e.amount);
    _wallet = e?.row.walletId;
    _toWallet = e?.row.toWalletId;
    _category = e?.row.categoryId;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  /// Wallets to choose from: those in use, and hidden ones this entry is
  /// already in.
  List<Wallet> get _wallets => [
    for (final w in ref.watch(allWalletsProvider).value ?? const <Wallet>[])
      if (!w.row.hidden ||
          w.id == widget.entry?.row.walletId ||
          w.id == widget.entry?.row.toWalletId)
        w,
  ];

  ({String? from, String? to}) _places(List<Wallet> wallets) {
    if (wallets.isEmpty) return (from: null, to: null);
    final ids = [for (final w in wallets) w.id];
    final last = ref.read(settingsProvider).lastWallet;
    final from = ids.contains(_wallet)
        ? _wallet!
        : ids.contains(last)
        ? last!
        : ids.first;
    final to = _toWallet != from && ids.contains(_toWallet)
        ? _toWallet
        : ids.where((id) => id != from).firstOrNull;
    return (from: from, to: to);
  }

  Future<void> _save(String from, String? to) async {
    if (_saving) return;
    setState(() => _saving = true);
    final s = Strings.of(context);
    final ledger = ref.read(ledgerProvider);
    final settings = ref.read(settingsProvider.notifier);
    final stage = ParrotStage.maybeOf(context);
    final draft = EntryDraft(
      kind: _kind,
      amount: _amount.value,
      walletId: from,
      toWalletId: _kind == EntryKind.transfer ? to : null,
      categoryId: _category,
      note: _note.text,
      happenedAt: _when ?? widget.entry?.row.happenedAt ?? DateTime.now(),
      day: _when == null && widget.entry != null ? _day : null,
    );
    try {
      if (widget.entry case final e?) {
        await ledger.changeEntry(e.row.id, draft);
        showToast(s.saved);
      } else {
        final id = await ledger.addEntry(draft);
        unawaited(settings.setLastWallet(from));
        // The money is written down already; the parrot only shows it.
        stage?.carry(
          from: _kind == EntryKind.income ? null : from,
          to: switch (_kind) {
            EntryKind.income => from,
            EntryKind.transfer => to,
            _ => null,
          },
          after: widget.onDone == null ? Duration.zero : Motion.move,
        );
        showToast(
          '${s.saved}  ฿${draft.amount.digits}',
          action: s.undo,
          onAction: () => ledger.deleteEntry(id),
        );
      }
    } on Object {
      showToast(s.saveFailed);
      if (mounted) setState(() => _saving = false);
      return;
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _amount = const AmountInput();
      _note.clear();
      _category = null;
      _when = null;
    });
    widget.onDone?.call();
  }

  Future<void> _delete(Entry e) async {
    if (_saving) return;
    setState(() => _saving = true);
    final s = Strings.of(context);
    final ledger = ref.read(ledgerProvider);
    try {
      await ledger.deleteEntry(e.row.id);
    } on Object {
      showToast(s.saveFailed);
      if (mounted) setState(() => _saving = false);
      return;
    }
    showToast(
      s.deleted,
      action: s.undo,
      onAction: () => ledger.restoreEntry(e.row.id),
    );
    if (mounted) widget.onDone?.call();
  }

  Future<void> _pickDay() async {
    final shown = _day.date;
    final first = DateTime(2000);
    final last = DateTime(DateTime.now().year + 1, 12, 31);
    final day = await showDatePicker(
      context: context,
      initialDate: shown,
      firstDate: shown.isBefore(first) ? shown : first,
      lastDate: shown.isAfter(last) ? shown : last,
    );
    if (day == null || !mounted || Day.of(day) == _day) return;
    // Read the clock again: midnight may have passed in the meantime.
    final at = widget.entry?.row.happenedAt ?? DateTime.now();
    setState(
      () => _when = DateTime(day.year, day.month, day.day, at.hour, at.minute),
    );
  }

  /// The day shown on the form.
  Day get _day => switch ((_when, widget.entry)) {
    (final picked?, _) => Day.of(picked),
    (null, final entry?) => Day(entry.row.day),
    (null, null) => ref.read(todayProvider),
  };

  /// Beside a page the parrot is already on that page.
  bool get _twoPane =>
      MediaQuery.sizeOf(context).width >= Breakpoints.twoPane &&
      widget.onDone == null;

  void _setKind(EntryKind kind) => setState(() {
    if (kind == _kind) return;
    _kind = kind;
    _category = null;
  });

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final wallets = _wallets;
    final (:from, :to) = _places(wallets);
    final transfer = _kind == EntryKind.transfer;
    final ready =
        !_saving &&
        _amount.value.satang > 0 &&
        from != null &&
        (!transfer || to != null);

    final header = PanelHeader(
      onClose: widget.onClose,
      title: widget.entry == null ? s.addEntry : s.editEntry,
      actions: [
        if (widget.entry case final e?)
          RoundButton(
            label: s.delete,
            onTap: () => _delete(e),
            icon: Icons.delete_outline_rounded,
          ),
      ],
    );
    final kinds = Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, Space.xs, Space.m, 0),
      child: _Kinds(kind: _kind, onChanged: _setKind),
    );
    final details = Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.s),
      child: Row(
        children: [
          ChoiceTile(
            icon: Icons.calendar_today_rounded,
            label: s.dayName(_day, ref.watch(todayProvider)),
            onTap: _pickDay,
          ),
          const SizedBox(width: Space.s),
          Expanded(
            child: TextField(
              key: _noteField,
              controller: _note,
              maxLength: 200,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                hintText: s.note,
                isDense: true,
                counterText: '',
              ),
            ),
          ),
        ],
      ),
    );
    final keypad = Keypad(
      keyHeight: (MediaQuery.sizeOf(context).height * 0.07).clamp(46, 62),
      onKey: (k) => setState(() => _amount = _amount.press(k)),
      onBack: () => setState(() => _amount = _amount.back),
      onClear: () => setState(() => _amount = const AmountInput()),
      onSave: ready ? () => _save(from, to) : null,
    );

    Widget walletLine(String? chosen, ValueChanged<String> onChosen) =>
        ChipLine(
          children: [
            for (final w in wallets)
              ChoiceTile(
                picture: walletPicture(w.row.type),
                label: s.wallet(w.row),
                selected: w.id == chosen,
                onTap: () => onChosen(w.id),
              ),
            ChoiceTile(
              icon: Icons.add_rounded,
              label: wallets.length < 3 ? s.addWallet : '',
              onTap: () => showWalletEditor(context),
            ),
          ],
        );

    final choices = transfer
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Label(s.fromWallet),
              walletLine(
                from,
                (id) => setState(() {
                  // Choosing the other side swaps the two.
                  if (id == to) _toWallet = from;
                  _wallet = id;
                }),
              ),
              _Label(s.toWallet),
              if (wallets.length < 2)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Space.m,
                    0,
                    Space.m,
                    Space.s,
                  ),
                  child: Text(
                    s.needTwoWallets,
                    style: context.type.bodyMedium!.copyWith(
                      color: context.colors.textSoft,
                    ),
                  ),
                ),
              walletLine(
                to,
                (id) => setState(() {
                  if (id == from) _wallet = to;
                  _toWallet = id;
                }),
              ),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              walletLine(from, (id) => setState(() => _wallet = id)),
              const SizedBox(height: Space.s),
              _Categories(
                categories: ref.watch(categoriesProvider(_kind)),
                current: widget.entry?.category,
                chosen: _category,
                onChosen: (id) =>
                    setState(() => _category = id == _category ? null : id),
              ),
            ],
          );

    return LayoutBuilder(
      builder: (context, box) {
        final end = MediaQuery.paddingOf(context).bottom + Space.s;
        // Whatever holds the form has already made room for the keyboard, so
        // only the window itself still knows that it is open.
        final typing = View.of(context).viewInsets.bottom > 0;
        // Too low for everything at once, such as a phone on its side: let
        // the whole form scroll.
        if (box.maxHeight < (typing ? 340 : 560)) {
          return SingleChildScrollView(
            padding: EdgeInsets.only(bottom: end),
            child: Column(
              children: [
                header,
                kinds,
                _Sum(
                  amount: _amount,
                  kind: _kind,
                  parrot: widget.onClose != null && !_twoPane,
                ),
                choices,
                details,
                if (!typing) keypad,
              ],
            ),
          );
        }
        return Column(
          children: [
            header,
            kinds,
            _Sum(
              amount: _amount,
              kind: _kind,
              parrot: widget.onClose != null && !_twoPane,
            ),
            Expanded(child: SingleChildScrollView(child: choices)),
            details,
            if (!typing) keypad,
            SizedBox(height: typing ? 0 : end),
          ],
        );
      },
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.m, Space.s),
    child: Text(text, style: context.type.bodySmall),
  );
}

/// Expense, income or transfer, in one groove with a sliding marker.
class _Kinds extends StatelessWidget {
  const _Kinds({required this.kind, required this.onChanged});

  final EntryKind kind;
  final ValueChanged<EntryKind> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = Strings.of(context);
    const all = [EntryKind.expense, EntryKind.income, EntryKind.transfer];
    return Container(
      height: 46,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(23),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: Effects.span(context, Motion.move),
            curve: Motion.curve,
            alignment: Alignment(-1 + all.indexOf(kind).toDouble(), 0),
            child: FractionallySizedBox(
              widthFactor: 1 / all.length,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: switch (kind) {
                    EntryKind.expense => Dye.coral,
                    EntryKind.income => Dye.sky,
                    _ => Dye.yellow,
                  },
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
          Row(
            children: [
              for (final k in all)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: k == kind,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onChanged(k),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            s.kind(k),
                            style: context.type.labelLarge!.copyWith(
                              color: k == kind ? Dye.navy : c.textSoft,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// What has been typed, and the result when it is a sum. The parrot repeats
/// every digit.
class _Sum extends StatefulWidget {
  const _Sum({required this.amount, required this.kind, required this.parrot});

  final AmountInput amount;
  final EntryKind kind;
  final bool parrot;

  @override
  State<_Sum> createState() => _SumState();
}

class _SumState extends State<_Sum> {
  bool _talks = false;
  Timer? _quiet;

  @override
  void didUpdateWidget(_Sum old) {
    super.didUpdateWidget(old);
    if (!widget.parrot || old.amount.text == widget.amount.text) return;
    _talks = true;
    _quiet?.cancel();
    _quiet = Timer(const Duration(milliseconds: 170), () {
      if (mounted) setState(() => _talks = false);
    });
  }

  @override
  void dispose() {
    _quiet?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final amount = widget.amount;
    final empty = amount.text.isEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.m),
      child: SizedBox(
        height: 92,
        child: Row(
          children: [
            if (widget.parrot) ...[
              PerchedParrot(
                size: 84,
                width: 88,
                pose: _talks ? ParrotPose.talking : ParrotPose.perched,
                look: empty ? Offset.zero : const Offset(0.9, 0.3),
              ),
              const SizedBox(width: Space.s),
            ],
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '฿',
                              style: TextStyle(color: c.kind(widget.kind)),
                            ),
                            TextSpan(
                              text: empty ? '0' : amount.shown,
                              style: TextStyle(
                                color: empty ? c.textSoft : c.text,
                              ),
                            ),
                          ],
                        ),
                        style: context.type.displayLarge,
                      ),
                    ),
                  ),
                  if (amount.isSum)
                    Text(
                      '= ${amount.value.digits}',
                      style: context.type.titleMedium!.copyWith(
                        color: c.textSoft,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Categories extends StatelessWidget {
  const _Categories({
    required this.categories,
    required this.current,
    required this.chosen,
    required this.onChosen,
  });

  final List<CategoryRow> categories;

  /// The category the entry already has, which may be hidden by now.
  final CategoryRow? current;
  final String? chosen;
  final ValueChanged<String> onChosen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.colors;
    final all = [
      ...categories,
      if (current case final current?
          when current.hidden && current.id == chosen)
        current,
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.m - 3),
      child: LayoutBuilder(
        builder: (context, box) {
          final columns = math.max(4, box.maxWidth ~/ 92);
          final width = box.maxWidth / columns;
          return Wrap(
            children: [
              for (final category in all)
                SizedBox(
                  width: width,
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: Press(
                      selected: category.id == chosen,
                      color: category.id == chosen ? c.coralSoft : c.surface,
                      border: category.id == chosen
                          ? c.coral
                          : c.coral.withValues(alpha: 0),
                      onTap: () => onChosen(category.id),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 6,
                          horizontal: 2,
                        ),
                        child: Column(
                          children: [
                            Art(category.icon, size: 38),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                s.category(category),
                                maxLines: 1,
                                style: context.type.labelMedium!.copyWith(
                                  color: category.id == chosen
                                      ? c.text
                                      : c.textSoft,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
