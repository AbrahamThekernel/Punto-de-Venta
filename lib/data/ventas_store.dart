import 'package:flutter/foundation.dart';

import '../services/api_service.dart';
import 'caja_store.dart';
import 'inventario_store.dart';
import 'usuarios.dart';

/// Representa un producto vendido dentro de una venta confirmada.
class VentaLinea {
  const VentaLinea({
    this.productoId = 0,
    required this.producto,
    required this.cantidad,
    required this.precioUnitario,
  });

  final int productoId;
  final String producto;
  final int cantidad;
  final double precioUnitario;

  /// Importe total de esta línea: cantidad por precio unitario.
  double get subtotal => cantidad * precioUnitario;

  factory VentaLinea.fromJson(Map<String, dynamic> json) {
    return VentaLinea(
      productoId: (json['productoId'] as num?)?.toInt() ?? 0,
      producto: json['producto']?.toString() ?? '',
      cantidad: (json['cantidad'] as num?)?.toInt() ?? 0,
      precioUnitario: (json['precioUnitario'] as num?)?.toDouble() ?? 0,
    );
  }
}

/// Una venta que ya fue cobrada y que guarda el detalle de sus productos.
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

  factory VentaConfirmada.fromJson(Map<String, dynamic> json) {
    final lineasJson = json['lineas'];
    return VentaConfirmada(
      folio: (json['folio'] as num?)?.toInt() ?? (json['id'] as num?)?.toInt() ?? 0,
      fecha: (DateTime.tryParse(json['fecha']?.toString() ?? '') ??
              DateTime.now())
          .toLocal(),
      medioPago: medioPagoDesdeNombre(json['medioPago']?.toString()),
      lineas: lineasJson is List
          ? lineasJson
                .whereType<Map>()
                .map(
                  (linea) => VentaLinea.fromJson(
                    Map<String, dynamic>.from(linea),
                  ),
                )
                .toList(growable: false)
          : const <VentaLinea>[],
    );
  }
}

/// Historial de ventas respaldado por la API.
class VentasStore extends ChangeNotifier {
  VentasStore._();

  static final VentasStore instance = VentasStore._();

  final List<VentaConfirmada> _ventas = [];
  bool _cargando = false;
  String? _error;

  bool get cargando => _cargando;
  String? get error => _error;

  /// Devuelve las ventas confirmadas, de la más reciente a la más antigua.
  List<VentaConfirmada> get ventas => List.unmodifiable(_ventas.reversed);

  /// Cantidad de ventas confirmadas en el turno.
  int get cantidad => _ventas.length;

  /// Suma de todas las ventas confirmadas en el turno.
  double get totalVendido =>
      _ventas.fold(0.0, (suma, venta) => suma + venta.total);

  /// Carga las ventas del día desde la API.
  Future<void> cargar({bool forzar = false}) async {
    if (_cargando) return;
    if (!forzar && _ventas.isNotEmpty) return;

    _cargando = true;
    notifyListeners();
    try {
      final data = await ApiService.instance.getVentas();
      _ventas
        ..clear()
        ..addAll(data.map(VentaConfirmada.fromJson))
        ..sort((a, b) => a.fecha.compareTo(b.fecha));
      _error = null;
    } on ApiException catch (error) {
      _error = error.message;
    } catch (error) {
      _error = error.toString();
    } finally {
      _cargando = false;
      notifyListeners();
    }
  }

  /// Registra una venta en la base de datos, descuenta inventario y actualiza
  /// la caja. Devuelve null si el servidor rechazó la operación.
  Future<VentaConfirmada?> registrarVenta({
    required MedioPago medioPago,
    required DateTime fecha,
    required List<VentaLinea> lineas,
  }) async {
    try {
      final data = await ApiService.instance.crearVenta(
        usuarioId: Sesion.usuarioId,
        metodoPagoId: metodoPagoIdDesdeNombre(medioPago.label),
        lineas: lineas
            .map(
              (linea) => {
                'productoId': linea.productoId,
                'cantidad': linea.cantidad,
                'precioUnitario': linea.precioUnitario,
              },
            )
            .toList(growable: false),
      );
      final venta = VentaConfirmada.fromJson(data);
      _ventas.add(venta);
      _error = null;
      notifyListeners();

      // El servidor ya descontó el stock; refrescamos las copias locales.
      await InventarioStore.instance.cargar(forzar: true);
      await CajaStore.instance.cargar(forzar: true);
      return venta;
    } on ApiException catch (error) {
      _error = error.message;
      notifyListeners();
      return null;
    }
  }
}
