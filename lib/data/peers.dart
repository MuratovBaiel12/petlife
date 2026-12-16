import '../domain/companion.dart';
import 'dart:io';
import 'dart:math';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/life_pet.dart';

HttpServer? _server;
bool _private(InternetAddress a) {
  final b = a.rawAddress;
  return a.type == InternetAddressType.IPv4 &&
      (b[0] == 10 ||
          b[0] == 192 && b[1] == 168 ||
          b[0] == 172 && b[1] >= 16 && b[1] <= 31);
}

Future<String> startSharing(LifePet pet) async {
  try {
    final addresses = (await NetworkInterface.list(
      type: InternetAddressType.IPv4,
    )).expand((i) => i.addresses).where(_private);
    if (addresses.isEmpty) return 'Подключитесь к Wi-Fi';
    final prefs = SharedPreferencesAsync();
    final random = Random.secure();
    final key =
        await prefs.getString('invite') ??
        base64Url.encode(List.generate(18, (_) => random.nextInt(256)));
    await prefs.setString('invite', key);
    if (_server?.address.address != addresses.first.address) {
      await _server?.close(force: true);
      final server = await HttpServer.bind(addresses.first, 43817);
      _server = server;
      server.listen((r) async {
        if (r.method == 'GET' && r.uri.path == '/$key') {
          r.response.headers.contentType = ContentType.json;
          r.response.write(jsonEncode(Companion.of(pet)));
        } else {
          r.response.statusCode = 404;
        }
        await r.response.close();
      });
    }
    return '${addresses.first.address}/$key';
  } catch (_) {
    return 'Нет подключения к Wi-Fi';
  }
}

Future<void> stopSharing() async {
  await _server?.close(force: true);
  _server = null;
  await SharedPreferencesAsync().remove('invite');
}

Future<Companion?> readFriend(String code) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
  try {
    final pair = code.split('/');
    if (pair.length != 2 ||
        !_private(InternetAddress(pair.first)) ||
        !RegExp(r'^[\w-]{24}$').hasMatch(pair.last)) {
      return null;
    }
    if (InternetAddress(pair.first).address != pair.first) return null;
    final request = await client.getUrl(
      Uri.http('${pair.first}:43817', '/${pair.last}'),
    );
    request.followRedirects = false;
    final response = await request.close().timeout(const Duration(seconds: 4));
    if (response.statusCode != 200) return null;
    final bytes = <int>[];
    await for (final chunk in response.timeout(const Duration(seconds: 4))) {
      if (bytes.length + chunk.length > 1024) return null;
      bytes.addAll(chunk);
    }
    return Companion.parse(jsonDecode(utf8.decode(bytes)));
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}

bool get androidDevice => Platform.isAndroid;
