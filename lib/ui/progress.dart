import 'package:flutter/material.dart';
import '../domain/day.dart';
import '../domain/life_pet.dart';
import 'theme.dart';

class ProgressJournal extends StatefulWidget {
  const ProgressJournal(this.pet, {super.key});
  final LifePet pet;
  @override
  State<ProgressJournal> createState() => _ProgressJournalState();
}

class _ProgressJournalState extends State<ProgressJournal> {
  LifePet get pet => widget.pet;
  DateTime? selected;
  DateTime get date => selected ?? DateUtils.dateOnly(pet.now);
  void choose(DateTime day) =>
      setState(() => selected = DateUtils.isSameDay(day, pet.now) ? null : day);
  Future<void> calendar() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: pet.earliestDay,
      lastDate: pet.now,
      currentDate: pet.now,
    );
    if (picked != null && mounted) choose(picked);
  }

  @override
  Widget build(BuildContext context) {
    final day = date;
    final key = dayKey(day);
    final log = pet.logFor(key);
    final pending = pet.pendingFor(key);
    final late = pet.lateAnswers(key).toList();
    final replies = log.done.entries.toList()
      ..sort(
        (a, b) => (log.answers[a.key]?.start ?? a.key).compareTo(
          log.answers[b.key]?.start ?? b.key,
        ),
      );
    final total = pending.length + replies.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: outlined(
            color: gold,
            radius: 15,
            shadow: const Offset(2, 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 5,
            children: [
              Text('День ${pet.dayNumber} с LifePet', style: heading(23)),
              Text(
                '${pet.hasInstallDate ? 'Установлено' : 'Первая запись'} · ${dayKey(pet.since)}',
                style: small,
              ),
              Text(
                'Выполнено за всё время — ${pet.xp}. До нового уровня — ${pet.untilLevel}.',
                style: const TextStyle(fontSize: 14),
              ),
            ],
          ),
        ),
        Row(
          children: [
            IconButton(
              tooltip: 'Предыдущий день',
              onPressed: day.isAfter(pet.earliestDay)
                  ? () => choose(DateUtils.addDaysToDate(day, -1))
                  : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: TextButton(
                onPressed: calendar,
                child: Column(
                  children: [
                    Text(
                      selected == null ? 'Сегодня' : 'Выбрать дату',
                      style: small,
                    ),
                    Text(key, style: bold.copyWith(fontSize: 17)),
                  ],
                ),
              ),
            ),
            IconButton(
              tooltip: 'Следующий день',
              onPressed: selected == null
                  ? null
                  : () => choose(DateUtils.addDaysToDate(day, 1)),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Row(
          children: [
            for (final (label, n, color) in [
              ('Да', log.completed, const Color(0xffbcebcf)),
              ('Нет', replies.length - log.completed, const Color(0xffffcebc)),
              ('Ждут', pending.length, lavender),
            ])
              Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Text('$n', style: heading(21)),
                      Text(label, style: bold.copyWith(fontSize: 14)),
                    ],
                  ),
                ),
              ),
          ],
        ),
        Text('Сон — ${log.sleepText} · Еда — ${log.food.length}', style: small),
        if (log.food.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final m in Meal.values)
                if (log.food.contains(m.index))
                  Text(
                    '${['🍔', '🍝', '🥗'][m.index]} × ${log.food.where((f) => f == m.index).length}',
                    style: bold,
                  ),
            ],
          ),
        if (selected == null && pet.recovering)
          Text(pet.recoveryTip, style: small),
        Text('Ответы по блокам · ${replies.length} из $total', style: bold),
        if (total == 0)
          const Text('За этот день пока нет вопросов.', style: small),
        for (final q in pending)
          _Entry(
            name: q.block.name,
            question: q.block.question,
            start: q.block.start,
            end: q.end,
          ),
        for (final e in replies)
          if (log.answers[e.key] case final record?)
            _Entry.record(record, e.value == '✓', key)
          else
            _ArchiveEntry(pet, e.key, e.value == '✓'),
        if (late.isNotEmpty) ...[
          const Divider(),
          const Text('Ответы за прошлые дни', style: bold),
          for (final item in late)
            _Entry.record(item.record, item.yes, item.date, showDate: true),
        ],
        if (pending.isNotEmpty)
          Text(
            'Нажми «?» над питомцем, чтобы ответить на оставшиеся вопросы.',
            style: small,
          ),
      ],
    );
  }
}

class _Entry extends StatelessWidget {
  const _Entry({
    required this.name,
    required this.question,
    required this.start,
    required this.end,
    this.yes,
    this.foot,
    this.date,
  });
  final String name, question;
  final int start, end;
  final bool? yes;
  final String? foot, date;

  factory _Entry.record(
    AnswerRecord record,
    bool success,
    String day, {
    bool showDate = false,
  }) {
    final at = record.at;
    final source = record.push ? 'Уведомление' : 'В приложении';
    final stamp = at == null
        ? ''
        : ' · ${dayKey(at) == day ? '' : '${dayKey(at)} '}${timeLabel(minutesOf(at))}';
    return _Entry(
      name: record.name,
      question: record.text,
      start: record.start,
      end: record.end,
      yes: success,
      foot: '$source$stamp',
      date: showDate ? day : null,
    );
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      color: yes == null ? pale : cream,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 5,
      children: [
        Row(
          children: [
            Expanded(child: Text(name, style: bold)),
            Text(
              yes == null
                  ? 'Без ответа'
                  : yes!
                  ? 'Да'
                  : 'Нет',
              style: bold.copyWith(
                color: yes == null
                    ? muted
                    : yes!
                    ? const Color(0xff206144)
                    : const Color(0xff9e3927),
              ),
            ),
          ],
        ),
        Text(
          '${date == null ? '' : '$date · '}${timeLabel(start)} – ${timeLabel(end)}',
          style: small,
        ),
        Text(question),
        if (foot != null) Text(foot!, style: small),
      ],
    ),
  );
}

class _ArchiveEntry extends StatelessWidget {
  const _ArchiveEntry(this.pet, this.id, this.yes);
  final LifePet pet;
  final int id;
  final bool yes;
  @override
  Widget build(BuildContext context) {
    final block = pet.plan.where((b) => b.id == id).firstOrNull;
    final title =
        block?.name ?? (id >= 0 && id < 1440 ? timeLabel(id) : 'Блок');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$title · ${yes ? 'Да' : 'Нет'}', style: bold),
        Text(
          block == null
              ? 'Архив · текст не сохранился'
              : 'Архив · название из текущего плана',
          style: small,
        ),
      ],
    );
  }
}
