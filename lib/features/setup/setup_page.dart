import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/marks.dart';
import '../../art/parrot.dart';
import '../../art/pictures.dart';
import '../../data/wallet_brand.dart';
import '../../data/wallet_type.dart';
import '../../l10n/gen/strings.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount_field.dart';
import '../../ui/card.dart';
import '../../ui/effects.dart';
import '../../ui/empty.dart';
import '../../ui/names.dart';
import '../../ui/page_list.dart';
import '../../ui/panel.dart';
import '../../ui/picture_grid.dart';
import '../../ui/save_bar.dart';
import '../../ui/tabs.dart';
import '../../ui/toast.dart';
import '../settings/settings.dart';
import '../settings/settings_cards.dart';

/// One question of the setup.
typedef _Step = ({
  String title,
  String body,
  ParrotPose pose,
  List<Widget> cards,

  /// Whether the user can go on.
  bool ready,
});

/// What the very first start asks, one thing at a time. Everything already
/// has an answer, so going straight through is fine. The wallets are written
/// at the end, all at once: whoever leaves halfway starts again cleanly.
class SetupPage extends ConsumerStatefulWidget {
  const SetupPage({super.key});

  @override
  ConsumerState<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends ConsumerState<SetupPage> {
  /// Cards come later: what is on them is owed, which is another question.
  static final _brands = [
    for (final b in WalletBrand.values)
      if (b.type != WalletType.credit) b,
  ];

  int _step = 0;
  bool _saving = false;

  /// The ready-made wallet. Its name is in the language files.
  bool _cash = true;
  final _cashAmount = TextEditingController();

  /// The others that were chosen.
  final _chosen = <WalletBrand>{};

  /// Kept when a wallet is taken off again, in case that was a slip.
  late final _amounts = {
    for (final brand in _brands) brand: TextEditingController(),
  };

  @override
  void dispose() {
    _cashAmount.dispose();
    for (final amount in _amounts.values) {
      amount.dispose();
    }
    super.dispose();
  }

  void _go(int step) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _step = step);
  }

  static Money _read(TextEditingController amount) =>
      Money.tryParse(amount.text) ?? Money.zero;

  Future<void> _finish() async {
    if (_saving) return;
    _saving = true;
    final s = Strings.of(context);
    final ledger = ref.read(ledgerProvider);
    final settings = ref.read(settingsProvider.notifier);
    try {
      // The app takes the place of this page then.
      await settings.finishSetup(
        () => ledger.startWith(
          cash: _cash ? _read(_cashAmount) : null,
          wallets: [
            for (final brand in _brands)
              if (_chosen.contains(brand))
                (
                  name: brand.title,
                  type: brand.type,
                  opening: _read(_amounts[brand]!),
                  brand: brand,
                ),
          ],
        ),
      );
    } on Object {
      _saving = false;
      showToast(s.saveFailed);
    }
  }

  List<_Step> _steps(Strings s) => [
    (
      title: s.setupHello,
      body: s.setupHelloBody,
      pose: ParrotPose.talking,
      cards: const [LanguageCard(asDevice: false)],
      ready: true,
    ),
    (
      title: s.setupWallets,
      body: s.setupWalletsBody,
      pose: ParrotPose.looking,
      cards: _wallets(s),
      ready: _cash || _chosen.isNotEmpty,
    ),
    (
      title: s.setupLast,
      body: s.setupLastBody,
      pose: ParrotPose.perched,
      cards: const [ThemeCard(), LockCard()],
      ready: true,
    ),
  ];

  List<Widget> _wallets(Strings s) => [
    PictureGrid(
      edge: 0,
      children: [
        PictureChoice(
          picture: walletTypePicture(WalletType.cash),
          label: s.typeCash,
          selected: _cash,
          onTap: () => setState(() => _cash = !_cash),
        ),
        for (final brand in _brands)
          PictureChoice(
            picture: markOf(brand),
            label: brand.title,
            selected: _chosen.contains(brand),
            onTap: () => setState(
              () => _chosen.contains(brand)
                  ? _chosen.remove(brand)
                  : _chosen.add(brand),
            ),
          ),
      ],
    ),
    if (_cash || _chosen.isNotEmpty)
      FlatCard(
        title: s.walletBalance,
        child: Column(
          children: [
            if (_cash)
              _AmountLine(
                key: const ValueKey('cash'),
                picture: walletTypePicture(WalletType.cash),
                name: s.typeCash,
                amount: _cashAmount,
              ),
            for (final brand in _brands)
              if (_chosen.contains(brand))
                _AmountLine(
                  key: ValueKey(brand),
                  picture: markOf(brand),
                  name: brand.title,
                  amount: _amounts[brand]!,
                ),
          ],
        ),
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final steps = _steps(s);
    final step = steps[_step];
    final last = _step == steps.length - 1;
    final size = MediaQuery.sizeOf(context);
    final beside = size.width >= Breakpoints.twoPane && size.height >= 480;

    final head = _Head(step: step, large: beside);
    final page = LayoutBuilder(
      // Each step starts at its top.
      key: ValueKey(_step),
      builder: (context, box) => SingleChildScrollView(
        // Level with the parrot beside it. Not centred, or the choices would
        // move under the finger when one of them adds a line.
        padding: const EdgeInsets.all(Space.m)
            .copyWith(top: beside ? box.maxHeight * 0.2 : Space.m),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!beside) ...[head, const SizedBox(height: Space.l)],
            for (final (i, card) in step.cards.indexed)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : CardPage.gap),
                child: card,
              ),
          ],
        ),
      ),
    );

    final questions = Column(
      children: [
        _Top(
          step: _step,
          count: steps.length,
          label: s.setupStep(_step + 1, steps.length),
          onBack: _step == 0 ? null : () => _go(_step - 1),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: Effects.span(context, Motion.move),
            switchInCurve: Motion.curve,
            transitionBuilder: slideIn,
            layoutBuilder: (current, old) =>
                Stack(fit: StackFit.expand, children: [...old, ?current]),
            child: page,
          ),
        ),
        SaveBar(
          label: last ? s.setupStart : s.setupNext,
          onSave: !step.ready
              ? null
              : last
              ? _finish
              : () => _go(_step + 1),
        ),
      ],
    );

    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && _step > 0) _go(_step - 1);
      },
      child: Scaffold(
        body: SafeArea(
          top: false,
          bottom: false,
          child: beside
              ? Row(
                  children: [
                    Expanded(
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(Space.xl),
                          child: head,
                        ),
                      ),
                    ),
                    Expanded(child: questions),
                  ],
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: questions,
                  ),
                ),
        ),
      ),
    );
  }
}

/// The way back, and how far along this is.
class _Top extends StatelessWidget {
  const _Top({
    required this.step,
    required this.count,
    required this.label,
    required this.onBack,
  });

  final int step;
  final int count;

  /// Read out instead of the line.
  final String label;

  /// Null on the first step.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      Space.m,
      MediaQuery.paddingOf(context).top + Space.s,
      Space.m,
      0,
    ),
    child: SizedBox(
      height: 48,
      child: Row(
        children: [
          if (onBack case final onBack?) ...[
            RoundButton(
              icon: Icons.arrow_back_rounded,
              label: MaterialLocalizations.of(context).backButtonTooltip,
              onTap: onBack,
            ),
            const SizedBox(width: Space.m),
          ],
          Expanded(
            child: Semantics(
              label: label,
              child: ProgressLine((step + 1) / count),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The parrot with the question of this step.
class _Head extends StatelessWidget {
  const _Head({required this.step, required this.large});

  final _Step step;

  /// Beside the answers instead of above them.
  final bool large;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      PerchedParrot(
        size: large ? 220 : 120,
        width: large ? 260 : 150,
        pose: step.pose,
      ),
      const SizedBox(height: Space.m),
      Text(
        step.title,
        textAlign: TextAlign.center,
        style: context.type.headlineMedium,
      ),
      const SizedBox(height: Space.xs),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Text(
          step.body,
          textAlign: TextAlign.center,
          style: context.type.bodyLarge!.copyWith(
            color: context.colors.textSoft,
          ),
        ),
      ),
    ],
  );
}

/// A chosen wallet and what is in it.
class _AmountLine extends StatelessWidget {
  const _AmountLine({
    super.key,
    required this.picture,
    required this.name,
    required this.amount,
  });

  final String picture;
  final String name;
  final TextEditingController amount;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.xs),
      child: Row(
        children: [
          Art(picture, size: 36, tinted: true),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.titleMedium,
            ),
          ),
          const SizedBox(width: Space.s),
          Expanded(
            flex: 3,
            // On a card, a field has the colour of the page.
            child: Theme(
              data: Theme.of(context).copyWith(
                inputDecorationTheme: Theme.of(context).inputDecorationTheme
                    .copyWith(fillColor: c.bg),
              ),
              child: Semantics(
                label: name,
                child: AmountField(controller: amount),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
