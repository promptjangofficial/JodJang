import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// A scrolling page with a title. Keeps lines readable on a wide screen and
/// leaves room for whatever floats at the bottom.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.title, required this.slivers});

  final String title;
  final List<Widget> slivers;

  static const double maxWidth = 640;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.paddingOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        final right = box.maxWidth - Space.edge - maxWidth;
        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                Space.edge,
                inset.top + Space.l,
                right > Space.edge ? right : Space.edge,
                inset.bottom + Space.l,
              ),
              sliver: SliverMainAxisGroup(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: Space.m),
                      child: Text(title, style: context.type.headlineMedium),
                    ),
                  ),
                  ...slivers,
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
