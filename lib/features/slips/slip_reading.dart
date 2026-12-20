import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../data/day.dart';
import '../../data/slip_code.dart';
import '../../data/slip_text.dart';
import '../../state/providers.dart';
import '../attachments/attachment_files.dart';

/// What is known about a slip so far.
@immutable
class SlipReading {
  const SlipReading({
    this.code,
    this.text = const SlipText(),
    this.done = false,
  });

  /// Null when there is no QR.
  final SlipCode? code;

  /// Empty until it is [done], so that nothing changes once it can be seen.
  final SlipText text;

  /// Whether everything was tried.
  final bool done;
}

/// Reads a slip on this device: the QR at once, then the text, which takes
/// seconds. Read each time it is needed, so a slip from a backup can be read as
/// well, but only once while the app is open.
final slipReadingProvider = StreamProvider.autoDispose
    .family<SlipReading, SlipRow>((ref, slip) async* {
      final files = ref.watch(attachmentFilesProvider);
      final code = SlipCode.best(await files.codes(slip.file));
      // Nothing was paid yet.
      if (code is AskingCode) {
        yield SlipReading(code: code, done: true);
        return;
      }
      yield SlipReading(code: code);
      final paid = code is PaidCode ? code : null;
      final named = SlipText.timeIn(slip.name);
      var text = const SlipText();
      for (final way in ReadingWay.values) {
        final words = await files.text(slip.file, way);
        // Closed meanwhile: that does not stop what is being waited for.
        if (!ref.mounted) return;
        text = text.or(
          SlipText.parse(
            words,
            saved: named ?? slip.savedAt,
            reference: paid?.reference,
            day: paid?.day,
          ).until(ref.read(todayProvider)),
        );
        if (text.complete) break;
      }
      // PaoTang saves its slip when it is paid, and puts that in the name.
      if (slip.name?.startsWith('PaoTang_') ?? false) {
        text = text.or(SlipText(at: named).until(ref.read(todayProvider)));
      }
      ref.keepAlive();
      yield SlipReading(code: code, text: text, done: true);
    });

extension on SlipText {
  /// Without a day that is still to come, which must have been misread. One
  /// more is fine: the slip may be from where it is already tomorrow.
  SlipText until(Day today) =>
      at == null || Day.of(at!).number <= today.plusDays(1).number
      ? this
      : SlipText(amount: amount, fee: fee);
}
