import 'progress.dart';
import 'insights.dart';
import 'memory_game.dart';
import '../data/system.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import '../domain/day.dart';
import '../domain/life_pet.dart';
import 'buttons.dart';
import 'planner.dart';
import 'theme.dart';

enum Panel {
  inbox,
  friends,
  schedule,
  detail,
  edit,
  feed,
  sleep,
  settings,
  progress,
  shop,
  play,
  result,
  memory,
}

enum FeedbackEvent { fed }

Future<FeedbackEvent?> openPanel(
  BuildContext context,
  LifePet pet,
  Panel panel, {
  Block? block,
}) => showDialog<FeedbackEvent>(
  context: context,
  barrierColor: const Color(0x70322638),
  builder: (_) => _PetDialog(pet: pet, initial: panel, block: block),
);

class _PetDialog extends StatefulWidget {
  const _PetDialog({required this.pet, required this.initial, this.block});
  final LifePet pet;
  final Panel initial;
  final Block? block;
  @override
  State<_PetDialog> createState() => _PetDialogState();
}

class _PetDialogState extends State<_PetDialog> {
  LifePet get pet => widget.pet;
  late Panel panel = widget.initial;
  late Block? block = widget.block;
  late String nickname = pet.name;
  late String hours = (pet.today.hours ?? 8).toString().replaceFirst(
    RegExp(r'\.0$'),
    '',
  );
  final system = PetSystem.instance;
  bool editingNotes = false;
  String friendCode = '';
  String? error;
  MemoryRound? round;
  String outcome = '';
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void reply(PetQuestion q, bool yes) {
    pet.answer(q.date, q.block.id, yes);
    if (pet.questions.isEmpty) close();
  }

  void close([FeedbackEvent? event]) => Navigator.pop(context, event);
  void go(Panel next, {Block? target}) {
    FocusScope.of(context).unfocus();
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() {
      panel = next;
      block = target;
      error = null;
    });
  }

  String get title => switch (panel) {
    Panel.friends => 'Друзья и виджет',
    Panel.inbox => 'Вопросы от ${pet.name}',
    Panel.schedule => 'Расписание',
    Panel.detail => block!.name,
    Panel.edit => 'Блок дня',
    Panel.feed => 'Что ты ел?',
    Panel.sleep => 'Сон',
    Panel.settings => 'Настройки',
    Panel.progress => 'Прогресс',
    Panel.shop => 'Магазин · ${pet.coins} 🪙',
    Panel.play => 'Игры · ${pet.coins} 🪙',
    Panel.memory => 'Найди пару',
    Panel.result => outcome,
  };
  Widget primary(String text, VoidCallback tap) =>
      PetButton(text, tap, color: coral);
  Widget paragraph(String text) =>
      Text(text, style: const TextStyle(height: 1.5));

  List<Widget> contents() => switch (panel) {
    Panel.friends => [
      paragraph(
        'Используйте общую доверенную сеть Wi-Fi. По коду видны имя, облик и состояние питомца. Обмен без шифрования. Пока оба приложения открыты, проверяем статус каждые 10 секунд.',
      ),
      if (system.invite.isEmpty)
        primary('Поделиться питомцем', () => system.share(pet, true))
      else ...[
        SelectableText(system.invite),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            PetButton(
              'Копировать',
              () => Clipboard.setData(ClipboardData(text: system.invite)),
            ),
            PetButton('Закрыть доступ', () => system.share(pet, false)),
          ],
        ),
      ],
      TextFormField(
        decoration: const InputDecoration(labelText: 'Код друга'),
        onChanged: (v) => friendCode = v.trim(),
      ),
      primary('Добавить друга', () async {
        final added = await system.add(friendCode);
        if (mounted) {
          setState(
            () => error = added
                ? null
                : 'Проверь код и подключение друга к Wi-Fi',
          );
        }
      }),
      if (error != null) Text(error!),
      paragraph(
        'Добавь виджет «Питомец» на главный экран и выбери, кого показывать. При потере связи останется последний снимок.',
      ),
      RadioGroup<String>(
        groupValue: pet.widgetFriend,
        onChanged: (v) => pet.options(friend: v),
        child: Column(
          children: [
            RadioListTile(value: '', title: Text(pet.name)),
            for (final entry in system.friends.entries)
              RadioListTile(
                value: entry.key,
                title: Text(entry.value?.name ?? 'Друг'),
                subtitle: Text(
                  system.offline.contains(entry.key)
                      ? 'Нет связи'
                      : entry.value?.status ?? 'Подключение…',
                ),
                secondary: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    system.removeFriend(entry.key);
                    if (pet.widgetFriend == entry.key) pet.options(friend: '');
                  },
                ),
              ),
          ],
        ),
      ),
      if (pet.plus)
        SwitchListTile(
          title: const Text('Розовый виджет'),
          value: pet.customWidget,
          onChanged: (v) => pet.options(style: v),
        ),
    ],
    Panel.inbox => [
      if (pet.questions.isEmpty)
        paragraph(
          'Все вопросы закрыты. Здесь появятся напоминания, на которые ты не ответил.',
        ),
      for (final q in pet.questions)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: pale,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Text(
                '${q.date} · ${timeLabel(q.block.start)} – ${timeLabel(q.end)}',
                style: small,
              ),
              Text(q.block.question, style: bold),
              if (q.block.activity != Activity.study &&
                  !q.block.question.contains(q.block.name))
                Text(q.block.name, style: small),
              Wrap(
                spacing: 12,
                runSpacing: 10,
                children: [
                  PetButton('Да', () => reply(q, true), color: coral),
                  PetButton('Нет', () => reply(q, false)),
                ],
              ),
            ],
          ),
        ),
      if (pet.questions.isNotEmpty)
        Text('За «Да» +10 монет · Баланс ${pet.coins}', style: small),
    ],
    Panel.schedule => [
      PlanList(
        pet: pet,
        open: (b) => go(Panel.edit, target: b),
      ),
      primary('Добавить блок', () => go(Panel.edit)),
    ],
    Panel.detail => details(block!),
    Panel.edit => [
      _BlockForm(pet: pet, block: block, done: () => go(Panel.schedule)),
    ],
    Panel.feed => [
      for (final meal in Meal.values)
        TextButton(
          onPressed: () {
            pet.eat(meal);
            close(FeedbackEvent.fed);
          },
          style: TextButton.styleFrom(
            minimumSize: const Size.fromHeight(46),
            alignment: Alignment.centerLeft,
          ),
          child: Text(meal.title, style: bold.copyWith(fontSize: 16)),
        ),
      paragraph('Приёмов пищи сегодня — ${pet.today.food.length}'),
    ],
    Panel.sleep => [
      if (system.android)
        Text(
          pet.tracking && pet.access
              ? 'Учитываем время с выключенным экраном в блоках сна.'
              : 'Для оценки по экрану включи «Сон по экрану» в настройках.',
          style: small,
        ),
      if (!pet.tracking || !pet.access)
        const Text(
          'Оценка по времени вне LifePet может отличаться от реального сна.',
          style: small,
        ),
      paragraph(
        'Сколько часов ты спал? Ручная запись заменяет автоматическую оценку. Сегодня — ${pet.today.sleepText}.',
      ),
      TextFormField(
        initialValue: hours,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: 'Часы сна', errorText: error),
        onChanged: (value) => hours = value,
        onFieldSubmitted: (_) => saveSleep(),
      ),
      primary('Сохранить', saveSleep),
    ],
    Panel.settings => [
      TextFormField(
        initialValue: nickname,
        maxLength: 12,
        decoration: const InputDecoration(
          labelText: 'Имя питомца',
          counterText: '',
        ),
        onChanged: (value) => nickname = value,
        onFieldSubmitted: (_) => rename(),
      ),
      primary('Сохранить', rename),
      if (system.mobile) ...[
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Вопросы в конце блоков'),
          value: pet.alerts,
          onChanged: (v) {
            pet.options(reminders: v);
            if (v && !pet.notificationsAllowed) system.permission('notify');
          },
        ),
        if ((pet.alerts ||
                pet.plan.any((b) => b.importance != Importance.quiet)) &&
            !pet.notificationsAllowed)
          TextButton(
            onPressed: () => system.permission('notify'),
            child: const Text('Разрешить уведомления'),
          ),
        if (system.android && !system.exact)
          TextButton(
            onPressed: () => system.permission('exact'),
            child: const Text('Разрешить точные напоминания'),
          ),
      ],
      if (system.android) ...[
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Сон по экрану'),
          subtitle: const Text(
            'Android 9+. Нужен доступ к статистике использования. Считаем минуты с выключенным экраном. Если включены вопросы, питомец один раз напомнит о сне при активном экране.',
          ),
          value: pet.tracking,
          onChanged: (v) {
            pet.options(screen: v);
            if (v && !pet.access) system.permission('usage');
          },
        ),
        if (pet.tracking && !pet.access)
          TextButton(
            onPressed: () => system.permission('usage'),
            child: const Text('Разрешить доступ LifePet'),
          ),
      ],
      if (system.mobile) ...[
        if (system.problem != null) Text(system.problem!),
        PetButton('Друзья и виджет', () => go(Panel.friends)),
      ] else
        paragraph(
          'Напоминания появляются в открытом приложении. Системные функции доступны в мобильной версии.',
        ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('LifePet Plus · демо'),
        subtitle: const Text(
          'Скины, декор, аналитика и стиль виджета. Без оплаты.',
        ),
        value: pet.plus,
        onChanged: (v) => pet.options(premium: v),
      ),
    ],
    Panel.progress => [ProgressJournal(pet), if (pet.plus) Trends(pet)],
    Panel.shop => [
      const Text('Гардероб и комната', style: bold),
      const Text(
        'Купленные вещи остаются в коллекции. Их можно снимать и надевать бесплатно.',
        style: small,
      ),
      for (final item in Item.values)
        Row(
          children: [
            Icon(
              switch (item.slot) {
                0 => Icons.workspace_premium_outlined,
                1 => Icons.weekend_outlined,
                2 => Icons.checkroom_outlined,
                _ => Icons.pets_outlined,
              },
              color: pet.wear.contains(item) ? const Color(0xff197653) : muted,
              size: 22,
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(item.title)),
            const SizedBox(width: 8),
            PetButton(
              item.premium && !pet.plus
                  ? 'Plus'
                  : pet.items.contains(item)
                  ? pet.wear.contains(item)
                        ? 'Снять'
                        : 'Выбрать'
                  : item.premium
                  ? 'Выбрать'
                  : '${item.price} 🪙',
              () => setState(() {
                error = item.premium && !pet.plus
                    ? 'Включи демо LifePet Plus в настройках'
                    : pet.toggle(item)
                    ? null
                    : 'Не хватает монет';
              }),
            ),
          ],
        ),
      if (error != null)
        Text(
          error!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
    ],
    Panel.memory => [MemoryGame(pet, round!, () => go(Panel.play))],
    Panel.play => [
      const Text('Найди рыбку', style: bold),
      paragraph(
        'Угадай, где спрятана рыбка. Попытка стоит 5 монет. За победу получишь 15.',
      ),
      if (pet.canPlay)
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (int box = 1; box <= 3; box++)
              PetButton('📦 $box', () => guess(box)),
          ],
        )
      else
        const Text('Нужно ещё немного монет'),
      const Divider(),
      const Text('Найди пару', style: bold),
      paragraph(
        'Открой три пары за шесть ходов. Вход стоит 5 монет, за победу получишь 15.',
      ),
      if (pet.canPlay)
        primary('Начать · 5 🪙', () {
          round = pet.startMemory();
          if (round != null) go(Panel.memory);
        }),
    ],
    Panel.result => [PetButton('Ещё раз', () => go(Panel.play))],
  };
  void saveSleep() {
    final value = double.tryParse(hours.trim().replaceAll(',', '.'));
    if (value == null || !pet.recordSleep(value)) {
      setState(() => error = 'От 0 до 24 часов с шагом 0,5');
    } else {
      close();
    }
  }

  void rename() {
    pet.rename(nickname);
    close();
  }

  void guess(int box) {
    if (panel != Panel.play) return;
    final fish = pet.guess(box);
    if (fish == null) return;
    outcome = box == fish ? 'Поймал! +15 🪙' : 'Рыбка в коробке №$fish';
    go(Panel.result);
  }

  List<Widget> details(Block prior) {
    final b = pet.plan.where((item) => item.id == prior.id).firstOrNull;
    if (b == null) return [const Text('Этот временный блок закончился.')];
    return [
      Text(
        '${timeLabel(b.start)} – ${timeLabel(pet.end(pet.plan.indexOf(b)))}',
        style: small,
      ),
      _Notes(
        b.notes,
        editingNotes,
        (text) {
          final updated = Block(
            b.start,
            b.name,
            b.activity,
            text,
            b.tint,
            b.id,
            b.temporary,
            b.importance,
            b.restoreStart,
          );
          if (pet.saveBlock(updated, replacing: b)) {
            setState(
              () => block = pet.plan.firstWhere((item) => item.id == b.id),
            );
          } else {
            close();
          }
        },
        start: b.start,
        end: pet.plan.arcEnd(pet.plan.indexOf(b)),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 390;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.symmetric(
        horizontal: 12,
        vertical: MediaQuery.sizeOf(context).height * .05,
      ),
      constraints: const BoxConstraints(maxWidth: 440),
      child: ListenableBuilder(
        listenable: Listenable.merge([pet, system]),
        builder: (context, child) => Container(
          width: 440,
          decoration: outlined(),
          child: SingleChildScrollView(
            controller: scroll,
            padding: EdgeInsets.all(narrow ? 16 : 23),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (panel == Panel.detail)
                      IconButton(
                        tooltip: editingNotes
                            ? 'Готово'
                            : 'Редактировать заметки',
                        onPressed: () =>
                            setState(() => editingNotes = !editingNotes),
                        icon: Icon(
                          editingNotes ? Icons.check : Icons.edit_outlined,
                        ),
                      ),
                    Expanded(
                      child: Text(title, style: heading(narrow ? 21 : 23)),
                    ),
                    IconButton(
                      tooltip: 'Закрыть',
                      onPressed: () => close(),
                      icon: const Icon(Icons.close, size: 21),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Column(
                  key: ValueKey(panel),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 14,
                  children: contents(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BlockForm extends StatefulWidget {
  const _BlockForm({
    required this.pet,
    required this.block,
    required this.done,
  });
  final LifePet pet;
  final Block? block;
  final VoidCallback done;
  @override
  State<_BlockForm> createState() => _BlockFormState();
}

class _BlockFormState extends State<_BlockForm> {
  late String name = widget.block?.name ?? '', note = widget.block?.note ?? '';
  late Activity activity = widget.block?.activity ?? Activity.other;
  late final options = BlockOptions(widget.block);
  bool get custom => activity == Activity.other || widget.block != null;
  late final time = TextEditingController(
    text: timeLabel(widget.block?.start ?? 720),
  );
  bool get midnight => widget.block?.start == 0;
  String? error;
  @override
  void dispose() {
    time.dispose();
    super.dispose();
  }

  int? readStart() {
    final match = RegExp(
      r'^([01]?\d|2[0-3]):?([0-5]\d)$',
    ).firstMatch(time.text.trim());
    return match == null
        ? null
        : int.parse(match[1]!) * 60 + int.parse(match[2]!);
  }

  Future<void> pick() async {
    final value = readStart() ?? 720;
    final chosen = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: value ~/ 60, minute: value % 60),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (chosen != null && mounted) {
      time.text = timeLabel(chosen.hour * 60 + chosen.minute);
    }
  }

  Future<void> addMarker() async {
    final start = readStart();
    if (start == null) return;
    final others = widget.pet.plan
        .where((b) => b != widget.block)
        .map((b) => b.start);
    final end =
        others.where((m) => m > start).firstOrNull ??
        (others.firstOrNull ?? start) + 1440;
    final marker = await _quickMarker(context, start, end);
    if (mounted && marker != null) {
      setState(() {
        error = null;
        note = [...Block.splitNotes(note), marker].join('\n');
      });
    }
  }

  late int? tint = widget.block?.tint;

  void save() {
    final start = readStart();
    if (start == null ||
        !widget.pet.saveBlock(
          Block(
            start,
            custom ? name.trim() : activity.title,
            activity,
            note,
            tint,
            widget.block?.id,
            options.temporary,
            options.importance,
            widget.block?.restoreStart,
          ),
          replacing: widget.block,
        )) {
      setState(
        () => error = 'Укажи название и свободное время в формате ЧЧ:ММ',
      );
      return;
    }
    widget.done();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 14,
    children: [
      if (widget.block == null) options.duration(() => setState(() {})),
      DropdownButtonFormField<Activity>(
        initialValue: activity,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Категория'),
        items: [
          for (final type in Activity.values)
            DropdownMenuItem(value: type, child: Text(type.title)),
        ],
        onChanged: (v) => setState(() => activity = v!),
      ),
      if (custom)
        TextFormField(
          initialValue: name,
          maxLength: 18,
          onChanged: (v) => name = v,
          decoration: const InputDecoration(
            labelText: 'Название',
            counterText: '',
          ),
        ),
      TextField(
        controller: time,
        enabled: !midnight,
        keyboardType: TextInputType.datetime,
        decoration: InputDecoration(
          labelText: 'Начало',
          hintText: 'ЧЧ:ММ',
          suffixIcon: midnight
              ? null
              : IconButton(
                  onPressed: pick,
                  tooltip: 'Выбрать время',
                  icon: const Icon(Icons.access_time),
                ),
        ),
      ),
      const Text('Блок длится до начала следующего.', style: small),
      options.priority(() => setState(() {})),
      ColorChoices(
        tint ?? (activity == Activity.other ? 6 : activity.index),
        (i) => setState(() => tint = i),
      ),
      _Notes(
        Block.splitNotes(note),
        true,
        (value) => setState(() => note = value),
      ),
      TextButton.icon(
        onPressed: addMarker,
        icon: const Icon(Icons.add),
        label: const Text('Быстрая метка'),
      ),
      if (error != null) Text(error!),
      Wrap(
        spacing: 12,
        runSpacing: 14,
        children: [
          PetButton('Сохранить', save, color: coral),
          if (widget.block != null && !midnight)
            PetButton('Удалить блок', () {
              widget.pet.remove(widget.block!);
              widget.done();
            }),
        ],
      ),
    ],
  );
}

class _Notes extends StatelessWidget {
  const _Notes(this.items, this.editing, this.changed, {this.start, this.end});
  final int? start, end;
  final List<String> items;
  final bool editing;
  final ValueChanged<String> changed;

  Future<void> edit(BuildContext context, [int? index]) async {
    var text = index == null ? '' : items[index];
    final result = await showDialog<String>(
      context: context,
      builder: (c) {
        void save() {
          if (text.trim().isNotEmpty) Navigator.pop(c, text.trim());
        }

        return AlertDialog(
          backgroundColor: paper,
          title: Text(index == null ? 'Новая заметка' : 'Изменить заметку'),
          content: TextFormField(
            initialValue: text,
            autofocus: true,
            maxLength: 500,
            decoration: const InputDecoration(hintText: '08:30 Завтрак'),
            onChanged: (v) => text = v,
            onFieldSubmitted: (_) => save(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Отмена'),
            ),
            PetButton('Сохранить', save, color: coral),
          ],
        );
      },
    );
    if (result == null || !context.mounted) return;
    final next = [...items];
    if (index == null) {
      next.add(result);
    } else {
      next[index] = result;
    }
    changed(next.join('\n'));
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      const Text('Мини-заметки', style: bold),
      if (items.isEmpty) const Text('Пока нет заметок', style: small),
      for (final (i, item) in items.indexed)
        Container(
          decoration: outlined(color: paper, radius: 12, shadow: Offset.zero),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            children: [
              Expanded(child: Text(item)),
              if (editing) ...[
                IconButton(
                  tooltip: 'Изменить заметку',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => edit(context, i),
                ),
                IconButton(
                  tooltip: 'Удалить заметку',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    final yes = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: const Text('Удалить заметку?'),
                        content: Text(item),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(c),
                            child: const Text('Отмена'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(c, true),
                            child: const Text('Удалить'),
                          ),
                        ],
                      ),
                    );
                    if (yes == true && context.mounted) {
                      changed(([...items]..removeAt(i)).join('\n'));
                    }
                  },
                ),
              ],
            ],
          ),
        ),
      Row(
        children: [
          if (start != null)
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () async {
                    final marker = await _quickMarker(context, start!, end!);
                    if (marker != null && context.mounted) {
                      changed([...items, marker].join('\n'));
                    }
                  },
                  icon: const Icon(Icons.schedule),
                  label: const Text('Быстрая метка'),
                ),
              ),
            )
          else
            const Spacer(),
          IconButton.filled(
            tooltip: 'Добавить заметку',
            style: IconButton.styleFrom(
              backgroundColor: coral,
              foregroundColor: ink,
              side: const BorderSide(color: ink, width: 2),
            ),
            onPressed: () => edit(context),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    ],
  );
}

Future<String?> _quickMarker(BuildContext context, int start, int end) async {
  final initial = (start + 15).clamp(start, end - 1) % 1440;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
    builder: (c, child) => MediaQuery(
      data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true),
      child: child!,
    ),
  );
  if (!context.mounted || time == null) return null;
  final m = time.hour * 60 + time.minute;
  if ((m - start) % 1440 >= end - start) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Выбери время внутри блока')));
    return null;
  }
  String label = '';
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Быстрая метка'),
      content: TextField(
        autofocus: true,
        maxLength: 30,
        decoration: InputDecoration(hintText: '${timeLabel(m)} Завтрак'),
        onChanged: (v) => label = v.trim(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, true),
          child: const Text('Добавить'),
        ),
      ],
    ),
  );

  if (ok != true || label.isEmpty) return null;
  return '${timeLabel(m)} $label';
}
