import 'package:flutter/foundation.dart';

import '../services/api_service.dart';
import 'caja_store.dart';
import 'ventas_store.dart';

/// Una venta (o pago suelto) que pertenece a un corte ya cerrado.
class CorteVenta {
  const CorteVenta({
    this.id = 0,
    required this.folio,
    required this.fecha,
    required this.medioPago,
    this.concepto = 'VENTA',
    required this.total,
    this.lineas = const <VentaLinea>[],
  });

  final int id;
  final int folio;
  final DateTime fecha;
  final String medioPago;
  final String concepto;
  final double total;
  final List<VentaLinea> lineas;

  /// Medio de pago listo para mostrar con su ícono.
  MedioPago get medio => medioPagoDesdeNombre(medioPago);

  /// Cantidad de piezas vendidas en esta venta.
  int get piezas => lineas.fold(0, (suma, linea) => suma + linea.cantidad);

  factory CorteVenta.fromJson(Map<String, dynamic> json) {
    final lineasJson = json['lineas'];
    return CorteVenta(
      id: (json['id'] as num?)?.toInt() ?? 0,
      folio:
          (json['folio'] as num?)?.toInt() ??
          (json['id'] as num?)?.toInt() ??
          0,
      fecha:
          (DateTime.tryParse(json['fecha']?.toString() ?? '') ??
                  DateTime.now())
              .toLocal(),
      medioPago: json['medioPago']?.toString() ?? 'EFECTIVO',
      concepto: json['concepto']?.toString() ?? 'VENTA',
      total: (json['total'] as num?)?.toDouble() ?? 0,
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

/// Resumen de un corte cerrado guardado en la base de datos.
class CorteHistorico {
  const CorteHistorico({
    required this.id,
    required this.fecha,
    required this.apertura,
    this.cierre,
    required this.fondoInicial,
    required this.totalesPorMedio,
    required this.conteoPorMedio,
    required this.numPagos,
    required this.totalVentas,
    required this.totalSurtidos,
    required this.saldo,
    required this.efectivoEsperado,
    this.efectivoContado,
    this.diferencia,
    this.usuario = '',
  });

  final int id;
  final DateTime fecha;
  final DateTime apertura;
  final DateTime? cierre;
  final double fondoInicial;
  final Map<MedioPago, double> totalesPorMedio;
  final Map<MedioPago, int> conteoPorMedio;
  final int numPagos;
  final double totalVentas;
  final double totalSurtidos;
  final double saldo;
  final double efectivoEsperado;
  final double? efectivoContado;
  final double? diferencia;
  final String usuario;

  /// Texto corto para el estado del arqueo.
  String get etiquetaArqueo {
    final dif = diferencia;
    if (dif == null) return 'Sin arqueo';
    if (dif == 0) return 'Caja cuadrada';
    return dif > 0 ? 'Sobrante' : 'Faltante';
  }

  /// Cantidad de pagos registrados con un medio de pago.
  int conteo(MedioPago medio) => conteoPorMedio[medio] ?? 0;

  factory CorteHistorico.fromJson(Map<String, dynamic> json) {
    final totalesJson = json['totalesPorMedio'];
    final totales = <MedioPago, double>{
      for (final medio in MedioPago.values) medio: 0,
    };
    if (totalesJson is Map) {
      totalesJson.forEach((key, value) {
        final medio = medioPagoDesdeNombre(key.toString());
        totales[medio] = (value as num?)?.toDouble() ?? 0;
      });
    }
    final conteosJson = json['conteoPorMedio'];
    final conteos = <MedioPago, int>{
      for (final medio in MedioPago.values) medio: 0,
    };
    if (conteosJson is Map) {
      conteosJson.forEach((key, value) {
        final medio = medioPagoDesdeNombre(key.toString());
        conteos[medio] = (value as num?)?.toInt() ?? 0;
      });
    }

    DateTime parseFecha(dynamic value, DateTime alternativa) =>
        DateTime.tryParse(value?.toString() ?? '')?.toLocal() ?? alternativa;

    final apertura = parseFecha(json['apertura'], DateTime.now());
    final cierreTexto = json['cierre']?.toString();
    final cierre =
        cierreTexto == null || cierreTexto.isEmpty
            ? null
            : DateTime.tryParse(cierreTexto)?.toLocal();
    final fecha = parseFecha(json['fecha'], apertura);
    final contado = (json['efectivoContado'] as num?)?.toDouble();
    final efectivoEsperado =
        (json['efectivoEsperado'] as num?)?.toDouble() ?? 0;

    return CorteHistorico(
      id: (json['id'] as num?)?.toInt() ?? 0,
      fecha: fecha,
      apertura: apertura,
      cierre: cierre,
      fondoInicial: (json['fondoInicial'] as num?)?.toDouble() ?? 0,
      totalesPorMedio: totales,
      conteoPorMedio: conteos,
      numPagos: (json['numPagos'] as num?)?.toInt() ?? 0,
      totalVentas: (json['totalVentas'] as num?)?.toDouble() ?? 0,
      totalSurtidos: (json['totalSurtidos'] as num?)?.toDouble() ?? 0,
      saldo: (json['saldo'] as num?)?.toDouble() ?? 0,
      efectivoEsperado: efectivoEsperado,
      efectivoContado: contado,
      diferencia:
          (json['diferencia'] as num?)?.toDouble() ??
          (contado == null ? null : contado - efectivoEsperado),
      usuario: json['usuario']?.toString() ?? '',
    );
  }
}

/// Corte con todas las ventas y productos que lo integran.
class CorteDetalle {
  const CorteDetalle({required this.corte, required this.ventas});

  final CorteHistorico corte;
  final List<CorteVenta> ventas;

  factory CorteDetalle.fromJson(Map<String, dynamic> json) {
    final ventasJson = json['ventas'];
    return CorteDetalle(
      corte: CorteHistorico.fromJson(json),
      ventas: ventasJson is List
          ? ventasJson
                .whereType<Map>()
                .map(
                  (venta) =>
                      CorteVenta.fromJson(Map<String, dynamic>.from(venta)),
                )
                .toList(growable: false)
          : const <CorteVenta>[],
    );
  }
}

/// Historial de cortes cerrados respaldado por la API.
class CortesStore extends ChangeNotifier {
  CortesStore._();

  static final CortesStore instance = CortesStore._();

  final List<CorteHistorico> _cortes = [];
  final Map<int, CorteDetalle> _detalles = {};
  bool _cargando = false;
  String? _error;

  bool get cargando => _cargando;
  String? get error => _error;
  List<CorteHistorico> get cortes => List.unmodifiable(_cortes);

  /// Carga la lista de cortes cerrados desde la API.
  Future<void> cargar({bool forzar = false}) async {
    if (_cargando) return;
    if (!forzar && _cortes.isNotEmpty) return;

    _cargando = true;
    notifyListeners();
    try {
      final data = await ApiService.instance.getCortes();
      _cortes
        ..clear()
        ..addAll(data.map(CorteHistorico.fromJson));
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

  /// Carga (o reutiliza) el detalle de un corte.
  Future<CorteDetalle?> cargarDetalle(int corteId, {bool forzar = false}) async {
    if (!forzar && _detalles.containsKey(corteId)) {
      return _detalles[corteId];
    }
    try {
      final data = await ApiService.instance.getCorte(corteId);
      final detalle = CorteDetalle.fromJson(data);
      _detalles[corteId] = detalle;
      _error = null;
      notifyListeners();
      return detalle;
    } on ApiException catch (error) {
      _error = error.message;
      notifyListeners();
      return null;
    }
  }
}
