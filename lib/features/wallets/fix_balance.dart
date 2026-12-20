import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/pictures.dart';
import '../../data/day.dart';
import '../../data/ledger.dart';
import '../../data/wallet_type.dart';
import '../../l10n/gen/strings.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/chip.dart';
import '../../ui/names.dart';
import '../../ui/panel.dart';
import '../../ui/save_bar.dart';
import '../../ui/toast.dart';
import '../attachments/attachments.dart';
import '../people/people.dart';
import '../plans/plans.dart';

void showFixBalance(BuildContext context, String walletId) =>
    showPanel<void>(context, (_) => FixBalance(id: walletId), maxHeight: 400);

/// Asks what is really in a wallet and writes down the difference.
class FixBalance extends ConsumerStatefulWidget {
  const FixBalance({super.key, required this.id});

  final String id;

  @override
  ConsumerState<FixBalance> createState() => _FixBalanceState();
}

class _FixBalanceState extends ConsumerState<FixBalance> {
  final _text = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// With an optional minus in front. Null when it is not an amount.
  static Money? _read(String text) {
    final below = text.startsWith(RegExp('[-−]'));
    final digits = below ? text.substring(1) : text;
    if (!digits.contains(RegExp(r'\d'))) return null;
    final amount = Money.tryParse(digits);
    return amount == null || !below ? amount : -amount;
  }

  static bool _mayType(String text) =>
      text.isEmpty ||
      Money.tryParse(text.replaceFirst(RegExp('^[-−]'), '')) != null;

  Future<void> _save(Money actual) async {
    if (_saving) return;
    _saving = true;
    final s = Strings.of(context);
    final ledger = ref.read(ledgerProvider);
    final hidden = AmountsHidden.of(context);
    try {
      final made = await ledger.correctBalance(widget.id, actual);
      if (mounted) Navigator.pop(context);
      if (made == null) return;
      showToast(
        hidden ? s.balanceFixed : '${s.balanceFixed}  ${_signed(made.change)}',
        action: s.undo,
        onAction: () => ledger.deleteEntry(made.id),
      );
    } on Object {
      _saving = false;
      showToast(s.saveFailed);
    }
  }

  static String _signed(Money m) =>
      '${m.isNegative ? '−' : '+'}฿${m.abs.digits}';

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final soft = context.type.bodySmall;
    final hidden = AmountsHidden.of(context);
    final wallet = ref
        .watch(allWalletsProvider)
        .value
        ?.where((w) => w.id == widget.id)
        .firstOrNull;
    if (wallet == null) return const SizedBox.shrink();
    // What is owed on a card is typed as a plain number.
    final owed = wallet.row.type == WalletType.credit;
    final shown = owed ? -wallet.balance : wallet.balance;
    final typed = _read(_text.text);
    final actual = typed == null || !owed ? typed : -typed;
    final change = actual == null ? null : actual - wallet.balance;
    return Column(
      children: [
        PanelHeader(title: s.fixBalance, onClose: () => Navigator.pop(context)),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.m,
              vertical: Space.s,
            ),
            children: [
              Text(s.wallet(wallet.row), style: context.type.titleMedium),
              Text(s.balanceInApp(baht(context, shown)), style: soft),
              const SizedBox(height: Space.m),
              Text(owed ? s.walletOwed : s.walletBalance, style: soft),
              const SizedBox(height: Space.xs),
              TextField(
                controller: _text,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                inputFormatters: [
                  TextInputFormatter.withFunction(
                    (old, next) => _mayType(next.text) ? next : old,
                  ),
                ],
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  prefixText: '฿ ',
                  hintText: hidden ? null : shown.digits,
                ),
              ),
              const SizedBox(height: Space.s),
              Text(switch (change) {
                null => '',
                Money.zero => s.balanceSame,
                // Together with what is typed it would give the balance away.
                _ when hidden => '',
                final change => s.balanceChange(_signed(change)),
              }, style: context.type.bodyMedium),
              const SizedBox(height: Space.xs),
              Text(s.correctionBody, style: soft),
            ],
          ),
        ),
        SaveBar(
          onSave: actual == null || change == Money.zero
              ? null
              : () => _save(actual),
        ),
      ],
    );
  }
}

/// A correction that was made before. It can only be looked at and deleted:
/// to change it, the balance is simply fixed again. The same for money of a
/// loan, which its loan writes down.
void showCorrection(BuildContext context, Entry entry) => showPanel<void>(
  context,
  (_) => _Correction(entry),
  maxHeight: entry.row.personId != null
      ? 440
      : entry.row.kind.isDebt
      ? 420
      : 300,
);

class _Correction extends ConsumerWidget {
  const _Correction(this.entry);

  final Entry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final soft = context.type.bodySmall;
    final debt = entry.row.kind.isDebt;
    final plan = debt
        ? ref
              .watch(plansProvider)
              .value
              ?.where((p) => p.id == entry.row.planId)
              .firstOrNull
        : null;
    final person = debt
        ? ref
              .watch(peopleProvider)
              .value
              ?.where((p) => p.id == entry.row.personId)
              .firstOrNull
        : null;
    final withPerson = entry.row.personId != null;
    Future<void> delete() async {
      final ledger = ref.read(ledgerProvider);
      try {
        await ledger.deleteEntry(entry.row.id);
      } on Object {
        return showToast(s.saveFailed);
      }
      showToast(
        s.deleted,
        action: s.undo,
        onAction: () => ledger.restoreEntry(entry.row.id),
      );
      if (context.mounted) Navigator.pop(context);
    }

    return Column(
      children: [
        PanelHeader(
          title: withPerson
              ? s.personMoney
              : debt
              ? s.kind(entry.row.kind)
              : s.correction,
          onClose: () => Navigator.pop(context),
          actions: [
            RoundButton(
              label: s.addPictures,
              onTap: () => attachTo(entry.row.id, ref, s).ignore(),
              icon: Icons.attach_file_rounded,
            ),
            const SizedBox(width: Space.s),
            RoundButton(
              label: s.delete,
              onTap: delete,
              icon: Icons.delete_outline_rounded,
            ),
          ],
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(Space.m),
            children: [
              Row(
                children: [
                  Art(entryPicture(entry), size: 64, tinted: true),
                  const SizedBox(width: Space.m),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Amount(
                            entry.amount,
                            kind: entry.row.kind,
                            style: context.type.headlineMedium,
                          ),
                        ),
                        Text(
                          '${s.wallet(entry.wallet)}, ${s.dayName(Day(entry.row.day), ref.watch(todayProvider))}',
                          style: soft,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Space.m),
              EntryAttachments(entry.row.id, edge: 0),
              if (debt && entry.row.note.isNotEmpty) ...[
                Text(entry.row.note, style: context.type.titleMedium),
                const SizedBox(height: Space.xs),
              ],
              Text(
                withPerson
                    ? s.personMoneyBody
                    : debt
                    ? s.loanMoneyBody
                    : s.correctionBody,
                style: soft,
              ),
              if (plan != null) ...[
                const SizedBox(height: Space.m),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ChoiceTile(
                    picture: planPicture(plan),
                    label: s.openLoan,
                    onTap: () {
                      Navigator.pop(context);
                      showPlan(context, plan.id);
                    },
                  ),
                ),
              ],
              if (person != null) ...[
                const SizedBox(height: Space.m),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ChoiceTile(
                    picture: 'person',
                    label: s.openPerson(person.row.name),
                    onTap: () {
                      Navigator.pop(context);
                      showPerson(context, person.id);
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
