import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../data/slip_code.dart';
import '../../l10n/gen/strings.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import 'slip_reading.dart';
import 'slip_twin.dart';

/// Beside the picture of a slip: who sent the money and the reference, or that
/// it is no slip. Then how far reading it is.
class SlipNote extends ConsumerWidget {
  const SlipNote(this.slip, {super.key, this.twin, this.first = false});

  final SlipRow slip;

  final SlipTwin? twin;

  /// Whether it is the first one of its kind, see `Settings.slipWallet`.
  final bool first;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final reading =
        ref.watch(slipReadingProvider(slip)).value ?? const SlipReading();
    final code = reading.code;
    final text = reading.text;
    final warning = switch (code) {
      BrokenCode() => s.slipBroken,
      AskingCode() => s.slipAsks,
      OtherCode() => s.slipOther,
      PaidCode() ||
      null => reading.done && text.amount == null ? s.slipNoAmount : null,
    };
    final small = context.type.bodySmall;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // First, as there may be no room for everything.
        if (twin case (:final entry, :final sure))
          _Notice(
            key: const ValueKey('twin'),
            (sure ? s.slipTwice : s.slipMaybeTwice)(
              twinName(context, entry, ref.watch(todayProvider)),
            ),
            strong: true,
          ),
        if (code is PaidCode)
          SlipSender(name: senderOf(s, code), reference: code.reference),
        if (warning != null) _Notice(warning, key: const ValueKey('warning')),
        if (text.fee case final fee?)
          Semantics(
            liveRegion: true,
            child: Text(s.slipFee(baht(context, fee)), style: small),
          ),
        if (first)
          Semantics(liveRegion: true, child: Text(s.slipWallet, style: small)),
        if (!reading.done) Text(s.slipReading, style: small),
      ],
    );
  }
}

/// The bank or app that sent the money.
String senderOf(Strings s, PaidCode code) =>
    code.trueMoney ? s.trueMoney : s.bankName('b${code.bank}', code.bank!);

/// Who sent the money, and the reference to ask them about it.
class SlipSender extends StatelessWidget {
  const SlipSender({super.key, required this.name, required this.reference});

  final String? name;
  final String? reference;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (name case final name?)
          Text(
            name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.type.labelLarge,
          ),
        if (reference case final reference?)
          Text(
            Strings.of(context).slipReference(reference),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.type.bodySmall,
          ),
      ],
    ),
  );
}

/// Something to look out for. It comes a moment after the form, so it has to
/// be said.
class _Notice extends StatelessWidget {
  const _Notice(this.text, {super.key, this.strong = false});

  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.info_outline_rounded,
          size: 20,
          color: strong ? context.colors.expense : context.colors.textSoft,
        ),
        const SizedBox(width: Space.s),
        Flexible(
          child: Text(
            text,
            style: strong ? context.type.labelLarge : context.type.bodySmall,
          ),
        ),
      ],
    ),
  );
}
