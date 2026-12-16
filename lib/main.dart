import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'data/local_store.dart'
    if (dart.library.js_interop) 'data/browser_store.dart';
import 'domain/life_pet.dart';
import 'ui/home.dart';
import 'ui/welcome.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var welcome = false;
  var pet = LifePet(persist: writePet);
  try {
    final data = await readPet();
    welcome = data == null;
    if (data != null) {
      pet.restore(data);
    }
  } catch (_) {
    // Preserve unreadable data instead of overwriting it with defaults.
    pet = LifePet()..saveFailed = true;
  }
  if (!welcome) pet.startTracking();
  runApp(LifePetApp(pet: pet, welcome: welcome));
}

class LifePetApp extends StatelessWidget {
  const LifePetApp({super.key, required this.pet, this.welcome = false});
  final bool welcome;
  final LifePet pet;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'LifePet — Мой день',
    debugShowCheckedModeBanner: false,
    theme: petTheme(),
    locale: const Locale('ru'),
    supportedLocales: const [Locale('ru')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
      child: child!,
    ),
    home: welcome ? Welcome(pet) : Home(pet: pet),
  );
}
