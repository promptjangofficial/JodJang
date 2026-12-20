import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/slip_code.dart';
import '../../l10n/gen/strings.dart';
import '../../theme/tokens.dart';
import '../attachments/attachment_files.dart';

/// What the QR on a slip says. Null when there is none. Read each time it is
/// needed, so a slip from a backup can be read as well.
final slipCodeProvider = FutureProvider.autoDispose.family<SlipCode?, String>(
  (ref, file) async =>
      SlipCode.best(await ref.watch(attachmentFilesProvider).codes(file)),
);

/// Beside the picture of a slip: who sent the money and the reference, or that
/// it is no slip. Nothing while it is read, and without a QR.
class SlipNote extends ConsumerWidget {
  const SlipNote(this.file, {super.key});

  final String file;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final code = ref.watch(slipCodeProvider(file)).value;
    final warning = switch (code) {
      null => null,
      PaidCode() => null,
      BrokenCode() => s.slipBroken,
      AskingCode() => s.slipAsks,
      OtherCode() => s.slipOther,
    };
    if (warning != null) {
      // It comes a moment after the form, so it has to be said.
      return Semantics(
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
            Flexible(child: Text(warning, style: context.type.bodySmall)),
          ],
        ),
      );
    }
    if (code is! PaidCode) return const SizedBox.shrink();
    return MergeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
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
            style: context.type.bodySmall,
          ),
        ],
      ),
    );
  }
}
