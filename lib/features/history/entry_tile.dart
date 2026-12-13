import 'package:flutter/material.dart';

import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/amount_row.dart';
import '../home/home_data.dart';

class EntryTile extends StatelessWidget {
  const EntryTile(this.entry, {super.key});

  final EntryLine entry;

  @override
  Widget build(BuildContext context) => AmountRow(
    mark: Icon(entry.icon, size: 22, color: context.colors.textSoft),
    title: entry.title,
    detail: entry.detail,
    amount: Amount(entry.amount, kind: entry.kind),
  );
}
