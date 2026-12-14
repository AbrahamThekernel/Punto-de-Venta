import 'package:flutter/material.dart';

/// Archivo central del diseño del sistema.
/// Contiene todos los tokens de diseño: colores, tipografía, espaciados,
/// bordes, sombras y componentes visuales reutilizables.
class AppDesign {
  AppDesign._();

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // PALETA DE COLORES PRINCIPAL (modo claro)
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  /// Azul marino profundo — encabezados, texto principal, botones primarios.
  static const Color navy = Color(0xFF0F1E33);
  static const Color navyDark = Color(0xFF0B1628);

  /// Azul brillante — acciones primarias, enlaces, estados activos.
  static const Color blue = Color(0xFF2563EB);
  static const Color blueLight = Color(0xFFDBEAFE);

  /// Azul oscuro para hover / estados presionados.
  static const Color blueDark = Color(0xFF1D4ED8);

  /// Verde esmeralda — éxito, devoluciones confirmadas, stock restaurado.
  static const Color green = Color(0xFF10B981);
  static const Color greenLight = Color(0xFFD1FAE5);

  /// Naranja/ámbar — advertencia, ventas parciales con devolución.
  static const Color amber = Color(0xFFF59E0B);
  static const Color amberLight = Color(0xFFFDDECF);

  /// Rojo coral — cancelaciones, errores, stock insuficiente.
  static const Color coral = Color(0xFFEF4444);
  static const Color coralLight = Color(0xFFFEE2E2);

  /// Gris neutro — texto secundario, bordes, fondos sutiles.
  static const Color gray = Color(0xFF6B7280);
  static const Color grayLight = Color(0xFFF3F4F6);
  static const Color grayDark = Color(0xFF1F2937);

  /// Blanco puro para superficies.
  static const Color surface = Color(0xFFFFFFFF);
  static const Color background = Color(0xFFF8FAFC);

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // COLORES MODO OSCURO
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  static const Color backgroundDark = Color(0xFF0B1021);
  static const Color surfaceDark = Color(0xFF141A2B);
  static const Color surfaceVariantDark = Color(0xFF1E273B);
  static const Color textPrimaryDark = Color(0xFFF1F5F9);
  static const Color textSecondaryDark = Color(0xFF94A3B8);
  static const Color borderDark = Color(0xFF334155);

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // ESPACIADOS
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  static const double spacingXs = 4.0;
  static const double spacingSm = 8.0;
  static const double spacingMd = 16.0;
  static const double spacingLg = 24.0;
  static const double spacingXl = 32.0;
  static const double spacingXxl = 48.0;
  static const double spacingXxxl = 64.0;

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // BORDES REDONDEADOS
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  static const double radiusSm = 8.0;
  static const double radiusMd = 14.0;
  static const double radiusLg = 20.0;
  static const double radiusXl = 28.0;
  static const double radiusCircular = 100.0;

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // ELEVACIONES / SOMBRAS
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  static const double elevationSm = 2.0;
  static const double elevationMd = 4.0;
  static const double elevationLg = 8.0;
  static const double elevationXl = 16.0;

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // TIPOS DE TEXTO
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  static const TextStyle heading1 = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.w900,
    letterSpacing: -0.5,
    height: 1.15,
  );

  static const TextStyle heading2 = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.25,
    height: 1.3,
  );

  static const TextStyle heading3 = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w800,
    letterSpacing: 0,
    height: 1.4,
  );

  static const TextStyle bodyLarge = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.6,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.6,
  );

  static const TextStyle bodySmall = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.6,
  );

  static const TextStyle labelLarge = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.5,
  );

  static const TextStyle labelMedium = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.5,
  );

  static const TextStyle labelSmall = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w800,
    letterSpacing: 1.0,
  );

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // DECORACIONES
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  /// Decoración de tarjeta con fondo, borde sutil y sombra suave.
  static BoxDecoration cardDecoration({bool isDark = false}) {
    return BoxDecoration(
      color: isDark ? surfaceDark : surface,
      borderRadius: BorderRadius.circular(radiusLg),
      border: Border.all(
        color: isDark ? borderDark : const Color(0xFFE2E8F0),
        width: 1,
      ),
      boxShadow: [
        BoxShadow(
          color: (isDark ? Colors.black : navy).withValues(
            alpha: isDark ? 0.25 : 0.06,
          ),
          blurRadius: elevationLg,
          offset: const Offset(0, 8),
        ),
      ],
    );
  }

  /// Decoración de campo de texto.
  static BoxDecoration inputDecoration({bool isDark = false}) {
    return BoxDecoration(
      color: isDark ? surfaceVariantDark : surface,
      borderRadius: BorderRadius.circular(radiusMd),
      border: Border.all(
        color: isDark ? borderDark : const Color(0xFFE2E8F0),
        width: 1,
      ),
    );
  }

  /// Decoración de botón con color de fondo.
  static BoxDecoration buttonDecoration({
    required Color color,
    bool isDark = false,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radiusMd),
    );
  }

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // SOMBRAS
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  static List<BoxShadow> shadowSm({bool isDark = false}) => [
        BoxShadow(
          color: (isDark ? Colors.black : navy).withValues(
            alpha: isDark ? 0.3 : 0.04,
          ),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ];

  static List<BoxShadow> shadowMd({bool isDark = false}) => [
        BoxShadow(
          color: (isDark ? Colors.black : navy).withValues(
            alpha: isDark ? 0.3 : 0.06,
          ),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ];

  static List<BoxShadow> shadowLg({bool isDark = false}) => [
        BoxShadow(
          color: (isDark ? Colors.black : navy).withValues(
            alpha: isDark ? 0.4 : 0.08,
          ),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ];
}
