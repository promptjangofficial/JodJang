import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/pictures.dart';
import '../../data/entry_filter.dart';
import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/amount_row.dart';
import '../../ui/card.dart';
import '../../ui/chip.dart';
import '../../ui/empty.dart';
import '../../ui/names.dart';
import '../../ui/page_list.dart';
import '../../ui/panel.dart';
import '../../ui/toast.dart';
import '../../ui/wheel.dart';
import '../history/entry_list.dart';
import '../home/scene.dart';
import 'person_editor.dart';
import 'person_move.dart';
import 'split_form.dart';

/// Everyone money was lent to or borrowed from, each as a card of its own.
class PeopleTab extends ConsumerWidget {
  const PeopleTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final people = ref.watch(peopleProvider).value;
    if (people == null) return const SizedBox.shrink();
    return CardPage(
      wide: [
        if (people.isEmpty)
          FlatCard(
            child: Empty(
              picture: 'person',
              title: s.peopleEmptyTitle,
              body: s.peopleEmptyBody,
            ),
          ),
      ],
      cards: [
        for (final p in people)
          PersonHold(
            key: ValueKey(p.id),
            person: p,
            child: FlatCard(
              onTap: () => showPerson(context, p.id),
              child: PersonSummary(p),
            ),
          ),
        AddCard(label: s.splitBill, onTap: () => showSplit(context)),
        AddCard(label: s.addPerson, onTap: () => showPersonEditor(context)),
      ],
    );
  }
}

/// Which way it stands between the user and [p].
String standing(Strings s, Person p) => p.owed.satang > 0
    ? s.personOwesYou
    : p.owed.isNegative
    ? s.personYouOwe
    : s.personSettled;

/// What can be done with [p], what is most likely first.
List<PersonMove> movesOf(Person p) => p.owed.satang > 0
    ? const [PersonMove.gotBack, PersonMove.lend]
    : p.owed.isNegative
    ? const [PersonMove.payBack, PersonMove.borrow]
    : const [PersonMove.lend, PersonMove.borrow];

String moveName(Strings s, Person p, PersonMove move) => switch (move) {
  PersonMove.lend => p.owed.satang > 0 ? s.personLendMore : s.personLend,
  PersonMove.borrow => p.owed.isNegative ? s.personBorrowMore : s.personBorrow,
  PersonMove.gotBack => s.personGotBack,
  PersonMove.payBack => s.personPayBack,
};

/// Pictures from `lib/art/pictures.dart`.
String movePicture(PersonMove move) => switch (move) {
  PersonMove.lend => 'cash',
  PersonMove.borrow => 'loan',
  PersonMove.gotBack => 'undo',
  PersonMove.payBack => 'payOff',
};

/// A person in a line: who, which way it stands, and how much.
class PersonSummary extends ConsumerWidget {
  const PersonSummary(this.person, {super.key});

  final Person person;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final today = ref.watch(todayProvider);
    return AmountRow(
      mark: const Art('person', size: 42, tinted: true),
      title: person.row.name,
      detail: [
        standing(s, person),
        if (person.lastDay case final day?) s.dayName(day, today),
      ].join(', '),
      amount: Amount(person.owed.abs),
    );
  }
}

/// Opens a wheel with what can be done with a person when [child] is held.
class PersonHold extends ConsumerWidget {
  const PersonHold({super.key, required this.person, required this.child});

  final Person person;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    return WheelHold(
      title: person.row.name,
      picture: 'person',
      actions: [
        WheelAction(
          picture: 'edit',
          label: s.editItem,
          onChosen: () => showPersonEditor(context, person: person),
        ),
        for (final move in movesOf(person))
          WheelAction(
            picture: movePicture(move),
            label: moveName(s, person, move),
            onChosen: () => showPersonMove(context, person, move),
          ),
        WheelAction(
          picture: 'bin',
          label: s.delete,
          onChosen: () => removePerson(context, ref, person),
        ),
      ],
      child: child,
    );
  }
}

/// Deletes a person, with a way back. The money that moved stays. False when
/// that could not be saved.
Future<bool> removePerson(
  BuildContext context,
  WidgetRef ref,
  Person person,
) async {
  final s = Strings.of(context);
  final ledger = ref.read(ledgerProvider);
  final id = person.id;
  try {
    await ledger.deletePerson(id);
  } on Object {
    showToast(s.saveFailed);
    return false;
  }
  showToast(
    s.personRemoved,
    action: s.undo,
    onAction: () => ledger.restorePerson(id),
  );
  return true;
}

void showPerson(BuildContext context, String id) =>
    showPanel<void>(context, (_) => PersonPage(id: id));

/// One person: how it stands, and all money that went between them.
class PersonPage extends ConsumerWidget {
  const PersonPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    // Once they are deleted, so is their page.
    ref.listen(peopleProvider, (before, now) {
      final route = ModalRoute.of(context);
      final was = before?.value?.any((p) => p.id == id) ?? false;
      if (was && (now.value?.every((p) => p.id != id) ?? false)) {
        if (route != null && route.isActive) {
          Navigator.of(context).removeRoute(route);
        }
      }
    });
    final person = ref
        .watch(peopleProvider)
        .value
        ?.where((p) => p.id == id)
        .firstOrNull;
    if (person == null) return const SizedBox.shrink();
    return Column(
      children: [
        PanelHeader(
          title: person.row.name,
          onClose: () => Navigator.pop(context),
          actions: [
            RoundButton(
              label: s.editPerson,
              onTap: () => showPersonEditor(context, person: person),
              icon: Icons.edit_outlined,
            ),
          ],
        ),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: EntryList(
              filter: EntryFilter(personId: id),
              head: _PersonHead(person),
              empty: Empty(
                picture: 'person',
                title: s.personNothingTitle,
                body: s.personNothingBody,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PersonHead extends StatelessWidget {
  const _PersonHead(this.person);

  final Person person;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final small = context.type.bodySmall;
    final opening = Money(person.row.opening);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FlatCard(
          child: Row(
            children: [
              const Art('person', size: 56, tinted: true),
              const SizedBox(width: Space.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(standing(s, person), style: small),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: CountedAmount(
                        person.owed.abs,
                        style: context.type.headlineMedium,
                      ),
                    ),
                    if (!opening.isZero)
                      Text(
                        opening.isNegative
                            ? s.personBeforeYouOwed(baht(context, -opening))
                            : s.personBeforeTheyOwed(baht(context, opening)),
                        style: small,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Space.s),
        ChipLine(
          edge: 0,
          children: [
            for (final move in movesOf(person))
              ChoiceTile(
                picture: movePicture(move),
                label: moveName(s, person, move),
                onTap: () => showPersonMove(context, person, move),
              ),
            ChoiceTile(
              picture: 'split',
              label: s.splitBill,
              onTap: () => showSplit(context, personId: person.id),
            ),
          ],
        ),
      ],
    );
  }
}
