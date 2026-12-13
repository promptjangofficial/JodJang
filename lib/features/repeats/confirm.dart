import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/parrot_stage.dart';
import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../state/providers.dart';
import '../../ui/amount.dart';
import '../../ui/toast.dart';

/// Writes down what came back as an entry. [after] is how long something
/// still covers the jars. False when it could not be saved.
Future<bool> confirmRepeat(
  BuildContext context,
  WidgetRef ref,
  Repeat repeat,
  EntryDraft draft, {
  Duration after = Duration.zero,
}) async {
  final s = Strings.of(context);
  final ledger = ref.read(ledgerProvider);
  final stage = ParrotStage.maybeOf(context);
  final amount = baht(context, draft.amount);
  final String? id;
  try {
    id = await ledger.confirmRepeat(repeat, draft);
  } on Object {
    showToast(s.saveFailed);
    return false;
  }
  // A second tap: the first one did it already.
  if (id == null) return true;
  stage?.carry(
    from: draft.kind == EntryKind.income ? null : draft.walletId,
    to: switch (draft.kind) {
      EntryKind.income => draft.walletId,
      EntryKind.transfer => draft.toWalletId,
      _ => null,
    },
    after: after,
  );
  showToast(
    '${s.saved}  $amount',
    action: s.undo,
    onAction: () => ledger.reopenRepeat(repeat, entryId: id),
  );
  return true;
}

/// Leaves it out this time. False when that could not be saved.
Future<bool> skipRepeat(
  BuildContext context,
  WidgetRef ref,
  Repeat repeat,
) async {
  final s = Strings.of(context);
  final ledger = ref.read(ledgerProvider);
  try {
    if (!await ledger.skipRepeat(repeat)) return true;
  } on Object {
    showToast(s.saveFailed);
    return false;
  }
  showToast(
    s.skipped,
    action: s.undo,
    onAction: () => ledger.reopenRepeat(repeat),
  );
  return true;
}

/// Ends what comes back, with a way back. The entries it made stay. False
/// when that could not be saved.
Future<bool> removeRepeat(
  BuildContext context,
  WidgetRef ref,
  String id,
) async {
  final s = Strings.of(context);
  final ledger = ref.read(ledgerProvider);
  try {
    await ledger.deleteRepeat(id);
  } on Object {
    showToast(s.saveFailed);
    return false;
  }
  showToast(
    s.recurringRemoved,
    action: s.undo,
    onAction: () => ledger.restoreRepeat(id),
  );
  return true;
}
