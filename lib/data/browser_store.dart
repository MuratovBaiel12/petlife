import 'package:web/web.dart' as web;

Future<String?> readPet() async => web.window.localStorage.getItem('lifePet');
Future<void> writePet(String json) async =>
    web.window.localStorage.setItem('lifePet', json);
