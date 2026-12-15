import 'dialogs.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../domain/life_pet.dart';
import 'art.dart';
import 'buttons.dart';
import 'theme.dart';
import 'world.dart';

class PetCard extends StatelessWidget {
  const PetCard({
    super.key,
    required this.pet,
    required this.jump,
    required this.speech,
    required this.stroke,
    required this.sleep,
    required this.feed,
    required this.play,
  });
  final LifePet pet;
  final int jump;
  final String speech;
  final VoidCallback stroke, sleep, feed, play;
  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = width <= 940, mobile = width <= 800;
    return Container(
      decoration: outlined(),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Semantics(
            button: true,
            label: 'Погладить ${pet.name}',
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: stroke,
                behavior: HitTestBehavior.opaque,
                child: LayoutBuilder(
                  builder: (context, box) {
                    return Stack(
                      alignment: Alignment.topCenter,
                      children: [
                        PixelWorld(pet: pet, jump: jump),
                        Positioned(
                          top: box.maxWidth * .0513,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: box.maxWidth * .94,
                              maxHeight: box.maxWidth * .125,
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Stack(
                                clipBehavior: Clip.none,
                                alignment: Alignment.bottomCenter,
                                children: [
                                  Container(
                                    decoration: outlined(
                                      color: Colors.white,
                                      radius: 15,
                                      shadow: const Offset(2, 2),
                                    ),
                                    padding: pet.questions.isNotEmpty
                                        ? EdgeInsets.zero
                                        : EdgeInsets.symmetric(
                                            vertical: mobile ? 6 : 8,
                                            horizontal: mobile ? 10 : 15,
                                          ),
                                    child: pet.questions.isNotEmpty
                                        ? Tooltip(
                                            message: 'Вопросы о дисциплине',
                                            child: GestureDetector(
                                              key: const ValueKey('messages'),
                                              behavior: HitTestBehavior.opaque,
                                              onTap: () => openPanel(
                                                context,
                                                pet,
                                                Panel.inbox,
                                              ),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 21,
                                                      vertical: 8,
                                                    ),
                                                child: Text(
                                                  '?',
                                                  style: heading(
                                                    25,
                                                  ).copyWith(height: 1),
                                                ),
                                              ),
                                            ),
                                          )
                                        : Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                speech.replaceFirst(
                                                  RegExp(r' [♡♥]$'),
                                                  '',
                                                ),
                                                style: bold.copyWith(
                                                  fontSize: mobile ? 14 : 16,
                                                ),
                                              ),
                                              if (speech.endsWith('♡') ||
                                                  speech.endsWith('♥')) ...[
                                                const SizedBox(width: 4),
                                                Mark(
                                                  Glyph.health,
                                                  size: mobile ? 14 : 16,
                                                  fill: speech.endsWith('♥')
                                                      ? ink
                                                      : null,
                                                ),
                                              ],
                                            ],
                                          ),
                                  ),
                                  Positioned(
                                    bottom: -6,
                                    child: Transform.rotate(
                                      angle: math.pi / 4,
                                      child: Container(
                                        width: 13,
                                        height: 13,
                                        decoration: const BoxDecoration(
                                          color: Colors.white,
                                          border: Border(
                                            right: edge,
                                            bottom: edge,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          const SizedBox(
            height: 2,
            width: double.infinity,
            child: ColoredBox(color: ink),
          ),
          Padding(
            padding: compact
                ? const EdgeInsets.all(16)
                : const EdgeInsets.fromLTRB(26, 22, 26, 25),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              pet.name,
                              style: heading(mobile ? 21 : 23),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 5,
                              horizontal: 10,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xfff0e6ff),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              'Ур. ${pet.level}',
                              style: bold.copyWith(fontSize: 14),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    PetButton(
                      'Сон',
                      sleep,
                      icon: Glyph.moon,
                      color: null,
                      foreground: muted,
                      fontSize: 14,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                  ],
                ),
                for (final (title, glyph, value, color) in [
                  (
                    'Энергия',
                    Glyph.energy,
                    pet.energy,
                    const Color(0xffffcd46),
                  ),
                  (
                    'Дисциплина',
                    Glyph.discipline,
                    pet.discipline,
                    const Color(0xffa78afa),
                  ),
                  (
                    'Здоровье',
                    Glyph.health,
                    pet.health,
                    const Color(0xffff828a),
                  ),
                ])
                  Padding(
                    padding: const EdgeInsets.only(top: 17),
                    child: Row(
                      children: [
                        SizedBox(
                          width: compact ? 123 : 142,
                          child: Row(
                            children: [
                              Mark(glyph, fill: color),
                              const SizedBox(width: 7),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    title,
                                    style: bold.copyWith(
                                      fontSize: compact ? 14 : 16,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: CustomPaint(
                            size: const Size(double.infinity, 17),
                            painter: _Meter(value, color),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: compact ? 42 : 46,
                          child: FittedBox(
                            alignment: Alignment.centerRight,
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '$value%',
                              style: bold.copyWith(fontSize: compact ? 14 : 16),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: PetButton(
                        'Покормить',
                        feed,
                        icon: Glyph.food,
                        color: coral,
                        fontSize: mobile ? 14 : 16,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 13,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: PetButton(
                        'Поиграть',
                        play,
                        icon: Glyph.game,
                        fontSize: mobile ? 14 : 16,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Meter extends CustomPainter {
  const _Meter(this.value, this.color);
  final int value;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final shape = RRect.fromRectAndRadius(
      bounds.deflate(1),
      const Radius.circular(5),
    );
    canvas.save();
    canvas.clipRRect(shape);
    canvas.drawRect(bounds, Paint()..color = const Color(0xfff1eae1));
    canvas.drawRect(
      Rect.fromLTWH(0, 0, 2 + (size.width - 4) * value / 100, size.height),
      Paint()..color = color,
    );
    final pen = Paint()
      ..color = const Color(0x44392c2b)
      ..strokeWidth = 2;
    for (var i = 1; i < 10; i++) {
      final x = 1 + (size.width - 4) * i / 10;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), pen);
    }
    canvas.restore();
    canvas.drawRRect(
      shape,
      pen
        ..style = PaintingStyle.stroke
        ..color = ink,
    );
  }

  @override
  bool shouldRepaint(_Meter old) => old.value != value || old.color != color;
}
