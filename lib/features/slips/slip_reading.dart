import 'dart:async';

import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../data/day.dart';
import '../../data/ledger.dart';
import '../../data/slip_code.dart';
import '../../data/slip_reference.dart';
import '../../data/slip_source.dart';
import '../../data/slip_text.dart';
import '../../state/providers.dart';
import '../attachments/attachment_files.dart';

/// What is known about a slip so far.
@immutable
class SlipReading {
  const SlipReading({
    this.code,
    this.source,
    this.reference,
    this.text = const SlipText(),
    this.done = false,
  });

  /// Null when there is no QR.
  final SlipCode? code;

  /// Null when it is not known, or not yet.
  final SlipSource? source;

  /// Null when it has none, or that is not known yet.
  final SlipReference? reference;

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
      var source = SlipSource.of(code: code, name: slip.name);
      var reference = SlipReference.of(code: code);
      yield SlipReading(code: code, source: source, reference: reference);
      final paid = code is PaidCode ? code : null;
      final named = SlipText.timeIn(slip.name);
      var text = const SlipText();
      for (final way in ReadingWay.values) {
        final words = await files.text(slip.file, way);
        // Closed meanwhile: that does not stop what is being waited for.
        if (!ref.mounted) return;
        source ??= SlipSource.of(code: code, words: words);
        reference ??= SlipReference.of(words: words);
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
      yield SlipReading(
        code: code,
        source: source,
        reference: reference,
        text: text,
        done: true,
      );
    });

/// Finds the references of slips that were attached like any other picture, so
/// that a search finds them. Goes on with those that are added later.
class SlipReferences {
  SlipReferences(this._ledger, this._files);

  final Ledger _ledger;
  final AttachmentFiles _files;
  Future<void>? _work;
  bool _again = false;

  StreamSubscription<Object?> start() {
    _find();
    return _ledger.db
        .tableUpdates(TableUpdateQuery.onTable(_ledger.db.attachments))
        .listen((_) => _find());
  }

  void _find() {
    if (_work != null) {
      _again = true;
      return;
    }
    _again = false;
    _work = _ledger.readReferences(_read).catchError((_) {}).whenComplete(() {
      _work = null;
      if (_again) _find();
    });
  }

  Future<SlipReference?> _read(String file) async {
    try {
      final code = SlipCode.best(await _files.codes(file));
      return code is PaidCode ? SlipReference(code.reference) : null;
    } on Object {
      // It must not keep the others from being read.
      return null;
    }
  }
}

/// What a saved picture says about its slip: nothing for any other picture.
/// Read from the picture each time, so it is there for entries of older
/// versions and out of a backup as well.
final savedSlipProvider = FutureProvider.autoDispose
    .family<({PaidCode? code, SlipSource? source}), String>((ref, file) async {
      final ledger = ref.watch(ledgerProvider);
      final code = SlipCode.best(
        await ref.watch(attachmentFilesProvider).codes(file),
      );
      if (!ref.mounted) return (code: null, source: null);
      // Or it would go and come back with the keyboard.
      ref.keepAlive();
      if (code is PaidCode) return (code: code, source: null);
      return (
        code: null,
        source: SlipSource.of(name: await ledger.slipName(file)),
      );
    });

/// What is known by now about [slip]. Null when its picture is not one of
/// [attached] any more, as the entry may be about something else.
SlipReading? readingOf(
  WidgetRef ref,
  SlipRow? slip,
  List<NewAttachment> attached,
) => slip == null || !attached.any((a) => a.file == slip.file)
    ? null
    : ref.read(slipReadingProvider(slip)).value;

extension on SlipText {
  /// Without a day that is still to come, which must have been misread. One
  /// more is fine: the slip may be from where it is already tomorrow.
  SlipText until(Day today) =>
      at == null || Day.of(at!).number <= today.plusDays(1).number
      ? this
      : SlipText(amount: amount, fee: fee);
}
