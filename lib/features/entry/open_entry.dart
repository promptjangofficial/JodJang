import 'package:flutter/material.dart';

import '../../data/ledger.dart';
import '../../money/entry_kind.dart';
import '../../ui/panel.dart';
import '../wallets/fix_balance.dart';
import 'entry_form.dart';

typedef OpenEntry = void Function({EntryKind kind, Entry? entry});

/// Lets a page with an entry form beside it take over opening entries.
class EntryPlace extends InheritedWidget {
  const EntryPlace({
    super.key,
    required this.open,
    required this.onDeleted,
    required super.child,
  });

  final OpenEntry open;

  /// Entries that were deleted elsewhere. The form may be showing one.
  final ValueChanged<Set<String>> onDeleted;

  @override
  bool updateShouldNotify(EntryPlace old) => false;
}

/// Opens the form for a new entry, or for [entry] when it should be changed.
void openEntry(
  BuildContext context, {
  EntryKind kind = EntryKind.expense,
  Entry? entry,
}) {
  if (entry != null && (entry.row.kind.isCorrection || entry.row.kind.isDebt)) {
    return showCorrection(context, entry);
  }
  final place = context.getInheritedWidgetOfExactType<EntryPlace>();
  if (place != null) {
    place.open(kind: kind, entry: entry);
  } else {
    showEntryPanel(context, kind: kind, entry: entry);
  }
}

void showEntryPanel(
  BuildContext context, {
  EntryKind kind = EntryKind.expense,
  Entry? entry,
  String? wallet,
}) {
  showPanel<void>(
    context,
    (context) => EntryForm(
      kind: kind,
      entry: entry,
      wallet: wallet,
      onClose: () => Navigator.pop(context),
      onDone: () => Navigator.pop(context),
    ),
  );
}
