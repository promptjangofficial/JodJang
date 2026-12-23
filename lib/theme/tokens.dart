import 'package:flutter/material.dart';

import '../money/entry_kind.dart';

/// Every colour of the interface. Widgets read colours from here and never
/// write their own, so a later theme only has to supply another [AppColors].
///
/// The values are those of promptjang.com: navy and coral, flat, in a light
/// and a dark scheme. Drawings have their own colours in [Dye].
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.dark,
    required this.bg,
    required this.surface,
    required this.border,
    required this.main,
    required this.text,
    required this.textSoft,
    required this.coral,
    required this.coralSoft,
    required this.coralStrong,
    required this.onCoral,
    required this.income,
    required this.expense,
    required this.transfer,
    required this.tints,
  });

  static const light = AppColors(
    dark: false,
    bg: Color(0xFFF8FAFC),
    surface: Color(0xFFEEF2F6),
    border: Color(0xFFE2E8F0),
    main: Color(0xFF1E293B),
    text: Color(0xFF1E293B),
    textSoft: Color(0xFF5B6B81),
    coral: Color(0xFFFF6B4A),
    coralSoft: Color(0xFFFFE4DC),
    coralStrong: Color(0xFFC73E22),
    onCoral: Color(0xFF1E293B),
    income: Color(0xFF1F6F9F),
    expense: Color(0xFFC73E22),
    transfer: Color(0xFF5B6B81),
    tints: Tints(
      coral: Color(0xFFFFD5CA),
      yellow: Color(0xFFFFE7AE),
      sky: Color(0xFFC8E6F7),
      leaf: Color(0xFFC6EADA),
    ),
  );

  static const night = AppColors(
    dark: true,
    bg: Color(0xFF0B0F17),
    surface: Color(0xFF131A26),
    border: Color(0xFF2E3D54),
    main: Color(0xFF26354A),
    text: Color(0xFFE6EBF2),
    textSoft: Color(0xFF94A3B8),
    coral: Color(0xFFFF6B4A),
    coralSoft: Color(0xFF3A1F1A),
    coralStrong: Color(0xFFFF8A70),
    onCoral: Color(0xFF0B0F17),
    income: Color(0xFF6CC3EE),
    expense: Color(0xFFFF8A70),
    transfer: Color(0xFF94A3B8),
    tints: Tints(
      coral: Color(0xFF4A2B26),
      yellow: Color(0xFF4A3D22),
      sky: Color(0xFF21455C),
      leaf: Color(0xFF214A3D),
    ),
  );

  final bool dark;

  /// The page itself. Also what lies on a [surface], such as a field or a
  /// choice on a card.
  final Color bg;

  /// Cards, the dock, keys.
  final Color surface;
  final Color border;

  /// Large flat shapes. Too dim for text on the dark page.
  final Color main;
  final Color text;
  final Color textSoft;

  /// The accent: the one main action, and what is chosen.
  final Color coral;

  /// Behind something chosen.
  final Color coralSoft;

  /// Coral for small text, which needs more contrast.
  final Color coralStrong;

  /// Text and icons on coral.
  final Color onCoral;
  final Color income;
  final Color expense;
  final Color transfer;

  /// Behind drawings.
  final Tints tints;

  Color kind(EntryKind kind) => switch (kind) {
    EntryKind.expense => expense,
    EntryKind.income => income,
    EntryKind.transfer ||
    EntryKind.correctionUp ||
    EntryKind.correctionDown ||
    EntryKind.debtIn ||
    EntryKind.debtOut => transfer,
  };

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null || identical(this, other)) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      dark: t < 0.5 ? dark : other.dark,
      bg: mix(bg, other.bg),
      surface: mix(surface, other.surface),
      border: mix(border, other.border),
      main: mix(main, other.main),
      text: mix(text, other.text),
      textSoft: mix(textSoft, other.textSoft),
      coral: mix(coral, other.coral),
      coralSoft: mix(coralSoft, other.coralSoft),
      coralStrong: mix(coralStrong, other.coralStrong),
      onCoral: mix(onCoral, other.onCoral),
      income: mix(income, other.income),
      expense: mix(expense, other.expense),
      transfer: mix(transfer, other.transfer),
      tints: Tints(
        coral: mix(tints.coral, other.tints.coral),
        yellow: mix(tints.yellow, other.tints.yellow),
        sky: mix(tints.sky, other.tints.sky),
        leaf: mix(tints.leaf, other.tints.leaf),
      ),
    );
  }
}

/// Quiet colours behind drawings.
@immutable
class Tints {
  const Tints({
    required this.coral,
    required this.yellow,
    required this.sky,
    required this.leaf,
  });

  final Color coral;
  final Color yellow;
  final Color sky;
  final Color leaf;
}

/// The colours drawings are made of: those of the parrot, and a few more for
/// leaves, wood and paper. The same in every theme.
abstract final class Dye {
  static const coral = Color(0xFFFF6B4A);
  static const coralDeep = Color(0xFFE5553A);
  static const yellow = Color(0xFFFFC857);
  static const orange = Color(0xFFFFA41B);
  static const sky = Color(0xFF5BB8E8);
  static const blue = Color(0xFF3A8FC4);

  /// Glass on a light page.
  static const paleSky = Color(0xFFB9DDF2);
  static const cream = Color(0xFFF3EDE0);
  static const white = Color(0xFFFFFFFF);
  static const slate = Color(0xFF475569);
  static const navy = Color(0xFF1E293B);
  static const leaf = Color(0xFF57B894);
  static const leafDeep = Color(0xFF3A9478);
  static const wood = Color(0xFFBE8052);
  static const woodDeep = Color(0xFF97603A);
  static const pink = Color(0xFFF59BA8);
  static const none = Color(0x00000000);

  /// Letters for the drawings in `lib/art`.
  static const byLetter = {
    'R': coral,
    'D': coralDeep,
    'Y': yellow,
    'O': orange,
    'S': sky,
    'B': blue,
    'C': cream,
    'W': white,
    'L': slate,
    'N': navy,
    'G': leaf,
    'H': leafDeep,
    'T': wood,
    'U': woodDeep,
    'K': pink,
  };
}

/// The colours of banks and apps, for their marks only. In small letters, so
/// they can stand next to those of [Dye].
abstract final class BrandDye {
  static const byLetter = {
    'a': Color(0xFF22338A), // BAAC
    'g': Color(0xFFC9A335),
    'b': Color(0xFF0064FF), // Bangkok Bank
    'c': Color(0xFFD0313A), // KTC
    'd': Color(0xFF2B2B2B),
    'e': Color(0xFFEE4D2D), // ShopeePay
    'f': Color(0xFFFDB515), // SCB and PaoTang
    's': Color(0xFF4E2E7F),
    'i': Color(0xFF06C755), // LINE BK
    'j': Color(0xFF6F5F5E), // Krungsri
    'k': Color(0xFF0AA14B), // KBank
    'x': Color(0xFFC9EBD5),
    'l': Color(0xFFA5CD39), // GHB
    'o': Color(0xFFFF4310),
    'm': Color(0xFFEC5E8C), // GSB
    'n': Color(0xFF00A1E4), // Krungthai
    'p': Color(0xFF00B0F0), // PaoTang
    'z': Color(0xFF0086C4),
    'q': Color(0xFFFF0000), // TrueMoney
    'r': Color(0xFFA9001B),
    't': Color(0xFFFF4B00),
    'u': Color(0xFF0050FF), // ttb
    'v': Color(0xFFF68B1F),
    'w': Color(0xFF002D63),
    'y': Color(0xFFFFD500), // Krungsri and TrueMoney
  };
}

/// The sky of the home scene at one time of day.
@immutable
class SkyColors {
  const SkyColors({
    required this.sky,
    required this.far,
    required this.near,
    required this.cloud,
    required this.text,
    required this.glass,
  });

  static const morning = SkyColors(
    sky: Color(0xFFFFE3D3),
    far: Color(0xFFF9C9B4),
    near: Color(0xFF8CCDB2),
    cloud: Color(0xFFFFF4EC),
    text: Color(0xFF1E293B),
    glass: Color(0xFFFFFFFF),
  );
  static const day = SkyColors(
    sky: Color(0xFFCDEBFA),
    far: Color(0xFFA5D8EE),
    near: Color(0xFF84CDAE),
    cloud: Color(0xFFFFFFFF),
    text: Color(0xFF1E293B),
    glass: Color(0xFFFFFFFF),
  );
  static const evening = SkyColors(
    sky: Color(0xFFFFCFAE),
    far: Color(0xFFF59F83),
    near: Color(0xFF56708F),
    cloud: Color(0xFFFFE6D2),
    text: Color(0xFF1E293B),
    glass: Color(0xFFFFFFFF),
  );
  static const night = SkyColors(
    sky: Color(0xFF1B2840),
    far: Color(0xFF263853),
    near: Color(0xFF2B4A56),
    cloud: Color(0xFF2B3C58),
    text: Color(0xFFF3F6FA),
    glass: Color(0xFFBFD3EA),
  );

  final Color sky;

  /// Hills, far and near.
  final Color far;
  final Color near;
  final Color cloud;
  final Color text;
  final Color glass;
}

/// Distances.
abstract final class Space {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 16;
  static const double l = 24;
  static const double xl = 40;
}

/// How round things are.
abstract final class Corner {
  static const double s = 12;
  static const double m = 18;
  static const double l = 24;
}

/// Nothing changes at once, and nothing makes you wait: work goes on while
/// things are still moving.
abstract final class Motion {
  /// Presses, choices.
  static const quick = Duration(milliseconds: 180);

  /// Panels, pages, theme.
  static const move = Duration(milliseconds: 360);

  /// The parrot, the scene.
  static const long = Duration(milliseconds: 700);
  static const curve = Cubic(0.33, 1, 0.68, 1);
}

/// Window widths where the layout changes.
abstract final class Breakpoints {
  /// From here the bottom bar becomes a side rail.
  static const double rail = 600;

  /// From here two panes fit side by side.
  static const double twoPane = 900;
}

extension AppContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
  TextTheme get type => Theme.of(this).textTheme;
}
