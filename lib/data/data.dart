class ProveedorEntrega {
  const ProveedorEntrega({
    required this.id,
    required this.nombre,
    required this.fecha,
    required this.productos,
    required this.total,
  });

  final int id;
  final String nombre;
  final String fecha;
  final String productos;
  final double total;

  /// Crea una copia de la entrega reemplazando solo los campos indicados.
  ProveedorEntrega copyWith({
    String? nombre,
    String? fecha,
    String? productos,
    double? total,
  }) {
    return ProveedorEntrega(
      id: id,
      nombre: nombre ?? this.nombre,
      fecha: fecha ?? this.fecha,
      productos: productos ?? this.productos,
      total: total ?? this.total,
    );
  }
}

enum EstadoInventario { activo, bajaTemporal }

class Producto {
  const Producto({
    required this.nombre,
    required this.cantidad,
    this.marca = 'SIN MARCA',
    this.stockMinimo = 5,
    this.stockMaximo = 50,
    this.descripcion = '',
    this.estado = EstadoInventario.activo,
    // NUEVO: precio unitario del producto para calcular el total de una venta.
    this.precio = 0,
  });

  final String nombre;
  final String marca;
  final int cantidad;
  final int stockMinimo;
  final int stockMaximo;
  final String descripcion;
  final EstadoInventario estado;

  // NUEVO: precio de venta por pieza; se usa en la pantalla de nueva venta.
  final double precio;

  /// Indica si el producto está activo en el inventario.
  bool get activo => estado == EstadoInventario.activo;

  /// Indica si la existencia llegó al stock mínimo o menos.
  bool get porAgotarse => cantidad <= stockMinimo;

  /// Crea una copia del producto reemplazando solo los campos indicados.
  Producto copyWith({
    String? nombre,
    String? marca,
    int? cantidad,
    int? stockMinimo,
    int? stockMaximo,
    String? descripcion,
    EstadoInventario? estado,
    double? precio,
  }) {
    return Producto(
      nombre: nombre ?? this.nombre,
      marca: marca ?? this.marca,
      cantidad: cantidad ?? this.cantidad,
      stockMinimo: stockMinimo ?? this.stockMinimo,
      stockMaximo: stockMaximo ?? this.stockMaximo,
      descripcion: descripcion ?? this.descripcion,
      estado: estado ?? this.estado,
      precio: precio ?? this.precio,
    );
  }
}

const List<Producto> productosInventario = [
  Producto(
    nombre: 'CIGARROS MARLBORO CLAVO',
    marca: 'MARLBORO',
    cantidad: 5,
    stockMinimo: 5,
    stockMaximo: 40,
    descripcion: 'Cajetilla de cigarros sabor clavo.',
    precio: 75.00,
  ),
  Producto(
    nombre: 'AGUA PURIFICADA 1L',
    marca: 'BONAFONT',
    cantidad: 24,
    stockMinimo: 10,
    stockMaximo: 48,
    descripcion: 'Botella de agua purificada de 1 litro.',
    precio: 15.00,
  ),
  Producto(
    nombre: 'REFRESCO COCA COLA 600ML',
    marca: 'COCA COLA',
    cantidad: 18,
    stockMinimo: 8,
    stockMaximo: 36,
    descripcion: 'Refresco de cola de 600 ml.',
    precio: 20.00,
  ),
  Producto(
    nombre: 'GALLO FRIJOLES',
    marca: 'GALLO',
    cantidad: 12,
    stockMinimo: 6,
    stockMaximo: 24,
    descripcion: 'Frijoles refritos en bolsa.',
    precio: 25.00,
  ),
  Producto(
    nombre: 'GOMITAS SKWINKLES',
    marca: 'SKWINKLES',
    cantidad: 30,
    stockMinimo: 10,
    stockMaximo: 60,
    descripcion: 'Gomitas sabor sandía.',
    precio: 18.00,
  ),
  Producto(
    nombre: 'PAN BLANCO GRANDE',
    marca: 'BIMBO',
    cantidad: 8,
    stockMinimo: 5,
    stockMaximo: 30,
    descripcion: 'Pan blanco de caja grande.',
    precio: 45.00,
  ),
];

const List<String> marcasDisponibles = [
  'BIMBO',
  'BONAFONT',
  'CAMMEL',
  'COCA COLA',
  'GALLO',
  'JUMEX',
  'LALA',
  'MARLBORO',
  'PALL MALL',
  'PEPSI',
  'SABRITAS',
  'SKWINKLES',
];

const List<String> periodosReporte = [
  'ENERO',
  'FEBRERO',
  'MARZO',
  'ABRIL',
  'MAYO',
  'JUNIO',
  'JULIO',
  'AGOSTO',
  'SEPTIEMBRE',
  'OCTUBRE',
  'NOVIEMBRE',
  'DICIEMBRE',
];

/// Da formato de moneda a un número: 1234.5 se muestra como $1234.50MXN.
String formatearMoneda(double valor) => '\$${valor.toStringAsFixed(2)}MXN';
