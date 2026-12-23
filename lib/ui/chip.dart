import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../art/pictures.dart';
import '../theme/tokens.dart';
import 'effects.dart';
import 'press.dart';

/// One choice out of a few. The chosen one is filled with the main colour.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.icon,
    this.picture,
    this.color,
  });

  final String label;
  final IconData? icon;

  /// A drawing instead of an icon.
  final String? picture;
  final bool selected;
  final VoidCallback onTap;

  /// What it looks like when not chosen. On a card this should be the page.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = selected ? AppColors.night.text : c.text;
    return Press(
      style: PressStyle.wave,
      selected: selected,
      color: selected ? c.main : color ?? c.surface,
      radius: 22,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (picture case final picture?)
                Art(picture, size: 28, tinted: true)
              else if (icon case final icon?)
                Icon(icon, size: 18, color: ink),
              if ((picture != null || icon != null) && label.isNotEmpty)
                const SizedBox(width: Space.s),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.labelLarge!.copyWith(color: ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Chips in one line that scrolls sideways when they do not fit. Opens with
/// the chosen one in sight, and brings another one there when it is chosen.
class ChipLine extends StatefulWidget {
  const ChipLine({super.key, required this.children, this.edge = Space.m});

  final List<Widget> children;

  /// Room before the first and after the last chip.
  final double edge;

  @override
  State<ChipLine> createState() => _ChipLineState();
}

class _ChipLineState extends State<ChipLine> {
  final _line = ScrollController();

  /// One for each place, not for each chip, so that all keep what they are in
  /// the middle of when another one is chosen.
  final _places = <GlobalKey>[];

  static int _chosen(ChipLine line) =>
      line.children.indexWhere((c) => c is ChoiceTile && c.selected);

  @override
  void initState() {
    super.initState();
    _show(_chosen(widget), always: true);
  }

  @override
  void didUpdateWidget(ChipLine old) {
    super.didUpdateWidget(old);
    final now = _chosen(widget);
    if (now != _chosen(old)) _show(now);
  }

  /// Scrolls to chip [i] when it is not all in sight.
  void _show(int i, {bool always = false}) {
    if (i < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_line.hasClients || i != _chosen(widget)) return;
      final chip = _places[i].currentContext?.findRenderObject();
      if (chip == null) return;
      // Only this line: the page around it stays where it is.
      final at = _line.position;
      if (always) {
        at.ensureVisible(chip, alignment: 0.5).ignore();
        return;
      }
      final view = RenderAbstractViewport.of(chip);
      if (view.getOffsetToReveal(chip, 1).offset <= at.pixels &&
          view.getOffsetToReveal(chip, 0).offset >= at.pixels) {
        // It may still be on the way to the one before.
        if (at.isScrollingNotifier.value) at.jumpTo(at.pixels);
        return;
      }
      at
          .ensureVisible(
            chip,
            alignment: 0.5,
            duration: Effects.span(context, Motion.move),
            curve: Motion.curve,
          )
          .ignore();
    });
  }

  @override
  void dispose() {
    _line.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    while (_places.length < widget.children.length) {
      _places.add(GlobalKey());
    }
    return SingleChildScrollView(
      controller: _line,
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.symmetric(horizontal: widget.edge),
      child: Row(
        children: [
          for (final (i, child) in widget.children.indexed)
            Padding(
              padding: EdgeInsets.only(left: i == 0 ? 0 : Space.s),
              child: KeyedSubtree(key: _places[i], child: child),
            ),
        ],
      ),
    );
  }
}
