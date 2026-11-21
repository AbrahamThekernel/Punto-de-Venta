import 'package:flutter/material.dart';

import 'screens/splash_screen.dart';
import 'theme/app_theme.dart';

/// Punto de entrada de la aplicación: inicia Flutter y muestra la app.
void main() {
  runApp(const PuntoDeVentaApp());
}

class PuntoDeVentaApp extends StatefulWidget {
  const PuntoDeVentaApp({super.key});

  /// Busca y devuelve el estado global de [PuntoDeVentaApp] desde el contexto.
  static PuntoDeVentaAppState of(BuildContext context) {
    final state = context.findAncestorStateOfType<PuntoDeVentaAppState>();
    assert(state != null, 'No PuntoDeVentaApp found in context');
    return state!;
  }

  /// Crea el estado que controla el tema de la aplicación.
  @override
  State<PuntoDeVentaApp> createState() => PuntoDeVentaAppState();
}

class PuntoDeVentaAppState extends State<PuntoDeVentaApp> {
  ThemeMode _themeMode = ThemeMode.light;

  /// Cambia entre el tema claro y oscuro y actualiza la interfaz.
  void toggleTheme() {
    setState(() {
      _themeMode =
          _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    });
  }

  /// Construye la aplicación con sus temas y la pantalla inicial (splash).
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sistema de Gestión de Inventario DEVS',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: _themeMode,
      home: const SplashScreen(),
    );
  }
}
