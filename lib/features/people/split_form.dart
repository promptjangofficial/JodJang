import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/parrot_stage.dart';
import '../../data/database.dart';
import '../../data/day.dart';
import '../../data/ledger.dart';
import '../../data/split.dart';
import '../../data/wallet_type.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/amount_field.dart';
import '../../ui/chip.dart';
import '../../ui/names.dart';
import '../../ui/panel.dart';
import '../../ui/save_bar.dart';
import '../../ui/toast.dart';
import '../attachments/attachments.dart';
import '../entry/entry_parts.dart';
import '../settings/settings.dart';
import '../slips/slip_reading.dart';
import '../slips/slip_twin.dart';
import 'person_editor.dart';

/// Shares a bill with people. What is filled in already comes from the entry
/// form; [personId] shares it with someone from the start.
Future<void> showSplit(
  BuildContext context, {
  Money? total,
  String? note,
  String? categoryId,
  String? walletId,
  DateTime? at,
  List<NewAttachment> attachments = const [],
  SlipRow? slip,
  String? personId,
  VoidCallback? onSaved,
}) => showPanel<void>(
  context,
  (_) => SplitForm(
    total: total,
    note: note,
    categoryId: categoryId,
    walletId: walletId,
    at: at,
    attachments: attachments,
    slip: slip,
    personId: personId,
    onSaved: onSaved,
  ),
);

class SplitForm extends ConsumerStatefulWidget {
  const SplitForm({
    super.key,
    this.total,
    this.note,
    this.categoryId,
    this.walletId,
    this.at,
    this.attachments = const [],
    this.slip,
    this.personId,
    this.onSaved,
  });

  final Money? total;
  final String? note;
  final String? categoryId;
  final String? walletId;
  final DateTime? at;

  /// Pictures from the entry form. They can be looked at here.
  final List<NewAttachment> attachments;

  /// The slip the bill is from.
  final SlipRow? slip;
  final String? personId;
  final VoidCallback? onSaved;

  @override
  ConsumerState<SplitForm> createState() => _SplitFormState();
}

class _SplitFormState extends ConsumerState<SplitForm> {
  late final _total = TextEditingController(
    text: switch (widget.total) {
      final t? when t.satang > 0 => t.digits.replaceAll(',', ''),
      _ => '',
    },
  );
  late final _note = TextEditingController(text: widget.note);

  /// Null is the user, everywhere in here.
  String? _paidBy;
  late final List<String?> _sharers = [null, ?widget.personId];
  bool _equally = true;

  /// What each sharer pays when it is not shared equally.
  final _amounts = <String?, TextEditingController>{};
  late String? _wallet = widget.walletId;
  late String? _category = widget.categoryId;
  late DateTime? _when = widget.at;
  bool _saving = false;

  @override
  void dispose() {
    _total.dispose();
    _note.dispose();
    for (final c in _amounts.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// [m] as it would be typed.
  static String _typed(Money m) =>
      m.satang > 0 ? m.digits.replaceAll(',', '') : '';

  TextEditingController _amountOf(String? who) =>
      _amounts[who] ??= TextEditingController();

  SharedBill get _split => SharedBill(
    total: Money.tryParse(_total.text) ?? Money.zero,
    paidBy: _paidBy,
    sharers: _sharers,
    amounts: _equally
        ? null
        : {
            for (final who in _sharers)
              who: Money.tryParse(_amounts[who]?.text ?? '') ?? Money.zero,
          },
  );

  void _pay(String? who) => setState(() {
    // Whoever paid until now paid the rest, which no field held.
    if (!_equally) {
      for (final MapEntry(key: who, value: m) in _split.shares.entries) {
        _amountOf(who).text = _typed(m);
      }
    }
    _paidBy = who;
    // Whoever paid mostly shares it, and when someone else paid only the
    // user's share is written down.
    if (!_sharers.contains(who)) _sharers.add(who);
    if (who != null && !_sharers.contains(null)) _sharers.insert(0, null);
  });

  void _share(String? who) => setState(() {
    if (!_sharers.remove(who)) _sharers.add(who);
  });

  Future<void> _addPerson() async {
    final id = await showPersonEditor(context, open: false);
    if (id != null && mounted) setState(() => _sharers.add(id));
  }

  Future<void> _pickDay() async {
    final shown = _day.date;
    final today = ref.read(todayProvider).date;
    final day = await showDatePicker(
      context: context,
      initialDate: shown,
      firstDate: DateTime(today.year - 30),
      lastDate: DateTime(today.year + 1, 12, 31),
    );
    if (day == null || !mounted || Day.of(day) == _day) return;
    // The time stays, such as that of a slip.
    final at = _when ?? DateTime.now();
    setState(
      () => _when = DateTime(day.year, day.month, day.day, at.hour, at.minute),
    );
  }

  Day get _day => switch (_when) {
    final at? => Day.of(at),
    null => ref.read(todayProvider),
  };

  /// Where the user's share comes and goes when someone else paid. The
  /// wallet does not change, but a card would list it among what was spent
  /// with it.
  String? _quietWallet(List<Wallet> wallets) {
    final last = ref.read(settingsProvider).lastWallet;
    final plain = [
      for (final w in wallets)
        if (w.row.type != WalletType.credit) w.id,
    ];
    if (plain.contains(last)) return last;
    return plain.firstOrNull ?? wallets.firstOrNull?.id;
  }

  Future<void> _save(SharedBill split, String walletId) async {
    if (_saving) return;
    setState(() => _saving = true);
    if (widget.slip case final slip?) {
      bool sure;
      try {
        sure = await confirmSlip(context, ref, slip, widget.attachments);
      } on Object {
        // It is only a warning.
        sure = true;
      }
      if (!mounted) return;
      if (!sure) return setState(() => _saving = false);
    }
    final s = Strings.of(context);
    final ledger = ref.read(ledgerProvider);
    final settings = ref.read(settingsProvider.notifier);
    final stage = ParrotStage.maybeOf(context);
    final names = _names;
    final what = _note.text.trim();
    final slip = widget.slip?.id;
    final reading = readingOf(ref, widget.slip, widget.attachments);
    String name(String id) => names[id] ?? '';
    final drafts = split.drafts(
      walletId: walletId,
      at: _when ?? DateTime.now(),
      note: what,
      categoryId: _category,
      shareNote: (id) => what.isEmpty
          ? s.splitShareOfBill(name(id))
          : s.splitShareNote(name(id), what),
      paidNote: (id) => what.isEmpty
          ? s.splitPaidBill(name(id))
          : s.splitPaid(name(id), what),
    );
    final List<String> ids;
    try {
      ids = await ledger.addEntries(
        drafts,
        attachments: widget.attachments,
        slipId: slip,
        slipReference: reading?.reference,
      );
    } on Object {
      if (mounted) setState(() => _saving = false);
      showToast(s.saveFailed);
      return;
    }
    VoidCallback? forget;
    if (split.paidBy == null) {
      unawaited(settings.setLastWallet(walletId));
      forget = settings.rememberSlipWallet(reading?.source, walletId);
    }
    if (!mounted) return;
    Navigator.pop(context);
    widget.onSaved?.call();
    if (split.paidBy == null) stage?.carry(from: walletId);
    showToast(
      '${s.saved}  ${baht(context, split.total)}',
      action: s.undo,
      onAction: () {
        forget?.call();
        (slip == null
                ? ledger.deleteEntries(ids)
                : ledger.unfileSlip(slip, ids))
            .ignore();
      },
    );
  }

  Map<String, String> get _names => {
    for (final p in ref.read(peopleProvider).value ?? const <Person>[])
      p.id: p.row.name,
  };

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final small = context.type.bodySmall;
    final people = ref.watch(peopleProvider).value ?? const <Person>[];
    final names = {for (final p in people) p.id: p.row.name};
    String nameOf(String? who) => who == null ? s.splitMe : names[who] ?? '';
    // Someone deleted meanwhile drops out.
    ref.listen(peopleProvider, (before, now) {
      final was = {for (final p in before?.value ?? const <Person>[]) p.id};
      final still = {for (final p in now.value ?? const <Person>[]) p.id};
      bool gone(String? who) =>
          who != null && was.contains(who) && !still.contains(who);
      if (!_sharers.any(gone) && !gone(_paidBy)) return;
      setState(() {
        _sharers.removeWhere(gone);
        if (gone(_paidBy)) _paidBy = null;
      });
    });

    final split = _split;
    final shares = split.shares;
    final shown = ref.watch(walletsProvider);
    final wallets = [
      for (final w in ref.watch(allWalletsProvider).value ?? const <Wallet>[])
        if (!w.row.hidden || w.id == _wallet) w,
    ];
    final (:from, to: _) = pickWallets(
      wallets,
      from: _wallet,
      to: null,
      otherwise: ref.read(settingsProvider).lastWallet,
    );
    final wallet = _paidBy == null ? from : _quietWallet(shown);

    Widget inset(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.m),
      child: child,
    );
    Widget label(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.m, Space.xs),
      child: Text(text, style: small),
    );

    final mine = split.mine;
    final others = split.total - mine;
    final problem = split.total.isZero
        ? null
        : split.left.satang > 0
        ? s.splitLeft(baht(context, split.left))
        : split.left.isNegative || shares.values.any((m) => m.isNegative)
        ? s.splitOver
        : _paidBy == null && others.isZero
        ? s.splitNoOne
        : _paidBy != null && mine.isZero
        ? s.splitNotYou(nameOf(_paidBy))
        : null;
    final outcome = split.ready
        ? _paidBy == null
              ? s.splitYouPaid(baht(context, mine), baht(context, others))
              : s.splitTheyPaid(baht(context, mine), nameOf(_paidBy))
        : null;

    return Column(
      children: [
        PanelHeader(title: s.splitBill, onClose: () => Navigator.pop(context)),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: Space.s),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                label(s.splitTotal),
                inset(
                  AmountField(
                    controller: _total,
                    autofocus: (widget.total?.satang ?? 0) <= 0,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                label(s.note),
                inset(
                  TextField(
                    controller: _note,
                    maxLength: 200,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(counterText: ''),
                  ),
                ),
                label(s.splitPaidBy),
                ChipLine(
                  children: [
                    for (final who in [null, ...names.keys])
                      ChoiceTile(
                        picture: who == null ? null : 'person',
                        label: nameOf(who),
                        selected: who == _paidBy,
                        onTap: () => _pay(who),
                      ),
                  ],
                ),
                label(s.splitSharedBy),
                ChipLine(
                  children: [
                    for (final who in [null, ...names.keys])
                      ChoiceTile(
                        icon: _sharers.contains(who)
                            ? Icons.check_rounded
                            : null,
                        label: nameOf(who),
                        selected: _sharers.contains(who),
                        onTap: () => _share(who),
                      ),
                    ChoiceTile(
                      icon: Icons.add_rounded,
                      label: s.addPerson,
                      onTap: _addPerson,
                    ),
                  ],
                ),
                const SizedBox(height: Space.s),
                ChipLine(
                  children: [
                    ChoiceTile(
                      label: s.splitEqually,
                      selected: _equally,
                      onTap: () => setState(() => _equally = true),
                    ),
                    ChoiceTile(
                      label: s.splitByAmount,
                      selected: !_equally,
                      onTap: () => setState(() {
                        // What it was equally is the start.
                        for (final MapEntry(key: who, value: m)
                            in shares.entries) {
                          _amountOf(who).text = _typed(m);
                        }
                        _equally = false;
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: Space.xs),
                for (final who in _sharers)
                  inset(
                    _ShareRow(
                      name: nameOf(who),
                      share: shares[who] ?? Money.zero,
                      rest: !_equally && split.payerShares && who == _paidBy,
                      field: _equally || (split.payerShares && who == _paidBy)
                          ? null
                          : _amountOf(who),
                      onChanged: () => setState(() {}),
                    ),
                  ),
                if (problem ?? outcome case final text?) ...[
                  const SizedBox(height: Space.s),
                  inset(
                    Text(
                      text,
                      style: problem == null
                          ? small
                          : context.type.bodyMedium!.copyWith(
                              color: context.colors.coralStrong,
                            ),
                    ),
                  ),
                ],
                if (_paidBy == null) ...[
                  label(s.payFrom),
                  WalletPicker(
                    wallets: wallets,
                    transfer: false,
                    from: wallet,
                    to: null,
                    onFrom: (id) => setState(() => _wallet = id),
                    onTo: (_) {},
                  ),
                ],
                label(s.csvCategory),
                CategoryGrid(
                  categories: ref.watch(categoriesProvider(EntryKind.expense)),
                  current: null,
                  chosen: _category,
                  onChosen: (id) =>
                      setState(() => _category = id == _category ? null : id),
                ),
                label(s.csvDate),
                inset(
                  Align(
                    alignment: Alignment.centerLeft,
                    child: ChoiceTile(
                      icon: Icons.calendar_today_rounded,
                      label: s.dayName(_day, ref.watch(todayProvider)),
                      onTap: _pickDay,
                    ),
                  ),
                ),
                const SizedBox(height: Space.m),
                AttachmentStrip(
                  files: [for (final a in widget.attachments) a.file],
                ),
              ],
            ),
          ),
        ),
        SaveBar(
          onSave: split.ready && wallet != null && !_saving
              ? () => _save(split, wallet)
              : null,
        ),
      ],
    );
  }
}

/// One sharer and what they pay: worked out, or typed in.
class _ShareRow extends StatelessWidget {
  const _ShareRow({
    required this.name,
    required this.share,
    required this.rest,
    required this.field,
    required this.onChanged,
  });

  final String name;
  final Money share;

  /// Pays what the others leave.
  final bool rest;
  final TextEditingController? field;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final field = this.field;
    return LayoutBuilder(
      builder: (context, box) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.titleMedium,
              ),
            ),
            const SizedBox(width: Space.s),
            if (field != null)
              SizedBox(
                width: 150,
                child: AmountField(
                  controller: field,
                  onChanged: (_) => onChanged(),
                ),
              )
            else
              // Never more than half the line, so the name stays readable.
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: box.maxWidth / 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Amount(share, style: context.type.titleMedium),
                    ),
                    if (rest) Text(s.splitRest, style: context.type.bodySmall),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
