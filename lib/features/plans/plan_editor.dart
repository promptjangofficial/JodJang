import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/card_bill.dart';
import '../../data/day.dart';
import '../../data/installment.dart';
import '../../data/ledger.dart';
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
import '../entry/entry_parts.dart';
import '../repeats/repeats.dart';
import 'plans.dart';

/// Without a [plan] it makes a new one.
void showPlanEditor(BuildContext context, {Plan? plan}) =>
    showPanel<void>(context, (_) => PlanEditor(plan: plan));

/// Reads `0.69` as a rate in millionths a year. Null when it is not one.
int? readRate(String text, {required bool monthly}) {
  final m = RegExp(r'^(\d{0,3})(?:\.(\d{0,4}))?$').firstMatch(text.trim());
  if (m == null || text.trim().isEmpty) return null;
  final rate =
      (int.tryParse(m[1]!) ?? 0) * ratePerCent +
      int.parse((m[2] ?? '').padRight(4, '0'));
  return monthly ? rate * 12 : rate;
}

/// A rate as it is typed, at most four decimals.
String writeRate(int rate, {required bool monthly}) {
  final r = monthly ? (rate + 6) ~/ 12 : rate;
  final part = (r % ratePerCent).toString().padLeft(4, '0');
  final trimmed = part.replaceFirst(RegExp(r'0+$'), '');
  return trimmed.isEmpty
      ? '${r ~/ ratePerCent}'
      : '${r ~/ ratePerCent}.$trimmed';
}

class PlanEditor extends ConsumerStatefulWidget {
  const PlanEditor({super.key, this.plan});

  final Plan? plan;

  @override
  ConsumerState<PlanEditor> createState() => _PlanEditorState();
}

class _PlanEditorState extends ConsumerState<PlanEditor> {
  late final _old = widget.plan?.row;
  late final _name = TextEditingController(text: _old?.name);
  late final _price = TextEditingController(text: _plain(_old?.price));
  late final _down = TextEditingController(
    text: _old == null || _old.down == 0 ? '' : _plain(_old.down),
  );
  late Interest _interest = _old?.interest ?? Interest.none;
  // Flat rates are said per month, reducing ones per year.
  late bool _monthly = _interest != Interest.reducing;
  late final _rate = TextEditingController(
    text: _old == null || _old.rate == 0
        ? ''
        : writeRate(_old.rate, monthly: _monthly),
  );
  late final _months = TextEditingController(text: _old?.months.toString());
  late final _done = TextEditingController(
    text: _old == null || _old.done == 0 ? '' : '${_old.done}',
  );
  late final _payment = TextEditingController(text: _plain(_old?.payment));
  late String? _wallet = _old?.walletId;
  // The down payment is spending today unless it was paid before.
  String? _downFrom;
  bool _downBefore = false;
  late String? _category = _old?.categoryId;
  late Day? _first = _old == null ? null : Day(_old.firstDay);
  late int? _remind = _old == null ? 0 : _old.remindDays;
  bool _saving = false;

  static String _plain(int? satang) =>
      satang == null ? '' : Money(satang).digits.replaceAll(',', '');

  @override
  void dispose() {
    for (final c in [_name, _price, _down, _rate, _months, _done, _payment]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Where the first piece falls when the user has not picked a day: the
  /// next statement of a card, or a month from today.
  Day _firstDay(Wallet? wallet) {
    if (_first case final day?) return day;
    final today = ref.read(todayProvider);
    if (wallet?.row.statementDay case final statementDay?
        when wallet!.row.type == WalletType.credit) {
      final month = Month.of(today);
      final day = dayOfMonth(month, statementDay);
      return day.number > today.number
          ? day
          : dayOfMonth(month.plus(1), statementDay);
    }
    final d = today.date;
    final last = DateTime(d.year, d.month + 2, 0);
    return Day.of(
      DateTime(last.year, last.month, d.day < last.day ? d.day : last.day),
    );
  }

  Future<void> _pickDay(Day shown) async {
    final today = ref.read(todayProvider).date;
    final day = await showDatePicker(
      context: context,
      initialDate: shown.date,
      firstDate: DateTime(today.year - 30),
      lastDate: DateTime(today.year + 10, 12, 31),
    );
    if (day != null && mounted) setState(() => _first = Day.of(day));
  }

  Future<void> _save(PlanDraft draft, {String? downFrom}) async {
    if (_saving) return;
    _saving = true;
    final s = Strings.of(context);
    final ledger = ref.read(ledgerProvider);
    try {
      if (_old case final old?) {
        await ledger.changePlan(old, draft);
      } else {
        await ledger.addPlan(draft, downFrom: downFrom);
      }
    } on Object {
      _saving = false;
      showToast(s.saveFailed);
      return;
    }
    if (!mounted) return;
    if (draft.remindDays != null) await askForReminders(context, ref);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _remove(String id) async {
    if (_saving) return;
    _saving = true;
    final done = await removePlan(context, ref, id);
    _saving = false;
    if (done && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final small = context.type.bodySmall;
    final locked = widget.plan?.changed ?? false;
    final all = ref.watch(allWalletsProvider).value ?? const <Wallet>[];
    final wallets = [
      for (final w in all)
        if (!w.row.hidden || w.id == _old?.walletId) w,
    ];
    final (from: wallet, to: _) = pickWallets(
      wallets,
      from: _wallet,
      to: null,
      otherwise: null,
    );
    final chosen = all.where((w) => w.id == wallet).firstOrNull;
    final card = chosen?.row.type == WalletType.credit;
    final downFrom = pickWallets(
      wallets,
      from:
          _downFrom ??
          wallets.where((w) => w.row.type != WalletType.credit).firstOrNull?.id,
      to: null,
      otherwise: null,
    ).from;

    final price = Money.tryParse(_price.text) ?? Money.zero;
    final down = Money.tryParse(_down.text) ?? Money.zero;
    final months = int.tryParse(_months.text.trim()) ?? 0;
    final done = int.tryParse(_done.text.trim()) ?? 0;
    final rate = _interest == Interest.none
        ? 0
        : readRate(_rate.text, monthly: _monthly);
    final payment = Money.tryParse(_payment.text);
    final terms = Terms(
      principal: price - down,
      months: months,
      interest: _interest,
      rate: rate ?? 0,
      payment: payment == null || payment.isZero ? null : payment,
    );
    final pieces = locked ? widget.plan!.pieces : schedule(terms);
    final first = _firstDay(chosen);
    final interest = pieces.fold(Money.zero, (sum, p) => sum + p.interest);
    final termsReady =
        locked ||
        (price.satang > 0 &&
            down.satang < price.satang &&
            months > 0 &&
            months <= 600 &&
            rate != null &&
            (_interest == Interest.none || rate > 0) &&
            pieces.isNotEmpty &&
            done < pieces.length);
    final ready =
        _name.text.trim().isNotEmpty &&
        wallet != null &&
        termsReady &&
        (locked ||
            _old != null ||
            down.isZero ||
            _downBefore ||
            downFrom != null);

    Widget label(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.m, Space.xs),
      child: Text(text, style: small),
    );
    Widget inset(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.m),
      child: child,
    );
    Widget number(TextEditingController c, {String? hint}) => TextField(
      controller: c,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      maxLength: 3,
      decoration: InputDecoration(counterText: '', hintText: hint),
      onChanged: (_) => setState(() {}),
    );

    return Column(
      children: [
        PanelHeader(
          title: _old == null ? s.addPlan : s.editPlan,
          onClose: () => Navigator.pop(context),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: Space.s),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                label(s.planName),
                inset(
                  TextField(
                    controller: _name,
                    maxLength: 200,
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: s.planNameHint,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                if (locked) ...[
                  const SizedBox(height: Space.s),
                  inset(Text(s.planLocked, style: small)),
                ] else ...[
                  label(s.planPrice),
                  inset(
                    AmountField(
                      controller: _price,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  label(s.planDown),
                  inset(
                    AmountField(
                      controller: _down,
                      hint: '0',
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  if (_old == null && !down.isZero) ...[
                    label(s.planDownFrom),
                    ChipLine(
                      children: [
                        for (final w in wallets)
                          if (!w.row.hidden)
                            ChoiceTile(
                              picture: walletPicture(w.row.type),
                              label: s.wallet(w.row),
                              selected: !_downBefore && w.id == downFrom,
                              onTap: () => setState(() {
                                _downFrom = w.id;
                                _downBefore = false;
                              }),
                            ),
                        ChoiceTile(
                          label: s.planDownBefore,
                          selected: _downBefore,
                          onTap: () => setState(() => _downBefore = true),
                        ),
                      ],
                    ),
                  ],
                  label(s.planInterest),
                  ChipLine(
                    children: [
                      for (final (kind, name) in [
                        (Interest.none, s.interestNone),
                        (Interest.flat, s.interestFlat),
                        (Interest.reducing, s.interestReducing),
                      ])
                        ChoiceTile(
                          label: name,
                          selected: kind == _interest,
                          onTap: () => setState(() {
                            if (kind == _interest) return;
                            final old = readRate(_rate.text, monthly: _monthly);
                            _interest = kind;
                            if (kind != Interest.none) {
                              _monthly = kind == Interest.flat;
                              if (old != null && old > 0) {
                                _rate.text = writeRate(old, monthly: _monthly);
                              }
                            }
                          }),
                        ),
                    ],
                  ),
                  if (_interest != Interest.none) ...[
                    label(s.planRate),
                    inset(
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _rate,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                hintText: '0.00',
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: Space.s),
                          for (final monthly in [true, false])
                            Padding(
                              padding: const EdgeInsets.only(left: Space.xs),
                              child: ChoiceTile(
                                label: monthly ? s.ratePerMonth : s.ratePerYear,
                                selected: _monthly == monthly,
                                onTap: () => setState(() {
                                  if (_monthly == monthly) return;
                                  final old = readRate(
                                    _rate.text,
                                    monthly: _monthly,
                                  );
                                  _monthly = monthly;
                                  if (old != null && old > 0) {
                                    _rate.text = writeRate(
                                      old,
                                      monthly: monthly,
                                    );
                                  }
                                }),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            label(s.planMonths),
                            inset(number(_months, hint: '10')),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            label(s.planDone),
                            inset(number(_done, hint: '0')),
                          ],
                        ),
                      ),
                    ],
                  ),
                  label(s.planPayment),
                  inset(
                    AmountField(
                      controller: _payment,
                      hint: s.planPaymentHint,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  label(s.planFirstDay),
                  inset(
                    Align(
                      alignment: Alignment.centerLeft,
                      child: ChoiceTile(
                        icon: Icons.calendar_today_rounded,
                        label: s.dayName(first, ref.watch(todayProvider)),
                        onTap: () => _pickDay(first),
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.m),
                  inset(
                    _Outcome(
                      pieces: pieces,
                      interest: interest,
                      terms: terms,
                      possible:
                          pieces.isNotEmpty || months == 0 || price.isZero,
                    ),
                  ),
                ],
                label(s.planPaidFrom),
                WalletPicker(
                  wallets: wallets,
                  transfer: false,
                  from: wallet,
                  to: null,
                  onFrom: (id) => setState(() => _wallet = id),
                  onTo: (_) {},
                ),
                if (card) ...[
                  const SizedBox(height: Space.xs),
                  inset(Text(s.planCardNote, style: small)),
                ],
                label(s.remindMe),
                RemindPicker(
                  days: _remind,
                  onChanged: (days) => setState(() => _remind = days),
                ),
                label(s.csvCategory),
                CategoryGrid(
                  categories: ref.watch(categoriesProvider(EntryKind.expense)),
                  current: widget.plan?.category,
                  chosen: _category,
                  onChosen: (id) =>
                      setState(() => _category = id == _category ? null : id),
                ),
                if (_old case final old?) ...[
                  const SizedBox(height: Space.l),
                  inset(
                    Align(
                      alignment: Alignment.centerLeft,
                      child: ChoiceTile(
                        icon: Icons.delete_outline_rounded,
                        label: s.delete,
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
                  PlanDraft(
                    name: _name.text,
                    walletId: wallet,
                    categoryId: _category,
                    price: locked ? widget.plan!.price : price,
                    down: locked ? widget.plan!.down : down,
                    terms: locked ? widget.plan!.terms : terms,
                    firstDay: locked ? Day(_old!.firstDay) : first,
                    done: locked ? _old!.done : done,
                    remindDays: _remind,
                  ),
                  downFrom: _downBefore ? null : downFrom,
                )
              : null,
        ),
      ],
    );
  }
}

/// What the terms come to, or that they never end.
class _Outcome extends StatelessWidget {
  const _Outcome({
    required this.pieces,
    required this.interest,
    required this.terms,
    required this.possible,
  });

  final List<Piece> pieces;
  final Money interest;
  final Terms terms;
  final bool possible;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    if (!possible) {
      return Text(
        s.planImpossible,
        style: context.type.bodyMedium!.copyWith(
          color: context.colors.coralStrong,
        ),
      );
    }
    if (pieces.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.planSummary(baht(context, pieces.first.payment), pieces.length),
          style: context.type.titleMedium,
        ),
        if (!interest.isZero)
          Text(
            '${s.planInterestTotal(baht(context, interest))}, '
            '${s.planEffective(ratePercent(effectiveRate(terms)))}',
            style: context.type.bodySmall,
          ),
      ],
    );
  }
}
