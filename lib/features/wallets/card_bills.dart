import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/pictures.dart';
import '../../data/card_bill.dart';
import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/amount_row.dart';
import '../../ui/card.dart';
import '../../ui/names.dart';
import '../../ui/panel.dart';
import '../../ui/press.dart';
import '../entry/entry_form.dart';
import '../home/scene.dart';

typedef OpenBill = ({Wallet card, CardBill bill});

/// Bills of the cards in use with something left to pay, what is due first
/// on top.
final openBillsProvider = Provider<List<OpenBill>>((ref) {
  final cards = {for (final w in ref.watch(walletsProvider)) w.id: w};
  return [
    for (final bill in ref.watch(cardBillsProvider).value ?? const <CardBill>[])
      if (cards[bill.walletId] case final card? when !bill.left.isZero)
        (card: card, bill: bill),
  ]..sort((a, b) => a.bill.due.number.compareTo(b.bill.due.number));
});

/// Whether there is anything a [BillCard] could show.
bool hasBillCard(Wallet wallet) {
  final (:limit, :statementDay, :dueDay, remindDays: _) = wallet.terms;
  return limit != null || (statementDay != null && dueDay != null);
}

/// Opens a transfer to the card, filled in with what is left to pay.
void payBill(BuildContext context, CardBill bill) => showPanel<void>(
  context,
  (context) => EntryForm(
    bill: bill,
    onClose: () => Navigator.pop(context),
    onDone: () => Navigator.pop(context),
  ),
);

/// On the page of a credit card: its bill, and how much of the limit is left.
class BillCard extends ConsumerWidget {
  const BillCard(this.wallet, {super.key});

  final Wallet wallet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final small = context.type.bodySmall;
    final bill = (ref.watch(cardBillsProvider).value ?? const <CardBill>[])
        .where((b) => b.walletId == wallet.id)
        .firstOrNull;
    final limit = wallet.terms.limit;
    // The bank holds what instalments still owe against the limit.
    final held = ref.watch(heldProvider)[wallet.id] ?? Money.zero;
    final used = held - wallet.balance;
    final free = limit == null ? null : limit - used;
    final today = ref.watch(todayProvider);
    if (bill == null && limit == null) return const SizedBox.shrink();
    return FlatCard(
      title: bill == null ? null : s.cardBill,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (bill != null) ...[
            if (bill.left.isZero)
              Text(s.billPaid, style: context.type.bodyMedium)
            else ...[
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.leftToPay, style: small),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: CountedAmount(
                            bill.left,
                            style: context.type.headlineMedium,
                          ),
                        ),
                        Text(
                          s.reminderBodyPlain(s.dateName(bill.due, today)),
                          style: context.type.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: Space.m),
                  _PayButton(bill, name: s.wallet(wallet.row)),
                ],
              ),
              const SizedBox(height: Space.xs),
              Text(
                [
                  s.billedOn(
                    baht(context, bill.billed),
                    s.dateName(bill.statement, today),
                  ),
                  if (!bill.paid.isZero)
                    s.billPaidPart(baht(context, bill.paid)),
                ].join(', '),
                style: small,
              ),
              if (!bill.minimum.isZero) ...[
                const SizedBox(height: Space.s),
                Text(s.billMinimum(baht(context, bill.minimum)), style: small),
              ],
            ],
            if (!bill.later.isZero) ...[
              const SizedBox(height: Space.s),
              Text(s.billLater(baht(context, bill.later)), style: small),
            ],
          ],
          if (limit != null && free != null) ...[
            if (bill != null) const SizedBox(height: Space.m),
            ProgressLine(
              used.isNegative ? 0 : used.satang / limit.satang,
              color: free.isNegative ? context.colors.expense : Dye.sky,
            ),
            const SizedBox(height: 6),
            Text(
              free.isNegative
                  ? s.creditOver(baht(context, -free), baht(context, limit))
                  : s.creditLeft(baht(context, free), baht(context, limit)),
              style: small,
            ),
            if (!held.isZero)
              Text(s.creditHeld(baht(context, held)), style: small),
          ],
        ],
      ),
    );
  }
}

class _PayButton extends StatelessWidget {
  const _PayButton(this.bill, {required this.name});

  final CardBill bill;
  final String name;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.colors;
    return Press(
      onTap: () => payBill(context, bill),
      label: '${s.payBill}: $name',
      color: c.coralSoft,
      radius: 22,
      child: Container(
        height: 44,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: Space.m),
        child: Text(
          s.payBill,
          textScaler: MediaQuery.textScalerOf(context)
              .clamp(maxScaleFactor: 1.3),
          style: context.type.labelLarge!.copyWith(color: c.coralStrong),
        ),
      ),
    );
  }
}

/// On the home page: every card bill that is still open.
class BillsCard extends ConsumerWidget {
  const BillsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    return FlatCard(
      title: s.cardBills,
      child: Column(
        children: [
          for (final (:card, :bill) in ref.watch(openBillsProvider))
            Row(
              key: ValueKey(card.id),
              children: [
                Expanded(
                  child: Press(
                    onTap: () => openWallet(context, card.id),
                    style: PressStyle.marks,
                    radius: Corner.s,
                    child: AmountRow(
                      beforeButton: true,
                      mark: Art(
                        walletPicture(card.row),
                        size: 42,
                        tinted: true,
                      ),
                      title: s.wallet(card.row),
                      detail: s.shortDate(bill.due),
                      amount: Amount(bill.left),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                _PayButton(bill, name: s.wallet(card.row)),
              ],
            ),
        ],
      ),
    );
  }
}
