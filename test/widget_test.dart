import 'package:flutter_test/flutter_test.dart';

import 'package:punto_de_venta/main.dart';

/// Punto de entrada de las pruebas de widgets del sistema.
void main() {
  // Verifica que la pantalla de inicio de sesión se muestre al iniciar.
  testWidgets('La pantalla de inicio de sesión se muestra', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PuntoDeVentaApp());

    // CAMBIO: se espera el temporizador del splash (3 segundos) antes de
    // comprobar que la pantalla de inicio de sesión ya está visible.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(find.text('INICIO DE SESIÓN'), findsOneWidget);
    expect(find.text('ENTRAR'), findsOneWidget);
    expect(find.text('SALIR'), findsOneWidget);
  });
}
