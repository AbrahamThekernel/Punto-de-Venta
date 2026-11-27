import 'package:flutter/material.dart';

import '../services/api_service.dart';
import 'data.dart';
import 'inventario_store.dart';
import 'usuarios.dart';

/// Proveedores y compras (surtidos) respaldados por la API.
class ProveedoresStore extends ChangeNotifier {
  ProveedoresStore._() {
    // Cualquier cambio en inventario actualiza la lista de proveedores.
    InventarioStore.instance.addListener(notifyListeners);
  }

  static final ProveedoresStore instance = ProveedoresStore._();

  /// Nombres de proveedores registrados en la base de datos.
  final List<String> _proveedores = [];

  /// Relación nombre normalizado -> ID_Proveedor.
  final Map<String, int> _idsPorNombre = {};

  final List<ProveedorEntrega> _entregas = [];

  bool _cargando = false;
  String? _error;

  bool get cargando => _cargando;
  String? get error => _error;

  /// Devuelve los proveedores: los registrados en la base de datos y las
  /// marcas del inventario, sin duplicados y ordenados alfabéticamente.
  List<String> get proveedores {
    final nombres = <String>{};
    for (final producto in InventarioStore.instance.productos) {
      final marca = normalizar(producto.marca);
      if (marca.isNotEmpty && marca != 'SIN MARCA') {
        nombres.add(marca);
      }
    }
    nombres.addAll(_proveedores);
    final lista = nombres.toList()..sort();
    return List.unmodifiable(lista);
  }

  /// Devuelve los productos del inventario que pertenecen a la marca del
  /// proveedor indicado.
  List<Producto> productosDe(String proveedor) {
    final buscado = normalizar(proveedor);
    return InventarioStore.instance.productos
        .where((producto) => normalizar(producto.marca) == buscado)
        .toList(growable: false);
  }

  /// Indica si el proveedor viene de una marca registrada en inventario.
  bool esDeInventario(String proveedor) {
    final buscado = normalizar(proveedor);
    return InventarioStore.instance.productos.any(
      (producto) => normalizar(producto.marca) == buscado,
    );
  }

  /// Devuelve todos los productos del inventario.
  List<Producto> get todosLosProductos => InventarioStore.instance.productos;

  /// Devuelve una copia de solo lectura de las compras registradas.
  List<ProveedorEntrega> get entregas => List.unmodifiable(_entregas);

  /// Carga proveedores y surtidos desde la API.
  Future<void> cargar({bool forzar = false}) async {
    if (_cargando) return;
    if (!forzar && (_proveedores.isNotEmpty || _entregas.isNotEmpty)) return;

    _cargando = true;
    notifyListeners();
    try {
      final resultados = await Future.wait([
        ApiService.instance.getProveedores(),
        ApiService.instance.getSurtidos(),
      ]);

      _proveedores.clear();
      _idsPorNombre.clear();
      for (final proveedor in resultados[0]) {
        final nombre = normalizar(proveedor['nombre']?.toString() ?? '');
        if (nombre.isEmpty) continue;
        _proveedores.add(nombre);
        _idsPorNombre[nombre] =
            (proveedor['id'] as num?)?.toInt() ?? 0;
      }

      _entregas
        ..clear()
        ..addAll(resultados[1].map(ProveedorEntrega.fromJson));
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

  /// Da formato a la fecha de una compra: `dd/mm/yyyy - hh:mm HRS`.
  static String formatearFecha(DateTime fecha) {
    final dia = fecha.day.toString().padLeft(2, '0');
    final mes = fecha.month.toString().padLeft(2, '0');
    final anio = fecha.year.toString();
    final hora = fecha.hour.toString().padLeft(2, '0');
    final minuto = fecha.minute.toString().padLeft(2, '0');
    return '$dia/$mes/$anio - $hora:$minuto HRS';
  }

  /// Convierte una lista de nombres de producto en líneas de surtido.
  /// Se usa como respaldo si el formulario no envía cantidades.
  List<SurtidoLinea> _lineasDesdeNombres(String productos, double total) {
    final nombres = productos
        .split('\n')
        .map((linea) => normalizar(linea))
        .where((linea) => linea.isNotEmpty)
        .toList(growable: false);
    if (nombres.isEmpty) return const <SurtidoLinea>[];
    final costo = total / nombres.length;
    return nombres.map((nombre) {
      final producto = InventarioStore.instance.productos.firstWhere(
        (item) => normalizar(item.nombre) == nombre,
        orElse: () => Producto(nombre: nombre, cantidad: 0),
      );
      return SurtidoLinea(
        productoId: producto.id,
        producto: producto.nombre,
        cantidad: 1,
        costoUnitario: costo,
      );
    }).toList(growable: false);
  }

  Future<int?> _obtenerProveedorId(String nombre) async {
    final limpio = normalizar(nombre);
    final existente = _idsPorNombre[limpio];
    if (existente != null && existente > 0) return existente;

    try {
      final data = await ApiService.instance.crearProveedor(limpio);
      final id = (data['id'] as num?)?.toInt() ?? 0;
      if (id > 0) {
        _idsPorNombre[limpio] = id;
        if (!_proveedores.contains(limpio)) _proveedores.add(limpio);
      }
      return id > 0 ? id : null;
    } on ApiException catch (error) {
      _error = error.message;
      return null;
    }
  }

  /// Registra una compra nueva y la coloca al inicio del historial.
  Future<ProveedorEntrega?> registrarEntrega({
    required String nombre,
    required String productos,
    required double total,
    List<SurtidoLinea>? lineas,
    DateTime? fecha,
  }) async {
    final proveedorId = await _obtenerProveedorId(nombre);
    if (proveedorId == null) return null;

    final lista = lineas ?? _lineasDesdeNombres(productos, total);
    if (lista.isEmpty) {
      _error = 'Selecciona al menos un producto para la compra.';
      notifyListeners();
      return null;
    }

    try {
      final data = await ApiService.instance.crearSurtido(
        proveedorId: proveedorId,
        usuarioId: Sesion.usuarioId,
        metodoPagoId: 1,
        total: total,
        lineas: lista
            .map(
              (linea) => {
                'productoId': linea.productoId,
                'cantidad': linea.cantidad,
                'costoUnitario': linea.costoUnitario,
              },
            )
            .toList(growable: false),
      );
      final entrega = ProveedorEntrega.fromJson(data);
      _entregas.insert(0, entrega);
      _error = null;
      notifyListeners();

      // La API sumó las piezas al inventario; refrescamos la copia local.
      await InventarioStore.instance.cargar(forzar: true);
      return entrega;
    } on ApiException catch (error) {
      _error = error.message;
      notifyListeners();
      return null;
    }
  }

  /// Actualiza una compra existente sin cambiar su fecha original.
  Future<bool> actualizarEntrega({
    required int id,
    required String nombre,
    required String productos,
    required double total,
    List<SurtidoLinea>? lineas,
  }) async {
    final proveedorId = await _obtenerProveedorId(nombre);
    if (proveedorId == null) return false;

    final lista = lineas ?? _lineasDesdeNombres(productos, total);
    if (lista.isEmpty) {
      _error = 'Selecciona al menos un producto para la compra.';
      notifyListeners();
      return false;
    }

    try {
      final data = await ApiService.instance.actualizarSurtido(
        surtidoId: id,
        proveedorId: proveedorId,
        total: total,
        lineas: lista
            .map(
              (linea) => {
                'productoId': linea.productoId,
                'cantidad': linea.cantidad,
                'costoUnitario': linea.costoUnitario,
              },
            )
            .toList(growable: false),
      );
      final entrega = ProveedorEntrega.fromJson(data);
      final indice = _entregas.indexWhere((item) => item.id == id);
      if (indice != -1) {
        _entregas[indice] = entrega;
      } else {
        _entregas.insert(0, entrega);
      }
      _error = null;
      notifyListeners();

      await InventarioStore.instance.cargar(forzar: true);
      return true;
    } on ApiException catch (error) {
      _error = error.message;
      notifyListeners();
      return false;
    }
  }

  /// Nombre listo para guardar/comparar: sin espacios sobrantes y en
  /// mayúsculas, para que "Bimbo" y "BIMBO" cuenten como el mismo proveedor.
  static String normalizar(String nombre) =>
      nombre.trim().replaceAll(RegExp(r'\s+'), ' ').toUpperCase();

  /// Indica si un proveedor ya está registrado (sin distinguir mayúsculas).
  bool existe(String nombre) {
    final buscado = normalizar(nombre);
    return proveedores.any((proveedor) => normalizar(proveedor) == buscado);
  }

  /// Registra un proveedor. Devuelve `false` si el nombre está vacío o ya
  /// existe.
  Future<bool> agregar(String nombre) async {
    final nuevo = normalizar(nombre);
    if (nuevo.isEmpty || existe(nuevo)) return false;

    try {
      final data = await ApiService.instance.crearProveedor(nuevo);
      final id = (data['id'] as num?)?.toInt() ?? 0;
      if (id > 0) _idsPorNombre[nuevo] = id;
      if (!_proveedores.contains(nuevo)) _proveedores.add(nuevo);
      _error = null;
      notifyListeners();
      return true;
    } on ApiException catch (error) {
      _error = error.message;
      notifyListeners();
      return false;
    }
  }

  /// Elimina un proveedor agregado manualmente. Las marcas que vienen del
  /// inventario se administran desde la pantalla de Inventario.
  Future<bool> eliminar(String nombre) async {
    final buscado = normalizar(nombre);
    final id = _idsPorNombre[buscado];
    if (id == null || id <= 0) return false;

    try {
      await ApiService.instance.eliminarProveedor(id);
      _proveedores.removeWhere((proveedor) => normalizar(proveedor) == buscado);
      _idsPorNombre.remove(buscado);
      _error = null;
      notifyListeners();
      return true;
    } on ApiException catch (error) {
      _error = error.message;
      notifyListeners();
      return false;
    }
  }
}
