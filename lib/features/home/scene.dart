import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/jar.dart';
import '../../art/landscape.dart';
import '../../art/parrot_stage.dart';
import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/card.dart';
import '../../ui/effects.dart';
import '../../ui/names.dart';
import '../../ui/press.dart';
import '../settings/settings.dart';
import '../wallets/manage_wallet.dart';
import '../wallets/wallet_editor.dart';
import '../wallets/wallet_page.dart';

/// The part of the day the scene shows. Looked at again when the app comes
/// back and when anything on the page changes.
final dayPartProvider = Provider.autoDispose<DayPart>((ref) {
  ref.watch(totalProvider);
  return DayPart.at(DateTime.now().hour);
});

/// Everything there is, as a place: the total in the sky, the parrot on its
/// branch, and a shelf with a jar of coins for every wallet.
class HomeScene extends ConsumerStatefulWidget {
  const HomeScene({super.key});

  /// The branch, as a perch for the parrot.
  static const branch = 'branch';

  @override
  ConsumerState<HomeScene> createState() => _HomeSceneState();
}

class _HomeSceneState extends ConsumerState<HomeScene>
    with SingleTickerProviderStateMixin {
  late final _rise = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_rise.value > 0 || _rise.isAnimating) return;
    Effects.motionOf(context) ? _rise.forward() : _rise.value = 1;
  }

  @override
  void dispose() {
    _rise.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final part = ref.watch(dayPartProvider);
    final sky = part.colors;
    final hidden = ref.watch(settingsProvider).hideAmounts;
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final shelf = 34 + 14 * scale * 2;
    return ClipRRect(
      borderRadius: BorderRadius.circular(FlatCard.radius),
      child: SizedBox(
        height: 296 + shelf + (scale - 1) * 30,
        child: Stack(
          children: [
            Positioned.fill(
              bottom: shelf - 20,
              child: Landscape(
                part: part,
                rise: CurvedAnimation(parent: _rise, curve: Motion.curve),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              top: 16,
              child: Align(
                alignment: Alignment.topLeft,
                child: Tooltip(
                  message: hidden ? s.showAmounts : s.hideAmounts,
                  child: Press(
                    onTap: () => ref
                        .read(settingsProvider.notifier)
                        .setHideAmounts(!hidden),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                s.allWallets,
                                style: context.type.labelLarge!.copyWith(
                                  color: sky.text,
                                ),
                              ),
                            ),
                            const SizedBox(width: Space.s),
                            Icon(
                              hidden
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              size: 18,
                              color: sky.text,
                            ),
                          ],
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: CountedAmount(
                            ref.watch(totalProvider),
                            style: context.type.displayLarge!.copyWith(
                              color: sky.text,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 0,
              top: 196 + (scale - 1) * 30,
              width: 150,
              height: 34,
              child: Perch(
                name: HomeScene.branch,
                size: 116,
                along: 0.46,
                child: CustomPaint(
                  painter: _BranchPainter(night: part == .night),
                ),
              ),
            ),
            Positioned(left: 0, right: 0, bottom: 0, child: _Shelf(shelf)),
          ],
        ),
      ),
    );
  }
}

/// An amount that counts to its new value instead of jumping there.
class CountedAmount extends StatelessWidget {
  const CountedAmount(this.money, {super.key, this.style});

  final Money money;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: IntTween(end: money.satang),
    duration: Effects.span(context, Motion.long),
    curve: Motion.curve,
    builder: (_, satang, _) => Amount(Money(satang), style: style),
  );
}

/// A branch growing in from the right.
class _BranchPainter extends CustomPainter {
  const _BranchPainter({required this.night});

  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final wood = Paint()
      ..color = Dye.woodDeep
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawPath(
        Path()
          ..moveTo(w + 8, 14)
          ..quadraticBezierTo(w * 0.6, 2, w * 0.14, 4.5),
        wood,
      )
      ..drawPath(
        Path()
          ..moveTo(w * 0.8, 8)
          ..quadraticBezierTo(w * 0.72, 18, w * 0.62, 24),
        wood..strokeWidth = 5,
      );
    void leaf(Offset at, double turn, double long, Color color) {
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(turn)
        ..drawPath(
          Path()
            ..quadraticBezierTo(long * 0.5, -long * 0.42, long, 0)
            ..quadraticBezierTo(long * 0.5, long * 0.42, 0, 0),
          Paint()..color = color,
        )
        ..restore();
    }

    final light = night ? Dye.leafDeep : Dye.leaf;
    leaf(Offset(w * 0.16, 4), 3.5, 24, light);
    leaf(Offset(w * 0.18, 5), 2.5, 22, Dye.leafDeep);
    leaf(Offset(w * 0.62, 24), 2.2, 24, light);
    leaf(Offset(w * 0.64, 23), 1.1, 20, Dye.leafDeep);
    leaf(Offset(w * 0.9, 8), -1.1, 24, light);
  }

  @override
  bool shouldRepaint(_BranchPainter old) => old.night != night;
}

/// The jars, with their names and balances on the front of the shelf.
class _Shelf extends ConsumerWidget {
  const _Shelf(this.height);

  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final c = context.colors;
    final wallets = ref.watch(walletsProvider);
    final most = wallets.fold(
      1,
      (most, w) => w.balance.satang > most ? w.balance.satang : most,
    );
    const jar = 54.0;
    return LayoutBuilder(
      builder: (context, box) {
        final slots = wallets.length + (wallets.length < 5 ? 1 : 0);
        final room = (box.maxWidth - 16) / slots;
        final width = room.clamp(64.0, 118.0);
        Widget slot({
          required Widget jar,
          required Widget name,
          required Widget below,
          required VoidCallback onTap,
        }) => SizedBox(
          width: width,
          child: Press(
            onTap: onTap,
            radius: Corner.s,
            child: Column(
              children: [
                SizedBox(height: 54 * Jar.shape, child: jar),
                SizedBox(
                  height: height - 2,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(3, 16, 3, 0),
                    child: Column(
                      children: [
                        FittedBox(fit: BoxFit.scaleDown, child: name),
                        FittedBox(fit: BoxFit.scaleDown, child: below),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        return Stack(
          alignment: Alignment.bottomCenter,
          children: [
            Positioned.fill(
              top: 54 * Jar.shape - 3,
              child: ColoredBox(
                color: c.surface,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Container(height: 10, color: Dye.wood),
                ),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: box.maxWidth - 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final (i, w) in wallets.indexed)
                      WalletHold(
                        key: ValueKey(w.id),
                        wallet: w,
                        child: slot(
                          onTap: () => openWallet(context, w.id),
                          jar: Jar(
                            key: ValueKey(w.id),
                            id: w.id,
                            width: jar,
                            level: w.balance.satang / most,
                            lid: jarLids[i % jarLids.length],
                            picture: walletPicture(w.row.type),
                            glass: ref.watch(dayPartProvider).colors.glass,
                          ),
                          name: Text(
                            s.wallet(w.row),
                            style: context.type.labelMedium,
                          ),
                          below: CountedAmount(
                            w.balance,
                            style: context.type.labelMedium!.copyWith(
                              color: w.balance.isNegative
                                  ? c.expense
                                  : c.textSoft,
                            ),
                          ),
                        ),
                      ),
                    if (wallets.length < 5)
                      slot(
                        onTap: () => showWalletEditor(context),
                        jar: const _NewJar(width: jar),
                        name: Text(
                          s.addWallet,
                          style: context.type.labelMedium!.copyWith(
                            color: c.textSoft,
                          ),
                        ),
                        below: const SizedBox.shrink(),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Room for one more jar.
class _NewJar extends StatelessWidget {
  const _NewJar({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: 0.75,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Jar(level: 0, lid: Dye.cream, width: width),
        Positioned(
          top: width * 0.55,
          child: const Icon(Icons.add_rounded, color: Dye.slate, size: 26),
        ),
      ],
    ),
  );
}

/// Opens the page of one wallet.
void openWallet(BuildContext context, String id) =>
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => WalletPage(id: id)));

/// How full a wallet's jar is next to the fullest one, and its lid.
({double level, Color lid}) jarOf(Wallet wallet, List<Wallet> wallets) {
  final most = wallets.fold(
    1,
    (most, w) => w.balance.satang > most ? w.balance.satang : most,
  );
  final i = wallets.indexWhere((w) => w.id == wallet.id);
  return (
    level: i < 0 ? 0 : wallet.balance.satang / most,
    lid: i < 0 ? Dye.slate : jarLids[i % jarLids.length],
  );
}
