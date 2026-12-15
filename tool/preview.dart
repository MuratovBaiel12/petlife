import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petlife/main.dart';
import 'package:petlife/domain/day.dart';
import 'package:petlife/domain/life_pet.dart';

void main() {
  for (final width in [375, 1280]) {
    testWidgets('Preview $width', (t) async {
      await t.runAsync(() async {
        final loader = FontLoader('LifePetSans');
        for (final f in ['regular', 'bold', 'black']) {
          loader.addFont(rootBundle.load('assets/fonts/roboto-$f.ttf'));
        }
        await loader.load();
        final icons = FontLoader('MaterialIcons')
          ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
        await icons.load();
      });
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width.toDouble(), width == 375 ? 820 : 1000);
      addTearDown(t.view.reset);
      var now = DateTime(2026, 12, 13, 13, 20);
      final pet = LifePet(clock: () => now);
      final key = GlobalKey();
      await t.pumpWidget(
        RepaintBoundary(
          key: key,
          child: LifePetApp(pet: pet),
        ),
      );
      await t.pump(const Duration(milliseconds: 350));
      Future<void> capture(String name) async {
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        await t.runAsync(() async {
          final image =
              await (key.currentContext!.findRenderObject()
                      as RenderRepaintBoundary)
                  .toImage();
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            'build/$name.png',
          ).writeAsBytes(data!.buffer.asUint8List());
          image.dispose();
        });
      }

      await capture('preview$width');
      if (width == 375) {
        now = DateTime(2026, 12, 13, 15, 10);
        pet.refresh();
        await capture('question');
        await t.tap(find.text('?'));
        await capture('inbox');
        await t.tap(find.text('Да'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        pet.setInstallation(DateTime(2026, 12, 4));
        pet.enqueue(PetQuestion('13.12.2026', pet.plan[0], 480));
        pet.answer(
          '13.12.2026',
          0,
          false,
          push: true,
          answeredAt: DateTime(2026, 12, 13, 8, 3),
        );
        pet.enqueue(PetQuestion('13.12.2026', pet.plan[1], 600));
        await t.pump();
        await t.tap(find.text('Прогресс'));
        await capture('progress');
        await t.tap(find.byTooltip('Закрыть'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        await t.tap(find.text('Изменить'));
        await t.pump();
        await t.drag(find.text('План дня'), const Offset(0, -520));
        await t.pump(const Duration(seconds: 1));
        await t.pump();
        await capture('edit');
        await t.tap(find.text('Сон').last);
        await capture('edit-block');
      }
    });
  }
}
