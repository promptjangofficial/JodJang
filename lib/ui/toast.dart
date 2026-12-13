import 'package:flutter/material.dart';

import '../shell/app_frame.dart';
import '../theme/tokens.dart';

/// Given to the app, so a message outlives the page that caused it.
final toastKey = GlobalKey<ScaffoldMessengerState>();

/// A short message at the bottom, above the dock, with at most one action.
void showToast(String text, {String? action, VoidCallback? onAction}) {
  final messenger = toastKey.currentState;
  if (messenger == null) return;
  final width = MediaQuery.sizeOf(messenger.context).width;
  final phone = width < Breakpoints.rail;
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        // Long enough to think about taking something back.
        duration: Duration(seconds: action == null ? 4 : 7),
        persist: false,
        margin: phone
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
        action: action == null
            ? null
            : SnackBarAction(label: action, onPressed: onAction!),
      ),
    );
}
