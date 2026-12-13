import 'package:flutter/material.dart';

import '../../l10n/gen/strings.dart';
import '../../ui/empty.dart';
import '../../ui/page_body.dart';
import '../home/home_data.dart';
import 'entry_tile.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key, required this.data});

  final HomeData data;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return PageBody(
      title: s.navHistory,
      slivers: [
        if (data.entries.isEmpty)
          SliverToBoxAdapter(
            child: Empty(title: s.noEntriesTitle, body: s.noEntriesBody),
          )
        else
          SliverList.builder(
            itemCount: data.entries.length,
            itemBuilder: (_, i) => EntryTile(data.entries[i]),
          ),
      ],
    );
  }
}
