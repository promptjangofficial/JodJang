import 'package:flutter/widgets.dart';

/// Whether blur and moving light are drawn. Everything must look finished
/// with effects off, because that is what slow devices see.
class Effects extends InheritedWidget {
  const Effects({super.key, required this.full, required super.child});

  final bool full;

  static bool of(BuildContext context) {
    final full =
        context.dependOnInheritedWidgetOfExactType<Effects>()?.full ?? false;
    return full;
  }

  /// Like [of], but also off when the user asked the system for less motion.
  static bool motionOf(BuildContext context) =>
      of(context) && !MediaQuery.disableAnimationsOf(context);

  @override
  bool updateShouldNotify(Effects oldWidget) => full != oldWidget.full;
}
