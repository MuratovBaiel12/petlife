import 'package:flutter/material.dart';
import '../domain/life_pet.dart';
import 'theme.dart';
import 'buttons.dart';

class MemoryGame extends StatefulWidget {
  const MemoryGame(this.pet, this.round, this.leave, {super.key});
  final LifePet pet;
  final MemoryRound round;
  final VoidCallback leave;
  @override
  State<MemoryGame> createState() => _MemoryGameState();
}

class _MemoryGameState extends State<MemoryGame> {
  MemoryRound get round => widget.round;
  void flip(int i) async {
    if (round.second != null || round.over || round.visible(i)) return;
    setState(() => round.flip(i));
    if (round.over) widget.pet.settleMemory(round);
    if (round.second != null) {
      await Future<void>.delayed(const Duration(milliseconds: 750));
      if (mounted) setState(round.conceal);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 14,
    children: [
      Text(
        round.over
            ? (round.won
                  ? 'Все пары найдены! +15 монет'
                  : 'Попытки закончились')
            : 'Пары ${round.matched.length ~/ 2}/3 · Осталось ходов ${round.turns}',
        style: bold,
      ),
      GridView.count(
        shrinkWrap: true,
        primary: false,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 3,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        children: [
          for (int i = 0; i < 6; i++)
            Semantics(
              button: true,
              label: 'Карточка ${i + 1}',
              child: GestureDetector(
                onTap: () => flip(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  alignment: Alignment.center,
                  decoration: outlined(
                    radius: 14,
                    color: round.matched.contains(i)
                        ? const Color(0xffbcebcf)
                        : round.visible(i) || round.over
                        ? gold
                        : lavender,
                    shadow: const Offset(2, 2),
                  ),
                  child: Text(
                    round.visible(i) || round.over
                        ? ['🐟', '🐾', '🍎'][round.cards[i]]
                        : '?',
                    style: heading(28),
                  ),
                ),
              ),
            ),
        ],
      ),
      if (round.over) PetButton('К играм', widget.leave, color: coral),
    ],
  );
}
