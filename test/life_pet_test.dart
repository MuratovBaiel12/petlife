import 'dart:convert';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:petlife/domain/day.dart';
import 'package:petlife/domain/life_pet.dart';

void main() {
  late DateTime now;
  late LifePet pet;
  setUp(() {
    now = DateTime(2026, 12, 13, 12);
    pet = LifePet(clock: () => now, random: Random(1));
  });
  test('Block questions default on and respect a saved opt-out', () {
    expect(pet.alerts, isTrue);
    pet.options(reminders: false);
    final fresh = LifePet(clock: () => now)..restore(pet.encode());
    expect(fresh.alerts, isFalse);
  });
  test('Initial stats', () {
    expect([pet.energy, pet.discipline, pet.health], [60, 20, 70]);
  });
  test('One day only, including missed questions after cold start', () {
    pet.startTracking();
    expect(
      pet.saveBlock(
        const Block(
          810,
          'Врач',
          Activity.other,
          '',
          2,
          null,
          true,
          Importance.call,
        ),
      ),
      isTrue,
    );
    expect(
      pet.saveBlock(
        const Block(
          840,
          'Урок',
          Activity.study,
          '',
          3,
          null,
          false,
          Importance.notify,
        ),
      ),
      isTrue,
    );
    final snapshot = pet.encode();
    final same = LifePet(clock: () => now)..restore(snapshot);
    expect(
      same.plan.firstWhere((b) => b.temporary).importance,
      Importance.call,
    );
    now = DateTime(2026, 12, 14, 16);
    same.refresh();
    final cold = LifePet(clock: () => now)..restore(snapshot);
    for (final model in [cold, same]) {
      expect(model.plan.any((b) => b.temporary), isFalse);
      expect(
        model.plan.firstWhere((b) => b.start == 840).importance,
        Importance.notify,
      );
      expect(
        model.questions.where((q) => q.block.temporary).single.date,
        '13.12.2026',
      );
    }
  });
  test('Original browser format survives a save and restart', () {
    const raw =
        '{"name":"Кекс","coins":30,"v":[50,60,70],"xp":7,"items":[0,1],"wear":[0],"log":{"13.12.2026":{"done":{"0":"✓"},"food":[0,2],"hours":6.5}},"plan":[[0,"Сон",0,""],[360,"Подъём",1,"Завтрак"]]}';
    pet.restore(raw);
    expect(pet.level, 2);
    expect(pet.today.completed, 1);
    expect(pet.wear, {Item.bow});
    expect(pet.active, 1);
    expect(pet.alerts, isTrue);
    expect(jsonDecode(pet.encode()), {
      ...jsonDecode(raw) as Map<String, dynamic>,
      'alerts': true,
    });
  });
  test('Completion, skip, level, midnight and daily reset', () {
    expect(pet.finish(pet.plan.last, true), isFalse);
    expect(pet.finish(pet.plan.first, true), isTrue);
    expect(pet.finish(pet.plan.first, true), isFalse);
    expect(pet.discipline, 28);
    expect(pet.coins, 130);
    expect(pet.finish(pet.plan[1], false), isTrue);
    expect(pet.discipline, 23);
    now = DateTime(2026, 12, 13, 23, 59);
    for (final b in pet.plan.skip(2)) {
      pet.finish(b, true);
    }
    expect(pet.level, 2);
    expect(pet.discipline, 55);
    now = DateTime(2026, 12, 14);
    expect(pet.refresh(), isNull);
    expect(pet.today.completed, 0);
    expect(pet.finish(pet.plan.first, true), isTrue);
    expect(pet.recent.last.value.completed, 5);
  });
  test('Boundary prompt only once, never for an already recorded block', () {
    now = DateTime(2026, 12, 13, 15);
    expect(pet.refresh(), defaultPlan[2]);
    expect(pet.refresh(), isNull);
    pet.finish(pet.plan[3], true);
    now = DateTime(2026, 12, 13, 16);
    expect(pet.refresh(), isNull);
  });
  test('Plan stays sorted with a fixed start even for a single block', () {
    expect(
      pet.saveBlock(
        const Block(1, 'Сон', Activity.sleep),
        replacing: pet.plan.first,
      ),
      false,
    );
    expect(pet.saveBlock(const Block(600, 'Чтение', Activity.study)), false);
    expect(pet.saveBlock(const Block(1440, 'Завтра', Activity.rest)), false);
    for (final b in pet.plan) {
      pet.remove(b);
    }
    expect(pet.plan.length, 1);
    expect(pet.end(0), 1440);
    expect(pet.saveBlock(const Block(570, 'Прогулка', Activity.rest)), true);
    expect(pet.end(0), 570);
  });
  test('Sleep overlap is counted across a restart, manual entry overrides', () {
    now = DateTime(2026, 12, 13, 7);
    pet.hide();
    now = DateTime(2026, 12, 13, 10);
    final restored = LifePet(clock: () => now)..restore(pet.encode());
    expect(restored.energy, 70);
    restored.resume();
    expect(restored.energy, 70);
    now = DateTime(2026, 12, 14, 1);
    expect(restored.recordSleep(4.1), false);
    expect(restored.recordSleep(4.5), true);
    restored.hide();
    now = DateTime(2026, 12, 14, 4);
    restored.resume();
    expect(restored.energy, 54);
    restored.nightTick();
    expect(restored.energy, 52);
  });
  test('Meals and equipment respect limits and ownership', () {
    pet.eat(Meal.healthy);
    pet.eat(Meal.healthy);
    pet.eat(Meal.fast);
    expect(pet.health, 81);
    expect(pet.today.food, [2, 2, 0]);
    pet.toggle(Item.bow);
    pet.toggle(Item.crown);
    expect(pet.wear, {Item.crown});
    expect(pet.toggle(Item.sky), false);
    expect(pet.guess(1), isNull);
    pet.toggle(Item.bow);
    expect(pet.wear, {Item.bow});
    expect(pet.coins, 0);
  });
  test('Sky stays equipped and fish game charges per try', () {
    pet.finish(pet.plan.first, true);
    pet.finish(pet.plan[1], true);
    pet.toggle(Item.sky);
    pet.toggle(Item.bow);
    expect(pet.wear, {Item.sky, Item.bow});
    pet.finish(pet.plan[2], true);
    final fish = pet.guess(2);
    expect(fish, inInclusiveRange(1, 3));
    expect(pet.coins, fish == 2 ? 20 : 5);
  });

  test('Midnight and 24 hour labels', () {
    expect(timeLabel(1440), '00:00');
    expect(timeLabel(1439), '23:59');
    expect(timeLabel(65), '01:05');
  });
  test('Screen estimate and manual override', () {
    pet.options(screen: true);
    pet.updateScreen(240, 480);
    expect(pet.energy, 48);
    pet.recordSleep(8);
    pet.updateScreen(0, 480);
    expect(pet.energy, 96);
  });
  test('Previous-day notification only awards once', () {
    expect(pet.answer('12.12.2026', 1140, true), true);
    expect(pet.answer('12.12.2026', 1140, true), false);
    expect(pet.coins, 130);
    expect(pet.today.completed, 0);
  });
  test('Plus trial and skin do not debit coins', () {
    expect(pet.toggle(Item.ginger), false);
    pet.options(premium: true);
    expect(pet.toggle(Item.ginger), true);
    expect(pet.coins, 120);
    pet.options(premium: false);
    expect(pet.wear, isEmpty);
  });

  test('Carried reminders, push answers and moved blocks retain identity', () {
    now = DateTime(2026, 12, 13, 15);
    pet.refresh();
    final saved = LifePet(clock: () => now)..restore(pet.encode());
    expect(saved.questions.single.block.name, 'Учёба');
    final original = saved.plan;
    final draft = [...original]..[2] = original[2].at(660);
    draft.insert(2, const Block(600, 'Чтение', Activity.rest, '', 3, -10));
    expect(saved.retime(original, draft), isTrue);
    expect(saved.answer(dayKey(now), 600, true), true);
    expect(saved.questions, isEmpty);
    expect(saved.finish(saved.plan[3], true), false);
    expect(saved.finish(saved.plan[2], false), true);
    expect(saved.discipline, 23);
  });
  test('One hour on either side, with short slot fallback', () {
    expect(insertion(defaultPlan, 2), (start: 600, end: 660));
    expect(insertion(defaultPlan, 3), (start: 840, end: 900));
    expect(
      insertion(const [
        Block(0, 'А', Activity.rest),
        Block(30, 'Б', Activity.rest),
        Block(60, 'В', Activity.rest),
      ], 1),
      (start: 30, end: 45),
    );
  });

  test(
    'Recover missed blocks on cold start including midnight and push answers',
    () {
      pet.startTracking();
      pet.answer(dayKey(now), 600, true);
      final saved = pet.encode();
      now = DateTime(2026, 12, 14, 1, 10);
      final resumed = LifePet(clock: () => now)..restore(saved);
      expect(resumed.questions.map((q) => q.block.start), [900, 960, 1140]);
      expect(resumed.questions.last.date, '13.12.2026');
      resumed.answer('13.12.2026', 900, false);
      final again = LifePet(clock: () => now)..restore(resumed.encode());
      expect(again.questions.map((q) => q.block.start), [960, 1140]);
    },
  );

  test('Installation counts local calendar days including the first', () {
    pet.startTracking();
    expect(pet.dayNumber, 1);
    pet.setInstallation(DateTime(2026, 12, 10, 23, 59));
    expect(pet.dayNumber, 4);
    now = DateTime(2026, 12, 14);
    pet.refresh();
    expect(pet.dayNumber, 5);
    final browser = LifePet(clock: () => now)..restore(pet.encode());
    expect(browser.dayNumber, 2);
    expect(browser.hasInstallDate, isFalse);
  });
  test('Push response survives edits, restart and duplicate delivery', () {
    final q = PetQuestion('12.12.2026', pet.plan[2], 900);
    pet.enqueue(q);
    expect(pet.pendingFor(q.date).length, 1);
    final stamp = DateTime(2026, 12, 13, 7, 33);
    expect(
      pet.answer(q.date, q.block.id, false, push: true, answeredAt: stamp),
      true,
    );
    pet.enqueue(q);
    expect(pet.questions, isEmpty);
    expect(pet.answer(q.date, q.block.id, true), false);
    pet.remove(q.block);
    final restored = LifePet(clock: () => now)..restore(pet.encode());
    final log = restored.logFor(q.date);
    expect(log.completed, 0);
    expect(log.answers[600]!.text, q.block.question);
    expect(log.answers[600]!.at, stamp);
    expect(log.answers[600]!.push, true);
    expect(restored.lateAnswers(dayKey(now)).single.yes, false);
    expect(restored.pendingFor(q.date), isEmpty);
  });
}
