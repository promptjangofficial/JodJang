import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';

/// A flat picture made of a few shapes, written down as short lines of text:
///
///     c x y r COLOUR                circle
///     e x y rx ry COLOUR [turn]     ellipse
///     r x y w h round COLOUR [turn] rectangle with round corners
///     p COLOUR path                 filled shape, corners softened
///     s COLOUR width path           pen stroke with round ends
///
/// Paths use the letters of SVG: M L H V C Q Z, in capitals. Colours are the
/// letters in [Dye.byLetter] and [BrandDye.byLetter]. Turns are in degrees, round the shape's middle.
class Drawing {
  Drawing(String source)
    : _shapes = [
        for (final line in source.trim().split('\n'))
          if (line.trim().isNotEmpty) _shape(line.trim()),
      ];

  /// The square drawings are made in.
  static const double size = 48;

  final List<(Path, Paint)> _shapes;

  /// Draws into a square of [side].
  void paint(Canvas canvas, double side) {
    canvas
      ..save()
      ..scale(side / size);
    for (final (path, paint) in _shapes) {
      canvas.drawPath(path, paint);
    }
    canvas.restore();
  }

  static (Path, Paint) _shape(String line) {
    final words = line.split(' ');
    double n(int i) => double.parse(words[i]);
    Path turned(Path path, int i) {
      if (words.length <= i) return path;
      final middle = path.getBounds().center;
      return path.transform(
        (Matrix4.translationValues(middle.dx, middle.dy, 0)
              ..rotateZ(n(i) * math.pi / 180)
              ..translateByDouble(-middle.dx, -middle.dy, 0, 1))
            .storage,
      );
    }

    Paint fill(String letter) =>
        Paint()..color = (Dye.byLetter[letter] ?? BrandDye.byLetter[letter])!;
    switch (words.first) {
      case 'c':
        final at = Offset(n(1), n(2));
        return (
          Path()..addOval(Rect.fromCircle(center: at, radius: n(3))),
          fill(words[4]),
        );
      case 'e':
        final oval = Rect.fromCenter(
          center: Offset(n(1), n(2)),
          width: n(3) * 2,
          height: n(4) * 2,
        );
        return (turned(Path()..addOval(oval), 6), fill(words[5]));
      case 'r':
        final box = RRect.fromRectAndRadius(
          Rect.fromLTWH(n(1), n(2), n(3), n(4)),
          Radius.circular(n(5)),
        );
        return (turned(Path()..addRRect(box), 7), fill(words[6]));
      case 'p':
        return (parsePath(words.skip(2).join(' ')), fill(words[1]));
      case 's':
        return (
          parsePath(words.skip(3).join(' ')),
          fill(words[1])
            ..style = PaintingStyle.stroke
            ..strokeWidth = n(2)
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
    }
    throw FormatException('Not a shape', line);
  }
}

final _piece = RegExp(r'[MLHVCQZ]|-?\d*\.?\d+');

/// Reads the part of SVG's path language that the drawings use.
Path parsePath(String source) {
  final pieces = [for (final m in _piece.allMatches(source)) m[0]!];
  final path = Path();
  var i = 0;
  var at = Offset.zero;
  var letter = '';
  double next() => double.parse(pieces[i++]);
  Offset point() => Offset(next(), next());
  while (i < pieces.length) {
    if ('MLHVCQZ'.contains(pieces[i])) letter = pieces[i++];
    switch (letter) {
      case 'M':
        at = point();
        path.moveTo(at.dx, at.dy);
        letter = 'L';
      case 'L':
        at = point();
        path.lineTo(at.dx, at.dy);
      case 'H':
        at = Offset(next(), at.dy);
        path.lineTo(at.dx, at.dy);
      case 'V':
        at = Offset(at.dx, next());
        path.lineTo(at.dx, at.dy);
      case 'C':
        final a = point();
        final b = point();
        at = point();
        path.cubicTo(a.dx, a.dy, b.dx, b.dy, at.dx, at.dy);
      case 'Q':
        final a = point();
        at = point();
        path.quadraticBezierTo(a.dx, a.dy, at.dx, at.dy);
      case 'Z':
        path.close();
    }
  }
  return path;
}
