import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'card.dart';

/// Opens something to fill in: the whole screen on a phone, a card in the
/// middle on anything wider. It rises from where the thumb is.
Future<T?> showPanel<T>(
  BuildContext context,
  WidgetBuilder builder, {
  double maxHeight = 760,
}) {
  final still = MediaQuery.disableAnimationsOf(context);
  return Navigator.of(context).push(
    PageRouteBuilder<T>(
      opaque: false,
      barrierDismissible: true,
      barrierColor: context.colors.ground.withValues(alpha: 0.72),
      transitionDuration: still ? Duration.zero : Motion.move,
      reverseTransitionDuration: still ? Duration.zero : Motion.quick,
      pageBuilder: (context, _, _) {
        final size = MediaQuery.sizeOf(context);
        if (size.width < Breakpoints.rail) {
          return Scaffold(body: Builder(builder: builder));
        }
        return Center(
          child: Padding(
            padding:
                MediaQuery.viewInsetsOf(context) +
                MediaQuery.paddingOf(context) +
                const EdgeInsets.all(Space.m),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 460, maxHeight: maxHeight),
              child: MediaQuery.removeViewInsets(
                context: context,
                removeBottom: true,
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  removeBottom: true,
                  child: OnyxCard(
                    padding: EdgeInsets.zero,
                    child: ScaffoldMessenger(
                      child: Scaffold(
                        backgroundColor: context.colors.slab.withValues(
                          alpha: 0,
                        ),
                        body: Builder(builder: builder),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      transitionsBuilder: (context, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Motion.curve,
          reverseCurve: Curves.easeIn,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, 0.08),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    ),
  );
}

/// The line at the top of a panel or a page: close or back, what this is, and
/// at most a few small actions.
class PanelHeader extends StatelessWidget {
  const PanelHeader({
    super.key,
    this.title,
    this.actions = const [],
    this.onClose,
    this.closeIcon = Icons.close_rounded,
  });

  final String? title;
  final List<Widget> actions;

  /// Null leaves out the button.
  final VoidCallback? onClose;
  final IconData closeIcon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
      top: MediaQuery.paddingOf(context).top + Space.s,
      left: onClose == null ? Space.m : Space.xs,
      right: Space.xs,
    ),
    child: SizedBox(
      height: 48,
      child: Row(
        children: [
          if (onClose != null)
            IconButton(
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              onPressed: onClose,
              icon: Icon(closeIcon),
            ),
          Expanded(
            child: Text(
              title ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.titleLarge,
            ),
          ),
          ...actions,
        ],
      ),
    ),
  );
}
