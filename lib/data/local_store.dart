import 'package:shared_preferences/shared_preferences.dart';

final _prefs = SharedPreferencesAsync();
Future<String?> readPet() => _prefs.getString('lifePet');
Future<void> writePet(String json) => _prefs.setString('lifePet', json);
