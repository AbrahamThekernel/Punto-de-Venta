import 'package:flutter/material.dart';

import '../design/app_design.dart';

class AppColors {
  AppColors._();

  static const Color navy = Color.fromARGB(
    255,
    57,
    91,
    204,
  ); // COLOR DE FONDO Y BOTONES PRINCIPALES (AZUL MARINO)
  static const Color navyLight = Color.fromARGB(255, 62, 74, 134); // COLOR DE TEXTO EN MODO CLARO (AZUL MARINO MÁS CLARO)
  static const Color blue = Color.fromARGB(
    255,
    66,
    110,
    154,
  ); // COLOR PRINCIPAL DE BOTONES Y ELEMENTOS DESTACADOS
  static const Color blueLight =
      AppDesign.blueLight; // COLOR CLARO PARA BOTONES Y DETALLES EN MODO CLARO
  static const Color coral = Color.fromARGB(
    255,
    255,
    69,
    7,
  ); // COLOR DE ALERTA O AVISO (CORAL)
  static const Color background = Color.fromARGB(
    255,
    255,
    41,
    41,
  ); // COLOR DE FONDO GENERAL DE LA APP
  static const Color surface = Color.fromARGB(
    255,
    214,
    253,
    255,
  ); // COLOR DE FONDO DE TARJETAS Y BOTONES DEL MENÚ
  static const Color textMuted = Color.fromARGB(
    255,
    0,
    18,
    21,
  ); // COLOR DE TEXTO SECUNDARIO O ATENUADO
  static const Color border = Color.fromARGB(
    255,
    11,
    162,
    147,
  ); // COLOR DE BORDES DE CAMPOS Y BOTONES
  static const Color success =
      AppDesign.success; // COLOR PARA MENSAJES DE ÉXITO
  static const Color warning = Color.fromARGB(
    255,
    255,
    111,
    1,
  ); // COLOR PARA MENSAJES DE ADVERTENCIA
  static const Color error = Color.fromARGB(255, 255, 206, 29); // COLOR PARA MENSAJES DE ERROR
  static const Color info = Color.fromARGB(
    255,
    40,
    91,
    133,
  ); // COLOR PARA MENSAJES INFORMATIVOS
  static const Color paleBlue = Color.fromARGB(255, 39, 40, 40); // COLOR AZUL PÁLIDO PARA SUBTÍTULOS, ETIQUETAS Y RESALTADOS EN MODO OSCURO
  static const Color darkSuccess = Color.fromARGB(
    255,
    27,
    94,
    32,
  ); // COLOR DE FONDO VERDE PARA EL CAMBIO EXACTO EN MODO OSCURO
  static const Color darkError = Color.fromARGB(
    255,
    183,
    28,
    28,
  ); // COLOR DE FONDO ROJO PARA EL FALTANTE EN MODO OSCURO
}

class AppTheme {
  AppTheme._();

  /// Devuelve el tema claro de la aplicación con sus colores y estilos.
  static ThemeData get light {
    final base = ThemeData(
      useMaterial3: true,
      // NUEVO: Roboto se aplica como fuente general del tema claro.
      fontFamily: 'Roboto',
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color.fromARGB(
          255,
          78,
          165,
          251,
        ), // COLOR BASE PARA GENERAR LA PALETA DEL TEMA CLARO
        primary: const Color.fromARGB(255, 34, 109, 117), // COLOR PRINCIPAL DE LA INTERFAZ EN MODO CLARO
        secondary: AppDesign
            .blueLight, // COLOR SECUNDARIO DE LA INTERFAZ EN MODO CLARO
        surface: const Color.fromARGB(
          255,
          255,
          254,
          254,
        ), // COLOR DE SUPERFICIES (TARJETAS, MENÚS) EN MODO CLARO
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: AppDesign
          .backgroundLight, // COLOR DE FONDO DE LAS PANTALLAS EN MODO CLARO
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: AppDesign
            .textPrimaryLight, // COLOR DEL TEXTO DE CONTENIDO EN MODO CLARO
        displayColor: AppDesign.textPrimaryLight, // COLOR DE TÍTULOS Y TEXTOS DESTACADOS EN MODO CLARO
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppDesign.surfaceLight, // COLOR DE RELLENO DE LOS CAMPOS DE TEXTO EN MODO CLARO
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDesign.radiusMd),
          borderSide: const BorderSide(
            color: AppDesign.borderLight,
          ), // COLOR DEL BORDE NORMAL DE LOS CAMPOS EN MODO CLARO
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDesign.radiusMd),
          borderSide: const BorderSide(
            color: AppDesign.borderLight,
          ), // COLOR DEL BORDE CUANDO EL CAMPO ESTÁ HABILITADO EN MODO CLARO
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDesign.radiusMd),
          borderSide: const BorderSide(
            color: Color.fromARGB(255, 86, 165, 244),
            width: 1.6,
          ), // COLOR DEL BORDE CUANDO EL CAMPO ESTÁ SELECCIONADO EN MODO CLARO
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color.fromARGB(255, 3, 97, 191), // COLOR DE FONDO DE LOS BOTONES PRINCIPALES EN MODO CLARO (DISEÑO DEL BOTÓN DE ENTRAR)
          foregroundColor: const Color.fromARGB(
            255,
            178,
            233,
            255,
          ), // COLOR DEL TEXTO/ÍCONO DE LOS BOTONES PRINCIPALES EN MODO CLARO
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDesign.radiusMd),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color.fromARGB(
            255,
            32,
            81,
            121,
          ), // COLOR DEL TEXTO DE LOS BOTONES CON BORDE EN MODO CLARO
          side: const BorderSide(
            color: AppDesign.blue,
          ), // COLOR DEL BORDE DE LOS BOTONES SECUNDARIOS EN MODO CLARO
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDesign.radiusMd),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: AppDesign
            .surfaceLight, // COLOR DE FONDO DE LAS TARJETAS EN MODO CLARO
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDesign.radiusLg),
        ),
        margin: EdgeInsets.zero,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppDesign.backgroundLight, // COLOR DE FONDO DE LA BARRA SUPERIOR EN MODO CLARO
        foregroundColor: AppDesign
            .navy, // COLOR DE TEXTO/ÍCONOS DE LA BARRA SUPERIOR EN MODO CLARO
        elevation: 0,
        centerTitle: true,
      ),
      dividerTheme: const DividerThemeData(
        color: AppDesign
            .dividerLight, // COLOR DE LAS LÍNEAS DIVISORIAS EN MODO CLARO
        thickness: 1,
      ),
    );
  }

  /// Devuelve el tema oscuro de la aplicación con sus colores y estilos.
  static ThemeData get dark {
    final base = ThemeData(
      useMaterial3: true,
      // NUEVO: Roboto se aplica como fuente general del tema oscuro.
      fontFamily: 'Roboto',
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor:
            AppDesign.blue, // COLOR BASE PARA GENERAR LA PALETA DEL TEMA OSCURO
        primary: const Color.fromARGB(
          255,
          24,
          101,
          131,
        ), // COLOR PRINCIPAL DE LA INTERFAZ EN MODO OSCURO
        secondary:
            AppDesign.blue, // COLOR SECUNDARIO DE LA INTERFAZ EN MODO OSCURO
        surface: const Color.fromARGB(
          255,
          64,
          64,
          99,
        ), // COLOR DE SUPERFICIES (TARJETAS, MENÚS) EN MODO OSCURO
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: const Color.fromARGB(
        255,
        53,
        53,
        96,
      ), // COLOR DE FONDO DE LAS PANTALLAS EN MODO OSCURO
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: Colors.white, // COLOR DEL TEXTO DE CONTENIDO EN MODO OSCURO
        displayColor:
            Colors.white, // COLOR DE TÍTULOS Y TEXTOS EN NEGRITA EN MODO OSCURO
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color.fromARGB(
          255,
          92,
          92,
          159,
        ), // COLOR DE RELLENO DE LOS CAMPOS DE TEXTO EN MODO OSCURO
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDesign.radiusMd),
          borderSide: const BorderSide(
            color: AppDesign.borderDark,
          ), // COLOR DEL BORDE NORMAL DE LOS CAMPOS EN MODO OSCURO
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDesign.radiusMd),
          borderSide: const BorderSide(
            color: AppDesign.borderDark,
          ), // COLOR DEL BORDE CUANDO EL CAMPO ESTÁ HABILITADO EN MODO OSCURO
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDesign.radiusMd),
          borderSide: const BorderSide(
            color: AppDesign.blueLight,
            width: 1.6,
          ), // COLOR DEL BORDE CUANDO EL CAMPO ESTÁ SELECCIONADO EN MODO OSCURO
        ),
        labelStyle: const TextStyle(
          color: AppColors.paleBlue,
        ), // COLOR AZUL PÁLIDO DE LAS ETIQUETAS DE LOS CAMPOS EN MODO OSCURO
        hintStyle: const TextStyle(
          color: AppColors.paleBlue,
        ), // COLOR AZUL PÁLIDO DEL TEXTO DE AYUDA DE LOS CAMPOS EN MODO OSCURO
        errorStyle: const TextStyle(
          color: AppColors.error,
        ), // COLOR ROJO LEGIBLE DE LOS ERRORES EN MODO OSCURO
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color.fromARGB(
            255,
            72,
            202,
            228,
          ), // COLOR AZUL CLARO DE LOS BOTONES PRINCIPALES EN MODO OSCURO
          foregroundColor: Colors.black, // COLOR NEGRO DEL TEXTO DE LOS BOTONES AZULES EN MODO OSCURO
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDesign.radiusMd),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.paleBlue, // COLOR AZUL PÁLIDO DEL TEXTO DE LOS BOTONES CON BORDE EN MODO OSCURO
          side: const BorderSide(color: AppColors.paleBlue), // COLOR AZUL PÁLIDO DEL BORDE DE LOS BOTONES SECUNDARIOS EN MODO OSCURO
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDesign.radiusMd),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: AppDesign
            .surfaceDark, // COLOR DE FONDO DE LAS TARJETAS EN MODO OSCURO
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDesign.radiusLg),
        ),
        margin: EdgeInsets.zero,
      ),
      // NUEVO: en modo oscuro los diálogos usan un fondo gris claro con texto
      // negro, para que los botones negros de CANCELAR/ELIMINAR se lean bien.
      dialogTheme: DialogThemeData(
        backgroundColor: const Color.fromARGB(255, 217, 217, 217),
        titleTextStyle: base.textTheme.headlineSmall?.copyWith(
          color: Colors.black,
          fontWeight: FontWeight.w800,
        ),
        contentTextStyle: base.textTheme.bodyMedium?.copyWith(
          color: Colors.black,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppDesign.backgroundDark, // COLOR DE FONDO DE LA BARRA SUPERIOR EN MODO OSCURO
        foregroundColor: AppDesign.textPrimaryDark, // COLOR DE TEXTO/ÍCONOS DE LA BARRA SUPERIOR EN MODO OSCURO
        elevation: 0,
        centerTitle: true,
      ),
      dividerTheme: const DividerThemeData(
        color: Color.fromARGB(
          255,
          123,
          123,
          238,
        ), // COLOR DE LAS LÍNEAS DIVISORIAS EN MODO OSCURO
        thickness: 1,
      ),
      iconTheme: const IconThemeData(
        color: AppColors
            .paleBlue, // COLOR AZUL PÁLIDO GENERAL DE LOS ÍCONOS EN MODO OSCURO
      ),
    );
  }
}
