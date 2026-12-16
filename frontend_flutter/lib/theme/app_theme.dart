import 'package:flutter/material.dart';

/// Paleta y tema de la app. Todas las pantallas toman sus colores de aquí.
/// Estilo sobrio de ferretería: un solo color de acento (naranja) para las
/// acciones, texto oscuro, bordes finos y esquinas poco redondeadas.
class AppColores {
  static const naranja = Color(0xFFE85D04);
  static const naranjaSuave = Color(0xFFFDF0E6);
  static const fondo = Color(0xFFF4F3F1);
  static const superficie = Colors.white;
  static const borde = Color(0xFFDDDAD5);
  static const texto = Color(0xFF1F1F1F);
  static const textoSecundario = Color(0xFF66625C);
  static const exito = Color(0xFF2E7D32);
  static const exitoSuave = Color(0xFFEAF3EA);
  static const alerta = Color(0xFF9A5B00);
  static const alertaSuave = Color(0xFFFBF3E4);
  static const peligro = Color(0xFFC62828);
  static const peligroSuave = Color(0xFFFBEAEA);
  static const info = Color(0xFF3B5B85);
  static const infoSuave = Color(0xFFEEF2F7);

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
}

class AppTema {
  static const radio = 8.0;
  static const fuente = 'Barlow';

  static ThemeData claro() {
    final esquema = ColorScheme.fromSeed(
      seedColor: AppColores.naranja,
      primary: AppColores.naranja,
      surface: AppColores.superficie,
      brightness: Brightness.light,
    );

    OutlineInputBorder borde(Color color, [double ancho = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: color, width: ancho),
        );

    final base = ThemeData(
      useMaterial3: true,
      fontFamily: fuente,
      colorScheme: esquema,
    );

    return base.copyWith(
      scaffoldBackgroundColor: AppColores.fondo,
      textTheme: base.textTheme.apply(
        bodyColor: AppColores.texto,
        displayColor: AppColores.texto,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColores.superficie,
        foregroundColor: AppColores.texto,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: fuente,
          fontSize: 20,
          fontWeight: FontWeight.w700,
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
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: borde(AppColores.borde),
        enabledBorder: borde(AppColores.borde),
        focusedBorder: borde(AppColores.texto, 1.4),
        errorBorder: borde(AppColores.peligro),
        focusedErrorBorder: borde(AppColores.peligro, 1.4),
        labelStyle: const TextStyle(color: AppColores.textoSecundario),
        hintStyle: const TextStyle(color: Color(0xFF9A958E)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColores.naranja,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFFE4E1DC),
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          textStyle: const TextStyle(
              fontFamily: fuente, fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColores.texto,
          minimumSize: const Size.fromHeight(46),
          side: const BorderSide(color: AppColores.borde),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          textStyle: const TextStyle(
              fontFamily: fuente, fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColores.superficie,
        selectedColor: AppColores.texto,
        side: const BorderSide(color: AppColores.borde),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        labelStyle: const TextStyle(
            fontFamily: fuente,
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColores.texto),
        secondaryLabelStyle: const TextStyle(
            fontFamily: fuente,
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: Colors.white),
        checkmarkColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColores.superficie,
        indicatorColor: Colors.transparent,
        elevation: 0,
        height: 62,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (estados) => TextStyle(
            fontFamily: fuente,
            fontSize: 12.5,
            fontWeight: estados.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: estados.contains(WidgetState.selected)
                ? AppColores.texto
                : AppColores.textoSecundario,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (estados) => IconThemeData(
            size: 22,
            color: estados.contains(WidgetState.selected)
                ? AppColores.naranja
                : AppColores.textoSecundario,
          ),
        ),
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: AppColores.superficie,
        indicatorColor: AppColores.fondo,
        selectedIconTheme: IconThemeData(color: AppColores.naranja),
        unselectedIconTheme: IconThemeData(color: AppColores.textoSecundario),
        selectedLabelTextStyle: TextStyle(
            fontFamily: fuente,
            fontWeight: FontWeight.w700,
            color: AppColores.texto),
        unselectedLabelTextStyle:
            TextStyle(fontFamily: fuente, color: AppColores.textoSecundario),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          textStyle: const TextStyle(
              fontFamily: fuente, fontSize: 14, fontWeight: FontWeight.w500),
        ),
      ),
      dividerTheme: const DividerThemeData(color: AppColores.borde, space: 1),
      snackBarTheme:
          const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );
  }
}
