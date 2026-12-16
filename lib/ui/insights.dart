import 'package:flutter/material.dart';
import '../domain/insights.dart';
import '../domain/life_pet.dart';
import '../domain/day.dart';
import 'theme.dart';

class Trends extends StatefulWidget {
  const Trends(this.pet, {super.key});
  final LifePet pet;
  @override
  State<Trends> createState() => _TrendsState();
}

class _TrendsState extends State<Trends> {
  int days = 7;
  int? index;
  bool sleep = true;
  @override
  Widget build(BuildContext context) {
    final data = Insights(widget.pet, days);
    final selected = index ?? days - 1;
    final row = data.rows[selected];
    final hardest = data.hardest;
    final average = data.average;
    return Container(
      decoration: outlined(
        color: cream,
        radius: 16,
        shadow: const Offset(2, 2),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Text('Обзор Plus', style: heading(20)),
          SegmentedButton<int>(
            showSelectedIcon: false,
            selected: {days},
            segments: const [
              ButtonSegment(value: 7, label: Text('7 дней')),
              ButtonSegment(value: 30, label: Text('30 дней')),
            ],
            onSelectionChanged: (v) => setState(() {
              days = v.single;
              index = null;
            }),
          ),
          Text(
            average == null
                ? 'Пока нет записей сна'
                : 'Средний сон — ${average.toStringAsFixed(1)} ч · ночей ${data.nights}',
            style: bold,
          ),
          Text(
            'Выполнено блоков — ${data.completed} из ${data.answered}${data.percent == null ? '' : ' · ${data.percent}%'}\nБез ответа — ${data.pending}',
            style: small,
          ),
          SegmentedButton<bool>(
            selected: {sleep},
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: true, label: Text('Сон')),
              ButtonSegment(value: false, label: Text('План')),
            ],
            onSelectionChanged: (v) => setState(() => sleep = v.single),
          ),
          SizedBox(
            height: 88,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, point) in data.rows.indexed)
                  Expanded(
                    child: Semantics(
                      button: true,
                      label: dayKey(point.day),
                      selected: i == selected,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() => index = i),
                        child: Container(
                          alignment: Alignment.bottomCenter,
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          decoration: BoxDecoration(
                            color: i == selected ? gold : paper,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: FractionallySizedBox(
                            widthFactor: .84,
                            heightFactor: sleep
                                ? ((point.log.sleep ?? 0) / 12).clamp(.035, 1.0)
                                : point.log.rate.clamp(.035, 1.0),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(5),
                                color:
                                    (sleep
                                        ? point.log.sleep == null
                                        : point.log.done.isEmpty)
                                    ? Colors.black12
                                    : sleep
                                    ? const Color(0xffa893ed)
                                    : coral,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(dayKey(data.rows.first.day).substring(0, 5), style: small),
              Text(sleep ? '0–12 ч' : '0–100%', style: small),
              const Text('Сегодня', style: small),
            ],
          ),
          Text(
            '${dayKey(row.day)} · ${sleep
                ? row.log.sleepText
                : row.log.done.isEmpty
                ? 'нет ответов'
                : '${row.log.completed} из ${row.log.done.length}'}',
            style: bold,
          ),
          const Divider(height: 1),
          Text(
            'Питание · ${data.meals[2]} полезных, ${data.meals[1]} обычных, ${data.meals[0]} фастфуд',
            style: small,
          ),
          if (hardest != null)
            Text(
              'Чаще всего пропускался блок «$hardest» · ${data.missed[hardest]} раз.',
              style: small,
            ),
        ],
      ),
    );
  }
}
