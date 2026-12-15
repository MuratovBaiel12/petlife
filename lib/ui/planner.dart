import 'package:flutter/gestures.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../domain/day.dart';
import '../domain/life_pet.dart';
import 'art.dart';
import 'buttons.dart';
import 'theme.dart';

const _palette = [
  Color(0xffbca6f9),
  Color(0xffffda70),
  Color(0xff84c8fa),
  Color(0xffffab88),
  Color(0xff8edbb2),
  Color(0xffffaac6),
  Color(0xff7adad5),
];
const _icons = [
  Glyph.moon,
  Glyph.sun,
  Glyph.book,
  Glyph.bus,
  Glyph.home,
  Glyph.game,
  Glyph.book,
  null,
];

class Planner extends StatefulWidget {
  const Planner({super.key, required this.pet, required this.open});
  final LifePet pet;
  final ValueChanged<Block> open;
  @override
  State<Planner> createState() => _PlannerState();
}

class _PlannerState extends State<Planner> {
  LifePet get pet => widget.pet;
  ValueChanged<Block> get open => widget.open;
  List<Block>? draft;
  late List<Block> original;
  int? selected;
  void edit() {
    setState(() {
      original = pet.plan;
      draft = [...original];
      selected = null;
    });
  }

  void save() {
    if (!pet.retime(original, draft!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Расписание уже изменилось. Открой редактор заново.'),
        ),
      );
    }
    cancel();
  }

  void cancel() => setState(() {
    draft = null;
    selected = null;
  });
  void move(int id, Offset xy) {
    final blocks = draft!;
    if (xy.distance < 45) return;
    var m = (math.atan2(xy.dx, -xy.dy) * 720 / math.pi) % 1440;
    final i = blocks.indexWhere((b) => b.id == id);
    if (i < 0) return;
    final b = blocks[i];
    if (m - b.start > 720) m -= 1440;
    if (m - b.start < -720) m += 1440;
    final low = (i == 0 ? blocks.last.start - 1440 : blocks[i - 1].start) + 1;
    final high = blocks.arcEnd(i) - 1;
    final start = ((m / 5).round() * 5).clamp(low, high) % 1440;
    setState(() {
      final previous = i == 0 ? blocks.last : blocks[i - 1];
      blocks[i] = b.at(start, displaced: previous.temporary);
      blocks.sort((a, b) => a.start.compareTo(b.start));
      selected = blocks.indexWhere((b) => b.id == id);
    });
  }

  Future<void> insert(int i) async {
    final blocks = draft!;
    final slot = insertion(blocks, i);
    if (slot == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Сначала раздвинь соседние границы')),
      );
      return;
    }
    final added = await showDialog<Block>(
      context: context,
      builder: (_) => _BlockEditor(slot.start, slot.end),
    );
    if (!mounted || added == null || draft != blocks) return;
    setState(() {
      if (slot.start == blocks[i].start) {
        blocks[i] = blocks[i].at(slot.end, displaced: added.temporary);
      }
      blocks.insert(i, added);
      selected = i;
    });
  }

  void openBlock(Block block) {
    final blocks = draft;
    if (blocks == null) {
      open(block);
      return;
    }
    editBlock(blocks, blocks.indexOf(block));
  }

  Future<void> editBlock(List<Block> blocks, int i) async {
    final result = await showDialog<Object>(
      context: context,
      builder: (_) => _BlockEditor(
        blocks[i].start,
        blocks.arcEnd(i),
        block: blocks[i],
        canRemove:
            blocks[i].temporary || blocks.where((b) => !b.temporary).length > 1,
      ),
    );
    if (!mounted || result == null || draft != blocks) return;
    setState(() {
      if (result == _BlockAction.remove) {
        final removed = blocks.removeAt(i);
        if (i == 0 && !removed.temporary) {
          blocks[0] = blocks.first.at(removed.start);
        }
        if (removed.temporary &&
            i < blocks.length &&
            blocks[i].restoreStart == removed.start) {
          blocks[i] = blocks[i].at(removed.start, reset: true);
        }
        selected = null;
      } else if (result is Block) {
        blocks[i] = result;
        selected = i;
      }
    });
  }

  Widget plus(int i, double side) {
    final minute = draft![i].start;
    final p =
        Offset(side / 2, side / 2) + _ClockFace.point(minute, side * 100 / 360);
    return Positioned(
      left: p.dx - 16,
      top: p.dy - 16,
      width: 32,
      height: 32,
      child: Tooltip(
        message: 'Добавить блок у ${timeLabel(minute)}',
        child: Semantics(
          button: true,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              key: ValueKey('plus-$i'),
              behavior: HitTestBehavior.opaque,
              onTap: () => insert(i),
              child: Center(
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: outlined(
                    color: coral,
                    radius: 12,
                    shadow: const Offset(1, 2),
                  ),
                  child: const Icon(Icons.add, size: 14),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget handle(int i, double side) {
    final id = draft![i].id;
    final offset = _ClockFace.point(draft![i].start, 149) * (side / 360);
    final center = Offset(side / 2, side / 2) + offset;
    return Positioned(
      key: ValueKey(id),
      left: center.dx - 22,
      top: center.dy - 22,
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: RawGestureDetector(
          gestures: {
            EagerGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                  EagerGestureRecognizer.new,
                  (_) {},
                ),
          },
          child: Listener(
            key: ValueKey('handle-$i'),
            behavior: HitTestBehavior.opaque,

            onPointerDown: (_) => setState(() => selected = i),
            onPointerMove: (e) {
              final box =
                  dialKey.currentContext!.findRenderObject() as RenderBox;
              move(
                id,
                box.globalToLocal(e.position) - Offset(side / 2, side / 2),
              );
            },
            child: SizedBox.square(
              dimension: 44,
              child: Center(
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: outlined(
                    color: selected == i ? gold : coral,
                    radius: 12,
                    shadow: const Offset(1, 2),
                  ),
                  child: const Icon(Icons.drag_indicator, size: 14),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  final dialKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = width <= 940;
    final plan = draft ?? pet.plan;
    final editing = draft != null;
    final index = selected ?? plan.blockAt(pet.minute);
    final end = plan.arcEnd(index);
    return Container(
      decoration: outlined(),
      padding: compact
          ? const EdgeInsets.all(16)
          : const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Column(
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'План дня',
                        style: heading(width <= 800 ? 21 : 23),
                      ),
                    ),
                  ),
                ),
                if (editing) ...[
                  PetButton(
                    'Сохранить',
                    save,
                    color: coral,
                    fontSize: 14,
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    shadow: const Offset(2, 2),
                  ),
                  IconButton(
                    tooltip: 'Отмена',
                    onPressed: cancel,
                    icon: const Icon(Icons.close),
                  ),
                ] else
                  PetButton(
                    'Изменить',
                    edit,
                    icon: Glyph.edit,
                    color: paper,
                    fontSize: 14,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 6,
                    ),
                    radius: 10,
                    shadow: Offset.zero,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 370),
            child: AspectRatio(
              aspectRatio: 1,
              child: LayoutBuilder(
                builder: (context, box) {
                  final side = box.maxWidth;
                  return Stack(
                    key: dialKey,
                    fit: StackFit.expand,
                    children: [
                      GestureDetector(
                        onTapUp: (event) {
                          final xy =
                              event.localPosition * (360 / side) -
                              const Offset(180, 180);
                          if (xy.distance < 105 || xy.distance > 152) {
                            return;
                          }
                          final m =
                              ((math.atan2(xy.dx, -xy.dy) * 720 / math.pi) %
                                      1440)
                                  .floor();
                          openBlock(plan[plan.blockAt(m)]);
                        },
                        child: CustomPaint(
                          key: const ValueKey("day-dial"),
                          painter: _ClockFace([
                            ...plan,
                          ], editing ? -1 : pet.minute),
                          child: Center(
                            child: SizedBox(
                              width: side * .48,
                              height: side * .40,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: SizedBox(
                                  width: 174,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        selected == null ? 'Сейчас' : 'Начало',
                                        style: small,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        timeLabel(
                                          selected == null
                                              ? pet.minute
                                              : plan[index].start,
                                        ),
                                        style: heading(45),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        plan[index].name,
                                        style: bold,
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'до ${timeLabel(end)}',
                                        style: small,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (editing) ...[
                        for (int i = 0; i < plan.length; i++) handle(i, side),
                        for (int i = 0; i < plan.length; i++) plus(i, side),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 4),
          const CustomPaint(size: Size(double.infinity, 2), painter: _Dashes()),
          const SizedBox(height: 9),
          PlanList(pet: pet, open: openBlock, preview: draft),
        ],
      ),
    );
  }
}

class _Dashes extends CustomPainter {
  const _Dashes();
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..strokeWidth = 2
      ..color = const Color(0xffeaded1);
    for (double x = 0; x < size.width; x += 9) {
      canvas.drawLine(Offset(x, 1), Offset(x + 6, 1), pen);
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => false;
}

class PlanList extends StatelessWidget {
  const PlanList({
    super.key,
    required this.pet,
    required this.open,
    this.preview,
  });
  final List<Block>? preview;
  final LifePet pet;
  final ValueChanged<Block> open;

  @override
  Widget build(BuildContext context) {
    final plan = preview ?? pet.plan;
    final active = plan.blockAt(pet.minute);
    final compact = MediaQuery.sizeOf(context).width <= 800;
    return Column(
      children: [
        for (final (i, block) in plan.indexed)
          Material(
            color: i == active ? pale : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              onTap: () => open(block),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                constraints: const BoxConstraints(minHeight: 42),
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 8,
                ),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final status =
                        pet.today.done[block.id] ??
                        (i == active ? 'Сейчас' : '');
                    final tight =
                        box.maxWidth < 310 ||
                        MediaQuery.textScalerOf(context).scale(14) > 16;
                    final time = Text(
                      '${timeLabel(block.start)} – ${timeLabel(plan.arcEnd(i))}',
                      style: TextStyle(fontSize: compact ? 13 : 14),
                    );
                    return Row(
                      children: [
                        Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: _palette[block.colorIndex],
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(width: 1.5, color: ink),
                          ),
                        ),
                        SizedBox(width: compact ? 7 : 12),
                        if (!tight) ...[
                          time,
                          SizedBox(width: compact ? 7 : 12),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (tight) time,
                              Text(
                                block.name,
                                style: bold.copyWith(
                                  fontSize: compact ? 14 : 16,
                                ),
                              ),
                              if (block.note.isNotEmpty)
                                Text(
                                  block.note,
                                  style: small.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (status.isNotEmpty) ...[
                          const SizedBox(width: 4),
                          Text(
                            status,
                            style: bold.copyWith(
                              fontSize: 13,
                              color: const Color(0xff845134),
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ClockFace extends CustomPainter {
  const _ClockFace(this.plan, this.minute);
  final List<Block> plan;
  final int minute;
  static double angle(num t) => t * math.pi / 720 - math.pi / 2;
  static Offset point(num t, double radius) =>
      Offset.fromDirection(angle(t), radius);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 360);
    canvas.translate(180, 180);
    final pen = Paint()
      ..color = const Color(0xff78675e)
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < 96; i++) {
      final hour = i % 4 == 0;
      canvas.drawLine(
        point(i * 15, 102),
        point(i * 15, hour ? 95 : 99),
        pen..strokeWidth = hour ? 2 : 1,
      );
    }
    for (var i = 0; i < 24; i++) {
      final text = TextPainter(
        text: TextSpan(
          text: two(i),
          style: bold.copyWith(
            color: ink,
            fontSize: i % 3 == 0 ? 15 : 12,
            fontFamily: 'LifePetSans',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(
        canvas,
        point(i * 60, 168) - Offset(text.width / 2, text.height / 2),
      );
      text.dispose();
    }
    pen
      ..color = ink
      ..strokeWidth = 2;
    final fill = Paint();
    const outer = Rect.fromLTWH(-149, -149, 298, 298),
        inner = Rect.fromLTWH(-107, -107, 214, 214);
    for (final (i, b) in plan.indexed) {
      final t = b.start, e = plan.arcEnd(i);
      final sweep = (e - t) * math.pi / 720;
      final segment = Path();
      if (plan.length == 1) {
        segment
          ..fillType = PathFillType.evenOdd
          ..addOval(outer)
          ..addOval(inner);
      } else {
        segment
          ..arcTo(outer, angle(t), sweep, true)
          ..arcTo(inner, angle(e), -sweep, false)
          ..close();
      }
      canvas.drawPath(segment, fill..color = _palette[b.colorIndex]);
      canvas.drawPath(segment, pen);
      final icon = _icons[b.activity.index];
      if (icon != null && e - t >= 55) {
        final p = point((t + e) / 2, 128);
        canvas.save();
        canvas.translate(p.dx - 11, p.dy - 11);
        GlyphPainter(icon).paint(canvas, const Size.square(22));
        canvas.restore();
      }
    }
    for (final (i, b) in plan.indexed) {
      for (final match in RegExp(r'(\d\d):(\d\d)').allMatches(b.note)) {
        final t = int.parse(match[1]!) * 60 + int.parse(match[2]!);
        if (plan.blockAt(t) == i) {
          canvas.drawCircle(point(t, 112), 4, fill..color = paper);
          canvas.drawCircle(point(t, 112), 4, pen);
        }
      }
    }
    if (minute >= 0) {
      canvas.drawCircle(
        point(minute, 150),
        7,
        fill..color = const Color(0xffff684e),
      );
      canvas.drawCircle(point(minute, 150), 7, pen);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ClockFace old) =>
      minute != old.minute || plan != old.plan;
}

class ColorChoices extends StatelessWidget {
  const ColorChoices(this.selected, this.choose, {super.key});
  final int selected;
  final ValueChanged<int> choose;
  @override
  Widget build(BuildContext context) => Wrap(
    children: [
      for (final (i, color) in _palette.indexed)
        Semantics(
          selected: selected == i,
          button: true,
          child: IconButton(
            tooltip: const [
              'Сиреневый',
              'Жёлтый',
              'Голубой',
              'Персиковый',
              'Зелёный',
              'Розовый',
              'Бирюзовый',
            ][i],
            onPressed: () => choose(i),
            padding: const EdgeInsets.all(4),
            constraints: const BoxConstraints.tightFor(width: 40, height: 42),
            icon: Container(
              width: 30,
              height: 30,
              decoration: outlined(
                color: color,
                radius: 15,
                shadow: Offset.zero,
              ),
              child: i == selected
                  ? const Icon(Icons.check, size: 20, color: ink)
                  : null,
            ),
          ),
        ),
    ],
  );
}

class BlockOptions {
  BlockOptions(Block? b)
    : temporary = b?.temporary ?? false,
      importance = b?.importance ?? Importance.quiet;
  bool temporary;
  Importance importance;

  Widget duration(VoidCallback changed) => SizedBox(
    width: double.infinity,
    child: SegmentedButton<bool>(
      segments: const [
        ButtonSegment(value: true, label: Text('Временно')),
        ButtonSegment(value: false, label: Text('Навсегда')),
      ],
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: coral,
        selectedForegroundColor: ink,
      ),
      selected: {temporary},
      onSelectionChanged: (v) {
        temporary = v.single;
        changed();
      },
    ),
  );

  Widget priority(VoidCallback changed) => DropdownButtonFormField<Importance>(
    initialValue: importance,
    isExpanded: true,
    decoration: const InputDecoration(labelText: 'Важность'),
    items: [
      for (final level in Importance.values)
        DropdownMenuItem(value: level, child: Text(level.title)),
    ],
    onChanged: (v) {
      importance = v!;
      changed();
    },
  );
}

enum _BlockAction { remove }

class _BlockEditor extends StatefulWidget {
  const _BlockEditor(
    this.start,
    this.end, {
    this.block,
    this.canRemove = false,
  });
  final Block? block;
  final bool canRemove;
  final int start, end;
  @override
  State<_BlockEditor> createState() => _BlockEditorState();
}

class _BlockEditorState extends State<_BlockEditor> {
  late String title = widget.block?.name ?? '';
  late Activity type = widget.block?.activity ?? Activity.other;
  late final options = BlockOptions(widget.block);
  bool get custom => type == Activity.other || widget.block != null;
  late int? tint = widget.block?.tint;
  bool invalid = false;
  void submit() {
    if (custom && title.trim().isEmpty) {
      setState(() => invalid = true);
      return;
    }
    Navigator.pop(
      context,
      Block(
        widget.start,
        custom ? title.trim() : type.title,
        type,
        widget.block?.note ?? '',
        tint,
        widget.block?.id ?? -DateTime.now().millisecondsSinceEpoch,
        options.temporary,
        options.importance,
        widget.block?.restoreStart,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    insetPadding: const EdgeInsets.all(16),
    child: Container(
      width: 400,
      decoration: outlined(),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.block == null ? 'Новый блок' : 'Изменить блок',
                    style: heading(22),
                  ),
                ),
                IconButton(
                  tooltip: 'Закрыть',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            if (widget.block != null)
              Text(
                '${timeLabel(widget.start)} – ${timeLabel(widget.end)} · ${widget.end - widget.start} мин',
                style: bold,
              ),
            if (widget.block == null) options.duration(() => setState(() {})),
            DropdownButtonFormField<Activity>(
              initialValue: type,
              decoration: const InputDecoration(labelText: 'Категория'),
              items: [
                for (final a in Activity.values)
                  DropdownMenuItem(value: a, child: Text(a.title)),
              ],
              onChanged: (v) => setState(() => type = v!),
            ),
            if (custom)
              TextFormField(
                initialValue: title,

                maxLength: 18,
                onChanged: (v) => title = v,
                onFieldSubmitted: (_) => submit(),
                decoration: InputDecoration(
                  labelText: 'Название',
                  hintText: 'Например, английский',
                  errorText: invalid ? 'Введи название' : null,
                  counterText: '',
                ),
              ),
            options.priority(() => setState(() {})),
            const Text('Цвет', style: bold),
            ColorChoices(
              tint ?? (type == Activity.other ? 6 : type.index),
              (i) => setState(() => tint = i),
            ),
            Wrap(
              spacing: 10,
              runSpacing: 12,
              children: [
                PetButton(
                  widget.block == null ? 'Добавить' : 'Применить',
                  submit,
                  color: coral,
                ),
                if (widget.canRemove)
                  PetButton(
                    'Удалить блок',
                    () => Navigator.pop(context, _BlockAction.remove),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
