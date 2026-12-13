import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/parrot.dart';
import '../../l10n/gen/strings.dart';
import '../../theme/tokens.dart';
import '../../ui/big_button.dart';
import '../../ui/empty.dart';
import 'lock.dart';

/// Shows the app, or the lock in front of it. What was open stays as it was,
/// but cannot be seen, heard or touched meanwhile.
class LockGate extends ConsumerStatefulWidget {
  const LockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<LockGate> createState() => _LockGateState();
}

class _LockGateState extends ConsumerState<LockGate> {
  /// Nothing behind the lock is even built before it was open once.
  late bool _opened = !ref.read(lockProvider);

  @override
  Widget build(BuildContext context) {
    final locked = ref.watch(lockProvider);
    if (!locked) _opened = true;
    ref.listen(lockProvider, (_, now) {
      if (now) FocusManager.instance.primaryFocus?.unfocus();
    });
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_opened)
          Offstage(
            offstage: locked,
            child: TickerMode(
              enabled: !locked,
              child: ExcludeFocus(excluding: locked, child: widget.child),
            ),
          ),
        if (locked) const _LockPage(),
      ],
    );
  }
}

class _LockPage extends ConsumerStatefulWidget {
  const _LockPage();

  @override
  ConsumerState<_LockPage> createState() => _LockPageState();
}

class _LockPageState extends ConsumerState<_LockPage> {
  late final AppLifecycleListener _life;

  /// Asks by itself once each time the user comes. After a no there is the
  /// button, or Android's page would come back for ever.
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      onResume: _askOnce,
      onHide: () {
        // Android's own page hides the app as well.
        if (!ref.read(lockProvider.notifier).asking) _asked = false;
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final life = WidgetsBinding.instance.lifecycleState;
      if (life == null || life == AppLifecycleState.resumed) _askOnce();
    });
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  void _askOnce() {
    if (_asked || !mounted) return;
    _asked = true;
    _unlock();
  }

  void _unlock() =>
      ref.read(lockProvider.notifier).unlock(Strings.of(context).unlockTitle);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Material(
      color: context.colors.bg,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Space.l),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(
                    child: PerchedParrot(
                      size: 150,
                      width: 150,
                      pose: ParrotPose.sleeping,
                    ),
                  ),
                  const SizedBox(height: Space.l),
                  Text(
                    s.locked,
                    textAlign: TextAlign.center,
                    style: context.type.headlineMedium,
                  ),
                  const SizedBox(height: Space.l),
                  BigButton(label: s.unlock, onTap: _unlock),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
