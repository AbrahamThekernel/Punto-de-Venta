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

  /// Registra un producto nuevo; devuelve false si los datos no son válidos o el nombre ya existe.
  bool agregarProducto({
    required String nombre,
    required String marca,
    required int stockMinimo,
    required int stockMaximo,
    int cantidadInicial = 0,
    String descripcion = '',
    // NUEVO: se recibe el precio para poder calcular el total de las ventas.
    double precio = 0,
  }) {
    final nombreNormalizado = _normalizar(nombre);
    if (nombreNormalizado.isEmpty || existe(nombreNormalizado)) return false;
    if (stockMinimo < 0 || stockMaximo < stockMinimo || cantidadInicial < 0) {
      return false;
    }
    // NUEVO: el precio no puede ser negativo.
    if (precio < 0) return false;

    _productos.add(
      Producto(
        nombre: nombreNormalizado,
        marca: _normalizar(marca),
        cantidad: cantidadInicial,
        stockMinimo: stockMinimo,
        stockMaximo: stockMaximo,
        descripcion: descripcion.trim(),
        precio: precio,
      ),
    );
    notifyListeners();
    return true;
  }

  /// Descuenta cierta cantidad de piezas de un producto (baja parcial).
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

  /// Deja el producto con 0 piezas sin eliminarlo del inventario.
  bool darDeBajaTotal(String nombre) {
    final indice = _indiceDe(nombre);
    if (indice == -1) return false;

    final producto = _productos[indice];
    if (!producto.activo || producto.cantidad == 0) return false;

    _productos[indice] = producto.copyWith(cantidad: 0);
    notifyListeners();
    return true;
  }

  /// Actualiza el stock mínimo de un producto si el valor es válido.
  bool actualizarStockMinimo(String nombre, int nuevoMinimo) {
    final indice = _indiceDe(nombre);
    if (indice == -1) return false;

    final producto = _productos[indice];
    if (nuevoMinimo < 0 || nuevoMinimo > producto.stockMaximo) return false;

    _productos[indice] = producto.copyWith(stockMinimo: nuevoMinimo);
    notifyListeners();
    return true;
  }

  /// Marca un producto como baja temporal para ocultarlo del inventario activo.
  void darDeBajaTemporal(String nombre) {
    final indice = _indiceDe(nombre);
    if (indice == -1 || !_productos[indice].activo) return;

    _productos[indice] = _productos[indice].copyWith(
      estado: EstadoInventario.bajaTemporal,
    );
    notifyListeners();
  }

  /// Vuelve a activar un producto que estaba en baja temporal.
  void reactivar(String nombre) {
    final indice = _indiceDe(nombre);
    if (indice == -1 || _productos[indice].activo) return;

    _productos[indice] = _productos[indice].copyWith(
      estado: EstadoInventario.activo,
    );
    notifyListeners();
  }

  // NUEVO: descuenta del inventario todos los productos de una venta ya pagada.
  // Primero valida todas las existencias y después aplica los cambios, para no
  // dejar el inventario a medias si algún producto ya no tiene suficiente stock.
  bool registrarVenta(Map<String, int> cantidadesVendidas) {
    if (cantidadesVendidas.isEmpty) return false;

    // Validación previa de cada producto y cantidad solicitada.
    for (final entry in cantidadesVendidas.entries) {
      final indice = _indiceDe(entry.key);
      if (indice == -1) return false;

      final producto = _productos[indice];
      if (!producto.activo ||
          entry.value <= 0 ||
          entry.value > producto.cantidad) {
        return false;
      }
    }

    // Aplicación de los descuentos al inventario.
    for (final entry in cantidadesVendidas.entries) {
      final indice = _indiceDe(entry.key);
      final producto = _productos[indice];
      _productos[indice] = producto.copyWith(
        cantidad: producto.cantidad - entry.value,
      );
    }

    notifyListeners();
    return true;
  }

  /// Elimina definitivamente un producto de la lista del inventario.
  void darDeBajaPermanente(String nombre) {
    final indice = _indiceDe(nombre);
    if (indice == -1) return;

    _productos.removeAt(indice);
    notifyListeners();
  }
}
