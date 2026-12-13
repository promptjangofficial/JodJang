import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/day.dart';
import '../../data/ledger.dart';
import '../../data/rhythm.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount_field.dart';
import '../../ui/chip.dart';
import '../../ui/names.dart';
import '../../ui/panel.dart';
import '../../ui/toast.dart';
import '../entry/entry_parts.dart';
import '../settings/settings.dart';
import '../wallets/wallet_editor.dart';
import 'repeats.dart';

/// Without a [repeat] it makes a new one.
void showRepeatEditor(BuildContext context, {Repeat? repeat}) =>
    showPanel<void>(context, (_) => RepeatEditor(repeat: repeat));

class RepeatEditor extends ConsumerStatefulWidget {
  const RepeatEditor({super.key, this.repeat});

  final Repeat? repeat;

  @override
  ConsumerState<RepeatEditor> createState() => _RepeatEditorState();
}

class _RepeatEditorState extends ConsumerState<RepeatEditor> {
  late final _old = widget.repeat?.row;
  late final _amount = TextEditingController(
    text: widget.repeat?.amount.digits,
  );
  late final _name = TextEditingController(text: _old?.note);
  late EntryKind _kind = _old?.kind ?? EntryKind.expense;
  late String? _wallet = _old?.walletId;
  late String? _toWallet = _old?.toWalletId;
  late String? _category = _old?.categoryId;
  late Rhythm _rhythm = _old?.rhythm ?? Rhythm.month;
  late Day _next = widget.repeat?.next ?? ref.read(todayProvider);
  late int? _remind = _old == null ? 0 : _old.remindDays;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    _name.dispose();
    super.dispose();
  }

  /// Runs [work] once, however often a button is tapped, then closes.
  Future<bool> _write(Future<void> Function(Ledger) work) async {
    if (_saving) return false;
    _saving = true;
    final s = Strings.of(context);
    try {
      await work(ref.read(ledgerProvider));
      return true;
    } on Object {
      _saving = false;
      showToast(s.saveFailed);
      return false;
    }
  }

  Future<void> _save(RepeatDraft draft) async {
    final done = await _write(
      (ledger) => _old == null
          ? ledger.addRepeat(draft)
          : ledger.changeRepeat(_old, draft),
    );
    if (!done || !mounted) return;
    // Asked while the panel is still there, so it is clear what it is for.
    if (draft.remindDays != null) await askForReminders(context, ref);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _remove(String id) async {
    final s = Strings.of(context);
    final ledger = ref.read(ledgerProvider);
    if (!await _write((ledger) => ledger.deleteRepeat(id))) return;
    if (mounted) Navigator.pop(context);
    showToast(
      s.recurringRemoved,
      action: s.undo,
      onAction: () => ledger.restoreRepeat(id),
    );
  }

  Future<void> _pickDay() async {
    final today = ref.read(todayProvider).date;
    final shown = _next.date;
    final last = DateTime(today.year + 5, 12, 31);
    final day = await showDatePicker(
      context: context,
      initialDate: shown,
      firstDate: shown.isBefore(today) ? shown : today,
      lastDate: shown.isAfter(last) ? shown : last,
    );
    if (day != null && mounted) setState(() => _next = Day.of(day));
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final transfer = _kind == EntryKind.transfer;
    final wallets = [
      for (final w in ref.watch(allWalletsProvider).value ?? const <Wallet>[])
        if (!w.row.hidden || w.id == _old?.walletId || w.id == _old?.toWalletId)
          w,
    ];
    final (:from, :to) = pickWallets(
      wallets,
      from: _wallet,
      to: _toWallet,
      otherwise: ref.read(settingsProvider).lastWallet,
    );
    final amount = Money.tryParse(_amount.text) ?? Money.zero;
    final ready =
        amount.satang > 0 && from != null && (!transfer || to != null);

    Widget label(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.m, Space.xs),
      child: Text(text, style: context.type.bodySmall),
    );
    Widget inset(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.m),
      child: child,
    );
    return Column(
      children: [
        PanelHeader(
          title: _old == null ? s.addRecurring : s.editRecurring,
          onClose: () => Navigator.pop(context),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: Space.s),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                inset(
                  KindSwitch(
                    kind: _kind,
                    onChanged: (kind) => setState(() {
                      if (kind == _kind) return;
                      _kind = kind;
                      _category = null;
                    }),
                  ),
                ),
                label(s.recurringAmount),
                inset(
                  AmountField(
                    controller: _amount,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                label(s.recurringName),
                inset(
                  TextField(
                    controller: _name,
                    maxLength: 200,
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: s.recurringNameHint,
                    ),
                  ),
                ),
                label(s.howOften),
                ChipLine(
                  children: [
                    for (final r in Rhythm.values)
                      ChoiceTile(
                        label: s.rhythm(r),
                        selected: r == _rhythm,
                        onTap: () => setState(() => _rhythm = r),
                      ),
                  ],
                ),
                label(s.nextTime),
                inset(
                  Align(
                    alignment: Alignment.centerLeft,
                    child: ChoiceTile(
                      icon: Icons.calendar_today_rounded,
                      label: s.dayName(_next, ref.watch(todayProvider)),
                      onTap: _pickDay,
                    ),
                  ),
                ),
                label(s.remindMe),
                ChipLine(
                  children: [
                    for (final days in const [0, 1, 3, 7, null])
                      ChoiceTile(
                        label: switch (days) {
                          null => s.remindNever,
                          0 => s.remindSameDay,
                          final days => s.remindBefore(days),
                        },
                        selected: days == _remind,
                        onTap: () => setState(() => _remind = days),
                      ),
                  ],
                ),
                if (!transfer) label(s.csvWallet),
                WalletPicker(
                  wallets: wallets,
                  transfer: transfer,
                  from: from,
                  to: to,
                  onFrom: (id) => setState(() {
                    if (transfer && id == to) _toWallet = from;
                    _wallet = id;
                  }),
                  onTo: (id) => setState(() {
                    if (id == from) _wallet = to;
                    _toWallet = id;
                  }),
                ),
                if (!transfer) ...[
                  label(s.csvCategory),
                  CategoryGrid(
                    categories: ref.watch(categoriesProvider(_kind)),
                    current: widget.repeat?.category,
                    chosen: _category,
                    onChosen: (id) =>
                        setState(() => _category = id == _category ? null : id),
                  ),
                ],
                if (_old case final old?) ...[
                  const SizedBox(height: Space.l),
                  inset(
                    Align(
                      alignment: Alignment.centerLeft,
                      child: ChoiceTile(
                        icon: Icons.delete_outline_rounded,
                        label: s.removeRecurring,
                        onTap: () => _remove(old.id),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        SaveBar(
          onSave: ready
              ? () => _save(
                  RepeatDraft(
                    kind: _kind,
                    amount: amount,
                    walletId: from,
                    toWalletId: to,
                    categoryId: _category,
                    note: _name.text,
                    rhythm: _rhythm,
                    next: _next,
                    remindDays: _remind,
                  ),
                )
              : null,
        ),
      ],
    );
  }
}
