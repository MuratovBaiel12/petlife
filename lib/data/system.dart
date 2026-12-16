import '../domain/companion.dart';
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
  bool get mobile =>
      android || (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS);
  bool exact = true;
  final friends = <String, Companion?>{};
  final lastSeen = <String, DateTime>{};
  final offline = <String>{};
  Future<ByteData> Function(Companion)? render;
  int? _look;
  String? _image;
  Future<void> _cacheFriend(String code, Companion avatar) async {
    final stamp = DateTime.now();
    final previous = friends[code];
    final changed =
        previous?.label != avatar.label ||
        previous?.look != avatar.look ||
        offline.contains(code);
    friends[code] = avatar;
    lastSeen[code] = stamp;
    offline.remove(code);
    if (!changed) return;
    await SharedPreferencesAsync().setString(
      'peer:$code',
      jsonEncode([stamp.millisecondsSinceEpoch, avatar]),
    );
  }

  Future<void> removeFriend(String code) async {
    friends.remove(code);
    lastSeen.remove(code);
    offline.remove(code);
    await SharedPreferencesAsync().remove('peer:$code');
    await saveFriends();
  }

  String invite = '';
  bool busy = false;
  String? problem;
  Future<void> setup(LifePet pet) async {
    if (!mobile) return;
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
      friends[code] = null;
      offline.add(code);
      final cached = await prefs.getString('peer:$code');
      if (cached != null) {
        final data = jsonDecode(cached) as List;
        lastSeen[code] = DateTime.fromMillisecondsSinceEpoch(data[0]);
        friends[code] = Companion.parse(data[1]);
      }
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
    await _cacheFriend(code, label);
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
    try {
      await Future.wait(
        friends.keys.toList().map((code) async {
          final result = await readFriend(code);
          if (!friends.containsKey(code)) return;
          if (result == null) {
            offline.add(code);
          } else {
            await _cacheFriend(code, result);
          }
        }),
      );
    } finally {
      busy = false;
      notifyListeners();
    }
    await sync(pet);
  }

  Future<void> permission(String action) async {
    if (mobile) await channel.invokeMethod(action);
  }

  bool _syncing = false, _again = false;
  Future<void> sync(LifePet pet) async {
    if (!mobile) return;
    if (_syncing) {
      _again = true;
      return;
    }
    _syncing = true;
    try {
      final friend = friends[pet.widgetFriend];
      final sharing = friends.containsKey(pet.widgetFriend);
      final avatar = sharing
          ? friend ?? const Companion('Друг', 'Нет связи', 0)
          : Companion.of(pet);
      if (_look != avatar.look && render != null) {
        final data = await render!(avatar);
        _image = base64Encode(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
        _look = avatar.look;
      }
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
        'avatar': _image,
        'name': avatar.name,
        'status': sharing
            ? (offline.contains(pet.widgetFriend) ? 'Нет связи' : avatar.status)
            : '${avatar.status} · ${pet.energy}%',
        'stamp': sharing
            ? lastSeen[pet.widgetFriend]?.millisecondsSinceEpoch
            : DateTime.now().millisecondsSinceEpoch,
        'pink': pet.customWidget,
      });
      if (result == null) return;
      exact = result['exact'] ?? true;
      pet.access = result['access'];
      pet.screenAwake =
          pet.tracking && pet.access && result['interactive'] == true;
      pet.notificationsAllowed = result['allowed'];
      final sleep = result['sleep'] as List;
      pet.updateScreen(
        sleep.first,
        sleep[1],
        ongoing: sleep.length > 2 && sleep[2] == 1,
        tomorrow: sleep.length > 3 && sleep[3] == 1,
      );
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
