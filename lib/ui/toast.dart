import 'package:flutter/material.dart';

import '../shell/app_frame.dart';
import '../theme/tokens.dart';

/// Given to the app, so a message outlives the page that caused it.
final toastKey = GlobalKey<ScaffoldMessengerState>();

/// A short message at the bottom, above the dock, with at most one action.
void showToast(String text, {String? action, VoidCallback? onAction}) {
  final messenger = toastKey.currentState;
  if (messenger == null) return;
  final phone = MediaQuery.sizeOf(messenger.context).width < Breakpoints.rail;
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        duration: const Duration(seconds: 4),
        persist: false,
        width: phone ? null : 420,
        margin: phone
            ? const EdgeInsets.fromLTRB(
                Space.m,
                0,
                Space.m,
                AppFrame.dockSpace + Space.s,
              )
            : null,
        action: action == null
            ? null
            : SnackBarAction(label: action, onPressed: onAction!),
      ),
    );
}
