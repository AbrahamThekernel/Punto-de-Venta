import 'package:flutter/material.dart';

import '../services/api_service.dart';
import 'data.dart';
import 'usuarios.dart';

/// Inventario respaldado por la API y la base de datos SQLite.
///
/// Mantiene una copia en memoria para que las pantallas puedan leer los
/// productos de forma síncrona, pero todas las altas y cambios se envían al
/// servidor. Al iniciar cada pantalla se llama a [cargar] para refrescar.
class InventarioStore extends ChangeNotifier {
  InventarioStore._();

  static final InventarioStore instance = InventarioStore._();

  final List<Producto> _productos = [];

  bool _cargando = false;
  String? _error;

  /// Indica si hay una carga en curso.
  bool get cargando => _cargando;

  /// Último error de comunicación con la API, o null si todo está bien.
  String? get error => _error;

  /// Devuelve una copia de solo lectura de todos los productos.
  List<Producto> get productos => List.unmodifiable(_productos);

  /// Devuelve los productos activos (disponibles en el inventario).
  List<Producto> get activos =>
      _productos.where((producto) => producto.activo).toList(growable: false);

  /// Devuelve los productos que están en baja temporal.
  List<Producto> get enBajaTemporal =>
      _productos.where((producto) => !producto.activo).toList(growable: false);

  /// Limpia un nombre: quita espacios extra y lo convierte a mayúsculas.
  static String _normalizar(String nombre) =>
      nombre.trim().replaceAll(RegExp(r'\s+'), ' ').toUpperCase();

  /// Busca un producto por nombre y devuelve su índice, o -1 si no existe.
  int _indiceDe(String nombre) {
    final buscado = _normalizar(nombre);
    return _productos.indexWhere(
      (producto) => _normalizar(producto.nombre) == buscado,
    );
  }

  /// Indica si ya hay un producto registrado con ese nombre.
  bool existe(String nombre) {
    final buscado = _normalizar(nombre);
    return _productos.any(
      (producto) => _normalizar(producto.nombre) == buscado,
    );
  }

  /// Carga (o recarga) el inventario desde la API.
  Future<void> cargar({bool forzar = false}) async {
    if (_cargando) return;
    if (!forzar && _productos.isNotEmpty) return;

    _cargando = true;
    notifyListeners();
    try {
      final data = await ApiService.instance.getProductos();
      _productos
        ..clear()
        ..addAll(data.map(Producto.fromJson));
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

  /// Registra un producto nuevo; devuelve false si los datos no son válidos
  /// o el nombre ya existe.
  Future<bool> agregarProducto({
    required String nombre,
    required String marca,
    required int stockMinimo,
    required int stockMaximo,
    int cantidadInicial = 0,
    String descripcion = '',
    double precio = 0,
  }) async {
    final nombreNormalizado = _normalizar(nombre);
    if (nombreNormalizado.isEmpty || existe(nombreNormalizado)) return false;
    if (stockMinimo < 0 || stockMaximo < stockMinimo || cantidadInicial < 0) {
      return false;
    }
    if (precio < 0) return false;

    try {
      final data = await ApiService.instance.crearProducto(
        nombre: nombreNormalizado,
        marca: _normalizar(marca),
        stockMinimo: stockMinimo,
        stockMaximo: stockMaximo,
        cantidadInicial: cantidadInicial,
        precio: precio,
        descripcion: descripcion.trim(),
      );
      _productos.add(Producto.fromJson(data));
      _error = null;
      notifyListeners();
      return true;
    } on ApiException catch (error) {
      _error = error.message;
      notifyListeners();
      return false;
    }
  }

  /// Descuenta cierta cantidad de piezas de un producto (baja parcial).
  Future<bool> darDeBajaParcial(String nombre, int cantidadBaja) async {
    final indice = _indiceDe(nombre);
    if (indice == -1) return false;

    final producto = _productos[indice];
    if (!producto.activo ||
        cantidadBaja <= 0 ||
        cantidadBaja > producto.cantidad) {
      return false;
    }

    try {
      final data = await ApiService.instance.darDeBaja(
        productoId: producto.id,
        cantidad: cantidadBaja,
        tipo: 'PARCIAL',
        usuarioId: Sesion.usuarioId,
      );
      _productos[indice] = Producto.fromJson(data);
      _error = null;
      notifyListeners();
      return true;
    } on ApiException catch (error) {
      _error = error.message;
      notifyListeners();
      return false;
    }
  }

  /// Deja el producto con 0 piezas sin eliminarlo del inventario.
  Future<bool> darDeBajaTotal(String nombre) async {
    final indice = _indiceDe(nombre);
    if (indice == -1) return false;

    final producto = _productos[indice];
    if (!producto.activo || producto.cantidad == 0) return false;

    try {
      final data = await ApiService.instance.darDeBaja(
        productoId: producto.id,
        cantidad: producto.cantidad,
        tipo: 'TOTAL',
        usuarioId: Sesion.usuarioId,
      );
      _productos[indice] = Producto.fromJson(data);
      _error = null;
      notifyListeners();
      return true;
    } on ApiException catch (error) {
      _error = error.message;
      notifyListeners();
      return false;
    }
  }

  /// Actualiza el stock mínimo de un producto si el valor es válido.
  Future<bool> actualizarStockMinimo(String nombre, int nuevoMinimo) async {
    final indice = _indiceDe(nombre);
    if (indice == -1) return false;

    final producto = _productos[indice];
    if (nuevoMinimo < 0 || nuevoMinimo > producto.stockMaximo) return false;

    try {
      final data = await ApiService.instance.actualizarStockMinimo(
        producto.id,
        nuevoMinimo,
      );
      _productos[indice] = Producto.fromJson(data);
      _error = null;
      notifyListeners();
      return true;
    } on ApiException catch (error) {
      _error = error.message;
      notifyListeners();
      return false;
    }
  }

  /// Marca un producto como baja temporal para ocultarlo del inventario activo.
  Future<bool> darDeBajaTemporal(String nombre) async {
    final indice = _indiceDe(nombre);
    if (indice == -1 || !_productos[indice].activo) return false;

    try {
      final data = await ApiService.instance.darDeBajaTemporal(
        _productos[indice].id,
        Sesion.usuarioId,
      );
      _productos[indice] = Producto.fromJson(data);
      _error = null;
      notifyListeners();
      return true;
    } on ApiException catch (error) {
      _error = error.message;
      notifyListeners();
      return false;
    }
  }

  /// Vuelve a activar un producto que estaba en baja temporal.
  Future<bool> reactivar(String nombre) async {
    final indice = _indiceDe(nombre);
    if (indice == -1 || _productos[indice].activo) return false;

    try {
      final data = await ApiService.instance.reactivarProducto(
        _productos[indice].id,
      );
      _productos[indice] = Producto.fromJson(data);
      _error = null;
      notifyListeners();
      return true;
    } on ApiException catch (error) {
      _error = error.message;
      notifyListeners();
      return false;
    }
  }

  /// Elimina definitivamente un producto de la lista del inventario.
  Future<bool> darDeBajaPermanente(String nombre) async {
    final indice = _indiceDe(nombre);
    if (indice == -1) return false;

    try {
      await ApiService.instance.eliminarProducto(_productos[indice].id);
      _productos.removeAt(indice);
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
