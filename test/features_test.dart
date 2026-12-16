import 'dart:convert';
import 'package:petlife/main.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petlife/domain/life_pet.dart';
import 'package:petlife/domain/day.dart';
import 'package:petlife/domain/companion.dart';
import 'package:petlife/domain/insights.dart';
import 'package:petlife/ui/dialogs.dart';
import 'package:petlife/ui/insights.dart';
import 'package:petlife/ui/world.dart';
import 'package:petlife/ui/theme.dart';

void main() {
  late DateTime now;
  late LifePet pet;
  setUp(() {
    now = DateTime(2026, 12, 16, 12);
    pet = LifePet(clock: () => now, random: Random(4));
  });

  testWidgets('First start names a pet and keeps the initial stats', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 720);
    addTearDown(t.view.reset);
    await t.pumpWidget(LifePetApp(pet: pet, welcome: true));
    await t.enterText(find.byType(TextField), 'Ирис');
    final start = find.text('Открыть мой день');
    await t.ensureVisible(start);
    await t.pump();
    await t.tap(start);
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Ирис'), findsOneWidget);
    expect([pet.energy, pet.discipline, pet.health], [60, 20, 70]);
    expect(t.takeException(), isNull);
  });

  test('Screen-off estimates belong to the wake day and keep manual edits', () {
    pet.options(screen: true);
    pet.updateScreen(15, 20, ongoing: true, tomorrow: true);
    expect(pet.today.sleep, isNull);
    expect(pet.logFor('17.12.2026').screenMinutes, 15);
    now = DateTime(2026, 12, 17, 8);
    pet.refresh();
    pet.updateScreen(455, 510);
    expect(pet.energy, 91);
    expect(pet.today.screenMinutes, 455);
    expect(pet.today.elapsed, 510);
    pet.recordSleep(6);
    pet.updateScreen(500, 510);
    expect(pet.energy, 72);
    final restored = LifePet(clock: () => now)..restore(pet.encode());
    expect(restored.today.sleep, 6);
  });

  test('Overnight fallback combines both sides of midnight once', () {
    final plan = pet.plan;
    expect(pet.retime(plan, [...plan.skip(1), plan.first.at(1380)]), isTrue);
    now = DateTime(2026, 12, 16, 23);
    pet.refresh();
    pet.hide();
    now = DateTime(2026, 12, 17, 7);
    pet.resume();
    expect(pet.today.sleep, 8);
    final restored = LifePet(clock: () => now)..restore(pet.encode());
    expect(restored.today.sleep, 8);
    expect(restored.logFor('16.12.2026').sleep, isNull);
  });

  test('Trends use calendar windows, missing nights are not zero', () {
    pet.recordSleep(7);
    pet.eat(Meal.fast);
    pet.eat(Meal.regular);
    pet.eat(Meal.healthy);
    pet.answer('16.12.2026', 600, false);
    pet.answer('10.12.2026', 480, true);
    pet.answer('09.12.2026', 960, true);
    pet.enqueue(PetQuestion('13.12.2026', pet.plan.last, 1440));
    final week = Insights(pet, 7);
    expect(week.rows.length, 7);
    expect(week.average, 7);
    expect(week.meals, [1, 1, 1]);
    expect(week.pending, 1);
    expect(week.percent, 50);
    expect(week.hardest, 'Учёба');
    expect(Insights(pet, 30).percent, 67);
  });

  test('Memory match grants the prize exactly once', () {
    final game = pet.startMemory()!;
    expect(pet.coins, 115);
    game.flip(0);
    game.flip(0);
    expect(game.turns, 6);
    game.flip(game.cards.lastIndexOf(game.cards.first));
    for (int i = 0; i < 6; i++) {
      if (!game.visible(i)) {
        game.flip(i);
        game.flip(game.cards.lastIndexOf(game.cards[i]));
      }
    }
    expect(game.won, isTrue);
    expect(pet.settleMemory(game), isTrue);
    expect(pet.settleMemory(game), isFalse);
    expect(pet.coins, 130);
  });
  test('Exhausting turns does not take more coins', () {
    final game = pet.startMemory()!;
    for (int i = 0; i < 6; i++) {
      game.flip(0);
      game.flip(game.cards.indexWhere((c) => c != game.cards.first));
      game.conceal();
    }
    expect(game.over, isTrue);
    expect(game.won, isFalse);
    expect(pet.settleMemory(game), isTrue);
    expect(pet.coins, 115);
  });
  test('Friend card preserves costume without exposing the plan', () {
    pet.options(premium: true);
    pet.toggle(Item.ginger);
    pet.toggle(Item.crown);
    final raw = jsonEncode(Companion.of(pet));
    expect(raw, isNot(contains('Завтрак')));
    final profile = Companion.parse(jsonDecode(raw))!;
    expect(profile.has(Companion.crown), isTrue);
    expect(profile.has(Companion.ginger), isTrue);
    expect(Companion.parse(['Моти', 'Отдыхает'])?.look, 0);
    expect(Companion.parse(['', '', 999]), isNull);
    pet.options(premium: false);
    expect(Companion.of(pet).has(Companion.ginger), isFalse);
  });

  testWidgets('Widget avatar is a PNG, outfit changes it', (t) async {
    final first = await t.runAsync(() => renderCompanion(Companion.of(pet)));
    expect(first!.getUint32(0), 0x89504e47);
    pet.toggle(Item.bow);
    final next = await t.runAsync(() => renderCompanion(Companion.of(pet)));
    expect(
      first.buffer.asUint8List(),
      isNot(equals(next!.buffer.asUint8List())),
    );
  });
  testWidgets('Trends on small phone with 30 columns', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 850);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: petTheme(),
        home: Scaffold(body: SingleChildScrollView(child: Trends(pet))),
      ),
    );
    await t.tap(find.text('30 дней'));
    await t.pumpAndSettle();
    await t.tap(find.text('План'));
    await t.pumpAndSettle();
    expect(find.textContaining('нет ответов'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
  testWidgets('Play memory through the game menu', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: petTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => openPanel(context, pet, Panel.play),
              child: const Text('play'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('play'));
    await t.pumpAndSettle();
    await t.tap(find.text('Начать · 5 🪙'));
    await t.pumpAndSettle();
    expect(find.text('?'), findsNWidgets(6));
    expect(pet.coins, 115);
    await t.tap(find.text('?').first);
    await t.pumpAndSettle();
    expect(find.text('?'), findsNWidgets(5));
  });
}
