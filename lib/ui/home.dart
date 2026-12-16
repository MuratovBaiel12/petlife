import '../data/system.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../domain/day.dart';
import '../domain/life_pet.dart';
import 'art.dart';
import 'buttons.dart';
import 'dialogs.dart';
import 'pet_card.dart';
import 'planner.dart';
import 'theme.dart';
import 'world.dart';

class Home extends StatefulWidget {
  const Home({super.key, required this.pet});
  final LifePet pet;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  LifePet get pet => widget.pet;
  final system = PetSystem.instance;
  void sync() => system.sync(pet);
  final scroll = ScrollController();
  late final Timer clock, nightTimer;
  Timer? speechTimer;
  String? message;
  int jumps = 0;
  bool visible = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    system.render = renderCompanion;
    system.setup(pet);
    pet.addListener(sync);
    clock = Timer.periodic(const Duration(seconds: 1), (timer) {
      tick();
      if (timer.tick % 10 == 0 &&
          (visible ||
              system.android &&
                  (system.invite.isNotEmpty || pet.widgetFriend.isNotEmpty))) {
        if (!visible) pet.refresh();
        if (system.friends.isNotEmpty) {
          system.poll(pet);
        } else {
          sync();
        }
      }
    });
    nightTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      if (visible) {
        tick();
        pet.nightTick();
      }
    });
  }

  void tick() {
    if (!visible) return;
    pet.refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      visible = false;
      pet.hide();
    } else if (state == AppLifecycleState.resumed) {
      visible = true;
      pet.resume();
      system.poll(pet);
      sync();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    pet.removeListener(sync);
    clock.cancel();
    nightTimer.cancel();
    speechTimer?.cancel();
    scroll.dispose();
    super.dispose();
  }

  void stroke([String text = 'Мур-р-р! ♥']) {
    speechTimer?.cancel();
    setState(() {
      message = text;
      jumps++;
    });
    speechTimer = Timer(
      const Duration(milliseconds: 2600),
      () => setState(() => message = null),
    );
  }

  Future<void> show(Panel panel, [Block? block]) async {
    pet.refresh();
    final event = await openPanel(context, pet, panel, block: block);
    if (!mounted || event == null) return;
    if (event == FeedbackEvent.fed) stroke('Мур-р! Спасибо!');
  }

  Widget nav(bool mobile, bool compact) {
    final links = [
      (
        'Мой день',
        Glyph.home,
        () => scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        ),
      ),
      ('Расписание', Glyph.calendar, () => show(Panel.schedule)),
      ('Магазин', Glyph.shop, () => show(Panel.shop)),
      ('Прогресс', Glyph.progress, () => show(Panel.progress)),
    ];
    final buttons = [
      for (final (i, (title, icon, action)) in links.indexed)
        PetButton(
          title,
          action,
          icon: icon,
          vertical: mobile,
          gap: mobile ? 3 : 9,
          fontSize: mobile
              ? 12
              : compact
              ? 14
              : 16,
          padding: EdgeInsets.symmetric(
            horizontal: mobile
                ? 4
                : compact
                ? 9
                : 14,
            vertical: mobile ? 8 : 10,
          ),
          foreground: i == 0 ? ink : const Color(0xff69554d),
          color: i == 0 ? coral : null,
          shadow: const Offset(2, 2),
        ),
    ];
    if (!mobile) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        spacing: compact ? 3 : 12,
        children: buttons,
      );
    }
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: header,
        border: Border(top: edge),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(6, 9, 6, 9),
        child: Row(
          children: [
            for (final b in buttons)
              Expanded(child: Center(heightFactor: 1, child: b)),
          ],
        ),
      ),
    );
  }

  Widget top(double width, bool mobile, bool compact) => Container(
    decoration: const BoxDecoration(
      color: header,
      border: Border(bottom: edge),
    ),
    child: SafeArea(
      bottom: false,
      child: Center(
        child: SizedBox(
          width: width,
          height: mobile ? 66 : 82,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                flex: mobile ? 1 : 3,
                child: Align(
                  alignment: Alignment.centerLeft,
                  widthFactor: 1,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 10,
                      children: [
                        const Mark(Glyph.paw, size: 39),
                        Text('LifePet', style: heading(mobile ? 24 : 30)),
                      ],
                    ),
                  ),
                ),
              ),
              if (!mobile)
                Flexible(
                  flex: 11,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: nav(false, compact),
                    ),
                  ),
                ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: mobile ? 8 : 12,
                  children: [
                    PetButton(
                      '${pet.coins}',
                      () => show(Panel.shop),
                      icon: Glyph.coin,
                      iconSize: 22,
                      color: gold,
                      radius: 22,
                      shadow: const Offset(2, 2),
                    ),
                    PetButton(
                      '',
                      () => show(Panel.settings),
                      icon: Glyph.settings,
                      tooltip: 'Настройки',
                      color: paper,
                      padding: const EdgeInsets.all(9),
                      radius: 21,
                      shadow: const Offset(2, 2),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final mobile = width <= 800, compact = width <= 940;
    final contentWidth = math.min(width * .92, 1120.0);
    return ListenableBuilder(
      listenable: pet,
      builder: (context, child) {
        final date = DateFormat('EEE, d MMMM', 'ru').format(pet.now);
        final card = PetCard(
          pet: pet,
          jump: jumps,
          speech: message ?? pet.speech,
          stroke: stroke,
          sleep: () => show(Panel.sleep),
          feed: () => show(Panel.feed),
          play: () => show(Panel.play),
        );
        final planner = Planner(pet: pet, open: (b) => show(Panel.detail, b));
        return Scaffold(
          bottomNavigationBar: mobile ? nav(true, true) : null,
          body: SingleChildScrollView(
            controller: scroll,
            child: Column(
              children: [
                top(contentWidth, mobile, compact),
                SafeArea(
                  top: false,
                  bottom: !mobile,
                  child: SizedBox(
                    width: mobile
                        ? math.min(560.0, contentWidth)
                        : contentWidth,
                    child: Column(
                      children: [
                        Padding(
                          padding: EdgeInsets.only(
                            top: mobile ? 22 : 32,
                            bottom: mobile ? 16 : 22,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'Мой день',
                                      style: heading(mobile ? 26 : 36),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    spacing: mobile ? 4 : 10,
                                    children: [
                                      const Mark(Glyph.calendar),
                                      Text(
                                        date[0].toUpperCase() +
                                            date.substring(1),
                                        style: bold.copyWith(
                                          fontSize: mobile ? 14 : 16,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (pet.saveFailed)
                          const Padding(
                            padding: EdgeInsets.only(bottom: 16),
                            child: Text(
                              'Нет доступа к сохранению. Изменения могут потеряться после закрытия приложения.',
                            ),
                          ),
                        if (mobile) ...[
                          card,
                          const SizedBox(height: 24),
                          planner,
                        ] else
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 11, child: card),
                              SizedBox(width: compact ? 16 : 26),
                              Expanded(flex: 10, child: planner),
                            ],
                          ),
                        SizedBox(height: mobile ? 32 : 45),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
