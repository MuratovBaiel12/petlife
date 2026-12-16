import 'package:flutter/material.dart';
import '../domain/life_pet.dart';
import '../data/system.dart';
import 'home.dart';
import 'buttons.dart';
import 'world.dart';
import 'theme.dart';

class Welcome extends StatefulWidget {
  const Welcome(this.pet, {super.key});
  final LifePet pet;
  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> {
  late String name = widget.pet.name;
  bool reminders = true;
  int taps = 0;
  void start() {
    FocusScope.of(context).unfocus();
    final pet = widget.pet;
    pet.options(reminders: reminders);
    pet.rename(name);
    pet.startTracking();
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute<void>(builder: (_) => Home(pet: pet)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Container(
              decoration: outlined(),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GestureDetector(
                    onTap: () => setState(() => taps++),
                    child: PixelWorld(pet: widget.pet, jump: taps),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 14,
                      children: [
                        Text('Привет! Я Моти', style: heading(26)),
                        const Text(
                          'Настрой свой день на круглых часах. Будем вовремя отдыхать, есть и копить монеты за выполненные дела.',
                        ),
                        TextFormField(
                          initialValue: name,
                          maxLength: 12,
                          decoration: const InputDecoration(
                            labelText: 'Имя питомца',
                            counterText: '',
                          ),
                          onChanged: (value) => name = value,
                        ),
                        if (PetSystem.instance.mobile)
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'Вопросы в конце блоков',
                              style: bold,
                            ),
                            subtitle: const Text(
                              'Ответь в уведомлении или нажми «?» над питомцем.',
                              style: small,
                            ),
                            value: reminders,
                            onChanged: (v) => setState(() => reminders = v),
                          ),
                        PetButton('Открыть мой день', start, color: coral),
                        const Text(
                          'Расписание и ответы хранятся на устройстве.',
                          textAlign: TextAlign.center,
                          style: small,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
