import 'package:flutter/material.dart';

import 'data.dart';

/// Inventario en memoria, compartido entre las pantallas.
///
/// Es un singleton simple: los cambios se pierden al cerrar la app. Cuando
/// agregues base de datos (SQLite/Drift/Isar), solo hay que persistir
/// [_productos] aquí; las pantallas no cambian.
class InventarioStore extends ChangeNotifier {
  InventarioStore._();

  static final InventarioStore instance = InventarioStore._();

  final List<Producto> _productos = [...productosInventario];

  List<Producto> get productos => List.unmodifiable(_productos);

  List<Producto> get activos =>
      _productos.where((producto) => producto.activo).toList(growable: false);

  List<Producto> get enBajaTemporal =>
      _productos.where((producto) => !producto.activo).toList(growable: false);

  static String _normalizar(String nombre) =>
      nombre.trim().replaceAll(RegExp(r'\s+'), ' ').toUpperCase();

  int _indiceDe(String nombre) {
    final buscado = _normalizar(nombre);
    return _productos.indexWhere(
      (producto) => _normalizar(producto.nombre) == buscado,
    );
  }

  bool existe(String nombre) {
    final buscado = _normalizar(nombre);
    return _productos.any(
      (producto) => _normalizar(producto.nombre) == buscado,
    );
  }

  bool agregarProducto({
    required String nombre,
    required String marca,
    required int stockMinimo,
    required int stockMaximo,
    int cantidadInicial = 0,
    String descripcion = '',
  }) {
    final nombreNormalizado = _normalizar(nombre);
    if (nombreNormalizado.isEmpty || existe(nombreNormalizado)) return false;
    if (stockMinimo < 0 || stockMaximo < stockMinimo || cantidadInicial < 0) {
      return false;
    }

    _productos.add(
      Producto(
        nombre: nombreNormalizado,
        marca: _normalizar(marca),
        cantidad: cantidadInicial,
        stockMinimo: stockMinimo,
        stockMaximo: stockMaximo,
        descripcion: descripcion.trim(),
      ),
    );
    notifyListeners();
    return true;
  }

  bool darDeBajaParcial(String nombre, int cantidadBaja) {
    final indice = _indiceDe(nombre);
    if (indice == -1) return false;

    final producto = _productos[indice];
    if (!producto.activo ||
        cantidadBaja <= 0 ||
        cantidadBaja > producto.cantidad) {
      return false;
    }

    _productos[indice] = producto.copyWith(
      cantidad: producto.cantidad - cantidadBaja,
    );
    notifyListeners();
    return true;
  }

  bool darDeBajaTotal(String nombre) {
    final indice = _indiceDe(nombre);
    if (indice == -1) return false;

    final producto = _productos[indice];
    if (!producto.activo || producto.cantidad == 0) return false;

    _productos[indice] = producto.copyWith(cantidad: 0);
    notifyListeners();
    return true;
  }

  bool actualizarStockMinimo(String nombre, int nuevoMinimo) {
    final indice = _indiceDe(nombre);
    if (indice == -1) return false;

    final producto = _productos[indice];
    if (nuevoMinimo < 0 || nuevoMinimo > producto.stockMaximo) return false;

    _productos[indice] = producto.copyWith(stockMinimo: nuevoMinimo);
    notifyListeners();
    return true;
  }

  void darDeBajaTemporal(String nombre) {
    final indice = _indiceDe(nombre);
    if (indice == -1 || !_productos[indice].activo) return;

    _productos[indice] = _productos[indice].copyWith(
      estado: EstadoInventario.bajaTemporal,
    );
    notifyListeners();
  }

  void reactivar(String nombre) {
    final indice = _indiceDe(nombre);
    if (indice == -1 || _productos[indice].activo) return;

    _productos[indice] = _productos[indice].copyWith(
      estado: EstadoInventario.activo,
    );
    notifyListeners();
  }

  void darDeBajaPermanente(String nombre) {
    final indice = _indiceDe(nombre);
    if (indice == -1) return;

    _productos.removeAt(indice);
    notifyListeners();
  }
}
