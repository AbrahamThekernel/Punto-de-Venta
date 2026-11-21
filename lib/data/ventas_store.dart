import 'package:flutter/foundation.dart';

import 'caja_store.dart';

// NUEVO: representa un producto vendido dentro de una venta confirmada.
class VentaLinea {
  const VentaLinea({
    required this.producto,
    required this.cantidad,
    required this.precioUnitario,
  });

  final String producto;
  final int cantidad;
  final double precioUnitario;

  /// Importe total de esta línea: cantidad por precio unitario.
  double get subtotal => cantidad * precioUnitario;
}

// NUEVO: una venta que ya fue cobrada y que guarda el detalle de sus productos.
class VentaConfirmada {
  const VentaConfirmada({
    required this.folio,
    required this.fecha,
    required this.medioPago,
    required this.lineas,
  });

  final int folio;
  final DateTime fecha;
  final MedioPago medioPago;
  final List<VentaLinea> lineas;

  /// Suma de los importes de todos los productos vendidos.
  double get total => lineas.fold(0.0, (suma, linea) => suma + linea.subtotal);

  /// Cantidad total de piezas vendidas en esta venta.
  int get piezas => lineas.fold(0, (suma, linea) => suma + linea.cantidad);
}

// NUEVO: historial en memoria de las ventas confirmadas.
// Es un singleton compartido entre la pantalla de venta y el menú de ventas,
// por lo que el contador y la lista se actualizan al confirmar cada cobro.
class VentasStore extends ChangeNotifier {
  VentasStore._();

  static final VentasStore instance = VentasStore._();

  final List<VentaConfirmada> _ventas = [];
  int _folio = 0;

  /// Devuelve las ventas confirmadas, de la más reciente a la más antigua.
  List<VentaConfirmada> get ventas => List.unmodifiable(_ventas.reversed);

  /// Cantidad de ventas confirmadas en el turno.
  int get cantidad => _ventas.length;

  /// Suma de todas las ventas confirmadas en el turno.
  double get totalVendido =>
      _ventas.fold(0.0, (suma, venta) => suma + venta.total);

  /// Registra una venta ya pagada con sus productos y notifica a la interfaz.
  VentaConfirmada registrarVenta({
    required MedioPago medioPago,
    required DateTime fecha,
    required List<VentaLinea> lineas,
  }) {
    final venta = VentaConfirmada(
      folio: ++_folio,
      fecha: fecha,
      medioPago: medioPago,
      lineas: List.unmodifiable(lineas),
    );
    _ventas.add(venta);
    notifyListeners();
    return venta;
  }
}
