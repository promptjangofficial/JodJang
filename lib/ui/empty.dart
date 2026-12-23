import 'package:flutter/material.dart';

import '../art/parrot.dart';
import '../art/pictures.dart';
import '../theme/tokens.dart';

/// What a list shows before there is anything in it: a blank receipt,
/// what belongs here and how to get started. No parrot: there is only one, and
/// it is already sitting somewhere on the page.
class Empty extends StatelessWidget {
  const Empty({
    super.key,
    this.picture = 'receipt',
    required this.title,
    required this.body,
  });

  final String picture;

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Space.m),
    child: Column(
      children: [
        Art(picture, size: 72, tinted: true),
        const SizedBox(height: Space.s),
        Text(
          title,
          style: context.type.titleMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 2),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: Text(
            body,
            textAlign: TextAlign.center,
            style: context.type.bodyMedium!.copyWith(
              color: context.colors.textSoft,
            ),
          ),
        ),
      ],
    ),
  );
}

/// The parrot on a thin perch, as on the empty pages of promptjang.com.
class PerchedParrot extends StatelessWidget {
  const PerchedParrot({
    super.key,
    this.size = 96,
    this.width = 150,
    this.pose = ParrotPose.perched,
    this.look = Offset.zero,
    this.facesLeft = false,
  });

  final double size;
  final double width;
  final ParrotPose pose;
  final Offset look;
  final bool facesLeft;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: size,
    child: Stack(
      alignment: Alignment.topCenter,
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: size * Parrot.feet.dy - 1.5,
          height: 3,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: context.colors.textSoft,
              borderRadius: BorderRadius.circular(1.5),
            ),
          ),
        ),
        Parrot(size: size, pose: pose, look: look, facesLeft: facesLeft),
      ],
    ),
  );
}
