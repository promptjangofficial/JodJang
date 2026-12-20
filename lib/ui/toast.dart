import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../shell/app_frame.dart';
import '../theme/tokens.dart';

/// Given to the app, so a message outlives the page that caused it.
final toastKey = GlobalKey<ScaffoldMessengerState>();

/// A short message at the bottom, above the dock, with at most one action.
/// While a panel shows as a card it shows there too, because the dimmed
/// screen behind the card would hide it.
void showToast(String text, {String? action, VoidCallback? onAction}) {
  final messenger = toastKey.currentState;
  if (messenger == null) return;
  final panel = PanelToasts._top();
  final Size(:width, :height) = MediaQuery.sizeOf(messenger.context);
  final high = ToastsOnTop._active;
  final phone = width < Breakpoints.rail;
  void act() {
    // Taking something back once is enough: the other copy goes too.
    if (panel != null && panel.mounted) panel.hideCurrentSnackBar();
    messenger.hideCurrentSnackBar();
    onAction!();
  }

  SnackBar bar(EdgeInsets margin) => SnackBar(
    content: Text(text),
    // Long enough to think about taking something back.
    duration: Duration(seconds: action == null ? 4 : 7),
    persist: false,
    margin: margin,
    action: action == null
        ? null
        : SnackBarAction(label: action, onPressed: act),
  );

  messenger
    ..clearSnackBars()
    ..showSnackBar(
      bar(
        phone
            ? EdgeInsets.fromLTRB(
                Space.m,
                0,
                Space.m,
                high
                    ? math.max(
                        0,
                        height -
                            MediaQuery.paddingOf(messenger.context).top -
                            MediaQuery.viewInsetsOf(messenger.context).bottom -
                            ToastsOnTop._end,
                      )
                    : AppFrame.dockSpace + Space.s,
              )
            // Beside the dock, so it never covers the keypad on the right.
            : EdgeInsets.fromLTRB(
                AppFrame.railSpace + Space.m,
                0,
                width - AppFrame.railSpace - Space.m - 420,
                Space.m,
              ),
      ),
    );
  panel
    ?..clearSnackBars()
    ..showSnackBar(
      bar(switch (panel.context.size) {
        final size? when high => EdgeInsets.fromLTRB(
          Space.m,
          0,
          Space.m,
          math.max(0, size.height - ToastsOnTop._end),
        ),
        _ => const EdgeInsets.all(Space.m),
      }),
    );
}

/// While this is in front and [on], messages come at the top. For a form that
/// is needed again at once, so that they do not cover its keypad.
class ToastsOnTop extends StatefulWidget {
  const ToastsOnTop({super.key, required this.on, required this.child});

  final bool on;
  final Widget child;

  static final _open = <_ToastsOnTopState>[];

  /// Where they end: below the title and the kinds of entry.
  static const double _end = 124;

  static bool get _active =>
      _open.any((t) => t.widget.on && (t._route?.isCurrent ?? false));

  @override
  State<ToastsOnTop> createState() => _ToastsOnTopState();
}

class _ToastsOnTopState extends State<ToastsOnTop> {
  ModalRoute<Object?>? _route;

  @override
  void initState() {
    super.initState();
    ToastsOnTop._open.add(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  @override
  void dispose() {
    ToastsOnTop._open.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// A panel's own place for short messages, used when it shows as a card.
class PanelToasts extends StatefulWidget {
  const PanelToasts({super.key, required this.child});

  final Widget child;

  static final _open = <_PanelToastsState>[];

  /// The messages of the panel on top, if a panel is on top.
  static ScaffoldMessengerState? _top() {
    for (final panel in _open.reversed) {
      if (panel._route?.isCurrent ?? false) return panel._key.currentState;
    }
    return null;
  }

  @override
  State<PanelToasts> createState() => _PanelToastsState();
}

class _PanelToastsState extends State<PanelToasts> {
  final _key = GlobalKey<ScaffoldMessengerState>();
  ModalRoute<Object?>? _route;

  @override
  void initState() {
    super.initState();
    PanelToasts._open.add(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  @override
  void dispose() {
    PanelToasts._open.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ScaffoldMessenger(key: _key, child: widget.child);
}
