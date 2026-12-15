import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/life_pet.dart';
import '../domain/day.dart';
import 'peers_stub.dart' if (dart.library.io) 'peers.dart';

class PetSystem extends ChangeNotifier {
  static final instance = PetSystem();
  static const channel = MethodChannel('lifepet/system');
  bool get android => androidDevice;
  final friends = <String, String>{};
  String invite = '';
  bool busy = false;
  String? problem;
  Future<void> setup(LifePet pet) async {
    if (!android) return;
    try {
      final installed = await channel.invokeMethod<int>('installedAt');
      if (installed != null && installed > 0) {
        pet.setInstallation(DateTime.fromMillisecondsSinceEpoch(installed));
      }
    } on PlatformException {
      // The local history still provides a fallback.
    }
    final prefs = SharedPreferencesAsync();
    for (final code in await prefs.getStringList('friends') ?? <String>[]) {
      friends[code] = 'Нет связи';
    }
    if (await prefs.containsKey('invite')) invite = await startSharing(pet);
    await sync(pet);
    await poll(pet);
  }

  Future<void> share(LifePet pet, bool enabled) async {
    if (!enabled) await stopSharing();
    invite = enabled ? await startSharing(pet) : '';
    notifyListeners();
  }

  Future<bool> add(String code) async {
    final label = await readFriend(code);
    if (label == null || code == invite) return false;
    friends[code] = label;
    await saveFriends();
    return true;
  }

  Future<void> saveFriends() async {
    await SharedPreferencesAsync().setStringList(
      'friends',
      friends.keys.toList(),
    );
    notifyListeners();
  }

  Future<void> poll(LifePet pet) async {
    if (friends.isEmpty || busy) return;
    busy = true;
    await Future.wait(
      friends.keys.toList().map((code) async {
        final result = await readFriend(code);
        if (friends.containsKey(code)) friends[code] = result ?? 'Нет связи';
      }),
    );
    busy = false;
    notifyListeners();
    await sync(pet);
  }

  Future<void> permission(String action) async {
    if (android) await channel.invokeMethod(action);
  }

  bool _syncing = false, _again = false;
  Future<void> sync(LifePet pet) async {
    if (!android) return;
    if (_syncing) {
      _again = true;
      return;
    }
    _syncing = true;
    try {
      final friend = friends[pet.widgetFriend];
      final result = await channel.invokeMapMethod<String, dynamic>('sync', {
        'plan': jsonEncode(pet.plan),
        'daily': jsonEncode(pet.regularPlan),
        'temporaryDay': pet.temporaryDay,
        'petName': pet.name,
        'alerts': pet.alerts,
        'done': [
          for (final entry in pet.recent)
            for (final id in entry.value.done.keys) '${entry.key}|$id',
        ],
        'screen': pet.tracking,
        'name': friend?.split(' · ').first ?? pet.name,
        'status': friend == null
            ? '${pet.mood} · ${pet.energy}%'
            : friend.split(' · ').last,
        'pink': pet.customWidget,
      });
      if (result == null) return;
      pet.access = result['access'];
      pet.notificationsAllowed = result['allowed'];
      final sleep = result['sleep'] as List;
      pet.updateScreen(sleep.first, sleep.last);
      final answers = (result['answers'] as List).cast<String>();
      // Android stores events in a set, so match the original question first.
      for (final raw in answers.where((v) => v.startsWith('['))) {
        pet.enqueue(PetQuestion.fromJson(jsonDecode(raw)));
      }
      for (final raw in answers.where((v) => !v.startsWith('['))) {
        final parts = raw.split('|');
        final stamp = int.tryParse(parts.elementAtOrNull(3) ?? '');
        pet.answer(
          parts[0],
          int.parse(parts[1]),
          parts[2] == '1',
          push: true,
          answeredAt: stamp == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(stamp),
        );
      }
      if (answers.isNotEmpty && await pet.saved) {
        await channel.invokeMethod('ack', answers);
      }
      problem = null;
    } on PlatformException {
      problem = 'Не удалось обновить системные данные';
    } finally {
      _syncing = false;
      notifyListeners();
      if (_again) {
        _again = false;
        unawaited(sync(pet));
      }
    }
  }
}
