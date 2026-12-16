import 'dart:ui' as ui;
import 'dart:typed_data';
import '../domain/companion.dart';
import 'package:lottie/lottie.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../domain/life_pet.dart';

// Coordinates match the 200 × 114 pixel canvas. Keep the meadow on a
// separate layer so the animation only repaints the cat and sparkles.
class PixelWorld extends StatefulWidget {
  const PixelWorld({super.key, required this.pet, required this.jump});
  final LifePet pet;
  final int jump;
  @override
  State<PixelWorld> createState() => _PixelWorldState();
}

class _PixelWorldState extends State<PixelWorld>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 41),
  )..repeat();
  int _jumpAt = -1000;
  int get ms => _clock.lastElapsedDuration?.inMilliseconds ?? 0;
  @override
  void didUpdateWidget(PixelWorld oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.jump != widget.jump) _jumpAt = ms;
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pet = widget.pet;
    return ClipRect(
      child: AspectRatio(
        aspectRatio: 200 / 114,
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                painter:
                    pet.wear.contains(Item.room) ||
                        pet.wear.contains(Item.stars)
                    ? _Room(pet.wear.contains(Item.stars))
                    : _Meadow(pet.wear.contains(Item.sky)),
              ),
            ),
            RepaintBoundary(
              child: AnimatedBuilder(
                animation: _clock,
                builder: (context, child) => CustomPaint(
                  painter: _Cat(
                    ms ~/ 110 * 110,
                    _jumpAt,
                    pet.night,
                    pet.tired,
                    pet.wear.contains(Item.bow),
                    pet.wear.contains(Item.crown),
                    pet.wear.contains(Item.ginger),
                    pet.wear.contains(Item.scarf),
                    pet.health < 50,
                    pet.discipline < 50,
                  ),
                ),
              ),
            ),
            if (widget.jump > 0)
              IgnorePointer(
                child: Lottie.asset(
                  "assets/affection.json",
                  key: ValueKey(widget.jump),
                  repeat: false,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Pixels {
  _Pixels(this.canvas, Size size) {
    canvas.scale(size.width / 200, size.height / 114);
  }
  final Canvas canvas;
  final _brush = Paint()..isAntiAlias = false;
  void rect(int x, int y, int w, int h, int rgb) {
    canvas.drawRect(
      Rect.fromLTWH(x.toDouble(), y.toDouble(), w.toDouble(), h.toDouble()),
      _brush..color = Color(rgb | 0xff000000),
    );
  }

  void shape(int x, int y, int w, int h, int c, [int b = 2]) {
    rect(x + b, y, w - 2 * b, h, c);
    rect(x, y + b, w, h - 2 * b, c);
  }
}

class _Meadow extends CustomPainter {
  const _Meadow(this.pink);
  final bool pink;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    final r = _Pixels(canvas, size).rect;
    var seed = 38;
    int rand(int n) {
      seed = seed * 16807 % 2147483647;
      return (seed / 2147483647 * n).floor();
    }

    r(0, 0, 200, 114, pink ? 0xffc4d8 : 0x8edbff);
    const sky = [0x9be0ff, 0xa7e5ff, 0xb4eaff, 0xc2eeff, 0xd0f3ff, 0xdef8ff];
    for (int i = 0; i < 6; i++) {
      r(0, 18 + i * 9, 200, 10, pink ? 0xffdfe8 : sky[i]);
    }
    void cloud(int x, int y) {
      for (final [u, v, w, h] in const [
        [0, 9, 39, 5],
        [4, 5, 10, 6],
        [10, 2, 17, 9],
        [14, 0, 10, 4],
        [26, 6, 8, 5],
      ]) {
        r(x + u, y + v, w, h, 0xfffef5);
      }
      r(x + 4, y + 14, 31, 2, 0xe6f7ff);
    }

    cloud(13, 10);
    cloud(144, 22);
    cloud(41, 40);
    cloud(182, 3);
    cloud(-9, 32);
    for (var j = 0; j < 2; j++) {
      for (var i = 0; i < 200; i += 3) {
        final y = 53 + j * 11 + (math.sin(i / 13 + j * 4) * 6).round();
        r(i, y, 3, 40, j == 1 ? 0x77cbb3 : 0x7ecbdc);
        r(i, y, 3, 3, j == 1 ? 0xade6be : 0xa5e2ea);
      }
    }
    void foliage(int x, int y, int w, int c) {
      for (var i = 0; i < w; i += 2) {
        final h = (math.sqrt(w * w - i * i) * .84).round();
        r(x - i, y - h, 2 * i + 2, h * 2, c);
      }
    }

    for (var x = 0; x < 215; x += 10) {
      final y = 72 - rand(6);
      foliage(x, y, 11, 0x439b87);
      foliage(x, y - 3, 10, 0x72c281);
      foliage(x, y - 6, 7, 0xa1df77);
    }
    r(0, 78, 200, 36, 0xb9e779);
    r(0, 78, 200, 3, 0x91d574);
    for (final x in [5, 194]) {
      r(x - 5, 32, 11, 56, 0x805343);
      r(x - 3, 42, 5, 45, 0xad7151);
      r(x - 8, 85, 17, 3, 0x805343);
      for (var j = 0; j < 16; j++) {
        final u = x + rand(38) - 19, v = rand(35) + 7;
        foliage(u, v, 16, 0x307f69);
        foliage(u, v - 4, 15, 0x4da45f);
        foliage(u, v - 9, 12, 0x74c854);
        foliage(u, v - 14, 8, 0xabe45c);
      }
      for (var j = 0; j < 50; j++) {
        r(x + rand(56) - 28, rand(41), 3, 2, 0xc4ed74);
      }
    }
    for (var i = 0; i < 180; i++) {
      r(
        rand(200),
        81 + rand(33),
        2 + rand(5),
        1,
        [0x90d562, 0xdaf68a, 0xa2db60][rand(3)],
      );
    }
    for (var i = 0; i < 34; i++) {
      final x = rand(200), y = 84 + rand(30);
      if (x > 66 && x < 136 && y < 103) continue;
      final c = [0xfffef4, 0xff91ae, 0xfff17e][rand(3)];
      r(x, y, 1, 5, 0x55a752);
      r(x - 2, y - 1, 5, 3, c);
      r(x - 1, y - 2, 3, 5, c);
      r(x, y, 1, 1, 0xff9635);
    }
    r(76, 94, 49, 5, 0x81c259);
    r(81, 99, 39, 1, 0x81c259);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Meadow old) => pink != old.pink;
}

class _Cat extends CustomPainter {
  const _Cat(
    this.time,
    this.jump,
    this.night,
    this.tired,
    this.bow,
    this.crown,
    this.ginger,
    this.scarf,
    this.hungry,
    this.distracted,
  );
  final int time, jump;
  final bool night, tired, bow, crown, ginger, scarf, hungry, distracted;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    final pixels = _Pixels(canvas, size);
    final r = pixels.rect, shape = pixels.shape;
    final phase = ((time - jump) / 600).clamp(0.0, 1.0);
    final dy =
        math.sin(time / (tired ? 800 : 420)).round() -
        (7 * math.sin(phase * math.pi)).round();
    canvas.translate(100, dy.toDouble());
    final white = ginger ? 0xffbb72 : 0xfffdf2;
    const shade = 0xf5ddcc, dark = 0x432d34;
    for (final a in [0, 2]) {
      for (var i = 0; i < 13; i++) {
        shape(
          13 + i + a,
          87 - (i * i / 10).round() + a,
          10 - a * 2,
          10 - a * 2,
          a == 2 ? white : dark,
        );
      }
    }
    shape(-17, 68, 34, 29, dark, 5);
    shape(-15, 69, 30, 26, shade, 4);
    shape(-13, 70, 26, 23, white, 4);
    for (final x in [-14, 3]) {
      shape(x, 89, 11, 9, dark);
      shape(x + 2, 89, 7, 7, white, 1);
    }
    for (final f in [-1.0, 1.0]) {
      canvas.save();
      canvas.scale(f, 1);
      for (var i = 0; i < 8; i++) {
        r(15 - i * 2, 34 + i * 2, 4 + i * 2, 3, dark);
        if (i > 0) r(17 - i * 2, 36 + i * 2, i * 2, 3, white);
        if (i > 2) r(18 - i, 38 + i * 2, i - 2, 2, 0xffacac);
      }
      canvas.restore();
    }
    for (final [w, y, h] in const [
      [13, 43, 34],
      [19, 48, 26],
      [22, 52, 19],
      [24, 57, 10],
    ]) {
      r(-w, y, w * 2, h, dark);
    }
    for (final [w, y, h] in const [
      [12, 45, 30],
      [17, 48, 24],
      [20, 53, 17],
      [22, 57, 10],
      [15, 47, 27],
      [19, 51, 21],
    ]) {
      r(-w, y, w * 2, h, white);
    }
    r(-13, 72, 26, 3, shade);
    r(-9, 75, 18, 2, dark);
    for (final x in [-12, 8]) {
      if ((tired && !night) || time % 4100 < 150) {
        r(x, 61, 5, 2, dark);
      } else {
        r(x, 57, 4, 7, dark);
        r(x, 57, 2, 2, white);
      }
      if (tired) r(x - 1, 63, 6, 2, 0x977fa9);
      r(
        x - 2,
        65,
        8,
        3,
        tired
            ? 0xc3a4bd
            : hungry
            ? 0xccc693
            : 0xffa5ac,
      );
    }
    r(-1, 63, 2, 3, dark);
    r(-4, 66, 4, 2, dark);
    r(1, 66, 4, 2, dark);
    r(-5, 64, 2, 3, dark);
    r(4, 64, 2, 3, dark);
    r(-14, 77, 28, 5, dark);
    r(-13, 78, 26, 3, 0xff745d);
    shape(-4, 78, 8, 8, dark);
    shape(-2, 80, 4, 4, 0xffca35, 1);
    for (final x in [-12, 6]) {
      r(x, 84, 2, 5, shade);
      r(x + 4, 84, 2, 5, shade);
      r(x, 89, 6, 1, dark);
    }
    if (scarf) {
      shape(-16, 76, 32, 8, dark);
      r(-14, 78, 28, 4, 0x28c7bc);
      r(6, 81, 6, 9, 0x16928c);
    }
    if (hungry) {
      r(-6, 66, 12, 3, white);
      r(-3, 66, 6, 2, dark);
    }
    if (distracted) {
      r(26, 40, 4, 9, 0xff7652);
      r(26, 51, 4, 3, 0xff7652);
    }
    if (bow) {
      for (final x in [5, 15]) {
        shape(x, 40, 10, 10, dark);
        shape(x + 2, 42, 6, 6, 0xff5977, 1);
      }
      shape(12, 43, 6, 6, 0xc13852, 1);
    }
    if (crown) {
      r(-8, 35, 16, 10, dark);
      r(-6, 37, 12, 6, 0xffd638);
      for (final x in [-8, -1, 5]) {
        r(x, 32, 3, 7, 0xffbd18);
      }
    }
    for (final [x, y] in const [
      [-35, 49],
      [34, 61],
      [-29, 76],
      [42, 43],
    ]) {
      final k = math.sin(time / 300 + x) > 0 ? 3 : 2;
      r(x - k, y, k * 2 + 1, 1, 0xfffbe0);
      r(x, y - k, 1, k * 2 + 1, 0xfffbe0);
    }
    canvas.restore();
    if (night) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = const Color(0x44493596),
      );
    }
  }

  @override
  bool shouldRepaint(_Cat old) =>
      time != old.time ||
      jump != old.jump ||
      tired != old.tired ||
      night != old.night ||
      bow != old.bow ||
      crown != old.crown ||
      ginger != old.ginger ||
      scarf != old.scarf ||
      hungry != old.hungry ||
      distracted != old.distracted;
}

class _Room extends CustomPainter {
  const _Room(this.stars);
  final bool stars;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    final r = _Pixels(canvas, size).rect;
    r(0, 0, 200, 114, stars ? 0x494179 : 0xffdbb4);
    for (var i = 0; i < 200; i += 12) {
      r(i, 0, 3, 80, stars ? 0x534c87 : 0xf8caa1);
    }
    r(0, 78, 200, 36, 0xd19071);
    for (var i = 78; i < 114; i += 9) {
      r(0, i, 200, 1, 0x945b53);
    }
    r(0, 75, 200, 4, 0x70404b);
    r(12, 18, 42, 46, 0x73485b);
    r(15, 21, 36, 40, stars ? 0x27265d : 0x9adfff);
    r(31, 20, 3, 43, 0xfff4dd);
    r(14, 40, 38, 3, 0xfff4dd);
    r(9, 62, 48, 4, 0xfff4dd);
    r(40, 88, 120, 15, 0x874b59);
    r(44, 90, 112, 11, stars ? 0xad94ea : 0xff9d98);
    r(145, 47, 42, 30, 0x804855);
    r(148, 49, 36, 11, 0xe4aa71);
    r(148, 63, 36, 11, 0xe4aa71);
    for (final y in [53, 67]) {
      r(164, y, 5, 3, 0xffdf79);
    }
    r(152, 37, 12, 10, 0xee8066);
    r(157, 22, 3, 15, 0x499365);
    r(150, 25, 8, 7, 0x68c788);
    r(159, 20, 7, 8, 0x68c788);
    if (stars) {
      for (int i = 0; i < 18; i++) {
        final x = (i * 43) % 196, y = 5 + i * 17 % 40;
        r(x - 2, y, 5, 1, 0xffed95);
        r(x, y - 2, 1, 5, 0xffed95);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Room old) => old.stars != stars;
}

// Reuse the in-app painter so widget outfits stay in sync with the shop.
Future<ByteData> renderCompanion(Companion avatar) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..scale(2)
    ..translate(-56.0, -24.0);
  _Cat(
    500,
    -1000,
    avatar.status == 'Бодрствует ночью',
    avatar.has(Companion.tired),
    avatar.has(Companion.bow),
    avatar.has(Companion.crown),
    avatar.has(Companion.ginger),
    avatar.has(Companion.scarf),
    avatar.has(Companion.hungry),
    avatar.has(Companion.distracted),
  ).paint(canvas, const Size(200, 114));
  final picture = recorder.endRecording();
  final image = await picture.toImage(176, 176);
  picture.dispose();
  try {
    return (await image.toByteData(format: ui.ImageByteFormat.png))!;
  } finally {
    image.dispose();
  }
}
