import 'life_pet.dart';

/// Only the fields shared with a friend. No times, notes or answers.
class Companion {
  const Companion(this.name, this.status, this.look);
  final String name, status;
  final int look;
  static const bow = 1,
      crown = 2,
      ginger = 4,
      scarf = 8,
      tired = 16,
      hungry = 32,
      distracted = 64,
      sleeping = 128;
  bool has(int flag) => look & flag != 0;
  String get label => '$name · $status';

  factory Companion.of(LifePet pet) {
    final resting = pet.night && pet.away && !pet.screenAwake;
    return Companion(
      pet.name,
      pet.mood,
      (pet.wear.contains(Item.bow) ? bow : 0) |
          (pet.wear.contains(Item.crown) ? crown : 0) |
          (pet.wear.contains(Item.ginger) ? ginger : 0) |
          (pet.wear.contains(Item.scarf) ? scarf : 0) |
          (pet.tired ? tired : 0) |
          (pet.health < 50 ? hungry : 0) |
          (pet.discipline < 50 ? distracted : 0) |
          (resting ? sleeping : 0),
    );
  }
  List<Object> toJson() => [name, status, look];
  static Companion? parse(dynamic data) {
    if (data is! List || data.length < 2) return null;
    final n = data[0], s = data[1], mask = data.length > 2 ? data[2] : 0;
    if (n is! String ||
        n.trim().isEmpty ||
        n.length > 64 ||
        s is! String ||
        s.length > 48 ||
        mask is! int ||
        mask < 0 ||
        mask > 255) {
      return null;
    }
    return Companion(n, s, mask);
  }
}
