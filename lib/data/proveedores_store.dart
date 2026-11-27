import 'package:flutter/material.dart';

import 'data.dart';
import 'inventario_store.dart';

/// Proveedores registrados en memoria, compartidos entre las pantallas.
///
/// Es un singleton simple: los cambios se pierden al cerrar la app. Los
/// proveedores se alimentan de las marcas de los productos del inventario y de
/// los nombres que se agreguen manualmente desde el formulario.
class ProveedoresStore extends ChangeNotifier {
  ProveedoresStore._() {
    // NUEVO: cualquier cambio en inventario actualiza la lista de proveedores.
    InventarioStore.instance.addListener(notifyListeners);
  }

  static final ProveedoresStore instance = ProveedoresStore._();

  // NUEVO: proveedores agregados manualmente que aún no están en inventario.
  final List<String> _proveedoresPersonalizados = [];

  // NUEVO: compras registradas desde el formulario de proveedores.
  final List<ProveedorEntrega> _entregas = [];
  int _siguienteId = 1;

  /// Devuelve los proveedores: marcas del inventario + nombres agregados
  /// manualmente, sin duplicados y ordenados alfabéticamente.
  List<String> get proveedores {
    final nombres = <String>{};
    for (final producto in InventarioStore.instance.productos) {
      final marca = normalizar(producto.marca);
      if (marca.isNotEmpty && marca != 'SIN MARCA') {
        nombres.add(marca);
      }
    }
    nombres.addAll(_proveedoresPersonalizados);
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

  /// Devuelve todos los productos del inventario. Se usa cuando un proveedor
  /// agregado manualmente todavía no tiene una marca registrada.
  List<Producto> get todosLosProductos => InventarioStore.instance.productos;

  /// Devuelve una copia de solo lectura de las compras registradas.
  List<ProveedorEntrega> get entregas => List.unmodifiable(_entregas);

  /// Da formato a la fecha de una compra: `dd/mm/yyyy - hh:mm HRS`.
  static String formatearFecha(DateTime fecha) {
    final dia = fecha.day.toString().padLeft(2, '0');
    final mes = fecha.month.toString().padLeft(2, '0');
    final anio = fecha.year.toString();
    final hora = fecha.hour.toString().padLeft(2, '0');
    final minuto = fecha.minute.toString().padLeft(2, '0');
    return '$dia/$mes/$anio - $hora:$minuto HRS';
  }

  /// Registra una compra nueva y la coloca al inicio del historial.
  ProveedorEntrega registrarEntrega({
    required String nombre,
    required String productos,
    required double total,
    DateTime? fecha,
  }) {
    final entrega = ProveedorEntrega(
      id: _siguienteId++,
      nombre: normalizar(nombre),
      fecha: formatearFecha(fecha ?? DateTime.now()),
      productos: productos.trim(),
      total: total,
    );
    _entregas.insert(0, entrega);
    notifyListeners();
    return entrega;
  }

  /// Actualiza una compra existente sin cambiar su fecha original.
  void actualizarEntrega({
    required int id,
    required String nombre,
    required String productos,
    required double total,
  }) {
    final indice = _entregas.indexWhere((entrega) => entrega.id == id);
    if (indice == -1) return;
    _entregas[indice] = _entregas[indice].copyWith(
      nombre: normalizar(nombre),
      productos: productos.trim(),
      total: total,
    );
    notifyListeners();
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
  bool agregar(String nombre) {
    final nuevo = normalizar(nombre);
    if (nuevo.isEmpty || existe(nuevo)) return false;
    _proveedoresPersonalizados.add(nuevo);
    notifyListeners();
    return true;
  }

  /// Elimina un proveedor agregado manualmente. Las marcas que vienen del
  /// inventario se administran desde la pantalla de Inventario.
  void eliminar(String nombre) {
    final buscado = normalizar(nombre);
    final indice = _proveedoresPersonalizados.indexWhere(
      (proveedor) => normalizar(proveedor) == buscado,
    );
    if (indice == -1) return;
    _proveedoresPersonalizados.removeAt(indice);
    notifyListeners();
  }
}
