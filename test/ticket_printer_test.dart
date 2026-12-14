import 'package:flutter_test/flutter_test.dart';

import 'package:punto_de_venta/services/ticket_printer.dart';

void main() {
  test('genera el PDF de reimpresión con folio y productos', () async {
    final bytes = await TicketPrinter.generarPdf(
      TicketData(
        titulo: 'REIMPRESIÓN DE TICKET',
        fecha: DateTime(2026, 12, 13, 18, 30),
        folio: 42,
        medio: 'EFECTIVO',
        total: 75,
        lineas: const [
          TicketLine(
            producto: 'AGUA PURIFICADA 1L',
            cantidad: 5,
            precioUnitario: 15,
          ),
        ],
        nota: 'Copia del ticket original',
      ),
    );

    expect(bytes.length, greaterThan(1000));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });
}
