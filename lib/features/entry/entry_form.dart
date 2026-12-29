import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/parrot.dart';
import '../../art/parrot_stage.dart';
import '../../data/card_bill.dart';
import '../../data/database.dart';
import '../../data/day.dart';
import '../../data/goal.dart';
import '../../data/ledger.dart';
import '../../data/tax.dart';
import '../../data/wallet_type.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/chip.dart';
import '../../ui/empty.dart';
import '../../ui/names.dart';
import '../../ui/panel.dart';
import '../../ui/toast.dart';
import '../attachments/attachment_files.dart';
import '../attachments/attachments.dart';
import '../list/list.dart';
import '../people/split_form.dart';
import '../repeats/confirm.dart';
import '../settings/settings.dart';
import '../slips/slip_note.dart';
import '../slips/slip_reading.dart';
import '../slips/slip_twin.dart';
import '../tax/tax_tag.dart';
import 'amount_input.dart';
import 'entry_parts.dart';
import 'keypad.dart';

/// Everything about one entry. Opens as a page on a phone and stays open
/// beside the page on a wide screen.
class EntryForm extends ConsumerStatefulWidget {
  const EntryForm({
    super.key,
    this.kind = EntryKind.expense,
    this.entry,
    this.repeat,
    this.items,
    this.bill,
    this.goal,
    this.slip,
    this.wallet,
    this.title,
    this.actions = const [],
    this.onClose,
    this.onDone,
  });

  final EntryKind kind;

  /// The entry to change. Null makes a new one.
  final Entry? entry;

  /// What came back, to be confirmed with this form.
  final Repeat? repeat;

  /// What was ticked on the list, to be written down as one expense.
  final List<ItemRow>? items;

  /// The card bill to pay, as a transfer to the card.
  final CardBill? bill;

  /// The goal this is for: as a transfer it puts money into the goal's wallet,
  /// as an expense it buys what was wished for.
  final Goal? goal;

  /// The slip to write down. Its picture goes with the entry.
  final SlipRow? slip;

  /// The wallet a new entry starts with, instead of the one used last.
  final String? wallet;

  /// Instead of the usual one.
  final String? title;

  /// More buttons at the top.
  final List<Widget> actions;

  /// Shows a close button.
  final VoidCallback? onClose;

  /// After saving or deleting.
  final VoidCallback? onDone;

  /// Turns the form for a new entry that is in front into one for [kind], and
  /// keeps what was typed. False when there is none.
  static bool turn(WidgetRef ref, EntryKind kind) {
    final form = ref
        .read(_newForms)
        .where((f) => ModalRoute.of(f.context)?.isCurrent ?? false)
        .lastOrNull;
    form?._setKind(kind);
    return form != null;
  }

  @override
  ConsumerState<EntryForm> createState() => _EntryFormState();
}

/// The open forms for a new entry.
final _newForms = Provider<List<_EntryFormState>>((_) => []);

class _EntryFormState extends ConsumerState<EntryForm> {
  late EntryKind _kind;
  late AmountInput _amount;
  late final _note = TextEditingController(
    text: widget.entry?.row.note ?? widget.repeat?.row.note,
  );

  /// Keeps the note field, and with it the keyboard, when the form changes
  /// its layout to make room for that keyboard.
  final _noteField = GlobalKey();
  String? _wallet;
  String? _toWallet;
  String? _category;

  /// Whether the user chose it, or chose none. Until then it is the one that
  /// the same note had before.
  bool _pickedCategory = false;
  String _lastNote = '';
  TaxTag _tax = _noTax;

  static const TaxTag _noTax = (kind: null, withheld: null);

  /// Only when the user picked a day or a time, or a slip said so. Until then
  /// a new entry is made now and an existing one keeps its time.
  DateTime? _when;
  bool _saving = false;

  /// Whether the user did it, so that what is read from the slip leaves it
  /// alone.
  bool _typed = false;
  bool _pickedDay = false;
  bool _pickedTime = false;

  /// The wallet that slips like this one are paid from. Only offered: what the
  /// user picks is in [_wallet].
  String? _paidFrom;

  /// Whether it is the first slip of its kind, so that the wallet has to be
  /// picked.
  bool _firstOfKind = false;

  /// What the slip would write down twice. It stays once this is being saved,
  /// or it would be the entry that is made here.
  SlipTwin? _twin;
  bool _splitting = false;

  /// The pictures of a new entry. One that is saved already has its own, and
  /// those change at once.
  late List<NewAttachment> _attached = [
    if (widget.slip case final slip?) (file: slip.file, hash: slip.hash),
  ];
  bool _attaching = false;

  static const _noteLength = 200;

  late final List<_EntryFormState> _open;

  @override
  void initState() {
    super.initState();
    _open = ref.read(_newForms);
    if (widget.entry == null &&
        widget.repeat == null &&
        widget.items == null &&
        widget.bill == null &&
        widget.goal == null &&
        widget.slip == null) {
      _open.add(this);
    }
    final e = widget.entry;
    _kind = e?.row.kind ?? widget.kind;
    _amount = e == null ? const AmountInput() : AmountInput.of(e.amount);
    _wallet = e?.row.walletId ?? widget.wallet;
    _toWallet = e?.row.toWalletId;
    _category = e?.row.categoryId;
    if (e != null) {
      final taken = e.row.withheld;
      _tax = (kind: e.row.tax, withheld: taken == null ? null : Money(taken));
    }
    if (widget.items case final items?) {
      final total = priceOf(items);
      if (!total.isZero) _amount = AmountInput.of(total);
      final names = items.map((i) => i.name).join(', ');
      _note.text = names.characters.take(_noteLength).toString();
      // What is bought from a list mostly is. One tap changes it.
      _category = ref
          .read(categoriesProvider(EntryKind.expense))
          .where((c) => c.seedKey == 'groceries')
          .firstOrNull
          ?.id;
    }
    if (widget.bill case final bill?) {
      _kind = EntryKind.transfer;
      if (!bill.left.isZero) _amount = AmountInput.of(bill.left);
      _toWallet = bill.walletId;
      _wallet = _payFrom(bill.walletId);
    }
    if (widget.goal case final goal?) {
      if (_buys) {
        _amount = AmountInput.of(goal.target);
        _note.text = goal.row.name;
        _wallet = goal.wallet?.id;
      } else {
        _toWallet = goal.wallet?.id;
        _wallet = _payFrom(_toWallet);
      }
    }
    if (_suggests) {
      _note.addListener(_noteChanged);
      if (_note.text.isNotEmpty) _noteChanged();
    }
    if (widget.slip case final slip?) {
      ref.listenManual(
        slipReadingProvider(slip),
        (_, reading) => _fill(reading.value),
        fireImmediately: true,
      );
    }
    if (widget.repeat case final r?) {
      _kind = r.row.kind;
      _amount = AmountInput.of(r.amount);
      _wallet = r.row.walletId;
      _toWallet = r.row.toWalletId;
      _category = r.row.categoryId;
      if (r.next.number < ref.read(todayProvider).number) {
        _when = r.draft(DateTime.now()).happenedAt;
      }
    }
  }

  /// Writes down what the slip says.
  void _fill(SlipReading? reading) {
    if (reading == null || _saving) return;
    // The picture was taken off meanwhile.
    if (!_attached.any((a) => a.file == widget.slip?.file)) return;
    final text = reading.text;
    final amount = _typed ? null : text.amount;
    final at = text.at;
    setState(() {
      if (reading.source case final source?) {
        final wallets = ref.read(walletsProvider);
        final last = ref.read(settingsProvider).slipWallet(source);
        _paidFrom = wallets.any((w) => w.id == last) ? last : null;
        _firstOfKind = reading.done && _paidFrom == null && wallets.length > 1;
      }
      if (amount != null) {
        _amount = AmountInput.of(amount).plusFee(text.fee);
      }
      if (at != null && !(_pickedDay && _pickedTime)) {
        _when = _join(
          _pickedDay ? _day : Day.of(at),
          TimeOfDay.fromDateTime(_pickedTime ? _when! : at),
        );
      }
    });
  }

  SlipReading? get _reading => readingOf(ref, widget.slip, _attached);

  void _type(AmountInput amount) => setState(() {
    _typed = true;
    _amount = amount;
  });

  /// Whether the note says which category it is. Only for what has none yet.
  bool get _suggests =>
      widget.entry == null &&
      widget.repeat == null &&
      widget.items == null &&
      widget.bill == null;

  void _noteChanged() {
    // Also called when only the cursor moved.
    final note = _note.text.trim();
    if (note == _lastNote) return;
    _lastNote = note;
    _suggest().ignore();
  }

  Future<void> _suggest() async {
    final note = _lastNote;
    final kind = _kind;
    if (_pickedCategory || kind == EntryKind.transfer) return;
    final id = await ref.read(ledgerProvider).categoryForNote(note, kind);
    if (!mounted || _saving || _pickedCategory) return;
    if (note != _lastNote || kind != _kind || id == _category) return;
    setState(() => _category = id);
  }

  /// The wallet used last, or another one with money of its own, to move some
  /// to the wallet [to].
  String? _payFrom(String? to) {
    final last = ref.read(settingsProvider).lastWallet;
    final from = [
      for (final w in ref.read(walletsProvider))
        if (w.row.type != WalletType.credit && w.id != to) w.id,
    ];
    return from.contains(last) ? last : from.firstOrNull;
  }

  /// Whether saving finishes a wish.
  bool get _buys => widget.goal != null && widget.kind == EntryKind.expense;

  @override
  void dispose() {
    _open.remove(this);
    _note.dispose();
    super.dispose();
  }

  /// Wallets to choose from: those in use, and hidden ones this entry is
  /// already in.
  List<Wallet> get _wallets => [
    for (final w in ref.watch(allWalletsProvider).value ?? const <Wallet>[])
      if (!w.row.hidden ||
          w.id == widget.entry?.row.walletId ||
          w.id == widget.entry?.row.toWalletId ||
          w.id == widget.repeat?.row.walletId ||
          w.id == widget.repeat?.row.toWalletId ||
          w.id == widget.bill?.walletId ||
          w.id == widget.goal?.wallet?.id)
        w,
  ];

  Future<void> _save(String from, String? to) async {
    if (_saving) return;
    setState(() => _saving = true);
    if (widget.slip case final slip?) {
      bool sure;
      try {
        sure = await confirmSlip(context, ref, slip, _attached);
      } on Object {
        // It is only a warning.
        sure = true;
      }
      if (!mounted) return;
      if (!sure) return setState(() => _saving = false);
    }
    final s = Strings.of(context);
    final ledger = ref.read(ledgerProvider);
    final reading = _reading;
    final settings = ref.read(settingsProvider.notifier);
    final stage = ParrotStage.maybeOf(context);
    final amount = baht(context, _amount.value);
    final draft = EntryDraft(
      kind: _kind,
      amount: _amount.value,
      walletId: from,
      toWalletId: _kind == EntryKind.transfer ? to : null,
      categoryId: _category,
      note: _note.text,
      tax: _tax.kind,
      // Nothing would show it after a change to a category that is not for tax.
      withheld:
          _category == widget.entry?.row.categoryId ||
              taxKindFor(_kind, _tax.kind, _categoryRow) != null
          ? _tax.withheld
          : null,
      attachments: _attached,
      slipId: widget.slip?.id,
      slipReference: reading?.reference,
      happenedAt: _when ?? widget.entry?.row.happenedAt ?? DateTime.now(),
      day: _when == null && widget.entry != null ? _day : null,
    );
    if (widget.repeat case final r?) {
      final done = await confirmRepeat(
        context,
        ref,
        r,
        draft,
        after: Motion.move,
      );
      if (!mounted) return;
      if (!done) return setState(() => _saving = false);
      return widget.onDone?.call();
    }
    try {
      if (widget.entry case final e?) {
        await ledger.changeEntry(e.row.id, draft);
        showToast(s.saved);
      } else {
        final bought = [
          for (final i in widget.items ?? const <ItemRow>[]) i.id,
        ];
        final wish = _buys ? widget.goal : null;
        final slip = widget.slip;
        final id = wish != null
            ? await ledger.buyGoal(wish.id, draft)
            : bought.isEmpty
            ? await ledger.addEntry(draft)
            : await ledger.buyItems(bought, draft);
        unawaited(settings.setLastWallet(from));
        // With an income it is where the money went, and the slip says where
        // it came from.
        final forget = _kind == EntryKind.income
            ? null
            : settings.rememberSlipWallet(reading?.source, from);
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
          '${s.saved}  $amount',
          action: s.undo,
          onAction: () {
            forget?.call();
            (slip != null
                    ? ledger.unfileSlip(slip.id, [id])
                    : wish != null
                    ? ledger.unbuyGoal(wish.id, id)
                    : bought.isEmpty
                    ? ledger.deleteEntry(id)
                    : ledger.unbuyItems(bought, id))
                .ignore();
          },
        );
      }
    } on Object {
      showToast(s.saveFailed);
      if (mounted) setState(() => _saving = false);
      return;
    }
    if (!mounted) return;
    // The next slip has a form of its own.
    if (widget.slip != null) return widget.onDone?.call();
    setState(() {
      _saving = false;
      _amount = const AmountInput();
      _note.clear();
      _category = null;
      _pickedCategory = false;
      _tax = _noTax;
      _when = null;
      _attached = const [];
    });
    widget.onDone?.call();
  }

  Future<void> _skip(Repeat r) async {
    if (_saving) return;
    setState(() => _saving = true);
    final done = await skipRepeat(context, ref, r);
    if (!mounted) return;
    if (!done) return setState(() => _saving = false);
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
    if (day == null || !mounted) return;
    _pickedDay = true;
    if (Day.of(day) == _day) return;
    // Read the clock again: midnight may have passed in the meantime.
    final at = _when ?? widget.entry?.row.happenedAt ?? DateTime.now();
    setState(() => _when = _join(Day.of(day), TimeOfDay.fromDateTime(at)));
  }

  Future<void> _pickTime() async {
    final shown = _at ?? DateTime.now();
    final time = await pickTime(context, shown);
    if (time == null || !mounted) return;
    _pickedTime = true;
    // A slip may have filled it in meanwhile, or midnight passed.
    final at = _at;
    if (at != null && time == TimeOfDay.fromDateTime(at)) return;
    final day = widget.entry == null && at == null ? Day.of(shown) : _day;
    setState(() => _when = _join(day, time));
  }

  static DateTime _join(Day day, TimeOfDay time) {
    final date = day.date;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  /// The time shown on the form. Null for now, or when it is not known.
  DateTime? get _at => _when ?? widget.entry?.at;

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

  /// Only a new expense of its own can be shared.
  bool get _splits =>
      _kind == EntryKind.expense &&
      widget.entry == null &&
      widget.repeat == null &&
      widget.items == null &&
      widget.bill == null &&
      widget.goal == null;

  /// Takes what was typed to a bill shared with people. Once that is saved,
  /// this form is done too.
  void _split(String? wallet) {
    // The pictures would go to the next entry.
    if (_attaching || _saving) return;
    _splitting = true;
    showSplit(
      context,
      total: _amount.value,
      note: _note.text.trim(),
      categoryId: _category,
      walletId: wallet,
      at: _when,
      attachments: _attached,
      slip: widget.slip,
      onSaved: () {
        if (!mounted) return;
        if (widget.slip != null) {
          _saving = true;
          return widget.onDone?.call();
        }
        setState(() {
          _amount = const AmountInput();
          _note.clear();
          _category = null;
          _pickedCategory = false;
          _tax = _noTax;
          _when = null;
          _attached = const [];
        });
        widget.onDone?.call();
      },
    ).whenComplete(() => _splitting = false).ignore();
  }

  void _setKind(EntryKind kind) {
    if (kind == _kind) return;
    setState(() {
      _kind = kind;
      _category = null;
      _pickedCategory = false;
      _tax = _noTax;
    });
    if (_suggests) _suggest().ignore();
  }

  CategoryRow? get _categoryRow => _kind == EntryKind.transfer
      ? null
      : ref
            .read(allCategoriesProvider)
            .value
            ?.where((c) => c.id == _category)
            .firstOrNull;

  Future<void> _attach() async {
    final s = Strings.of(context);
    // Or the keyboard comes back and hides what was added.
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _attaching = true);
    if (widget.entry case final e?) {
      await attachTo(e.row.id, ref, s);
    } else {
      final added = await pickAttachments(ref.read(attachmentFilesProvider), s);
      if (mounted) setState(() => _attached = [..._attached, ...added]);
    }
    if (mounted) setState(() => _attaching = false);
  }

  void _detach(String file) {
    final s = Strings.of(context);
    final i = _attached.indexWhere((a) => a.file == file);
    if (i < 0) return;
    final gone = _attached[i];
    final left = [..._attached]..removeAt(i);
    setState(() => _attached = left);
    showToast(
      s.pictureRemoved,
      action: s.undo,
      onAction: () {
        // Not into the next entry, if this one was saved meanwhile.
        if (mounted && identical(_attached, left)) {
          setState(() => _attached = [...left]..insert(i, gone));
        }
      },
    );
  }

  Future<void> _tagTax() async {
    final kind = _kind;
    final tag = await showTaxTag(
      context,
      kind: kind,
      year: _day.date.year,
      category: _categoryRow,
      tag: _tax,
    );
    // The home screen widget can turn the form to another kind meanwhile.
    if (tag != null && mounted && kind == _kind) setState(() => _tax = tag);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    ref.listen(allCategoriesProvider, (_, now) {
      // The chosen one may have been deleted while this form stayed open.
      if (now.value?.every((c) => c.id != _category) ?? false) {
        setState(() => _category = null);
      }
    });
    if (widget.slip case final slip?) {
      final twin = ref.watch(slipTwinProvider(slip));
      if (!_saving && !_splitting) {
        _twin = _attached.any((a) => a.file == slip.file) ? twin : null;
      }
    }
    final wallets = _wallets;
    final (:from, :to) = pickWallets(
      wallets,
      from:
          _wallet ??
          // With an income the slip is that of whoever sent it. And where a
          // transfer goes may be picked already.
          (_kind == EntryKind.income || _paidFrom == _toWallet
              ? null
              : _paidFrom),
      to: _toWallet,
      otherwise: ref.read(settingsProvider).lastWallet,
    );
    final transfer = _kind == EntryKind.transfer;
    final ready =
        !_saving &&
        !_attaching &&
        _amount.value.satang > 0 &&
        from != null &&
        (!transfer || to != null);

    final billed = widget.bill == null
        ? null
        : wallets.where((w) => w.id == widget.bill!.walletId).firstOrNull;
    final header = PanelHeader(
      onClose: widget.onClose,
      title: widget.title != null
          ? widget.title!
          : widget.repeat != null
          ? s.confirm
          : billed != null
          ? s.cardBillOf(s.wallet(billed.row))
          : widget.goal != null
          ? (_buys ? s.wishBuy : s.goalPutIn)
          : widget.entry == null
          ? s.addEntry
          : s.editEntry,
      actions: [
        if (widget.repeat case final r?)
          RoundButton(
            label: s.skipOnce,
            onTap: () => _skip(r),
            icon: Icons.skip_next_rounded,
          ),
        if (_splits)
          // There is no room for the word beside other buttons.
          widget.actions.isNotEmpty
              ? RoundButton(
                  label: s.splitShort,
                  onTap: () => _split(from),
                  icon: Icons.call_split_rounded,
                )
              : ChoiceTile(
                  picture: 'split',
                  label: s.splitShort,
                  onTap: () => _split(from),
                ),
        for (final action in widget.actions) ...[
          const SizedBox(width: Space.s),
          action,
        ],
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
      child: KindSwitch(kind: _kind, onChanged: _setKind),
    );
    final day = s.dayName(_day, ref.watch(todayProvider));
    final note = TextField(
      key: _noteField,
      controller: _note,
      maxLength: _noteLength,
      textInputAction: TextInputAction.done,
      decoration: InputDecoration(
        hintText: s.note,
        isDense: true,
        counterText: '',
        suffixIcon: AttachButton(onTap: _attaching ? null : _attach),
        suffixIconConstraints: const BoxConstraints(),
      ),
    );
    Widget dayTile(String day) => ChoiceTile(
      // Beside a time it is clear what it is, and room is short.
      icon: _at == null ? Icons.calendar_today_rounded : null,
      label: day,
      onTap: _pickDay,
    );
    final whenAndTax = [
      const SizedBox(width: Space.s),
      TimeButton(at: _at, onTap: _pickTime),
      const SizedBox(width: Space.s),
      TaxButton(
        counts: taxKindFor(_kind, _tax.kind, _categoryRow) != null,
        onTap: _tagTax,
      ),
    ];
    // What the day and the note have to share on a line [width] wide.
    double forDayAndNote(double width) =>
        width - TimeButton.width(context, _at) - 44 - 3 * Space.s;
    const leastNote = 72.0;
    // On one line, or with the note on a line of its own.
    Widget details(String day, {required bool apart}) => Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.s),
      child: apart
          ? Column(
              children: [
                Row(
                  children: [
                    Flexible(child: dayTile(day)),
                    ...whenAndTax,
                  ],
                ),
                const SizedBox(height: Space.s),
                note,
              ],
            )
          : LayoutBuilder(
              builder: (context, box) => Row(
                children: [
                  ConstrainedBox(
                    // Some room is left for the note.
                    constraints: BoxConstraints(
                      maxWidth: math.max(
                        0,
                        forDayAndNote(box.maxWidth) - leastNote,
                      ),
                    ),
                    child: dayTile(day),
                  ),
                  ...whenAndTax,
                  const SizedBox(width: Space.s),
                  Expanded(child: note),
                ],
              ),
            ),
    );
    final attached = switch (widget.entry) {
      final e? => [
        for (final a
            in ref.watch(attachmentsProvider(e.row.id)).value ??
                const <AttachmentRow>[])
          a.file,
      ],
      null => [for (final a in _attached) a.file],
    };
    final strip = widget.entry == null
        ? AttachmentStrip(
            files: attached,
            note: switch (widget.slip) {
              final slip? => (
                of: slip.file,
                text: SlipNote(
                  slip,
                  twin: _twin,
                  first: _firstOfKind && _kind != EntryKind.income,
                ),
              ),
              null => null,
            },
            onRemove: _detach,
          )
        : EntryAttachments(widget.entry!.row.id);
    final keypad = Keypad(
      keyHeight: (MediaQuery.sizeOf(context).height * 0.07).clamp(46, 62),
      onKey: (k) => _type(_amount.press(k)),
      onBack: () => _type(_amount.back),
      onClear: () => _type(const AmountInput()),
      onSave: ready ? () => _save(from, to) : null,
    );

    final choices = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        WalletPicker(
          wallets: wallets,
          transfer: transfer,
          from: from,
          to: to,
          onFrom: (id) => setState(() {
            // Choosing the other side swaps the two.
            if (transfer && id == to) _toWallet = from;
            _wallet = id;
          }),
          onTo: (id) => setState(() {
            if (id == from) _wallet = to;
            _toWallet = id;
          }),
        ),
        if (!transfer) ...[
          const SizedBox(height: Space.s),
          CategoryGrid(
            categories: ref.watch(categoriesProvider(_kind)),
            current: widget.entry?.category ?? widget.repeat?.category,
            chosen: _category,
            onChosen: (id) => setState(() {
              _pickedCategory = true;
              _category = id == _category ? null : id;
            }),
          ),
        ],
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
        final pictures = typing || attached.isEmpty
            ? 0
            : AttachmentStrip.height(
                MediaQuery.textScalerOf(context),
                // What a picture of a saved entry is comes a moment later.
                noted: widget.slip != null || widget.entry != null,
              );
        final least = (typing ? 340 : 560) + pictures;
        var shown = day;
        final room = forDayAndNote(box.maxWidth - 2 * Space.m);
        final dayWidth =
            TimeButton.textWidth(context, day) + (_at == null ? 54 : 28);
        // One that is written already should be readable.
        final noted = widget.entry?.row.note.isNotEmpty ?? false;
        var apart = room - dayWidth < (noted ? 220 : 104);
        // Too large a text for one line needs the second one.
        final low =
            box.maxHeight < least ||
            // Nor does the note get smaller while it is typed.
            apart &&
                (typing || room < leastNote + 44) &&
                box.maxHeight < least + 48 + Space.s;
        if (apart && !low && box.maxHeight < least + 48 + Space.s) {
          // A second line would push the keypad off the screen.
          final today = ref.watch(todayProvider);
          if (_day != today && _day != today.plusDays(-1)) {
            shown = s.shortDate(_day);
          }
          apart = false;
        }
        if (low) {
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
                details(shown, apart: apart),
                if (!typing) strip,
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
            details(shown, apart: apart),
            if (!typing) strip,
            if (!typing) keypad,
            SizedBox(height: typing ? 0 : end),
          ],
        );
      },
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
