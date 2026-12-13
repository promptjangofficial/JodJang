import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../l10n/gen/strings.dart';
import '../../theme/tokens.dart';
import '../../ui/page_list.dart';
import '../../ui/panel.dart';
import '../../ui/press.dart';

/// Whose work the app is made of: JodJang itself, then every font and package
/// by name. The texts are collected by Flutter when the app is built, from
/// LICENSE, the packages and the files named in pubspec.yaml.
class LicensesPage extends StatefulWidget {
  const LicensesPage({super.key});

  @override
  State<LicensesPage> createState() => _LicensesPageState();
}

class _LicensesPageState extends State<LicensesPage> {
  static const _own = 'jodjang';

  late final _all = _read();

  static Future<List<(String, List<LicenseEntry>)>> _read() async {
    final byName = <String, List<LicenseEntry>>{};
    await for (final entry in LicenseRegistry.licenses) {
      for (final name in entry.packages) {
        (byName[name] ??= []).add(entry);
      }
    }
    String order(String name) => name == _own ? '' : name.toLowerCase();
    final names = byName.keys.toList()
      ..sort((a, b) => order(a).compareTo(order(b)));
    return [
      for (final name in names)
        (name == _own ? 'JodJang' : name, byName[name]!),
    ];
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _all,
    builder: (context, read) {
      final all = read.data ?? const [];
      return _ReadingPage(
        title: Strings.of(context).licenses,
        count: all.length,
        builder: (context, i) {
          final (name, entries) = all[i];
          return Padding(
            padding: const EdgeInsets.only(bottom: Space.s),
            child: Press(
              style: PressStyle.marks,
              color: context.colors.surface,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => _LicensePage(name: name, entries: entries),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.m,
                  vertical: 13,
                ),
                child: Text(name, style: context.type.bodyLarge),
              ),
            ),
          );
        },
      );
    },
  );
}

/// The full texts for one name.
class _LicensePage extends StatefulWidget {
  const _LicensePage({required this.name, required this.entries});

  final String name;
  final List<LicenseEntry> entries;

  @override
  State<_LicensePage> createState() => _LicensePageState();
}

class _LicensePageState extends State<_LicensePage> {
  /// Null stands for the line between two licenses.
  late final List<LicenseParagraph?> _parts = [
    for (final (i, entry) in widget.entries.indexed) ...[
      if (i > 0) null,
      ...entry.paragraphs,
    ],
  ];

  @override
  Widget build(BuildContext context) => _ReadingPage(
    title: widget.name,
    count: _parts.length,
    builder: (context, i) {
      final part = _parts[i];
      if (part == null) {
        return Container(
          height: 2,
          margin: const EdgeInsets.symmetric(vertical: Space.m),
          color: context.colors.border,
        );
      }
      final centred = part.indent == LicenseParagraph.centeredIndent;
      return Padding(
        padding: EdgeInsets.only(
          left: centred ? 0 : Space.m * math.min(part.indent, 4),
          bottom: 12,
        ),
        child: Text(
          part.text,
          textAlign: centred ? TextAlign.center : null,
          style: context.type.bodyMedium,
        ),
      );
    },
  );
}

/// A title with a way back, and a long list no wider than is good to read.
class _ReadingPage extends StatelessWidget {
  const _ReadingPage({
    required this.title,
    required this.count,
    required this.builder,
  });

  static const double _widest = 680;

  final String title;
  final int count;
  final IndexedWidgetBuilder builder;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      top: false,
      bottom: false,
      child: Column(
        children: [
          PanelHeader(
            title: title,
            closeIcon: Icons.arrow_back_rounded,
            onClose: () => Navigator.pop(context),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final side = math.max(0.0, (box.maxWidth - _widest) / 2);
                return ListView.builder(
                  padding:
                      pageInsets(context) +
                      EdgeInsets.fromLTRB(side, Space.s, side, 0),
                  itemCount: count,
                  itemBuilder: builder,
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
