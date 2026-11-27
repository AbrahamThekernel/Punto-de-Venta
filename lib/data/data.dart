class SurtidoLinea {
  const SurtidoLinea({
    required this.productoId,
    required this.producto,
    required this.cantidad,
    required this.costoUnitario,
  });

  final int productoId;
  final String producto;
  final int cantidad;
  final double costoUnitario;

  double get subtotal => cantidad * costoUnitario;

  factory SurtidoLinea.fromJson(Map<String, dynamic> json) {
    return SurtidoLinea(
      productoId: (json['productoId'] as num?)?.toInt() ?? 0,
      producto: json['producto']?.toString() ?? '',
      cantidad: (json['cantidad'] as num?)?.toInt() ?? 0,
      costoUnitario: (json['costoUnitario'] as num?)?.toDouble() ?? 0,
    );
  }
}

class ProveedorEntrega {
  const ProveedorEntrega({
    required this.id,
    required this.nombre,
    required this.fecha,
    required this.productos,
    required this.total,
    this.proveedorId = 0,
    this.lineas = const <SurtidoLinea>[],
  });

  final int id;
  final int proveedorId;
  final String nombre;
  final String fecha;
  final String productos;
  final double total;
  final List<SurtidoLinea> lineas;

  /// Crea una copia de la entrega reemplazando solo los campos indicados.
  ProveedorEntrega copyWith({
    String? nombre,
    String? fecha,
    String? productos,
    double? total,
    List<SurtidoLinea>? lineas,
  }) {
    return ProveedorEntrega(
      id: id,
      proveedorId: proveedorId,
      nombre: nombre ?? this.nombre,
      fecha: fecha ?? this.fecha,
      productos: productos ?? this.productos,
      total: total ?? this.total,
      lineas: lineas ?? this.lineas,
    );
  }

  factory ProveedorEntrega.fromJson(Map<String, dynamic> json) {
    final lineasJson = json['lineas'];
    return ProveedorEntrega(
      id: (json['id'] as num?)?.toInt() ?? 0,
      proveedorId: (json['proveedorId'] as num?)?.toInt() ?? 0,
      nombre: json['nombre']?.toString() ?? '',
      fecha: json['fecha']?.toString() ?? '',
      productos: json['productos']?.toString() ?? '',
      total: (json['total'] as num?)?.toDouble() ?? 0,
      lineas: lineasJson is List
          ? lineasJson
                .whereType<Map>()
                .map(
                  (linea) => SurtidoLinea.fromJson(
                    Map<String, dynamic>.from(linea),
                  ),
                )
                .toList(growable: false)
          : const <SurtidoLinea>[],
    );
  }
}

enum EstadoInventario { activo, bajaTemporal }

class Producto {
  const Producto({
    this.id = 0,
    this.proveedorId = 0,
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

  /// Identificador en la base de datos (0 si todavía no se ha guardado).
  final int id;

  /// Proveedor al que pertenece el producto en la base de datos.
  final int proveedorId;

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
    int? id,
    int? proveedorId,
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
      id: id ?? this.id,
      proveedorId: proveedorId ?? this.proveedorId,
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

  factory Producto.fromJson(Map<String, dynamic> json) {
    return Producto(
      id: (json['id'] as num?)?.toInt() ?? 0,
      proveedorId: (json['proveedorId'] as num?)?.toInt() ?? 0,
      nombre: json['nombre']?.toString() ?? '',
      marca: json['marca']?.toString() ?? 'SIN MARCA',
      cantidad: (json['cantidad'] as num?)?.toInt() ?? 0,
      stockMinimo: (json['stockMinimo'] as num?)?.toInt() ?? 0,
      stockMaximo: (json['stockMaximo'] as num?)?.toInt() ?? 50,
      descripcion: json['descripcion']?.toString() ?? '',
      estado: (json['activo'] as bool? ?? true)
          ? EstadoInventario.activo
          : EstadoInventario.bajaTemporal,
      precio: (json['precio'] as num?)?.toDouble() ?? 0,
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
