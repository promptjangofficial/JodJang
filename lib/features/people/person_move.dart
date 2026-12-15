import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/parrot_stage.dart';
import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/amount_field.dart';
import '../../ui/panel.dart';
import '../../ui/save_bar.dart';
import '../../ui/toast.dart';
import '../entry/entry_parts.dart';
import 'people.dart';

/// Writes down money lent to [person], borrowed from them, or paid back.
void showPersonMove(BuildContext context, Person person, PersonMove move) =>
    showPanel<void>(context, (_) => PersonMoveForm(person: person, move: move));

class PersonMoveForm extends ConsumerStatefulWidget {
  const PersonMoveForm({super.key, required this.person, required this.move});

  final Person person;
  final PersonMove move;

  @override
  ConsumerState<PersonMoveForm> createState() => _PersonMoveFormState();
}

class _PersonMoveFormState extends ConsumerState<PersonMoveForm> {
  // Paying everything back is the most likely, so it is there already.
  late final _amount = TextEditingController(
    text: switch (widget.person.owedBack(widget.move)) {
      final owed when owed.isZero => '',
      final owed => owed.digits.replaceAll(',', ''),
    },
  );
  final _note = TextEditingController();
  String? _wallet;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  /// The person as they are now: an undo may have changed them since the
  /// form was opened.
  Person get _person =>
      ref
          .read(peopleProvider)
          .value
          ?.where((p) => p.id == widget.person.id)
          .firstOrNull ??
      widget.person;

  Future<void> _save(Money amount, String walletId) async {
    if (_saving) return;
    _saving = true;
    final s = Strings.of(context);
    final person = _person;
    final move = widget.move;
    final ledger = ref.read(ledgerProvider);
    final stage = ParrotStage.maybeOf(context);
    final name = person.row.name;
    final what = switch (move) {
      PersonMove.lend => s.personLentNote(name),
      PersonMove.borrow => s.personBorrowedNote(name),
      PersonMove.gotBack => s.personGotBackNote(name),
      PersonMove.payBack => s.personPaidBackNote(name),
    };
    final extra = _note.text.trim();
    final note = extra.isEmpty ? what : s.personNoteWith(what, extra);
    // Interest that comes in has a category of its own from the start.
    final interestCategory = move == PersonMove.gotBack
        ? ref
              .read(categoriesProvider(EntryKind.income))
              .where((c) => c.seedKey == 'interest')
              .firstOrNull
              ?.id
        : null;
    final drafts = person.drafts(
      move,
      amount,
      walletId: walletId,
      at: DateTime.now(),
      note: note,
      interestNote: s.interestOf(note),
      interestCategoryId: interestCategory,
    );
    final List<String> ids;
    try {
      ids = await ledger.addEntries(drafts);
    } on Object {
      _saving = false;
      showToast(s.saveFailed);
      return;
    }
    if (!mounted) return;
    Navigator.pop(context);
    move.kind.isIn ? stage?.carry(to: walletId) : stage?.carry(from: walletId);
    showToast(
      '${s.saved}  ${baht(context, amount)}',
      action: s.undo,
      onAction: () => ledger.deleteEntries(ids),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    // Kept open, so that they are there when it is saved.
    ref.watch(categoriesProvider(EntryKind.income));
    ref.listen(peopleProvider, (_, now) {
      final route = ModalRoute.of(context);
      if (now.value?.every((p) => p.id != widget.person.id) ?? false) {
        if (route != null && route.isActive) {
          Navigator.of(context).removeRoute(route);
        }
      }
    });
    final person = ref.watch(
      peopleProvider.select(
        (all) =>
            all.value?.where((p) => p.id == widget.person.id).firstOrNull ??
            widget.person,
      ),
    );
    final move = widget.move;
    final small = context.type.bodySmall;
    final amount = Money.tryParse(_amount.text) ?? Money.zero;
    final shown = ref.watch(walletsProvider);
    // Where money with them went last time, while that wallet is in use.
    final wallet =
        _wallet ??
        shown.where((w) => w.id == person.lastWalletId).firstOrNull?.id ??
        shown.firstOrNull?.id;
    final wallets = [
      for (final w in ref.watch(allWalletsProvider).value ?? const <Wallet>[])
        if (!w.row.hidden || w.id == wallet) w,
    ];
    final owed = person.owedBack(move);
    final extra = move.back && !owed.isZero && amount.satang > owed.satang
        ? amount - owed
        : Money.zero;

    Widget inset(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.m),
      child: child,
    );
    return Column(
      children: [
        PanelHeader(
          title: moveName(s, person, move),
          onClose: () => Navigator.pop(context),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: Space.s),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                inset(Text(person.row.name, style: context.type.titleMedium)),
                inset(
                  Text(
                    person.settled
                        ? standing(s, person)
                        : '${standing(s, person)} ${baht(context, person.owed.abs)}',
                    style: small,
                  ),
                ),
                const SizedBox(height: Space.s),
                inset(
                  AmountField(
                    controller: _amount,
                    autofocus: owed.isZero,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                if (!extra.isZero) ...[
                  const SizedBox(height: Space.xs),
                  inset(
                    Text(s.personExtra(baht(context, extra)), style: small),
                  ),
                ],
                const SizedBox(height: Space.m),
                inset(Text(s.note, style: small)),
                const SizedBox(height: Space.xs),
                inset(
                  TextField(
                    controller: _note,
                    maxLength: 200,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(counterText: ''),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Space.m,
                    Space.m,
                    Space.m,
                    Space.xs,
                  ),
                  child: Text(
                    move.kind.isIn ? s.personInto : s.payFrom,
                    style: small,
                  ),
                ),
                WalletPicker(
                  wallets: wallets,
                  transfer: false,
                  from: wallet,
                  to: null,
                  onFrom: (id) => setState(() => _wallet = id),
                  onTo: (_) {},
                ),
              ],
            ),
          ),
        ),
        SaveBar(
          onSave: amount.satang > 0 && wallet != null
              ? () => _save(amount, wallet)
              : null,
        ),
      ],
    );
  }
}
