import 'package:flutter/widgets.dart';

/// Whether things may move. Off when the user chose less movement here or in
/// the system: everything then changes at once or with a short fade.
abstract final class Effects {
  static bool motionOf(BuildContext context) =>
      !MediaQuery.disableAnimationsOf(context);

  /// A duration that is nothing when things should not move.
  static Duration span(BuildContext context, Duration d) =>
      motionOf(context) ? d : Duration.zero;
}
