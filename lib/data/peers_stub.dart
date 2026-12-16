import '../domain/companion.dart';
import '../domain/life_pet.dart';

Future<String> startSharing(LifePet pet) async => 'Недоступно в браузере';
Future<void> stopSharing() async {}
Future<Companion?> readFriend(String code) async => null;

bool get androidDevice => false;
