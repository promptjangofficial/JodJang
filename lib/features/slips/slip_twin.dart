import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../data/day.dart';
import '../../data/ledger.dart';
import '../../data/slip_reference.dart';
import '../../l10n/gen/strings.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/names.dart';
import 'slip_reading.dart';

/// An entry that is about the payment on a slip already. Only [sure] when the
/// picture or the reference is the same.
typedef SlipTwin = ({Entry entry, bool sure});

/// The entry that a slip would write down a second time, if there is one.
final slipTwinProvider = Provider.autoDispose.family<SlipTwin?, SlipRow>((
  ref,
  slip,
) {
  final reading = ref.watch(slipReadingProvider(slip)).value;
  final reference = reading?.reference;
  // Apart, so that one stays while the other is looked up.
  final picture = ref.watch(_samePictureProvider(slip.hash));
  final payment = reference == null
      ? null
      : ref.watch(_samePaymentProvider(reference));
  if (picture.value ?? payment?.value case final entry?) {
    return (entry: entry, sure: true);
  }
  final text = reading?.text;
  final amount = text?.amount;
  final at = text?.at;
  if (picture.isLoading || (payment?.isLoading ?? false)) return null;
  if (amount == null || at == null) return null;
  final similar = ref.watch(
    _similarProvider((
      amount: amount + (text?.fee ?? Money.zero),
      at: at,
      reference: reference,
    )),
  );
  return switch (similar.value) {
    final entry? => (entry: entry, sure: false),
    null => null,
  };
});

final _samePictureProvider = StreamProvider.autoDispose.family<Entry?, String>(
  (ref, hash) =>
      ref.watch(ledgerProvider).samePicture(hash).watchSingleOrNull(),
);

final _samePaymentProvider = StreamProvider.autoDispose
    .family<Entry?, SlipReference>(
      (ref, reference) =>
          ref.watch(ledgerProvider).samePayment(reference).watchSingleOrNull(),
    );

final _similarProvider = StreamProvider.autoDispose
    .family<Entry?, ({Money amount, DateTime at, SlipReference? reference})>(
      (ref, of) => ref
          .watch(ledgerProvider)
          .similarPayment(of.amount, of.at, reference: of.reference)
          .watchSingleOrNull(),
    );

/// An [entry] in a few words: how much, when and from where.
String twinName(BuildContext context, Entry entry, Day today) {
  final s = Strings.of(context);
  return [
    baht(context, entry.amount),
    s.dayName(Day(entry.row.day), today),
    s.wallet(entry.wallet),
  ].join(', ');
}

/// Before a slip is written down: asks whether to do that once more when there
/// is an entry from it for sure. Looks now, as [slipTwinProvider] may still be
/// at it.
Future<bool> confirmSlip(
  BuildContext context,
  WidgetRef ref,
  SlipRow? slip,
  List<NewAttachment> attached,
) async {
  if (slip == null || !attached.any((a) => a.file == slip.file)) return true;
  final ledger = ref.read(ledgerProvider);
  final today = ref.read(todayProvider);
  final reference = readingOf(ref, slip, attached)?.reference;
  var entry = await ledger.samePicture(slip.hash).getSingleOrNull();
  if (entry == null && reference != null) {
    entry = await ledger.samePayment(reference).getSingleOrNull();
  }
  if (entry == null) return true;
  if (!context.mounted) return false;
  final s = Strings.of(context);
  final name = twinName(context, entry, today);
  final sure = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(s.slipTwiceTitle),
      content: Text(s.slipTwice(name)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(s.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: TextButton.styleFrom(foregroundColor: context.colors.expense),
          child: Text(s.slipTwiceSave),
        ),
      ],
    ),
  );
  return sure ?? false;
}
