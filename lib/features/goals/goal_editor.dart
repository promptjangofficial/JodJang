import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/pictures.dart';
import '../../data/day.dart';
import '../../data/goal.dart';
import '../../data/goal_kind.dart';
import '../../data/ledger.dart';
import '../../data/wallet_type.dart';
import '../../l10n/gen/strings.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount_field.dart';
import '../../ui/chip.dart';
import '../../ui/names.dart';
import '../../ui/panel.dart';
import '../../ui/press.dart';
import '../../ui/save_bar.dart';
import '../../ui/toast.dart';
import 'goals.dart';

/// The longest name a goal can have.
const goalNameLength = 100;

const _goalPictures = [
  'star',
  'flight',
  'home',
  'car',
  'school',
  'health',
  'family',
  'gift',
  'savings',
  'other',
];

const _wishPictures = [
  'gift',
  'phone',
  'computer',
  'game',
  'bag',
  'bike',
  'car',
  'tools',
  'music',
  'book',
  'sport',
  'flight',
  'other',
];

/// Adds a goal, or a [wish], or changes [goal].
Future<void> showGoalEditor(
  BuildContext context, {
  bool wish = false,
  Goal? goal,
}) => showPanel<void>(
  context,
  (_) => GoalEditor(wish: goal?.isWish ?? wish, goal: goal),
);

class GoalEditor extends ConsumerStatefulWidget {
  const GoalEditor({super.key, required this.wish, this.goal});

  final bool wish;
  final Goal? goal;

  @override
  ConsumerState<GoalEditor> createState() => _GoalEditorState();
}

class _GoalEditorState extends ConsumerState<GoalEditor> {
  late final _name = TextEditingController(text: widget.goal?.row.name);
  late final _target = TextEditingController(text: _typed(widget.goal?.target));
  // What a wallet holds is not set aside by hand.
  late final _saved = TextEditingController(
    text: _typed(widget.goal?.wallet == null ? widget.goal?.saved : null),
  );
  late String _icon = widget.goal?.row.icon ?? _pictures.first;
  // A finished goal does not count its wallet, but has it back once it is
  // open again.
  late String? _wallet = (widget.goal?.done ?? false)
      ? widget.goal?.row.walletId
      : widget.goal?.wallet?.id;
  late Day? _due = widget.goal?.due;
  bool _saving = false;

  List<String> get _pictures => widget.wish ? _wishPictures : _goalPictures;

  static String _typed(Money? money) =>
      money == null || money.isZero ? '' : money.digits.replaceAll(',', '');

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    _saved.dispose();
    super.dispose();
  }

  Money get _targetNow => Money.tryParse(_target.text) ?? Money.zero;

  bool get _ready => _name.text.trim().isNotEmpty && !_targetNow.isZero;

  Future<void> _save(String? walletId) async {
    if (_saving) return;
    _saving = true;
    final s = Strings.of(context);
    final ledger = ref.read(ledgerProvider);
    final draft = GoalDraft(
      kind: widget.wish ? GoalKind.wish : GoalKind.saving,
      name: _name.text,
      icon: _icon,
      target: _targetNow,
      saved: Money.tryParse(_saved.text) ?? Money.zero,
      walletId: walletId,
      due: _due,
    );
    try {
      if (widget.goal case final old?) {
        await ledger.changeGoal(old.id, draft);
      } else {
        await ledger.addGoal(draft);
      }
      if (mounted) Navigator.pop(context);
    } on Object {
      _saving = false;
      showToast(s.saveFailed);
    }
  }

  Future<void> _remove(Goal goal) async {
    if (_saving) return;
    _saving = true;
    if (!await removeGoal(context, ref, goal)) {
      _saving = false;
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _pickDay() async {
    final today = ref.read(todayProvider);
    final shown = _due ?? today.plusDays(180);
    final first = shown.number < today.number ? shown : today;
    final last = DateTime(today.date.year + 50, 12, 31);
    final day = await showDatePicker(
      context: context,
      initialDate: shown.date,
      firstDate: first.date,
      lastDate: shown.date.isAfter(last) ? shown.date : last,
    );
    if (day != null && mounted) setState(() => _due = Day.of(day));
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.colors;
    final soft = context.type.bodySmall;
    final old = widget.goal;
    final wish = widget.wish;
    // A wallet is kept for one open goal only.
    final taken = {
      for (final g in ref.watch(goalsProvider) ?? const <Goal>[])
        if (!g.done && g.id != old?.id) g.wallet?.id,
    };
    final wallets = [
      for (final w in ref.watch(allWalletsProvider).value ?? const <Wallet>[])
        if (w.id == _wallet ||
            (!w.row.hidden &&
                w.row.type != WalletType.credit &&
                !taken.contains(w.id)))
          w,
    ];
    final chosen = wallets.where((w) => w.id == _wallet).firstOrNull;
    Widget inset(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.m),
      child: child,
    );
    Widget label(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.m, Space.xs),
      child: Text(text, style: soft),
    );
    return Column(
      children: [
        PanelHeader(
          title: old == null
              ? (wish ? s.addWish : s.addGoal)
              : (wish ? s.editWish : s.editGoal),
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
            padding: const EdgeInsets.only(bottom: Space.m),
            children: [
              label(wish ? s.wishName : s.goalName),
              inset(
                TextField(
                  controller: _name,
                  autofocus: old == null,
                  maxLength: goalNameLength,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: wish ? s.wishNameHint : s.goalNameHint,
                  ),
                ),
              ),
              label(wish ? s.wishPrice : s.goalAmount),
              inset(
                AmountField(
                  controller: _target,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              label(s.goalWhen),
              ChipLine(
                children: [
                  ChoiceTile(
                    label: s.goalAnyTime,
                    selected: _due == null,
                    onTap: () => setState(() => _due = null),
                  ),
                  ChoiceTile(
                    icon: Icons.calendar_today_rounded,
                    label: switch (_due) {
                      final due? => s.dateName(due, ref.watch(todayProvider)),
                      null => s.chooseDay,
                    },
                    selected: _due != null,
                    onTap: _pickDay,
                  ),
                ],
              ),
              label(s.goalWhere),
              ChipLine(
                children: [
                  ChoiceTile(
                    picture: 'payExtra',
                    label: s.goalAside,
                    selected: chosen == null,
                    onTap: () => setState(() => _wallet = null),
                  ),
                  for (final w in wallets)
                    ChoiceTile(
                      picture: walletPicture(w.row.type),
                      label: s.wallet(w.row),
                      selected: w.id == chosen?.id,
                      onTap: () => setState(() => _wallet = w.id),
                    ),
                ],
              ),
              const SizedBox(height: Space.xs),
              inset(
                Text(
                  chosen == null
                      ? s.goalByHand
                      : s.goalInWallet(s.wallet(chosen.row)),
                  style: soft,
                ),
              ),
              if (chosen == null) ...[
                label(s.goalSoFar),
                inset(
                  AmountField(
                    controller: _saved,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
              label(s.icon),
              inset(
                Wrap(
                  spacing: Space.s,
                  runSpacing: Space.s,
                  children: [
                    for (final key in _pictures)
                      Press(
                        label: key,
                        selected: key == _icon,
                        color: key == _icon ? c.coralSoft : c.surface,
                        border: key == _icon
                            ? c.coral
                            : c.coral.withValues(alpha: 0),
                        onTap: () => setState(() => _icon = key),
                        child: SizedBox.square(
                          dimension: 56,
                          child: Center(child: Art(key, size: 36)),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SaveBar(onSave: _ready ? () => _save(chosen?.id) : null),
      ],
    );
  }
}
