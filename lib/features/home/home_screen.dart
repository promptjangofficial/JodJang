import 'package:flutter/material.dart';

import '../../l10n/gen/strings.dart';
import '../../money/money.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/empty.dart';
import '../../ui/strata.dart';
import '../history/entry_tile.dart';
import '../wallets/wallet_tile.dart';
import 'home_data.dart';

/// The stone, what went out, the wallets and the latest entries. On a wide
/// screen the latest entries move into a pane of their own.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.data});

  final HomeData data;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth >= Breakpoints.twoPane;
      final inset = MediaQuery.paddingOf(context);
      final bottom = SizedBox(height: inset.bottom + Space.l);
      if (!wide) {
        return ListView(
          padding: EdgeInsets.zero,
          children: [
            _Stone(data: data),
            _Section(child: _Spent(data: data)),
            if (data.wallets.isNotEmpty) _Section(child: _Wallets(data: data)),
            _Section(child: _Latest(data: data)),
            bottom,
          ],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 6,
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _Stone(data: data, height: 380),
                _Section(child: _Spent(data: data)),
                if (data.wallets.isNotEmpty)
                  _Section(child: _Wallets(data: data)),
                bottom,
              ],
            ),
          ),
          Expanded(
            flex: 5,
            child: ListView(
              padding: EdgeInsets.only(top: inset.top + Space.s),
              children: [
                _Section(child: _Latest(data: data)),
                bottom,
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _Section extends StatelessWidget {
  const _Section({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Space.edge, Space.l, Space.edge, 0),
    child: child,
  );
}

class _Stone extends StatelessWidget {
  const _Stone({required this.data, this.height = 340});

  final HomeData data;
  final double height;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return SizedBox(
      height: height + top,
      child: Stack(
        children: [
          Positioned.fill(
            top: top + 112,
            child: Strata(
              shares: [
                for (final w in data.wallets) w.balance.satang.toDouble(),
              ],
            ),
          ),
          Positioned(
            left: Space.edge,
            right: Space.edge,
            top: top + Space.l,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  Strings.of(context).allWallets,
                  style: context.type.bodyLarge!.copyWith(
                    color: context.colors.textSoft,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Amount(data.total, style: context.type.displayLarge),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Spent extends StatelessWidget {
  const _Spent({required this.data});

  final HomeData data;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Row(
      children: [
        Expanded(
          child: _Figure(label: s.spentToday, money: data.spentToday),
        ),
        const SizedBox(width: Space.m),
        Expanded(
          child: _Figure(label: s.spentThisMonth, money: data.spentThisMonth),
        ),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.money});

  final String label;
  final Money money;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: context.type.bodySmall),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Amount(money, style: context.type.titleLarge),
      ),
    ],
  );
}

class _Wallets extends StatelessWidget {
  const _Wallets({required this.data});

  final HomeData data;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _Heading(Strings.of(context).wallets),
      for (final (i, w) in data.wallets.indexed) WalletTile(w, band: i),
    ],
  );
}

class _Latest extends StatelessWidget {
  const _Latest({required this.data});

  final HomeData data;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    if (data.entries.isEmpty) {
      return Empty(title: s.noEntriesTitle, body: s.noEntriesBody);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Heading(s.latest),
        for (final e in data.entries.take(8)) EntryTile(e),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Space.xs),
    child: Text(text, style: context.type.titleLarge),
  );
}
