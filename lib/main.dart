import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'data/local_store.dart'
    if (dart.library.js_interop) 'data/browser_store.dart';
import 'domain/life_pet.dart';
import 'ui/home.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var pet = LifePet(persist: writePet);
  try {
    final data = await readPet();
    if (data != null) pet.restore(data);
  } catch (_) {
    // Preserve unreadable data instead of overwriting it with defaults.
    pet = LifePet()..saveFailed = true;
  }
  pet.startTracking();
  runApp(LifePetApp(pet: pet));
}

class LifePetApp extends StatelessWidget {
  const LifePetApp({super.key, required this.pet});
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
    home: Home(pet: pet),
  );
}
