import 'package:flutter/foundation.dart';

import '../services/api_service.dart';
import 'caja_store.dart';
import 'inventario_store.dart';
import 'usuarios.dart';

/// Estado de una venta según sus devoluciones y cancelaciones.
enum EstadoVenta { completada, parcial, cancelada }

extension EstadoVentaInfo on EstadoVenta {
  /// Texto que se muestra en la app.
  String get label => switch (this) {
    EstadoVenta.completada => 'COMPLETADA',
    EstadoVenta.parcial => 'CON DEVOLUCIÓN',
    EstadoVenta.cancelada => 'CANCELADA',
  };

  /// Valor que entiende la API para filtrar por estado.
  String get api => switch (this) {
    EstadoVenta.completada => 'COMPLETADA',
    EstadoVenta.parcial => 'CON_DEVOLUCION',
    EstadoVenta.cancelada => 'CANCELADA',
  };
}

/// Convierte el estado enviado por la API al enum de la app.
EstadoVenta estadoVentaDesdeNombre(String? valor) {
  switch ((valor ?? '').trim().toUpperCase()) {
    case 'CANCELADA':
      return EstadoVenta.cancelada;
    case 'PARCIAL':
    case 'CON_DEVOLUCION':
      return EstadoVenta.parcial;
    default:
      return EstadoVenta.completada;
  }
}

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
    this.concepto = 'VENTA',
    this.estado = EstadoVenta.completada,
    this.devuelto = 0,
    this.motivo,
    this.devueltoPorProducto = const <int, int>{},
  });

  final int folio;
  final DateTime fecha;
  final MedioPago medioPago;
  final List<VentaLinea> lineas;
  final String concepto;
  final EstadoVenta estado;

  /// Importe ya devuelto o cancelado de esta venta.
  final double devuelto;
  final String? motivo;

  /// Cantidad devuelta por producto, usando el ID del producto como llave.
  final Map<int, int> devueltoPorProducto;

  /// Suma de los importes de todos los productos vendidos.
  double get total => lineas.fold(0.0, (suma, linea) => suma + linea.subtotal);

  /// Total que realmente quedó cobrado después de devoluciones.
  double get totalNeto {
    final neto = total - devuelto;
    return neto < 0 ? 0 : neto;
  }

  /// Cantidad total de piezas vendidas en esta venta.
  int get piezas => lineas.fold(0, (suma, linea) => suma + linea.cantidad);

  /// Piezas que todavía se pueden devolver.
  int get piezasDisponibles =>
      lineas.fold(0, (suma, linea) => suma + cantidadDisponible(linea));

  bool get cancelada => estado == EstadoVenta.cancelada;

  bool get puedeDevolver => !cancelada && piezasDisponibles > 0;

  bool get puedeCancelar => !cancelada && piezasDisponibles > 0;

  /// Cantidad ya devuelta de un producto.
  int cantidadDevuelta(int productoId) => devueltoPorProducto[productoId] ?? 0;

  /// Cantidad de una línea que aún no se ha devuelto.
  int cantidadDisponible(VentaLinea linea) {
    final disponible = linea.cantidad - cantidadDevuelta(linea.productoId);
    return disponible < 0 ? 0 : disponible;
  }

  factory VentaConfirmada.fromJson(Map<String, dynamic> json) {
    final lineasJson = json['lineas'];
    final devueltosJson = json['devueltoPorProducto'];
    final devueltos = <int, int>{};
    if (devueltosJson is Map) {
      devueltosJson.forEach((key, value) {
        final productoId = int.tryParse(key.toString());
        if (productoId != null) {
          devueltos[productoId] = (value as num?)?.toInt() ?? 0;
        }
      });
    }
    return VentaConfirmada(
      folio:
          (json['folio'] as num?)?.toInt() ??
          (json['id'] as num?)?.toInt() ??
          0,
      fecha:
          (DateTime.tryParse(json['fecha']?.toString() ?? '') ?? DateTime.now())
              .toLocal(),
      medioPago: medioPagoDesdeNombre(json['medioPago']?.toString()),
      concepto: json['concepto']?.toString() ?? 'VENTA',
      estado: estadoVentaDesdeNombre(json['estado']?.toString()),
      devuelto: (json['devuelto'] as num?)?.toDouble() ?? 0,
      motivo: json['motivo']?.toString(),
      devueltoPorProducto: devueltos,
      lineas: lineasJson is List
          ? lineasJson
                .whereType<Map>()
                .map(
                  (linea) =>
                      VentaLinea.fromJson(Map<String, dynamic>.from(linea)),
                )
                .toList(growable: false)
          : const <VentaLinea>[],
    );
  }
}

/// Rangos rápidos disponibles en la pantalla de ventas.
enum RangoVentas { hoy, sieteDias, mes, todo, personalizado }

extension RangoVentasInfo on RangoVentas {
  String get label => switch (this) {
    RangoVentas.hoy => 'HOY',
    RangoVentas.sieteDias => '7 DÍAS',
    RangoVentas.mes => 'ESTE MES',
    RangoVentas.todo => 'TODO',
    RangoVentas.personalizado => 'PERSONALIZADO',
  };
}

/// Filtros aplicados a la búsqueda de ventas.
class FiltroVentas {
  const FiltroVentas({
    this.rango = RangoVentas.hoy,
    this.desde,
    this.hasta,
    this.texto = '',
    this.medio,
    this.estado,
  });

  final RangoVentas rango;
  final DateTime? desde;
  final DateTime? hasta;
  final String texto;
  final MedioPago? medio;
  final EstadoVenta? estado;

  static DateTime _soloFecha(DateTime fecha) =>
      DateTime(fecha.year, fecha.month, fecha.day);

  static DateTime get _hoy => _soloFecha(DateTime.now());

  DateTime get desdeCalculado => switch (rango) {
    RangoVentas.hoy => _hoy,
    RangoVentas.sieteDias => _hoy.subtract(const Duration(days: 6)),
    RangoVentas.mes => DateTime(_hoy.year, _hoy.month, 1),
    RangoVentas.todo => DateTime(2000, 1, 1),
    RangoVentas.personalizado => _soloFecha(desde ?? _hoy),
  };

  DateTime get hastaCalculado => switch (rango) {
    RangoVentas.hoy || RangoVentas.sieteDias || RangoVentas.mes => _hoy,
    RangoVentas.todo => _hoy,
    RangoVentas.personalizado => _soloFecha(hasta ?? _hoy),
  };

  /// Texto corto que resume el rango activo.
  String get etiquetaRango {
    if (rango != RangoVentas.personalizado) return rango.label;
    final d = desdeCalculado;
    final h = hastaCalculado;
    String f(DateTime fecha) =>
        '${fecha.day.toString().padLeft(2, '0')}/'
        '${fecha.month.toString().padLeft(2, '0')}/${fecha.year}';
    return '${f(d)} A ${f(h)}';
  }

  bool get tieneFiltros =>
      texto.trim().isNotEmpty ||
      medio != null ||
      estado != null ||
      rango != RangoVentas.hoy;

  FiltroVentas copyWith({
    RangoVentas? rango,
    DateTime? desde,
    DateTime? hasta,
    String? texto,
    MedioPago? medio,
    EstadoVenta? estado,
    bool limpiarMedio = false,
    bool limpiarEstado = false,
  }) {
    return FiltroVentas(
      rango: rango ?? this.rango,
      desde: desde ?? this.desde,
      hasta: hasta ?? this.hasta,
      texto: texto ?? this.texto,
      medio: limpiarMedio ? null : (medio ?? this.medio),
      estado: limpiarEstado ? null : (estado ?? this.estado),
    );
  }
}

/// Historial de ventas respaldado por la API.
class VentasStore extends ChangeNotifier {
  VentasStore._();

  static final VentasStore instance = VentasStore._();

  final List<VentaConfirmada> _ventas = [];
  FiltroVentas _filtro = const FiltroVentas();
  bool _cargando = false;
  String? _error;
  int _peticion = 0;

  bool get cargando => _cargando;
  String? get error => _error;
  FiltroVentas get filtro => _filtro;

  /// Devuelve las ventas confirmadas, de la más reciente a la más antigua.
  List<VentaConfirmada> get ventas => List.unmodifiable(_ventas.reversed);

  /// Cantidad de ventas que cumplen el filtro actual.
  int get cantidad => _ventas.length;

  /// Suma de todas las ventas que cumplen el filtro actual.
  double get totalVendido =>
      _ventas.fold(0.0, (suma, venta) => suma + venta.total);

  /// Total devuelto o cancelado dentro del filtro actual.
  double get totalDevuelto =>
      _ventas.fold(0.0, (suma, venta) => suma + venta.devuelto);

  /// Total neto que quedó cobrado después de devoluciones.
  double get totalNeto =>
      _ventas.fold(0.0, (suma, venta) => suma + venta.totalNeto);

  static String _fechaApi(DateTime fecha) =>
      '${fecha.year.toString().padLeft(4, '0')}-'
      '${fecha.month.toString().padLeft(2, '0')}-'
      '${fecha.day.toString().padLeft(2, '0')}';

  /// Carga las ventas del filtro actual desde la API.
  Future<void> cargar({bool forzar = false}) async {
    if (_cargando && !forzar) return;
    if (!forzar && _ventas.isNotEmpty) return;

    final token = ++_peticion;
    _cargando = true;
    notifyListeners();
    try {
      final data = await ApiService.instance.getVentas(
        desde: _fechaApi(_filtro.desdeCalculado),
        hasta: _fechaApi(_filtro.hastaCalculado),
        texto: _filtro.texto.trim().isEmpty ? null : _filtro.texto.trim(),
        medio: _filtro.medio?.label,
        estado: _filtro.estado?.api,
      );
      if (token != _peticion) return;
      _ventas
        ..clear()
        ..addAll(data.map(VentaConfirmada.fromJson))
        ..sort((a, b) => a.fecha.compareTo(b.fecha));
      _error = null;
    } on ApiException catch (error) {
      if (token == _peticion) _error = error.message;
    } catch (error) {
      if (token == _peticion) _error = error.toString();
    } finally {
      if (token == _peticion) {
        _cargando = false;
        notifyListeners();
      }
    }
  }

  /// Cambia el filtro activo y vuelve a consultar la API.
  Future<void> aplicarFiltro(FiltroVentas filtro) async {
    _filtro = filtro;
    _ventas.clear();
    await cargar(forzar: true);
  }

  /// Vuelve al filtro inicial (ventas de hoy, sin búsqueda).
  Future<void> limpiarFiltro() => aplicarFiltro(const FiltroVentas());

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
      _error = null;
      await cargar(forzar: true);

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

  /// Devuelve una o varias piezas de una venta y actualiza stock y caja.
  Future<bool> devolverVenta({
    required int ventaId,
    required String motivo,
    required Map<int, int> cantidades,
  }) async {
    final lineas = cantidades.entries
        .where((entry) => entry.value > 0)
        .map((entry) => {'productoId': entry.key, 'cantidad': entry.value})
        .toList(growable: false);
    if (lineas.isEmpty) {
      _error = 'Indica al menos un producto y una cantidad para devolver.';
      notifyListeners();
      return false;
    }
    try {
      await ApiService.instance.devolverVenta(
        ventaId: ventaId,
        usuarioId: Sesion.usuarioId,
        motivo: motivo,
        lineas: lineas,
      );
      _error = null;
      await cargar(forzar: true);
      await InventarioStore.instance.cargar(forzar: true);
      await CajaStore.instance.cargar(forzar: true);
      return true;
    } on ApiException catch (error) {
      _error = error.message;
      notifyListeners();
      return false;
    }
  }

  /// Cancela una venta completa, devuelve el stock y registra el reembolso.
  Future<bool> cancelarVenta({
    required int ventaId,
    required String motivo,
  }) async {
    try {
      await ApiService.instance.cancelarVenta(
        ventaId: ventaId,
        usuarioId: Sesion.usuarioId,
        motivo: motivo,
      );
      _error = null;
      await cargar(forzar: true);
      await InventarioStore.instance.cargar(forzar: true);
      await CajaStore.instance.cargar(forzar: true);
      return true;
    } on ApiException catch (error) {
      _error = error.message;
      notifyListeners();
      return false;
    }
  }
}
