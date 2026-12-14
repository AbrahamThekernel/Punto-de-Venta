import 'package:flutter/material.dart';

import '../services/api_service.dart';
import 'usuarios.dart';

enum MedioPago { efectivo, tarjeta, cartera, transferencia }

extension MedioPagoInfo on MedioPago {
  /// Devuelve el nombre legible del medio de pago.
  String get label => switch (this) {
    MedioPago.efectivo => 'EFECTIVO',
    MedioPago.tarjeta => 'TARJETA',
    MedioPago.cartera => 'CARTERA DIGITAL',
    MedioPago.transferencia => 'TRANSFERENCIA',
  };

  /// Devuelve el ícono que representa al medio de pago.
  IconData get icon => switch (this) {
    MedioPago.efectivo => Icons.payments_outlined,
    MedioPago.tarjeta => Icons.credit_card,
    MedioPago.cartera => Icons.account_balance_wallet_outlined,
    MedioPago.transferencia => Icons.swap_horiz,
  };
}

/// Convierte el nombre guardado en la tabla Metodo_Pago al enum de la app.
MedioPago medioPagoDesdeNombre(String? valor) {
  switch ((valor ?? '').trim().toUpperCase()) {
    case 'TARJETA':
      return MedioPago.tarjeta;
    case 'CARTERA DIGITAL':
      return MedioPago.cartera;
    case 'TRANSFERENCIA':
      return MedioPago.transferencia;
    default:
      return MedioPago.efectivo;
  }
}

/// Un cobro ya confirmado.
class PagoRegistrado {
  const PagoRegistrado({
    this.id = 0,
    required this.folio,
    required this.fecha,
    required this.medio,
    required this.total,
    this.concepto = 'VENTA',
    this.recibido,
    this.referencia,
    this.esCredito = false,
  });

  final int id;
  final int folio;
  final DateTime fecha;
  final MedioPago medio;

  /// Lo que se cobró (lo que realmente entra a caja).
  final double total;

  /// `VENTA`, `DEVOLUCION`, `CANCELACION` o `PAGO`.
  final String concepto;

  /// Indica si el movimiento saca dinero de la caja.
  bool get esReembolso => concepto == 'DEVOLUCION' || concepto == 'CANCELACION';

  /// Solo efectivo: lo que entregó el cliente.
  final double? recibido;
  final String? referencia;
  final bool esCredito;

  /// Calcula el cambio a devolver; 0 si no aplica o no hay monto recibido.
  double get cambio {
    final r = recibido;
    if (r == null) return 0;
    return r > total ? r - total : 0;
  }

  factory PagoRegistrado.fromJson(Map<String, dynamic> json) {
    return PagoRegistrado(
      id: (json['id'] as num?)?.toInt() ?? 0,
      folio:
          (json['folio'] as num?)?.toInt() ??
          (json['id'] as num?)?.toInt() ??
          0,
      fecha:
          (DateTime.tryParse(json['fecha']?.toString() ?? '') ?? DateTime.now())
              .toLocal(),
      medio: medioPagoDesdeNombre(
        json['medio']?.toString() ?? json['medioPago']?.toString(),
      ),
      total: (json['total'] as num?)?.toDouble() ?? 0,
      concepto: json['concepto']?.toString() ?? 'VENTA',
      recibido: (json['recibido'] as num?)?.toDouble(),
      referencia: json['referencia']?.toString(),
      esCredito: json['esCredito'] as bool? ?? false,
    );
  }
}

/// Resultado de un corte ya cerrado.
class CorteCerrado {
  const CorteCerrado({
    required this.apertura,
    required this.cierre,
    required this.fondoInicial,
    required this.totalesPorMedio,
    required this.numPagos,
    required this.efectivoEsperado,
    required this.efectivoContado,
  });

  final DateTime apertura;
  final DateTime cierre;
  final double fondoInicial;
  final Map<MedioPago, double> totalesPorMedio;
  final int numPagos;
  final double efectivoEsperado;
  final double efectivoContado;

  /// Suma los totales de todos los medios de pago del corte.
  double get totalVentas =>
      totalesPorMedio.values.fold(0.0, (suma, v) => suma + v);

  /// Positivo = sobrante, negativo = faltante.
  double get diferencia => efectivoContado - efectivoEsperado;

  factory CorteCerrado.fromJson(Map<String, dynamic> json) {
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
    final apertura =
        (DateTime.tryParse(json['apertura']?.toString() ?? '') ??
                DateTime.now())
            .toLocal();
    return CorteCerrado(
      apertura: apertura,
      cierre: (DateTime.tryParse(json['cierre']?.toString() ?? '') ?? apertura)
          .toLocal(),
      fondoInicial: (json['fondoInicial'] as num?)?.toDouble() ?? 0,
      totalesPorMedio: totales,
      numPagos: (json['numPagos'] as num?)?.toInt() ?? 0,
      efectivoEsperado: (json['efectivoEsperado'] as num?)?.toDouble() ?? 0,
      efectivoContado: (json['efectivoContado'] as num?)?.toDouble() ?? 0,
    );
  }
}

/// Estado de la caja respaldado por la API.
class CajaStore extends ChangeNotifier {
  CajaStore._();

  static final CajaStore instance = CajaStore._();

  double _fondoInicial = 0;
  DateTime _apertura = DateTime.now();
  final List<PagoRegistrado> _pagos = [];
  CorteCerrado? _ultimoCorte;
  bool _cargando = false;
  String? _error;

  bool get cargando => _cargando;
  String? get error => _error;

  /// Devuelve el fondo inicial con el que abrió la caja.
  double get fondoInicial => _fondoInicial;

  /// Devuelve la fecha y hora de apertura del turno actual.
  DateTime get apertura => _apertura;

  /// Devuelve una lista de solo lectura con los pagos del turno.
  List<PagoRegistrado> get pagos => List.unmodifiable(_pagos);

  /// Devuelve el último corte cerrado, o null si aún no hay cortes.
  CorteCerrado? get ultimoCorte => _ultimoCorte;

  /// Devuelve la cantidad de pagos registrados en el turno.
  int get numPagos => _pagos.length;

  /// Suma los pagos realizados con un medio de pago específico.
  double totalPorMedio(MedioPago medio) => _pagos
      .where((p) => p.medio == medio)
      .fold(0.0, (suma, p) => suma + p.total);

  /// Cuenta cuántos pagos se hicieron con un medio de pago.
  int conteoPorMedio(MedioPago medio) =>
      _pagos.where((p) => p.medio == medio).length;

  /// Suma el total de todos los pagos registrados en el turno.
  double get totalVentas => _pagos.fold(0.0, (suma, p) => suma + p.total);

  /// Efectivo que debería haber físicamente en el cajón.
  double get efectivoEsperado =>
      _fondoInicial + totalPorMedio(MedioPago.efectivo);

  void _aplicarCaja(Map<String, dynamic> data) {
    _fondoInicial = (data['fondoInicial'] as num?)?.toDouble() ?? 0;
    _apertura =
        (DateTime.tryParse(data['apertura']?.toString() ?? '') ??
                DateTime.now())
            .toLocal();

    final pagosJson = data['pagos'];
    _pagos.clear();
    if (pagosJson is List) {
      _pagos.addAll(
        pagosJson.whereType<Map>().map(
          (pago) => PagoRegistrado.fromJson(Map<String, dynamic>.from(pago)),
        ),
      );
    }

    final ultimoJson = data['ultimoCorte'];
    _ultimoCorte = ultimoJson is Map
        ? CorteCerrado.fromJson(Map<String, dynamic>.from(ultimoJson))
        : null;
  }

  /// Carga el estado actual de la caja desde la API.
  Future<void> cargar({bool forzar = false}) async {
    if (_cargando) return;
    if (!forzar && _pagos.isNotEmpty) return;

    _cargando = true;
    notifyListeners();
    try {
      final data = await ApiService.instance.getCaja(Sesion.usuarioId);
      _aplicarCaja(data);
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

  /// Establece el fondo inicial de la caja (nunca menor a cero).
  Future<bool> definirFondo(double valor) async {
    final nuevo = valor < 0 ? 0.0 : valor;
    try {
      final data = await ApiService.instance.actualizarFondo(
        Sesion.usuarioId,
        nuevo,
      );
      _aplicarCaja(data);
      _error = null;
      notifyListeners();
      return true;
    } on ApiException catch (error) {
      _error = error.message;
      notifyListeners();
      return false;
    }
  }

  /// Registra un pago suelto desde el menú de pagos.
  Future<PagoRegistrado?> registrarPago({
    required MedioPago medio,
    required double total,
    double? recibido,
    String? referencia,
    bool esCredito = false,
  }) async {
    try {
      final data = await ApiService.instance.registrarPagoCaja(
        usuarioId: Sesion.usuarioId,
        metodoPagoId: metodoPagoIdDesdeNombre(medio.label),
        total: total,
        recibido: recibido,
        referencia: referencia,
        esCredito: esCredito,
      );
      await cargar(forzar: true);
      _error = null;
      return PagoRegistrado.fromJson(data);
    } on ApiException catch (error) {
      _error = error.message;
      notifyListeners();
      return null;
    }
  }

  /// Cierra el turno en la base de datos y abre uno nuevo.
  Future<CorteCerrado?> cerrarCorte(double efectivoContado) async {
    try {
      final data = await ApiService.instance.cerrarCorte(
        usuarioId: Sesion.usuarioId,
        efectivoContado: efectivoContado,
      );
      final corte = CorteCerrado.fromJson(data);
      _ultimoCorte = corte;
      await cargar(forzar: true);
      _error = null;
      return corte;
    } on ApiException catch (error) {
      _error = error.message;
      notifyListeners();
      return null;
    }
  }
}
