import 'package:flutter/material.dart';

import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/amount_row.dart';
import '../../ui/strata.dart';
import '../home/home_data.dart';

/// A wallet, marked with the same brightness as its band in the stone.
class WalletTile extends StatelessWidget {
  const WalletTile(this.wallet, {super.key, required this.band});

  final WalletLine wallet;

  /// Position of the wallet's band, from the bottom of the stone.
  final int band;

  @override
  Widget build(BuildContext context) {
    final light = context.colors.light;
    final strength = strataLight(band);
    return AmountRow(
      title: wallet.name,
      amount: Amount(wallet.balance),
      mark: Container(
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
      ),
    );
  }
}
