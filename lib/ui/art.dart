import 'package:flutter/material.dart';
import 'package:path_parsing/path_parsing.dart';
import 'theme.dart';

// The 24-unit paths are from LifePet/dist/app.js.
enum Glyph {
  home,
  calendar,
  shop,
  progress,
  settings,
  moon,
  food,
  game,
  edit,
  energy,
  discipline,
  health,
  book,
  sun,
  bus,
  paw,
  coin,
}

const _paths = [
  'M3 10L12 3L21 10V21H15V14H9V21H3Z',
  'M3 5H21V21H3ZM7 3V7M17 3V7M3 10H21M8 15H10',
  'M3 8H21L20 21H4ZM8 9V6A4 4 0 0 1 16 6V9',
  'M3 20V13H7V20ZM10 20V4H14V20ZM17 20V9H21V20Z',
  'M9 3H15L16 6L19 6L22 11L20 13L20 16L16 20L14 19L12 22L7 20L7 17L4 16L2 11L5 9L5 6L9 6ZM16 12A4 4 0 1 1 8 12A4 4 0 1 1 16 12',
  'M20 13A9 9 0 1 1 11 3A8 8 0 0 0 20 13Z',
  'M4 3V9Q7 14 10 9V3M7 3V21M19 21V3Q13 6 15 14H19',
  'M8 6H16Q21 5 22 17Q22 22 16 16H8Q2 22 2 17Q3 5 8 6ZM6 11H10M8 9V13M15 12H15.3M18 10H18.3',
  'M3 21L4 15L17 2L22 7L9 20ZM14 5L19 10',
  'M14 2L4 14H11L10 22L20 9H13Z',
  'M21 12A9 9 0 1 1 3 12A9 9 0 1 1 21 12ZM8 12L11 15L17 9',
  'M12 21L3 12C-2 3 9 1 12 7C15 1 26 3 21 12Z',
  'M2 5Q8 3 12 6Q16 3 22 5V20Q16 18 12 21Q8 18 2 20ZM12 6V21',
  'M4 17A8 8 0 1 1 20 17H4ZM2 21H22M12 2V1',
  'M3 18V7H21V18ZM7 18V21M17 18V21M3 13H21M7 16H8M16 16H17',
];

class _PathBuilder implements PathProxy {
  final path = Path();
  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
  @override
  void lineTo(double x, double y) => path.lineTo(x, y);
  @override
  void close() => path.close();
  @override
  void cubicTo(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) => path.cubicTo(x1, y1, x2, y2, x3, y3);
}

Path _parse(String s) {
  final builder = _PathBuilder();
  writeSvgPathDataToPath(s, builder);
  return builder.path;
}

final _shapes = _paths.map(_parse).toList();
final _paw = _parse('M9 24Q20 6 31 24Q37 37 20 32Q2 37 9 24Z')
  ..addOval(const Rect.fromLTWH(2, 9, 8, 10))
  ..addOval(const Rect.fromLTWH(11, 2, 8, 10))
  ..addOval(const Rect.fromLTWH(22, 2, 8, 10))
  ..addOval(const Rect.fromLTWH(30, 10, 8, 10));

class Mark extends StatelessWidget {
  const Mark(
    this.glyph, {
    super.key,
    this.size = 21,
    this.fill,
    this.color = ink,
  });
  final Glyph glyph;
  final double size;
  final Color? fill;
  final Color color;
  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(size, glyph == Glyph.paw ? size * .9 : size),
    painter: GlyphPainter(glyph, color: color, fill: fill),
  );
}

class GlyphPainter extends CustomPainter {
  const GlyphPainter(this.glyph, {this.fill, this.color = ink});
  final Glyph glyph;
  final Color? fill;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (glyph == Glyph.coin) {
      canvas.scale(size.width / 22);
      const center = Offset(11, 11);
      canvas.drawCircle(center, 10, Paint()..color = const Color(0xffffbd2e));
      canvas.drawCircle(center, 10, outline..color = const Color(0xff643b20));
      canvas.drawCircle(center, 7, outline..color = const Color(0xfffff184));
      canvas.drawLine(
        const Offset(11, 6),
        const Offset(11, 16),
        outline
          ..color = const Color(0xffae641f)
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.butt,
      );
    } else if (glyph == Glyph.paw) {
      canvas.scale(size.width / 40);
      canvas.drawPath(_paw, Paint()..color = const Color(0xffff987f));
      canvas.drawPath(_paw, outline..strokeWidth = 2.3);
    } else {
      canvas.scale(size.width / 24);
      final path = _shapes[glyph.index];
      if (fill != null) canvas.drawPath(path, Paint()..color = fill!);
      canvas.drawPath(path, outline);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(GlyphPainter old) =>
      glyph != old.glyph || color != old.color || fill != old.fill;
}
