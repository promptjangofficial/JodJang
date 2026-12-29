import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../data/slip_code.dart';
import '../../l10n/gen/strings.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/press.dart';
import '../../ui/toast.dart';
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

/// Who sent the money, and the reference to ask them about it. A tap copies
/// that.
class SlipSender extends StatefulWidget {
  const SlipSender({super.key, required this.name, required this.reference});

  final String? name;
  final String? reference;

  @override
  State<SlipSender> createState() => _SlipSenderState();
}

class _SlipSenderState extends State<SlipSender> {
  /// Runs while it says that it was copied. A message at the bottom would
  /// cover the keypad.
  Timer? _copied;

  @override
  void didUpdateWidget(SlipSender old) {
    super.didUpdateWidget(old);
    if (old.reference != widget.reference) _forget();
  }

  @override
  void dispose() {
    _forget();
    super.dispose();
  }

  void _forget() {
    _copied?.cancel();
    _copied = null;
  }

  Future<void> _copy(Strings s, String reference) async {
    try {
      await Clipboard.setData(ClipboardData(text: reference));
    } on Object {
      return showToast(s.copyFailed);
    }
    if (!mounted || reference != widget.reference) return;
    _forget();
    setState(
      () => _copied = Timer(
        const Duration(seconds: 2),
        () => setState(() => _copied = null),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final small = context.type.bodySmall!;
    final SlipSender(:name, :reference) = widget;
    final copied = _copied != null;
    final column = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (name != null)
          Text(
            name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.type.labelLarge,
          ),
        if (reference != null)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  copied ? s.referenceCopied : s.slipReference(reference),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: small,
                ),
              ),
              const SizedBox(width: Space.s),
              Icon(
                copied ? Icons.check_rounded : Icons.copy_rounded,
                size: 16,
                color: small.color,
              ),
            ],
          ),
      ],
    );
    if (reference == null) return MergeSemantics(child: column);
    final press = Press(
      label: copied
          ? s.referenceCopied
          : [?name, s.slipReference(reference), s.copyReference].join(', '),
      radius: Corner.s,
      onTap: () => _copy(s, reference).ignore(),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Align(
          alignment: Alignment.centerLeft,
          widthFactor: 1,
          heightFactor: 1,
          child: column,
        ),
      ),
    );
    return Semantics(liveRegion: copied, child: press);
  }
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
