import 'package:flutter/material.dart';

import '../features/history/history_screen.dart';
import '../features/home/home_data.dart';
import '../features/home/home_screen.dart';
import '../features/settings/settings.dart';
import '../features/settings/settings_screen.dart';
import '../features/wallets/wallets_screen.dart';
import '../l10n/gen/strings.dart';
import '../theme/tokens.dart';
import '../ui/glass.dart';

/// The four places in the app and the add button. A floating bar on a phone,
/// a rail at the side on a tablet.
class AppFrame extends StatefulWidget {
  const AppFrame({
    super.key,
    required this.data,
    required this.settings,
    this.onAdd,
  });

  final HomeData data;
  final Settings settings;

  /// Null hides the add button.
  final VoidCallback? onAdd;

  @override
  State<AppFrame> createState() => _AppFrameState();
}

class _AppFrameState extends State<AppFrame> {
  int _place = 0;

  static const _icons = [
    (Icons.layers_outlined, Icons.layers),
    (Icons.notes_rounded, Icons.notes_rounded),
    (Icons.account_balance_wallet_outlined, Icons.account_balance_wallet),
    (Icons.tune_rounded, Icons.tune_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final labels = [s.navHome, s.navHistory, s.navWallets, s.navSettings];
    final items = [
      for (final (i, label) in labels.indexed)
        _NavItem(
          icon: i == _place ? _icons[i].$2 : _icons[i].$1,
          label: label,
          selected: i == _place,
          onTap: () => setState(() => _place = i),
        ),
    ];
    final add = widget.onAdd == null
        ? null
        : _AddButton(label: s.addEntry, onTap: widget.onAdd!);
    final media = MediaQuery.of(context);
    final rail = media.size.width >= Breakpoints.rail;

    final page = AnimatedSwitcher(
      duration: media.disableAnimations ? Duration.zero : Motion.quick,
      switchInCurve: Motion.curve,
      child: KeyedSubtree(
        key: ValueKey(_place),
        child: switch (_place) {
          0 => HomeScreen(data: widget.data),
          1 => HistoryScreen(data: widget.data),
          2 => WalletsScreen(data: widget.data),
          _ => ListenableBuilder(
            listenable: widget.settings,
            builder: (_, _) => SettingsScreen(settings: widget.settings),
          ),
        },
      ),
    );

    if (rail) {
      return Scaffold(
        body: Row(
          children: [
            SizedBox(
              width: 96 + media.padding.left,
              child: SafeArea(
                right: false,
                child: Column(
                  children: [
                    const SizedBox(height: Space.l),
                    ?add,
                    if (add != null) const SizedBox(height: Space.l),
                    for (final item in items)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: Space.xs),
                        child: SizedBox(width: 80, height: 64, child: item),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(child: page),
          ],
        ),
      );
    }

    const barHeight = 64.0;
    final barSpace = barHeight + Space.m;
    return Scaffold(
      body: Stack(
        children: [
          // Pages scroll under the bar but can always be scrolled clear of it.
          Positioned.fill(
            child: MediaQuery(
              data: media.copyWith(
                padding: media.padding.copyWith(
                  bottom: media.padding.bottom + barSpace,
                ),
              ),
              child: page,
            ),
          ),
          Positioned(
            left: Space.m,
            right: Space.m,
            bottom: media.padding.bottom + Space.s,
            height: barHeight,
            child: Row(
              children: [
                Expanded(
                  child: Glass(
                    radius: barHeight / 2,
                    child: Row(
                      children: [for (final i in items) Expanded(child: i)],
                    ),
                  ),
                ),
                if (add != null) ...[const SizedBox(width: Space.s), add],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? context.colors.light : context.colors.textSoft;
    return Semantics(
      selected: selected,
      button: true,
      child: InkResponse(
        onTap: onTap,
        radius: 40,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: color),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: MediaQuery.textScalerOf(context)
                  .clamp(maxScaleFactor: 1.2),
              style: context.type.labelMedium!.copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }
}

/// The one main action, so the one thing that is solid light.
class _AddButton extends StatelessWidget {
  const _AddButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: label,
      child: SizedBox.square(
        dimension: 64,
        child: Material(
          color: c.light,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            splashColor: c.ground.withValues(alpha: 0.12),
            child: Icon(Icons.add_rounded, size: 32, color: c.ground),
          ),
        ),
      ),
    );
  }
}
