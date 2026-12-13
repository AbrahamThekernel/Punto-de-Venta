import 'package:flutter_test/flutter_test.dart';

import 'package:punto_de_venta/data/caja_store.dart';
import 'package:punto_de_venta/data/cortes_store.dart';

void main() {
  group('CorteHistorico', () {
    test('lee el resumen del corte y calcula la diferencia', () {
      final corte = CorteHistorico.fromJson({
        'id': 7,
        'fecha': '2026-12-10',
        'apertura': '2026-12-10T14:00:00.000Z',
        'cierre': '2026-12-11T02:00:00.000Z',
        'fondoInicial': 500,
        'totalesPorMedio': {'EFECTIVO': 145, 'TARJETA': 55},
        'conteoPorMedio': {'EFECTIVO': 2, 'TARJETA': 1},
        'numPagos': 3,
        'totalVentas': 200,
        'totalSurtidos': 40,
        'saldo': 160,
        'efectivoEsperado': 645,
        'efectivoContado': 640,
        'usuario': 'Caja de demostración',
      });

      expect(corte.id, 7);
      expect(corte.totalVentas, 200);
      expect(corte.saldo, 160);
      expect(corte.conteo(MedioPago.efectivo), 2);
      expect(corte.conteo(MedioPago.tarjeta), 1);
      expect(corte.totalesPorMedio[MedioPago.transferencia], 0);
      expect(corte.diferencia, -5);
      expect(corte.etiquetaArqueo, 'Faltante');
      expect(corte.usuario, 'Caja de demostración');
    });

    test('sin arqueo deja la diferencia en nulo', () {
      final corte = CorteHistorico.fromJson({
        'id': 8,
        'apertura': '2026-12-10T14:00:00.000Z',
        'fondoInicial': 500,
        'totalesPorMedio': <String, dynamic>{},
        'numPagos': 0,
        'totalVentas': 0,
        'totalSurtidos': 0,
        'saldo': 0,
        'efectivoEsperado': 500,
        'efectivoContado': null,
      });

      expect(corte.diferencia, isNull);
      expect(corte.etiquetaArqueo, 'Sin arqueo');
    });
  });

  group('CorteDetalle', () {
    test('lee las ventas con productos, cantidades y precios', () {
      final detalle = CorteDetalle.fromJson({
        'id': 3,
        'apertura': '2026-12-12T14:00:00.000Z',
        'cierre': '2026-12-13T02:00:00.000Z',
        'fondoInicial': 500,
        'totalesPorMedio': {'EFECTIVO': 165, 'TARJETA': 20},
        'conteoPorMedio': {'EFECTIVO': 1, 'TARJETA': 1},
        'numPagos': 2,
        'totalVentas': 185,
        'totalSurtidos': 0,
        'saldo': 185,
        'efectivoEsperado': 665,
        'efectivoContado': 665,
        'usuario': 'Caja de demostración',
        'ventas': [
          {
            'id': 11,
            'folio': 11,
            'fecha': '2026-12-12T15:00:00.000Z',
            'medioPago': 'EFECTIVO',
            'concepto': 'VENTA',
            'total': 165,
            'lineas': [
              {
                'productoId': 1,
                'producto': 'AGUA PURIFICADA 1L',
                'cantidad': 2,
                'precioUnitario': 15,
              },
              {
                'productoId': 2,
                'producto': 'REFRESCO COCA COLA 600ML',
                'cantidad': 1,
                'precioUnitario': 20,
              },
            ],
          },
        ],
      });

      expect(detalle.corte.id, 3);
      expect(detalle.ventas, hasLength(1));
      final venta = detalle.ventas.single;
      expect(venta.folio, 11);
      expect(venta.medio, MedioPago.efectivo);
      expect(venta.total, 165);
      expect(venta.piezas, 3);
      expect(venta.lineas, hasLength(2));
      expect(venta.lineas.first.producto, 'AGUA PURIFICADA 1L');
      expect(venta.lineas.first.cantidad, 2);
      expect(venta.lineas.first.precioUnitario, 15);
      expect(venta.lineas.first.subtotal, 30);
    });
  });
}
