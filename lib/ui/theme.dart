import 'package:flutter/material.dart';

const ink = Color(0xff392c2b),
    muted = Color(0xff715d55),
    cream = Color(0xfffff9ee),
    paper = Color(0xfffffef9),
    header = Color(0xfffffdf7),
    coral = Color(0xffff977c),
    lavender = Color(0xffe7ddff),
    pale = Color(0xfffff2db),
    gold = Color(0xfffff0b9);
const edge = BorderSide(color: ink, width: 2);
const small = TextStyle(fontSize: 14, color: muted);
const bold = TextStyle(fontWeight: FontWeight.w700);
TextStyle heading(double size) => TextStyle(
  fontSize: size,
  fontWeight: FontWeight.w900,
  letterSpacing: -1,
  height: 1.18,
);
BoxDecoration outlined({
  Color color = paper,
  double radius = 21,
  Offset shadow = const Offset(3, 4),
}) => BoxDecoration(
  color: color,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: ink, width: 2),
  boxShadow: shadow == Offset.zero
      ? null
      : [BoxShadow(offset: shadow, color: ink)],
);
ThemeData petTheme() {
  final border = OutlineInputBorder(
    borderSide: edge,
    borderRadius: BorderRadius.circular(9),
  );
  final base = ThemeData(
    fontFamily: 'LifePetSans',
    colorScheme: const ColorScheme.light(
      primary: ink,
      onPrimary: paper,
      surface: paper,
      onSurface: ink,
      secondary: coral,
    ),
    scaffoldBackgroundColor: cream,
  );
  return base.copyWith(
    textTheme: base.textTheme
        .apply(bodyColor: ink, displayColor: ink)
        .copyWith(
          bodyMedium: const TextStyle(
            fontFamily: 'LifePetSans',
            fontSize: 16,
            height: 1.25,
            color: ink,
            letterSpacing: 0,
          ),
        ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: Color(0xffc85136), width: 2),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: ink,
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 16),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
