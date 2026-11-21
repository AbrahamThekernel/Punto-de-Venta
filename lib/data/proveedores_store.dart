import 'package:flutter/material.dart';

import 'data.dart';

/// Proveedores registrados en memoria, compartidos entre las pantallas.
///
/// Es un singleton simple: los cambios se pierden al cerrar la app. Cuando
/// agregues base de datos (SQLite/Drift/Isar), solo hay que persistir
/// [_proveedores] aquí; las pantallas no cambian.
class ProveedoresStore extends ChangeNotifier {
  ProveedoresStore._();

  static final ProveedoresStore instance = ProveedoresStore._();

  final List<String> _proveedores = [...proveedoresDisponibles];

  /// Devuelve una copia de solo lectura de la lista de proveedores.
  List<String> get proveedores => List.unmodifiable(_proveedores);

  /// Nombre listo para guardar/comparar: sin espacios sobrantes y en
  /// mayúsculas, para que "Bimbo" y "BIMBO" cuenten como el mismo proveedor.
  static String normalizar(String nombre) =>
      nombre.trim().replaceAll(RegExp(r'\s+'), ' ').toUpperCase();

  /// Indica si un proveedor ya está registrado (sin distinguir mayúsculas).
  bool existe(String nombre) {
    final buscado = normalizar(nombre);
    return _proveedores.any((proveedor) => normalizar(proveedor) == buscado);
  }

  /// Registra un proveedor. Devuelve `false` si el nombre está vacío o ya
  /// existe.
  bool agregar(String nombre) {
    final nuevo = normalizar(nombre);
    if (nuevo.isEmpty || existe(nuevo)) return false;
    _proveedores.add(nuevo);
    notifyListeners();
    return true;
  }

  /// Elimina un proveedor de la lista si existe.
  void eliminar(String nombre) {
    final buscado = normalizar(nombre);
    final indice = _proveedores.indexWhere(
      (proveedor) => normalizar(proveedor) == buscado,
    );
    if (indice == -1) return;
    _proveedores.removeAt(indice);
    notifyListeners();
  }
}
