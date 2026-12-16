import 'day.dart';
import 'life_pet.dart';

class Insights {
  Insights(LifePet pet, int days) {
    for (int i = days - 1; i >= 0; i--) {
      final date = DateTime(pet.now.year, pet.now.month, pet.now.day - i);
      final key = dayKey(date);
      final log = pet.logFor(key);
      final waiting = pet.pendingFor(key).length;
      rows.add((day: date, log: log, waiting: waiting));
      pending += waiting;
      completed += log.completed;
      answered += log.done.length;
      if (log.sleep case final h?) {
        hours += h;
        nights++;
      }
      for (final meal in log.food) {
        if (meal >= 0 && meal < 3) meals[meal]++;
      }
      for (final entry in log.answers.entries) {
        if (log.done[entry.key] == '✓') continue;
        final title = entry.value.name;
        missed[title] = (missed[title] ?? 0) + 1;
      }
    }
  }
  final rows = <({DateTime day, DayLog log, int waiting})>[];
  final meals = [0, 0, 0];
  final missed = <String, int>{};
  int completed = 0, answered = 0, pending = 0, nights = 0;
  double hours = 0;
  double? get average => nights == 0 ? null : hours / nights;
  int? get percent =>
      answered == 0 ? null : (100 * completed / answered).round();
  String? get hardest => missed.isEmpty
      ? null
      : missed.keys.reduce((a, b) => missed[a]! >= missed[b]! ? a : b);
}
