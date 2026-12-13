import 'package:flutter/material.dart';

import '../money/entry_kind.dart';

/// Every colour in Onyx. Widgets read colours from here and never write their
/// own, so a later theme only has to supply another [OnyxColors].
@immutable
class OnyxColors extends ThemeExtension<OnyxColors> {
  const OnyxColors({
    required this.ground,
    required this.slab,
    required this.raised,
    required this.light,
    required this.text,
    required this.textSoft,
    required this.income,
    required this.expense,
    required this.transfer,
    required this.warning,
  });

  /// Polished black stone, white light. Money colours are named after the
  /// gemstones they come from: jade, carnelian, moonstone, citrine.
  static const onyx = OnyxColors(
    ground: Color(0xFF000000),
    slab: Color(0xFF0E0F10),
    raised: Color(0xFF1A1C1E),
    light: Color(0xFFFFFFFF),
    text: Color(0xFFF2F4F5),
    textSoft: Color(0xFF9BA1A6),
    income: Color(0xFF6FDCA9),
    expense: Color(0xFFFF8F7A),
    transfer: Color(0xFFA9BEFF),
    warning: Color(0xFFF0C35A),
  );

  /// The screen itself. True black, so OLED pixels are off.
  final Color ground;

  /// A solid surface lying on the ground.
  final Color slab;

  /// A surface lying on a slab, such as a selected item.
  final Color raised;

  /// The light that falls on the stone. Always used with transparency, except
  /// for the one main action on a screen.
  final Color light;
  final Color text;
  final Color textSoft;
  final Color income;
  final Color expense;
  final Color transfer;
  final Color warning;

  Color kind(EntryKind kind) => switch (kind) {
    EntryKind.expense => expense,
    EntryKind.income => income,
    EntryKind.transfer => transfer,
  };

  @override
  OnyxColors copyWith({
    Color? ground,
    Color? slab,
    Color? raised,
    Color? light,
    Color? text,
    Color? textSoft,
    Color? income,
    Color? expense,
    Color? transfer,
    Color? warning,
  }) => OnyxColors(
    ground: ground ?? this.ground,
    slab: slab ?? this.slab,
    raised: raised ?? this.raised,
    light: light ?? this.light,
    text: text ?? this.text,
    textSoft: textSoft ?? this.textSoft,
    income: income ?? this.income,
    expense: expense ?? this.expense,
    transfer: transfer ?? this.transfer,
    warning: warning ?? this.warning,
  );

  @override
  OnyxColors lerp(OnyxColors? other, double t) {
    if (other == null) return this;
    return OnyxColors(
      ground: Color.lerp(ground, other.ground, t)!,
      slab: Color.lerp(slab, other.slab, t)!,
      raised: Color.lerp(raised, other.raised, t)!,
      light: Color.lerp(light, other.light, t)!,
      text: Color.lerp(text, other.text, t)!,
      textSoft: Color.lerp(textSoft, other.textSoft, t)!,
      income: Color.lerp(income, other.income, t)!,
      expense: Color.lerp(expense, other.expense, t)!,
      transfer: Color.lerp(transfer, other.transfer, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
    );
  }
}

/// Distances. Content sits on [edge] from the side of the screen.
abstract final class Space {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 16;
  static const double l = 24;
  static const double xl = 40;
  static const double edge = 20;
}

/// How long things take. Short, because the app is opened many times a day.
abstract final class Motion {
  static const quick = Duration(milliseconds: 160);
  static const move = Duration(milliseconds: 280);
  static const sweep = Duration(milliseconds: 1400);
  static const curve = Curves.easeOutCubic;
}

/// Window widths where the layout changes.
abstract final class Breakpoints {
  /// From here the bottom bar becomes a side rail.
  static const double rail = 600;

  /// From here two panes fit side by side.
  static const double twoPane = 900;
}

extension OnyxContext on BuildContext {
  OnyxColors get colors => Theme.of(this).extension<OnyxColors>()!;
  TextTheme get type => Theme.of(this).textTheme;
}
