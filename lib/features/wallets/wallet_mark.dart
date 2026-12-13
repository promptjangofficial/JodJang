import 'package:flutter/material.dart';

import '../../theme/tokens.dart';
import '../../ui/strata.dart';

/// A square as bright as the wallet's band in the stone.
class WalletMark extends StatelessWidget {
  const WalletMark({super.key, required this.band});

  /// Position of the wallet's band, from the bottom of the stone. Negative
  /// when it has none.
  final int band;

  @override
  Widget build(BuildContext context) {
    final light = context.colors.light;
    final strength = band < 0 ? 0.0 : strataLight(band);
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: light.withValues(alpha: 0.28)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            light.withValues(alpha: strength),
            light.withValues(alpha: strength * 0.4),
          ],
        ),
      ),
    );
  }
}
