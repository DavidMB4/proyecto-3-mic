import 'package:flutter/material.dart';

/// Paleta y tema de la app. Todas las pantallas toman sus colores de aquí
/// para que el estilo sea uniforme (antes cada pantalla repetía hex sueltos).
class AppColores {
  static const naranja = Color(0xFFF96302);
  static const naranjaSuave = Color(0xFFFFF1E6);
  static const fondo = Color(0xFFF6F4F0);
  static const superficie = Colors.white;
  static const borde = Color(0xFFE7E3DC);
  static const texto = Color(0xFF1C1B1A);
  static const textoSecundario = Color(0xFF6B6760);
  static const exito = Color(0xFF1F8A4C);
  static const exitoSuave = Color(0xFFE6F4EC);
  static const alerta = Color(0xFFB86E00);
  static const alertaSuave = Color(0xFFFFF4DD);
  static const peligro = Color(0xFFC62828);
  static const peligroSuave = Color(0xFFFDECEC);
  static const info = Color(0xFF1D5FBF);
  static const infoSuave = Color(0xFFE8F0FC);

  static Color riesgo(String nivel) {
    switch (nivel.toLowerCase()) {
      case 'alto':
        return peligro;
      case 'medio':
        return alerta;
      default:
        return exito;
    }
  }

  static Color riesgoSuave(String nivel) {
    switch (nivel.toLowerCase()) {
      case 'alto':
        return peligroSuave;
      case 'medio':
        return alertaSuave;
      default:
        return exitoSuave;
    }
  }
}

class AppTema {
  static const radio = 16.0;

  static ThemeData claro() {
    final esquema = ColorScheme.fromSeed(
      seedColor: AppColores.naranja,
      primary: AppColores.naranja,
      surface: AppColores.superficie,
      brightness: Brightness.light,
    );

    OutlineInputBorder borde(Color color, [double ancho = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: ancho),
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: esquema,
      scaffoldBackgroundColor: AppColores.fondo,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColores.fondo,
        foregroundColor: AppColores.texto,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: AppColores.texto,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColores.superficie,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radio),
          side: const BorderSide(color: AppColores.borde),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColores.superficie,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: borde(AppColores.borde),
        enabledBorder: borde(AppColores.borde),
        focusedBorder: borde(AppColores.naranja, 1.6),
        errorBorder: borde(AppColores.peligro),
        focusedErrorBorder: borde(AppColores.peligro, 1.6),
        labelStyle: const TextStyle(color: AppColores.textoSecundario),
        hintStyle: const TextStyle(color: Color(0xFFA09B93)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColores.naranja,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFFE9E4DC),
          minimumSize: const Size.fromHeight(52),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColores.texto,
          minimumSize: const Size.fromHeight(48),
          side: const BorderSide(color: AppColores.borde),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      chipTheme: const ChipThemeData(
        backgroundColor: AppColores.superficie,
        selectedColor: AppColores.texto,
        side: BorderSide(color: AppColores.borde),
        shape: StadiumBorder(),
        labelStyle: TextStyle(
            fontSize: 13, fontWeight: FontWeight.w600, color: AppColores.texto),
        secondaryLabelStyle: TextStyle(
            fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
        checkmarkColor: Colors.white,
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColores.superficie,
        indicatorColor: AppColores.naranjaSuave,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (estados) => TextStyle(
            fontSize: 12,
            fontWeight: estados.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: estados.contains(WidgetState.selected)
                ? AppColores.naranja
                : AppColores.textoSecundario,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (estados) => IconThemeData(
            color: estados.contains(WidgetState.selected)
                ? AppColores.naranja
                : AppColores.textoSecundario,
          ),
        ),
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: AppColores.superficie,
        indicatorColor: AppColores.naranjaSuave,
        selectedIconTheme: IconThemeData(color: AppColores.naranja),
        selectedLabelTextStyle:
            TextStyle(fontWeight: FontWeight.w700, color: AppColores.naranja),
        unselectedLabelTextStyle: TextStyle(color: AppColores.textoSecundario),
      ),
      dividerTheme: const DividerThemeData(color: AppColores.borde, space: 1),
      snackBarTheme:
          const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );
  }
}
