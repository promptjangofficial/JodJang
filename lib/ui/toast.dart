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
  final width = MediaQuery.sizeOf(messenger.context).width;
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
            ? const EdgeInsets.fromLTRB(
                Space.m,
                0,
                Space.m,
                AppFrame.dockSpace + Space.s,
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
    ..showSnackBar(bar(const EdgeInsets.all(Space.m)));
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
