String two(int n) => n.toString().padLeft(2, '0');
String timeLabel(int minutes) =>
    '${two(minutes ~/ 60 % 24)}:${two(minutes % 60)}';
String dayKey(DateTime d) => '${two(d.day)}.${two(d.month)}.${d.year}';
int minutesOf(DateTime d) => d.hour * 60 + d.minute;

enum Importance {
  quiet('Не беспокоить'),
  notify('Уведомление'),
  call('Позвонить');

  const Importance(this.title);
  final String title;
}

enum Activity {
  sleep('Сон'),
  morning('Утро'),
  study('Учёба'),
  travel('Дорога'),
  home('Дом'),
  rest('Отдых'),
  work('Работа'),
  other('Другое');

  const Activity(this.title);
  final String title;
}

class Block {
  const Block(
    this.start,
    this.name,
    this.activity, [
    this.note = '',
    this.tint,
    int? id,
    this.temporary = false,
    this.importance = Importance.quiet,
    this.restoreStart,
  ]) : id = id ?? start;
  final int? tint;
  final int id;
  final bool temporary;
  final Importance importance;
  final int? restoreStart;
  int get colorIndex =>
      tint ?? (activity == Activity.other ? 6 : activity.index);
  Block at(int minute, {bool displaced = false, bool reset = false}) => Block(
    minute,
    name,
    activity,
    note,
    tint,
    id,
    temporary,
    importance,
    reset ? null : restoreStart ?? (displaced && !temporary ? start : null),
  );
  String get question => switch (activity) {
    Activity.study => 'Ты был на занятии «$name»?',
    Activity.sleep => 'Удалось выспаться?',
    Activity.rest => 'Удалось отдохнуть?',
    Activity.travel => 'Добрался до места?',
    _ => 'Удалось выполнить «$name»?',
  };
  final int start;
  final String name;
  final Activity activity;
  final String note;
  List<String> get notes => splitNotes(note);
  static List<String> splitNotes(String text) =>
      text.split('\n').where((n) => n.trim().isNotEmpty).toList();
  factory Block.fromJson(List<dynamic> a) => Block(
    a[0],
    a[1],
    Activity.values[a[2]],
    a[3],
    a.elementAtOrNull(4),
    a.elementAtOrNull(5),
    a.elementAtOrNull(6) ?? false,
    Importance.values[a.elementAtOrNull(7) ?? 0],
    a.elementAtOrNull(8),
  );
  List<Object?> toJson() => [
    start,
    name,
    activity.index,
    note,
    if (temporary ||
        importance != Importance.quiet ||
        restoreStart != null) ...[
      tint,
      id,
      temporary,
      importance.index,
      if (restoreStart != null) restoreStart,
    ] else ...[
      if (tint != null || id != start) tint,
      if (id != start) id,
    ],
  ];
}

const defaultPlan = [
  Block(0, 'Сон', Activity.sleep),
  Block(480, 'Утро', Activity.morning, '08:30 Завтрак'),
  Block(600, 'Учёба', Activity.study),
  Block(900, 'Дорога', Activity.travel),
  Block(960, 'Домашние дела', Activity.home),
  Block(1140, 'Отдых', Activity.rest),
];

DateTime parseDay(String date) {
  final parts = date.split('.').map(int.parse).toList();
  return DateTime(parts[2], parts[1], parts[0]);
}

class AnswerRecord {
  const AnswerRecord(
    this.name,
    this.text,
    this.start,
    this.end,
    this.at,
    this.push,
  );
  final String name, text;
  final int start, end;
  final DateTime? at;
  final bool push;
  List<Object?> toJson() => [
    name,
    text,
    start,
    end,
    at?.toIso8601String(),
    push,
  ];
  factory AnswerRecord.fromJson(List<dynamic> a) => AnswerRecord(
    a[0],
    a[1],
    a[2],
    a[3],
    a[4] == null ? null : DateTime.parse(a[4]),
    a[5],
  );
}

class DayLog {
  final answers = <int, AnswerRecord>{};
  final done = <int, String>{};
  final food = <int>[];
  int? screenMinutes, elapsed;
  int restMinutes = 0;
  bool inProgress = false;
  double? hours;
  double? get sleep =>
      hours ??
      (screenMinutes != null
          ? screenMinutes! / 60
          : restMinutes > 0
          ? restMinutes / 60
          : null);
  double get rate => done.isEmpty ? 0 : completed / done.length;
  int get completed => done.values.where((value) => value == '✓').length;
  String get sleepText => hours == null && screenMinutes != null
      ? "${screenMinutes! ~/ 60} ч ${screenMinutes! % 60} мин · экран"
      : hours == null
      ? restMinutes > 0
            ? '${restMinutes ~/ 60} ч ${restMinutes % 60} мин · оценка'
            : 'нет записи'
      : '${hours!.toStringAsFixed(hours!.truncate() == hours ? 0 : 1)} ч';

  DayLog();
  DayLog.fromJson(Map<String, dynamic> json) {
    done.addAll(
      (json['done'] as Map).map((k, v) => MapEntry(int.parse(k), v as String)),
    );
    for (final e in (json['answers'] as Map<String, dynamic>? ?? {}).entries) {
      answers[int.parse(e.key)] = AnswerRecord.fromJson(e.value);
    }
    food.addAll((json['food'] as List).cast<int>());
    screenMinutes = json["screenMinutes"];
    elapsed = json["elapsed"];
    restMinutes = json["restMinutes"] ?? 0;
    hours = (json['hours'] as num?)?.toDouble();
  }
  Map<String, dynamic> toJson() => {
    'done': done.map((k, v) => MapEntry(k.toString(), v)),
    if (answers.isNotEmpty)
      'answers': answers.map((k, v) => MapEntry(k.toString(), v)),
    'food': food,
    if (screenMinutes != null) 'screenMinutes': screenMinutes,
    if (elapsed != null) 'elapsed': elapsed,
    if (restMinutes > 0) 'restMinutes': restMinutes,
    if (hours != null) 'hours': hours,
  };
}

class PetQuestion {
  const PetQuestion(this.date, this.block, this.end);
  final String date;
  final Block block;
  final int end;
  String get key => '$date|${block.id}';
  List<Object> toJson() => [date, block, end];
  factory PetQuestion.fromJson(List<dynamic> a) =>
      PetQuestion(a[0], Block.fromJson(a[1]), a[2]);
}

extension CircularPlan on List<Block> {
  int blockAt(int minute) {
    final i = lastIndexWhere((b) => b.start <= minute);
    return i < 0 ? length - 1 : i;
  }

  // Keep the last arc continuous across midnight.
  int arcEnd(int i) => i + 1 < length ? this[i + 1].start : first.start + 1440;
  int endMinute(int i) => i + 1 < length
      ? this[i + 1].start
      : first.start == 0
      ? 1440
      : first.start;
}

// Make space next to the requested boundary without removing an existing block.
({int start, int end})? insertion(List<Block> plan, int index) {
  final t = plan[index].start;
  final after = (index + 1 < plan.length ? plan[index + 1].start : 1440) - t;
  final before = index == 0 ? 0 : t - plan[index - 1].start;
  if (after > 60) return (start: t, end: t + 60);
  if (before > 60) return (start: t - 60, end: t);
  if (after <= 1 && before <= 1) return null;
  if (after >= before) return (start: t, end: t + after ~/ 2);
  return (start: t - before ~/ 2, end: t);
}
