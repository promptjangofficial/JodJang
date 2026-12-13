import 'package:flutter/material.dart';

import '../../l10n/gen/strings.dart';
import '../../ui/empty.dart';
import '../../ui/page_body.dart';
import '../home/home_data.dart';
import 'wallet_tile.dart';

class WalletsScreen extends StatelessWidget {
  const WalletsScreen({super.key, required this.data});

  final HomeData data;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return PageBody(
      title: s.wallets,
      slivers: [
        if (data.wallets.isEmpty)
          SliverToBoxAdapter(
            child: Empty(title: s.noWalletsTitle, body: s.noWalletsBody),
          )
        else
          SliverList.builder(
            itemCount: data.wallets.length,
            itemBuilder: (_, i) => WalletTile(data.wallets[i], band: i),
          ),
      ],
    );
  }
}
