import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../data/slip_code.dart';
import '../../l10n/gen/strings.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import 'slip_reading.dart';

/// Beside the picture of a slip: who sent the money and the reference, or that
/// it is no slip. Then how far reading it is.
class SlipNote extends ConsumerWidget {
  const SlipNote(this.slip, {super.key, this.first = false});

  final SlipRow slip;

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
        if (code is PaidCode)
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  code.trueMoney
                      ? s.trueMoney
                      : s.bankName('b${code.bank}', code.bank!),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.labelLarge,
                ),
                Text(
                  s.slipReference(code.reference),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: small,
                ),
              ],
            ),
          ),
        if (warning != null)
          // It comes a moment after the form, so it has to be said.
          Semantics(
            liveRegion: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 20,
                  color: context.colors.textSoft,
                ),
                const SizedBox(width: Space.s),
                Flexible(child: Text(warning, style: small)),
              ],
            ),
          ),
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
