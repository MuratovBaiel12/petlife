import 'dart:convert';
import 'dart:math';
import 'package:flutter/widgets.dart' show ChangeNotifier, StringCharacters;
import 'day.dart';

enum Item {
  bow('Красный бантик', 40),
  crown('Золотая корона', 80),
  sky('Розовое небо', 100),
  scarf('Бирюзовый шарф', 50),
  room('Комната с окном', 90),
  ginger('Рыжий кот', 0),
  stars('Звёздная комната', 0);

  bool get premium => this == ginger || this == stars;
  int get slot => switch (this) {
    bow || crown => 0,
    sky || room || stars => 1,
    scarf => 2,
    ginger => 3,
  };

  const Item(this.title, this.price);
  final String title;
  final int price;
}

enum Meal {
  fast('🍔  Фастфуд   −5', -5),
  regular('🍝  Обычная еда   ±0', 0),
  healthy('🥗  Полезная еда   +8', 8);

  const Meal(this.title, this.effect);
  final String title;
  final int effect;
}

class LifePet extends ChangeNotifier {
  LifePet({DateTime Function()? clock, Random? random, this.persist})
    : _clock = clock ?? DateTime.now,
      _random = random ?? Random() {
    now = _clock();
  }

  final DateTime Function() _clock;
  final Random _random;
  final Future<void> Function(String)? persist;
  Future<bool> get saved async {
    await _writing;
    return !saveFailed;
  }

  Future<void> _writing = Future.value();
  bool plus = false, alerts = true, tracking = false, customWidget = false;
  bool access = false, notificationsAllowed = false;
  String widgetFriend = '';
  bool screenAwake = false;
  bool get away => _hidden != null;
  String get mood => night && away && !screenAwake
      ? (tracking && access ? 'Отдыхает' : 'Вне приложения')
      : night
      ? 'Бодрствует ночью'
      : energy < 45
      ? 'Устал'
      : health < 50
      ? 'Хочет перекусить'
      : discipline < 50
      ? 'Сбился с режима'
      : 'В ритме';
  void options({
    bool? premium,
    bool? reminders,
    bool? screen,
    bool? style,
    String? friend,
  }) {
    plus = premium ?? plus;
    alerts = reminders ?? alerts;
    tracking = screen ?? tracking;
    customWidget = plus && (style ?? customWidget);
    widgetFriend = friend ?? widgetFriend;
    if (!plus) wear.removeWhere((i) => i.premium);
    _commit();
  }

  void updateScreen(
    int minutes,
    int elapsed, {
    bool ongoing = false,
    bool tomorrow = false,
  }) {
    if (!tracking || elapsed <= 0) return;
    final wake = DateTime(now.year, now.month, now.day + (tomorrow ? 1 : 0));
    final log = _history.putIfAbsent(dayKey(wake), DayLog.new);
    if (log.hours != null ||
        (log.screenMinutes == minutes &&
            log.elapsed == elapsed &&
            ongoing == log.inProgress)) {
      return;
    }
    log.screenMinutes = minutes;
    log.elapsed = elapsed;
    log.inProgress = ongoing;
    final awake = max(0, elapsed - minutes);
    energy = (ongoing ? max(minutes / 5, 60 - awake / 5) : minutes / 5)
        .round()
        .clamp(0, 100);
    _commit();
  }

  bool saveFailed = false;
  late DateTime now;
  DateTime? _hidden;
  String name = 'Моти';
  int coins = 120, xp = 0, energy = 60, discipline = 20, health = 70;
  final items = <Item>{};
  final wear = <Item>{};
  final _history = <String, DayLog>{};
  final _questions = <String, PetQuestion>{};
  List<PetQuestion> get questions => _questions.values.toList();
  void enqueue(PetQuestion q) {
    if (_questions.containsKey(q.key) ||
        _history[q.date]?.done.containsKey(q.block.id) == true) {
      return;
    }
    _questions[q.key] = q;
    _commit();
  }

  final _plan = [...defaultPlan];
  String? _temporaryDay;
  String? get temporaryDay => _temporaryDay;
  List<Block> get regularPlan {
    final daily = _plan.where((b) => !b.temporary).toList();
    final occupied = daily.map((b) => b.start).toSet();
    for (final (i, b) in daily.indexed) {
      final start = b.restoreStart;
      if (start == null) continue;
      occupied.remove(b.start);
      final minute = occupied.add(start) ? start : b.start;
      occupied.add(minute);
      daily[i] = b.at(minute, reset: true);
    }
    return daily..sort((a, b) => a.start.compareTo(b.start));
  }

  bool _expire() {
    if (_temporaryDay == null || _temporaryDay == dayKey(now)) return false;
    final daily = regularPlan;
    _plan
      ..clear()
      ..addAll(daily);
    _temporaryDay = null;
    return true;
  }

  void _updateDay() {
    if (!_plan.any((b) => b.temporary) && _temporaryDay != null) {
      final daily = regularPlan;
      _plan
        ..clear()
        ..addAll(daily);
    }
    _temporaryDay = _plan.any((b) => b.temporary) ? dayKey(now) : null;
  }

  List<Block> get plan => List.unmodifiable(_plan);
  int get level => 1 + xp ~/ 5;
  int get untilLevel => 5 - xp % 5;
  int get minute => minutesOf(now);
  int indexAt(int m) => _plan.blockAt(m);
  int get active => indexAt(minute);
  int end(int i) => _plan.endMinute(i);
  bool get night => _plan[active].activity == Activity.sleep;
  bool get tired => night || energy < 45;
  bool get recovering => energy < 45 || health < 50 || discipline < 50;
  String get recoveryTip => night
      ? 'Пора спать. Отложи телефон, я тоже отдохну.'
      : energy < 45
      ? 'Энергии мало. Запиши сон или включи его учёт в настройках.'
      : health < 50
      ? 'Полезный приём пищи вернёт 8 очков здоровья.'
      : discipline < 50
      ? 'За выполненный блок получишь +8 к дисциплине и 10 монет.'
      : 'Режим в порядке. Продолжай в своём темпе.';
  String get speech => night
      ? 'Пора спать… zZ'
      : tired
      ? 'Давай отдохнём!'
      : health < 50
      ? 'Может, перекусим?'
      : discipline < 50
      ? 'Давай начнём с малого!'
      : 'Как твои дела? ♡';
  DayLog get today => _history.putIfAbsent(dayKey(now), DayLog.new);
  Iterable<MapEntry<String, DayLog>> get recent {
    today;
    return _orderedHistory.take(7);
  }

  List<MapEntry<String, DayLog>> get _orderedHistory =>
      _history.entries.where((e) => !parseDay(e.key).isAfter(now)).toList()
        ..sort((a, b) => parseDay(b.key).compareTo(parseDay(a.key)));

  DateTime? _installed;
  DateTime? _firstUse;
  bool get hasInstallDate => _installed != null;
  DateTime get since => _installed ?? _firstUse ?? now;
  void setInstallation(DateTime value) {
    _installed = value;
    notifyListeners();
  }

  int get dayNumber {
    DateTime calendar(DateTime d) => DateTime.utc(d.year, d.month, d.day);
    return max(1, calendar(now).difference(calendar(since)).inDays + 1);
  }

  DateTime get earliestDay {
    var first = since.isBefore(now) ? since : now;
    for (final date in {
      ..._history.keys,
      ..._questions.values.map((q) => q.date),
    }) {
      final d = parseDay(date);
      if (d.isBefore(first)) first = d;
    }
    return DateTime(first.year, first.month, first.day);
  }

  DayLog logFor(String date) => _history[date] ?? DayLog();
  List<PetQuestion> pendingFor(String date) =>
      _questions.values.where((q) => q.date == date).toList()
        ..sort((a, b) => a.block.start.compareTo(b.block.start));
  Iterable<({String date, AnswerRecord record, bool yes})> lateAnswers(
    String date,
  ) sync* {
    for (final entry in _history.entries) {
      if (entry.key == date) continue;
      for (final e in entry.value.answers.entries) {
        final at = e.value.at;
        if (at != null && dayKey(at) == date) {
          yield (
            date: entry.key,
            record: e.value,
            yes: entry.value.done[e.key] == '✓',
          );
        }
      }
    }
  }

  void rename(String value) {
    value = value.trim();
    if (value.isEmpty || value.characters.length > 12) return;
    name = value;
    _commit();
  }

  bool saveBlock(Block block, {Block? replacing}) {
    if (block.name.trim().isEmpty ||
        block.name.characters.length > 18 ||
        block.notes.any((n) => n.characters.length > 500) ||
        block.start < 0 ||
        block.start >= 1440 ||
        (replacing != null && !_plan.contains(replacing)) ||
        (replacing == _plan.first && block.start != _plan.first.start) ||
        _plan.any((b) => b != replacing && b.start == block.start)) {
      return false;
    }
    if (replacing != null) _plan.remove(replacing);
    final id = replacing?.id ?? -DateTime.now().millisecondsSinceEpoch;
    _plan.add(
      Block(
        block.start,
        block.name,
        block.activity,
        block.note,
        block.tint,
        id,
        block.temporary,
        block.importance,
        block.restoreStart,
      ),
    );
    _plan.sort((a, b) => a.start.compareTo(b.start));
    _updateDay();
    _commit();
    return true;
  }

  bool retime(List<Block> original, List<Block> draft) {
    if (original.length != _plan.length ||
        !draft.any((b) => !b.temporary) ||
        draft.first.start < 0) {
      return false;
    }
    for (final (i, b) in original.indexed) {
      if (b != _plan[i]) return false;
    }
    final ids = <int>{};
    for (final (i, b) in draft.indexed) {
      if (!ids.add(b.id) ||
          b.name.trim().isEmpty ||
          b.start >= 1440 ||
          (i > 0 && b.start <= draft[i - 1].start)) {
        return false;
      }
    }
    _questions.removeWhere(
      (_, q) => q.date == dayKey(now) && !ids.contains(q.block.id),
    );
    _plan
      ..clear()
      ..addAll(draft);
    _updateDay();
    _commit();
    return true;
  }

  void remove(Block block) {
    if (block != _plan.first &&
        (block.temporary || _plan.where((b) => !b.temporary).length > 1) &&
        _plan.remove(block)) {
      _updateDay();
      _questions.remove('${dayKey(now)}|${block.id}');
      _commit();
    }
  }

  bool finish(Block block, bool success) {
    refresh();
    if (!_plan.contains(block) ||
        block.start > minute ||
        today.done.containsKey(block.id)) {
      return false;
    }
    return answer(dayKey(now), block.id, success);
  }

  bool answer(
    String date,
    int start,
    bool success, {
    bool push = false,
    DateTime? answeredAt,
  }) {
    final log = _history.putIfAbsent(date, DayLog.new);
    if (log.done.containsKey(start)) return false;
    final q = _questions.remove('$date|$start');
    final index = _plan.indexWhere((b) => b.id == start);
    final block = q?.block ?? (index < 0 ? null : _plan[index]);
    if (block != null) {
      log.answers[start] = AnswerRecord(
        block.name,
        block.question,
        block.start,
        q?.end ?? end(index),
        push ? answeredAt : _clock(),
        push,
      );
    }
    log.done[start] = success ? '✓' : 'Пропуск';
    if (success) {
      coins += 10;
      xp++;
    }
    discipline = (discipline + (success ? 8 : -5)).clamp(0, 100);
    _commit();
    return true;
  }

  void eat(Meal meal) {
    refresh();
    today.food.add(meal.index);
    health = (health + meal.effect).clamp(0, 100);
    _commit();
  }

  bool recordSleep(double hours) {
    if (!hours.isFinite ||
        hours < 0 ||
        hours > 24 ||
        hours * 2 != (hours * 2).round()) {
      return false;
    }
    refresh();
    today.hours = hours;
    energy = min(100, (hours * 12).round());
    _commit();
    return true;
  }

  bool toggle(Item item) {
    if (item.premium && !plus) return false;
    if (!items.contains(item)) {
      if (coins < item.price) return false;
      coins -= item.price;
      items.add(item);
    }
    if (!wear.remove(item)) {
      wear.removeWhere((other) => other.slot == item.slot);
      wear.add(item);
    }
    _commit();
    return true;
  }

  MemoryRound? _round;
  MemoryRound? startMemory() {
    if (!canPlay) return null;
    coins -= 5;
    _round = MemoryRound(_random);
    _commit();
    return _round;
  }

  bool settleMemory(MemoryRound round) {
    if (_round != round || !round.over) return false;
    _round = null;
    if (round.won) coins += 15;
    _commit();
    return true;
  }

  bool get canPlay => coins >= 5;
  int? guess(int box) {
    if (!canPlay || box < 1 || box > 3) return null;
    final fish = 1 + _random.nextInt(3);
    coins += box == fish ? 10 : -5;
    _commit();
    return fish;
  }

  // Save a checkpoint so missed boundaries can be recovered after a cold start.
  DateTime? _checkpoint;
  void startTracking() {
    _firstUse ??= _history.isEmpty
        ? now
        : _orderedHistory.map((e) => parseDay(e.key)).last;
    _checkpoint = now;
    _commit();
  }

  bool _collectEnded(DateTime from) {
    if (!from.isBefore(now)) return false;
    var changed = false;
    final daily = regularPlan;
    // Day arithmetic uses local midnight even when daylight saving changes.
    for (
      var day = DateTime(from.year, from.month, from.day);
      !day.isAfter(now);
      day = DateTime(day.year, day.month, day.day + 1)
    ) {
      final date = dayKey(day);
      final blocks = date == _temporaryDay ? _plan : daily;
      for (final (i, b) in blocks.indexed) {
        final stop = blocks.endMinute(i);
        final boundary = DateTime(
          day.year,
          day.month,
          day.day,
          stop ~/ 60,
          stop % 60,
        );
        if (!boundary.isAfter(from) || boundary.isAfter(now)) continue;
        final q = PetQuestion(date, b, stop);
        if (_questions.containsKey(q.key) ||
            _history[date]?.done.containsKey(b.id) == true) {
          continue;
        }
        _questions[q.key] = q;
        changed = true;
      }
    }
    return changed;
  }

  Block? refresh() {
    final previous = active;
    final before = now;
    now = _clock();
    if (minute == minutesOf(before) && dayKey(now) == dayKey(before)) {
      return null;
    }
    final prompt =
        dayKey(now) == dayKey(before) &&
            previous != active &&
            end(previous) == minute &&
            !today.done.containsKey(_plan[previous].id)
        ? _plan[previous]
        : null;
    final collected = _collectEnded(before);
    if (_expire() || collected) {
      _commit();
    } else {
      notifyListeners();
    }
    return prompt;
  }

  void nightTick() {
    refresh();
    if (!(tracking && access) && _hidden == null && night && energy > 0) {
      energy = max(0, energy - 2);
      _commit();
    }
  }

  void hide() {
    if (_hidden != null) return;
    _hidden = _clock();
    _commit();
  }

  void resume() {
    refresh();
    final hidden = _hidden;
    if (hidden == null) return;
    _hidden = null;
    if (!(tracking && access)) {
      final earliest = now.subtract(const Duration(days: 1));
      var cursor = hidden.isBefore(earliest) ? earliest : hidden;
      var slept = 0;
      const step = Duration(minutes: 1);
      while (!cursor.add(step).isAfter(now)) {
        final i = indexAt(minutesOf(cursor));
        if (_plan[i].activity == Activity.sleep) {
          final endMinute = end(i);
          final wakeDay = DateTime(
            cursor.year,
            cursor.month,
            cursor.day +
                (endMinute < minutesOf(cursor) && endMinute != 1440 ? 1 : 0),
          );
          final key = dayKey(wakeDay);
          final log = _history.putIfAbsent(key, DayLog.new);
          if (log.hours == null && log.screenMinutes == null) {
            log.restMinutes++;
            slept++;
          }
        }
        cursor = cursor.add(step);
      }
      if (today.hours == null) energy = min(100, energy + slept ~/ 6);
    }
    _commit();
  }

  // Keep the original LifePet JSON shape, including minute keys and item indices.
  String encode() => jsonEncode({
    if (_firstUse != null) 'firstUse': dayKey(_firstUse!),
    if (plus) 'plus': true,
    'alerts': alerts,
    if (tracking) 'tracking': true,
    if (customWidget) 'customWidget': true,
    if (widgetFriend.isNotEmpty) 'widgetFriend': widgetFriend,
    'name': name,
    'coins': coins,
    'v': [energy, discipline, health],
    'xp': xp,
    'items': [for (final i in items) i.index],
    'wear': [for (final i in wear) i.index],
    if (_questions.isNotEmpty) 'questions': questions,
    'log': _history,
    'plan': _plan,
    if (_temporaryDay != null) 'temporaryDay': _temporaryDay,
    if (_checkpoint != null) 'checkedAt': _checkpoint!.millisecondsSinceEpoch,
    if (_hidden != null) 'hidden': _hidden!.millisecondsSinceEpoch,
  });
  void restore(String data) {
    final json = jsonDecode(data) as Map<String, dynamic>;
    if (json['firstUse'] != null) _firstUse = parseDay(json['firstUse']);
    final values = (json['v'] as List).cast<int>();
    plus = json['plus'] == true;
    // Older saves omitted the flag when reminders were off by default.
    alerts = json['alerts'] != false;
    tracking = json['tracking'] == true;
    customWidget = plus && json['customWidget'] == true;
    widgetFriend = json['widgetFriend'] ?? '';
    name = json['name'];
    coins = json['coins'];
    xp = json['xp'];
    energy = values[0].clamp(0, 100);
    discipline = values[1].clamp(0, 100);
    health = values[2].clamp(0, 100);
    items.addAll([for (final i in json['items']) Item.values[i]]);
    wear.addAll([for (final i in json['wear']) Item.values[i]]);
    if (!plus) wear.removeWhere((item) => item.premium);
    for (final raw in json['questions'] ?? []) {
      final q = PetQuestion.fromJson(raw);
      _questions[q.key] = q;
    }
    _history.addAll(
      (json['log'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, DayLog.fromJson(v)),
      ),
    );
    _plan
      ..clear()
      ..addAll([for (final b in json['plan']) Block.fromJson(b)]);
    var last = -1;
    if (_plan.isEmpty) throw const FormatException();
    for (final b in _plan) {
      if (b.start <= last || b.start >= 1440) throw const FormatException();
      last = b.start;
    }
    if (json['hidden'] != null) {
      _hidden = DateTime.fromMillisecondsSinceEpoch(json['hidden']);
    }
    _temporaryDay = json["temporaryDay"];
    final timestamp = json['checkedAt'] ?? json['hidden'];
    if (timestamp != null) {
      _checkpoint = DateTime.fromMillisecondsSinceEpoch(timestamp);
      if (_collectEnded(_checkpoint!)) _commit();
    }
    if (_expire()) _commit();
    resume();
  }

  void _commit() {
    if (_checkpoint != null) _checkpoint = now;
    today;
    notifyListeners();
    final write = persist;
    if (write == null) return;
    final snapshot = encode();
    _writing = _writing.then((_) async {
      var failed = false;
      try {
        await write(snapshot);
      } catch (_) {
        failed = true;
      }
      if (saveFailed != failed) {
        saveFailed = failed;
        notifyListeners();
      }
    });
  }
}

class MemoryRound {
  MemoryRound(Random random) : cards = ([0, 1, 2, 0, 1, 2]..shuffle(random));
  final List<int> cards;
  final matched = <int>{};
  int? first, second;
  int turns = 6;
  bool get won => matched.length == cards.length;
  bool get over => won || turns == 0;
  bool visible(int i) => matched.contains(i) || first == i || second == i;
  void flip(int i) {
    if (over || i < 0 || i >= cards.length || visible(i) || second != null) {
      return;
    }
    if (first == null) {
      first = i;
      return;
    }
    turns--;
    if (cards[first!] == cards[i]) {
      matched.addAll([first!, i]);
      first = null;
    } else {
      second = i;
    }
  }

  void conceal() {
    if (second != null) {
      first = null;
      second = null;
    }
  }
}
