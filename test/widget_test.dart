import 'package:petlife/domain/day.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petlife/domain/life_pet.dart';
import 'package:petlife/main.dart';

void main() {
  Future<LifePet> load(WidgetTester t, {double width = 375}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = Size(width, 850);
    addTearDown(t.view.reset);
    final pet = LifePet(clock: () => DateTime(2026, 12, 13, 13, 20));
    await t.pumpWidget(LifePetApp(pet: pet));
    await t.pump(const Duration(milliseconds: 300));
    return pet;
  }

  Future<void> tap(WidgetTester t, Finder finder) async {
    final target = finder.hitTestable().first;
    await t.tap(target);
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
  }

  for (final width in [320, 390, 800, 801, 940, 941, 1440]) {
    testWidgets('Home at width $width', (t) async {
      await load(t, width: width.toDouble());
      expect(find.text('13:20'), findsOneWidget);
      expect(find.text('Моти'), findsOneWidget);
      expect(find.text('Мой день'), findsNWidgets(2));
      await tap(t, find.text('Расписание'));
      expect(find.text('Добавить блок'), findsOneWidget);
      await tap(t, find.byTooltip('Закрыть'));
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Feed, sleep, rename and view history', (t) async {
    final pet = await load(t);
    await tap(t, find.text('Покормить'));
    await tap(t, find.textContaining('Полезная еда'));
    expect(pet.health, 78);
    expect(find.text('Мур-р! Спасибо!'), findsOneWidget);
    await tap(t, find.text('Сон'));
    await t.enterText(find.byType(TextField), '6,5');
    await tap(t, find.text('Сохранить'));
    expect(pet.energy, 78);
    await tap(t, find.byTooltip('Настройки'));
    await t.enterText(find.byType(TextField), 'Снежок');
    await tap(t, find.text('Сохранить'));
    expect(find.text('Снежок'), findsOneWidget);
    await tap(t, find.text('Прогресс'));
    expect(find.textContaining('Еда — 1'), findsOneWidget);
    expect(find.textContaining('6.5 ч'), findsOneWidget);
  });
  testWidgets('Dial hit testing, feedback and return to dashboard', (t) async {
    await load(t, width: 1280);
    await tap(t, find.text('Давай начнём с малого!'));
    expect(find.text('Мур-р-р!'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    expect(find.text('Давай начнём с малого!'), findsOneWidget);
    final center = t.getCenter(find.text('13:20'));
    await t.tapAt(center + const Offset(131, 0));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Всё получилось?'), findsNothing);
    expect(find.text('Мини-заметки'), findsOneWidget);
    expect(find.text('Изменить блок'), findsNothing);
    await tap(t, find.byTooltip('Добавить заметку'));
    await t.enterText(find.byType(TextField), 'Позвонить');
    await tap(t, find.text('Сохранить'));
    await tap(t, find.byTooltip('Добавить заметку'));
    await t.enterText(find.byType(TextField), 'Погулять');
    await tap(t, find.text('Сохранить'));
    await tap(t, find.byTooltip('Редактировать заметки'));
    await tap(t, find.byTooltip('Изменить заметку').last);
    await t.enterText(find.byType(TextField), 'Читать');
    await tap(t, find.text('Сохранить'));
    await tap(t, find.byTooltip('Закрыть'));
    expect(find.textContaining('Позвонить'), findsOneWidget);
    expect(find.textContaining('Читать'), findsOneWidget);
  });
  testWidgets('Long labels, small phone, keyboard open', (t) async {
    final pet = await load(t, width: 320);
    pet.rename('Снежный кот');
    t.platformDispatcher.textScaleFactorTestValue = 1.25;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pump();
    await tap(t, find.byTooltip('Настройки'));
    await t.enterText(find.byType(TextField), 'Рыжик');
    t.view.viewInsets = const FakeViewPadding(bottom: 340);
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await t.ensureVisible(find.text('Сохранить'));
    await t.pump();
    await tap(t, find.text('Сохранить'));
    expect(pet.name, 'Рыжик');
    expect(t.takeException(), isNull);
  });
  testWidgets('Shop and play', (t) async {
    final pet = await load(t, width: 1280);
    await tap(t, find.text('Магазин'));
    await tap(t, find.text('40 🪙'));
    expect(pet.wear, contains(Item.bow));
    await tap(t, find.text('100 🪙'));
    expect(find.text('Не хватает монет'), findsOneWidget);
    await tap(t, find.byTooltip('Закрыть'));
    await tap(t, find.text('Поиграть'));
    await tap(t, find.text('📦 1'));
    expect([75, 90], contains(pet.coins));
    await tap(t, find.text('Ещё раз'));
    expect(find.text('📦 2'), findsOneWidget);
  });

  testWidgets('Add and remove a schedule block without answering', (t) async {
    final pet = await load(t);
    await tap(t, find.text('Расписание'));
    await tap(t, find.text('Добавить блок'));
    await t.enterText(find.byType(TextField).first, 'Чтение');
    await t.enterText(find.byType(TextField).at(1), '10:00');
    await tap(t, find.text('Сохранить'));
    expect(find.textContaining('свободное время'), findsOneWidget);
    await t.enterText(find.byType(TextField).at(1), '12:15');
    await t.ensureVisible(find.text('Сохранить'));
    await t.pump();
    await tap(t, find.text('Сохранить'));
    expect(pet.plan[pet.active].name, 'Чтение');
    await tap(
      t,
      find.descendant(of: find.byType(Dialog), matching: find.text('Чтение')),
    );
    expect(find.text('Всё получилось?'), findsNothing);
    expect(pet.xp, 0);
    await tap(t, find.text('Удалить блок'));
    expect(pet.plan.length, 6);
  });

  testWidgets('Midnight handle crosses both ways and survives restore', (
    t,
  ) async {
    final pet = await load(t, width: 1280);
    for (final left in [true, false]) {
      await tap(t, find.text('Изменить'));
      final handle = find.byKey(ValueKey('handle-${left ? 0 : 5}'));
      expect(handle, findsOneWidget);
      await t.drag(handle, Offset(left ? -35 : 70, 0));
      await t.pump();
      await tap(t, find.text('Сохранить'));
      final saved = LifePet()..restore(pet.encode());
      final sleep = saved.plan.singleWhere((b) => b.activity == Activity.sleep);
      expect(sleep.start, left ? greaterThan(1200) : inInclusiveRange(1, 200));
      expect(
        saved.plan[saved.indexAt(0)].activity,
        left ? Activity.sleep : Activity.rest,
      );
      expect(saved.end(saved.plan.length - 1), saved.plan.first.start);
      expect(saved.plan.length, 6);
    }
  });

  for (final width in [320.0, 390.0, 1280.0]) {
    testWidgets('Dial keeps its bounds while editing at $width', (t) async {
      await load(t, width: width);
      final dial = find.byKey(const ValueKey('day-dial'));
      await t.ensureVisible(find.text('Изменить'));
      await t.pump();
      final bounds = t.getRect(dial);
      await tap(t, find.text('Изменить'));
      expect(t.getRect(dial), bounds);
      expect(find.byKey(const ValueKey('plus-0')), findsOneWidget);
      await tap(t, find.byTooltip('Отмена'));
      expect(t.getRect(dial), bounds);
    });
  }

  testWidgets('Drag boundaries only in edit mode, cancel and save', (t) async {
    final pet = await load(t, width: 1280);
    final handle = find.byKey(const ValueKey('handle-1'));
    expect(handle, findsNothing);
    for (final cancel in [true, false]) {
      await tap(t, find.text('Изменить'));
      expect(handle, findsOneWidget);
      await t.drag(handle, const Offset(-26, 35));
      await t.pump();
      expect(pet.plan[1].start, 480);
      expect(find.text('Начало'), findsOneWidget);
      await tap(t, cancel ? find.byTooltip('Отмена') : find.text('Сохранить'));
      expect(handle, findsNothing);
      if (cancel) {
        expect(pet.plan[1].start, 480);
      } else {
        expect(pet.plan[1].start, greaterThan(480));
      }
    }
  });

  testWidgets('Daily preset uses its category name and start notification', (
    t,
  ) async {
    final pet = await load(t, width: 1280);
    await tap(t, find.text('Изменить'));
    await tap(t, find.byKey(const ValueKey('plus-2')));
    await tap(t, find.text('Навсегда'));
    await tap(t, find.text('Другое'));
    await tap(t, find.text('Работа').last);
    expect(find.byType(TextField), findsNothing);
    await tap(t, find.text('Не беспокоить'));
    await tap(t, find.text('Уведомление').last);
    await tap(t, find.text('Добавить'));
    await tap(t, find.text('Сохранить'));
    final tomorrow = LifePet(clock: () => DateTime(2026, 12, 14))
      ..restore(pet.encode());
    expect(tomorrow.plan[2].name, 'Работа');
    expect(tomorrow.plan[2].importance, Importance.notify);
    expect(tomorrow.plan[2].temporary, isFalse);
  });

  testWidgets('Temporary call from the dial restores the daily boundary', (
    t,
  ) async {
    final pet = await load(t, width: 1280);
    await tap(t, find.text('Изменить'));
    await tap(t, find.byKey(const ValueKey('plus-2')));
    await tap(t, find.text('Временно'));
    expect(find.textContaining('до полуночи'), findsNothing);
    await t.enterText(find.byType(TextField), 'Врач');
    await tap(t, find.text('Не беспокоить'));
    await tap(t, find.text('Позвонить').last);
    await t.ensureVisible(find.text('Добавить'));
    await tap(t, find.text('Добавить'));
    await tap(t, find.text('Сохранить'));
    expect(pet.plan[2].temporary, isTrue);
    expect(pet.plan[2].importance, Importance.call);
    expect(pet.plan[3].start, 660);
    final tomorrow = LifePet(clock: () => DateTime(2026, 12, 14))
      ..restore(pet.encode());
    expect(tomorrow.plan.length, 6);
    expect(tomorrow.plan[2].start, 600);
  });

  testWidgets('Insert a coloured hour, cancel then save', (t) async {
    final pet = await load(t, width: 1280);
    for (final cancel in [true, false]) {
      await tap(t, find.text('Изменить'));
      await tap(t, find.byKey(const ValueKey('plus-2')));
      expect(find.text('10:00 – 11:00 · 60 мин'), findsNothing);
      await t.enterText(find.byType(TextField), 'Математика');
      await tap(t, find.byTooltip('Зелёный'));
      await tap(t, find.text('Добавить'));
      expect(pet.plan.length, 6);
      await tap(t, cancel ? find.byTooltip('Отмена') : find.text('Сохранить'));
      expect(pet.plan.length, cancel ? 6 : 7);
    }
    final saved = LifePet()..restore(pet.encode());
    expect(saved.plan[2].name, 'Математика');
    expect(saved.plan[2].tint, 4);
    expect(saved.plan[3].start, 660);
  });
  testWidgets('Questions answered once in the speech bubble', (t) async {
    final pet = await load(t);
    pet.enqueue(PetQuestion('12.12.2026', pet.plan[2], 900));
    await t.pump();
    expect(find.text('?'), findsOneWidget);
    await tap(t, find.byKey(const ValueKey('messages')));
    expect(find.textContaining('Ты был на занятии'), findsOneWidget);
    await tap(t, find.text('Да'));
    expect(pet.coins, 130);
    expect(pet.questions, isEmpty);
    expect(find.text("?"), findsNothing);
    expect(pet.answer('12.12.2026', 600, true), false);
    expect(pet.coins, 130);
  });

  testWidgets('Tap a sector to change name, colour and delete in draft', (
    t,
  ) async {
    final pet = await load(t, width: 1280);
    await tap(t, find.text('Изменить'));
    Future<void> sector() async {
      final center = t.getCenter(find.text('13:20'));
      await t.tapAt(center + const Offset(126, 0));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
    }

    await sector();
    await t.enterText(find.byType(TextField), 'Тихий час');
    await tap(t, find.byTooltip('Зелёный'));
    await tap(t, find.text('Применить'));
    expect(pet.plan.first.name, 'Сон');
    await tap(t, find.text('Сохранить'));
    expect(pet.plan.first.name, 'Тихий час');
    expect(pet.plan.first.tint, 4);
    await tap(t, find.text('Изменить'));
    await sector();
    await tap(t, find.text('Удалить блок'));
    await tap(t, find.byTooltip('Отмена'));
    expect(pet.plan.length, 6);
    await tap(t, find.text('Изменить'));
    await sector();
    await tap(t, find.text('Удалить блок'));
    await tap(t, find.text('Сохранить'));
    expect(pet.plan.length, 5);
    expect(pet.plan.first.start, 0);
    expect(pet.plan.first.name, 'Утро');
  });
  testWidgets('End of block only raises question bubble until answered', (
    t,
  ) async {
    var now = DateTime(2026, 12, 13, 14, 59);
    final pet = LifePet(clock: () => now);
    await t.pumpWidget(LifePetApp(pet: pet));
    now = DateTime(2026, 12, 13, 15, 30);
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(Dialog), findsNothing);
    await tap(t, find.text('?'));
    await tap(t, find.byTooltip('Закрыть'));
    await tap(t, find.text('?'));
    await tap(t, find.text('Нет'));
    expect(pet.discipline, 15);
    expect(find.text('?'), findsNothing);
  });

  testWidgets('Progress shows daily status and navigates to past questions', (
    t,
  ) async {
    final pet = await load(t, width: 320);
    pet.setInstallation(DateTime(2026, 12, 10));
    pet.enqueue(PetQuestion('12.12.2026', pet.plan[2], 900));
    pet.answer(
      '12.12.2026',
      600,
      true,
      push: true,
      answeredAt: DateTime(2026, 12, 12, 15, 21),
    );
    pet.enqueue(PetQuestion('13.12.2026', pet.plan[1], 600));
    await t.pump();
    await tap(t, find.text('Прогресс'));
    expect(find.text('День 4 с LifePet'), findsOneWidget);
    expect(find.text('Без ответа'), findsOneWidget);
    await tap(t, find.byTooltip('Предыдущий день'));
    expect(find.text('Ответы по блокам · 1 из 1'), findsOneWidget);
    expect(find.text('Уведомление · 15:21'), findsOneWidget);
    expect(find.text('Без ответа'), findsNothing);
    await tap(t, find.byTooltip('Следующий день'));
    expect(find.text('Сегодня'), findsOneWidget);
  });
}
