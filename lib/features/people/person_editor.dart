import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount_field.dart';
import '../../ui/chip.dart';
import '../../ui/panel.dart';
import '../../ui/save_bar.dart';
import '../../ui/toast.dart';
import 'people.dart';

/// The longest name a person can have.
const personNameLength = 100;

/// Adds someone, or changes [person]. Someone new is given back, and their
/// page opens unless [open] is false.
Future<String?> showPersonEditor(
  BuildContext context, {
  Person? person,
  bool open = true,
}) =>
    showPanel<String>(context, (_) => PersonEditor(person: person, open: open));

class PersonEditor extends ConsumerStatefulWidget {
  const PersonEditor({super.key, this.person, this.open = true});

  final Person? person;
  final bool open;

  @override
  ConsumerState<PersonEditor> createState() => _PersonEditorState();
}

/// Which way it stood before the app.
enum _Before { none, theyOwe, iOwe }

class _PersonEditorState extends ConsumerState<PersonEditor> {
  late final Money _opening = Money(widget.person?.row.opening ?? 0);
  late final _name = TextEditingController(text: widget.person?.row.name);
  late final _amount = TextEditingController(
    text: _opening.isZero ? '' : _opening.abs.digits.replaceAll(',', ''),
  );
  late _Before _before = _opening.isZero
      ? _Before.none
      : _opening.isNegative
      ? _Before.iOwe
      : _Before.theyOwe;
  final _amountFocus = FocusNode();
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _amountFocus.dispose();
    super.dispose();
  }

  Money get _openingNow {
    final amount = Money.tryParse(_amount.text) ?? Money.zero;
    return switch (_before) {
      _Before.none => Money.zero,
      _Before.theyOwe => amount,
      _Before.iOwe => -amount,
    };
  }

  bool get _ready =>
      _name.text.trim().isNotEmpty &&
      (_before == _Before.none || !_openingNow.isZero);

  Future<void> _save() async {
    if (_saving) return;
    _saving = true;
    final s = Strings.of(context);
    final ledger = ref.read(ledgerProvider);
    final old = widget.person;
    try {
      if (old == null) {
        final id = await ledger.addPerson(_name.text, opening: _openingNow);
        if (!mounted) return;
        Navigator.pop(context, id);
        if (widget.open) showPerson(context, id);
      } else {
        await ledger.changePerson(old.id, _name.text, opening: _openingNow);
        if (mounted) Navigator.pop(context);
      }
    } on Object {
      _saving = false;
      showToast(s.saveFailed);
    }
  }

  Future<void> _remove(Person person) async {
    if (_saving) return;
    _saving = true;
    final gone = await removePerson(context, ref, person);
    if (!gone) {
      _saving = false;
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final soft = context.type.bodySmall;
    final old = widget.person;
    return Column(
      children: [
        PanelHeader(
          title: old == null ? s.addPerson : s.editPerson,
          onClose: () => Navigator.pop(context),
          actions: [
            if (old != null)
              RoundButton(
                label: s.delete,
                onTap: () => _remove(old),
                icon: Icons.delete_outline_rounded,
              ),
          ],
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: Space.m),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.m),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(s.personName, style: soft),
                    const SizedBox(height: Space.xs),
                    TextField(
                      controller: _name,
                      autofocus: old == null,
                      maxLength: personNameLength,
                      textCapitalization: TextCapitalization.words,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(counterText: ''),
                    ),
                    const SizedBox(height: Space.m),
                    Text(s.personBefore, style: soft),
                    const SizedBox(height: Space.xs),
                  ],
                ),
              ),
              ChipLine(
                children: [
                  for (final (before, label) in [
                    (_Before.none, s.personBeforeNone),
                    (_Before.theyOwe, s.personBeforeTheyOwe),
                    (_Before.iOwe, s.personBeforeIOwe),
                  ])
                    ChoiceTile(
                      label: label,
                      selected: _before == before,
                      onTap: () {
                        setState(() => _before = before);
                        if (before != _Before.none) _amountFocus.requestFocus();
                      },
                    ),
                ],
              ),
              if (_before != _Before.none)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Space.m,
                    Space.s,
                    Space.m,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AmountField(
                        controller: _amount,
                        focusNode: _amountFocus,
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: Space.xs),
                      Text(s.personBeforeNote, style: soft),
                    ],
                  ),
                ),
            ],
          ),
        ),
        SaveBar(onSave: _ready ? _save : null),
      ],
    );
  }
}
