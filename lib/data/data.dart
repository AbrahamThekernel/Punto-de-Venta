class Venta {
  const Venta({
    required this.numero,
    required this.fecha,
    required this.total,
  });

  final int numero;
  final String fecha;
  final double total;
}

class ProveedorEntrega {
  const ProveedorEntrega({
    required this.nombre,
    required this.fecha,
    required this.total,
  });

  final String nombre;
  final String fecha;
  final double total;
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
  });

  final String nombre;
  final String marca;
  final int cantidad;
  final int stockMinimo;
  final int stockMaximo;
  final String descripcion;
  final EstadoInventario estado;

  bool get activo => estado == EstadoInventario.activo;

  bool get porAgotarse => cantidad <= stockMinimo;

  Producto copyWith({
    String? nombre,
    String? marca,
    int? cantidad,
    int? stockMinimo,
    int? stockMaximo,
    String? descripcion,
    EstadoInventario? estado,
  }) {
    return Producto(
      nombre: nombre ?? this.nombre,
      marca: marca ?? this.marca,
      cantidad: cantidad ?? this.cantidad,
      stockMinimo: stockMinimo ?? this.stockMinimo,
      stockMaximo: stockMaximo ?? this.stockMaximo,
      descripcion: descripcion ?? this.descripcion,
      estado: estado ?? this.estado,
    );
  }
}

const List<Venta> ventasDelDia = [
  Venta(numero: 6, fecha: '20/09/2026, 13:00 HRS', total: 1500.00),
  Venta(numero: 5, fecha: '20/09/2026, 12:00 HRS', total: 700.00),
  Venta(numero: 4, fecha: '20/09/2026, 11:40 HRS', total: 150.00),
  Venta(numero: 3, fecha: '20/09/2026, 11:35 HRS', total: 300.00),
  Venta(numero: 2, fecha: '20/09/2026, 11:00 HRS', total: 117.00),
  Venta(numero: 1, fecha: '20/09/2026, 10:50 HRS', total: 500.00),
];

const List<ProveedorEntrega> entregasDelDia = [
  ProveedorEntrega(
    nombre: 'BIMBO',
    fecha: '20/09/2026 - 10:00 HRS',
    total: 1500.00,
  ),
];

const List<Producto> productosInventario = [
  Producto(
    nombre: 'CIGARROS MARLBORO CLAVO',
    marca: 'MARLBORO',
    cantidad: 5,
    stockMinimo: 5,
    stockMaximo: 40,
    descripcion: 'Cajetilla de cigarros sabor clavo.',
  ),
  Producto(
    nombre: 'AGUA PURIFICADA 1L',
    marca: 'BONAFONT',
    cantidad: 24,
    stockMinimo: 10,
    stockMaximo: 48,
    descripcion: 'Botella de agua purificada de 1 litro.',
  ),
  Producto(
    nombre: 'REFRESCO COCA COLA 600ML',
    marca: 'COCA COLA',
    cantidad: 18,
    stockMinimo: 8,
    stockMaximo: 36,
    descripcion: 'Refresco de cola de 600 ml.',
  ),
  Producto(
    nombre: 'GALLO FRIJOLES',
    marca: 'GALLO',
    cantidad: 12,
    stockMinimo: 6,
    stockMaximo: 24,
    descripcion: 'Frijoles refritos en bolsa.',
  ),
  Producto(
    nombre: 'GOMITAS SKWINKLES',
    marca: 'SKWINKLES',
    cantidad: 30,
    stockMinimo: 10,
    stockMaximo: 60,
    descripcion: 'Gomitas sabor sandía.',
  ),
  Producto(
    nombre: 'PAN BLANCO GRANDE',
    marca: 'BIMBO',
    cantidad: 8,
    stockMinimo: 5,
    stockMaximo: 30,
    descripcion: 'Pan blanco de caja grande.',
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

const List<String> proveedoresDisponibles = [
  'BIMBO',
  'CAMMEL',
  'MARLBORO',
  'PALL MALL',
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

String formatearMoneda(double valor) => '\$${valor.toStringAsFixed(2)}MXN';
