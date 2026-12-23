import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'press.dart';
import 'toast.dart';

/// Opens something to fill in: the whole screen on a phone, a card in the
/// middle on anything wider. It rises from where the thumb is.
Future<T?> showPanel<T>(
  BuildContext context,
  WidgetBuilder builder, {
  double maxHeight = 760,
}) {
  final still = MediaQuery.disableAnimationsOf(context);
  // With a key of its own it stays as it is, with all that was typed, when the
  // window changes from one way of showing it to the other.
  final inside = Builder(key: GlobalKey(), builder: builder);
  return Navigator.of(context).push(
    PageRouteBuilder<T>(
      opaque: false,
      barrierDismissible: true,
      barrierColor: AppColors.night.bg.withValues(alpha: 0.55),
      transitionDuration: still ? Duration.zero : Motion.move,
      reverseTransitionDuration: still ? Duration.zero : Motion.quick,
      pageBuilder: (context, _, _) {
        final size = MediaQuery.sizeOf(context);
        if (size.width < Breakpoints.rail) {
          return Scaffold(body: inside);
        }
        return Center(
          child: Padding(
            padding:
                MediaQuery.viewInsetsOf(context) +
                MediaQuery.paddingOf(context) +
                const EdgeInsets.all(Space.m),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 460, maxHeight: maxHeight),
              // The padding above already made room for all of these.
              child: MediaQuery(
                data: MediaQuery.of(context)
                    .removeViewInsets(removeBottom: true)
                    .removePadding(
                      removeLeft: true,
                      removeTop: true,
                      removeRight: true,
                      removeBottom: true,
                    ),
                // It has the colour of the page, so without a line around it
                // nobody sees where it ends.
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(Corner.l),
                  ),
                  foregroundDecoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(Corner.l),
                    border: Border.all(
                      color: context.colors.border,
                      width: 1.5,
                    ),
                  ),
                  child: PanelToasts(child: Scaffold(body: inside)),
                ),
              ),
            ),
          ),
        );
      },
      transitionsBuilder: (context, animation, _, child) {
        final curved = animation.drive(CurveTween(curve: Motion.curve));
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: curved.drive(
              Tween(begin: const Offset(0, 0.08), end: Offset.zero),
            ),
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
      left: Space.m,
      right: Space.m,
    ),
    child: SizedBox(
      height: 48,
      child: Row(
        children: [
          if (onClose != null)
            RoundButton(
              label: MaterialLocalizations.of(context).closeButtonTooltip,
              onTap: onClose!,
              icon: closeIcon,
            ),
          if (onClose != null) const SizedBox(width: 12),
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

/// A small round button with only an icon.
class RoundButton extends StatelessWidget {
  const RoundButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;

  /// On a card this should be the page.
  final Color? color;

  /// Read out, and shown when held.
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    excludeFromSemantics: true,
    child: Press(
      label: label,
      style: PressStyle.wave,
      color: color ?? context.colors.surface,
      radius: 21,
      onTap: onTap,
      child: SizedBox.square(dimension: 42, child: Icon(icon, size: 21)),
    ),
  );
}
