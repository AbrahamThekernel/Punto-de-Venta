import 'package:flutter_test/flutter_test.dart';

import 'package:punto_de_venta/data/caja_store.dart';
import 'package:punto_de_venta/data/ventas_store.dart';

void main() {
  group('VentaConfirmada', () {
    test('calcula piezas disponibles, neto y estado parcial', () {
      final venta = VentaConfirmada.fromJson({
        'id': 14,
        'fecha': '2026-12-13T18:30:00.000Z',
        'medioPago': 'EFECTIVO',
        'concepto': 'VENTA',
        'estado': 'PARCIAL',
        'devuelto': 30,
        'motivo': 'Producto defectuoso',
        'devueltoPorProducto': {'2': 2},
        'lineas': [
          {
            'productoId': 2,
            'producto': 'AGUA PURIFICADA 1L',
            'cantidad': 5,
            'precioUnitario': 15,
          },
        ],
      });

      expect(venta.folio, 14);
      expect(venta.medioPago, MedioPago.efectivo);
      expect(venta.estado, EstadoVenta.parcial);
      expect(venta.devuelto, 30);
      expect(venta.total, 75);
      expect(venta.totalNeto, 45);
      expect(venta.cantidadDevuelta(2), 2);
      expect(venta.piezasDisponibles, 3);
      expect(venta.puedeDevolver, isTrue);
      expect(venta.puedeCancelar, isTrue);
    });

    test('una venta cancelada ya no admite devoluciones', () {
      final venta = VentaConfirmada.fromJson({
        'id': 15,
        'fecha': '2026-12-13T18:40:00.000Z',
        'medioPago': 'TARJETA',
        'estado': 'CANCELADA',
        'devuelto': 45,
        'devueltoPorProducto': {'7': 3},
        'lineas': [
          {
            'productoId': 7,
            'producto': 'GOMITAS',
            'cantidad': 3,
            'precioUnitario': 15,
          },
        ],
      });

      expect(venta.estado, EstadoVenta.cancelada);
      expect(venta.cancelada, isTrue);
      expect(venta.totalNeto, 0);
      expect(venta.piezasDisponibles, 0);
      expect(venta.puedeDevolver, isFalse);
      expect(venta.puedeCancelar, isFalse);
    });

    test('reconoce el estado CON_DEVOLUCION de la API', () {
      expect(estadoVentaDesdeNombre('CON_DEVOLUCION'), EstadoVenta.parcial);
      expect(estadoVentaDesdeNombre('CANCELADA'), EstadoVenta.cancelada);
      expect(estadoVentaDesdeNombre(null), EstadoVenta.completada);
    });
  });

  group('FiltroVentas', () {
    test('hoy abarca solo la fecha actual', () {
      const filtro = FiltroVentas();
      final hoy = DateTime.now();
      expect(filtro.desdeCalculado, DateTime(hoy.year, hoy.month, hoy.day));
      expect(filtro.hastaCalculado, DateTime(hoy.year, hoy.month, hoy.day));
      expect(filtro.tieneFiltros, isFalse);
    });

    test('siete días incluye hoy y los seis anteriores', () {
      const filtro = FiltroVentas(rango: RangoVentas.sieteDias);
      final dias = filtro.hastaCalculado
          .difference(filtro.desdeCalculado)
          .inDays;
      expect(dias, 6);
    });

    test('copyWith puede limpiar medio y estado', () {
      const filtro = FiltroVentas(
        texto: 'agua',
        medio: MedioPago.tarjeta,
        estado: EstadoVenta.parcial,
      );
      final limpio = filtro.copyWith(
        texto: '',
        limpiarMedio: true,
        limpiarEstado: true,
      );
      expect(limpio.texto, '');
      expect(limpio.medio, isNull);
      expect(limpio.estado, isNull);
      expect(limpio.tieneFiltros, isFalse);
    });
  });
}
