import 'package:flutter/material.dart';

import '../data/caja_store.dart';
import '../data/data.dart';
import '../data/inventario_store.dart';
import '../data/ventas_store.dart';
import '../services/ticket_printer.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'pagos_screen.dart';

// NUEVO: pantalla que permite buscar productos del inventario, elegir
// cantidades, calcular el total y enviarlo al menú de pagos.
class VentaFormScreen extends StatefulWidget {
  const VentaFormScreen({super.key});

  /// Crea el estado de la pantalla de nueva venta.
  @override
  State<VentaFormScreen> createState() => _VentaFormScreenState();
}

class _VentaFormScreenState extends State<VentaFormScreen> {
  // NUEVO: controlador de la barra de búsqueda de productos.
  final _busqueda = TextEditingController();

  // NUEVO: guarda la cantidad elegida de cada producto usando su nombre como llave.
  final Map<String, int> _cantidades = {};

  // Evita que se registre dos veces la misma venta si se pulsa PAGAR seguido.
  bool _procesando = false;

  /// Acceso rápido a la instancia compartida del inventario.
  InventarioStore get _store => InventarioStore.instance;

  /// Se suscribe a los cambios del inventario para mantener la búsqueda al día.
  @override
  void initState() {
    super.initState();
    _store.addListener(_actualizarInventario);
  }

  /// Cancela la suscripción y libera el controlador de búsqueda.
  @override
  void dispose() {
    _store.removeListener(_actualizarInventario);
    _busqueda.dispose();
    super.dispose();
  }

  // NUEVO: refresca la pantalla y descarta productos que ya no estén activos.
  void _actualizarInventario() {
    if (!mounted) return;
    setState(() {
      final disponibles = _store.activos.map((p) => p.nombre).toSet();
      _cantidades.removeWhere((nombre, _) => !disponibles.contains(nombre));
    });
  }

  // NUEVO: filtra los productos activos del inventario según la búsqueda.
  List<Producto> get _productosFiltrados {
    final consulta = _busqueda.text.trim().toUpperCase();
    return _store.activos
        .where((producto) {
          if (producto.cantidad <= 0) return false;
          if (consulta.isEmpty) return true;
          return producto.nombre.contains(consulta) ||
              producto.marca.contains(consulta);
        })
        .toList(growable: false);
  }

  // NUEVO: devuelve cuántas piezas de un producto se han seleccionado.
  int _cantidadDe(Producto producto) => _cantidades[producto.nombre] ?? 0;

  // NUEVO: calcula el total a pagar con el precio y la cantidad de cada producto.
  double get _total {
    var total = 0.0;
    for (final producto in _store.activos) {
      total += producto.precio * _cantidadDe(producto);
    }
    return total;
  }

  // NUEVO: convierte el carrito en líneas de venta con nombre, cantidad y
  // precio unitario para guardar el detalle completo en el historial.
  List<VentaLinea> get _lineasDeVenta {
    final lineas = <VentaLinea>[];
    for (final producto in _store.activos) {
      final cantidad = _cantidadDe(producto);
      if (cantidad <= 0) continue;
      lineas.add(
        VentaLinea(
          productoId: producto.id,
          producto: producto.nombre,
          cantidad: cantidad,
          precioUnitario: producto.precio,
        ),
      );
    }
    return lineas;
  }

  /// Muestra un mensaje temporal al usuario.
  void _mostrarMensaje(String mensaje) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
  }

  // NUEVO: agrega una pieza al carrito sin superar las existencias.
  void _agregar(Producto producto) {
    final actual = _cantidadDe(producto);
    if (actual >= producto.cantidad) {
      _mostrarMensaje('No hay más existencias de ${producto.nombre}.');
      return;
    }
    setState(() => _cantidades[producto.nombre] = actual + 1);
  }

  // NUEVO: quita una pieza del carrito.
  void _quitar(Producto producto) {
    final actual = _cantidadDe(producto);
    if (actual <= 0) return;

    setState(() {
      if (actual == 1) {
        _cantidades.remove(producto.nombre);
      } else {
        _cantidades[producto.nombre] = actual - 1;
      }
    });
  }

  // NUEVO: abre el menú de pagos con el total de la venta. Si el pago se
  // completa, la API registra la venta y descuenta el inventario.
  Future<void> _pagar() async {
    if (_cantidades.isEmpty || _procesando) return;
    final total = _total;
    // CAMBIO: se toma una foto del carrito antes de abrir pagos para guardar
    // exactamente los productos y precios que se cobraron.
    final lineas = _lineasDeVenta;

    final pago = await Navigator.of(context).push<PagoRegistrado>(
      MaterialPageRoute(
        builder: (_) => PagosScreen(
          total: total,
          registrarEnCaja: false,
          lineas: lineas
              .map(
                (linea) => TicketLine(
                  producto: linea.producto,
                  cantidad: linea.cantidad,
                  precioUnitario: linea.precioUnitario,
                ),
              )
              .toList(growable: false),
        ),
      ),
    );

    if (pago == null || !mounted) return;

    setState(() => _procesando = true);
    // La API guarda Venta + Detalle_Venta, descuenta existencias y actualiza
    // el corte de caja abierto en una sola transacción.
    final venta = await VentasStore.instance.registrarVenta(
      medioPago: pago.medio,
      fecha: pago.fecha,
      lineas: lineas,
    );
    if (!mounted) return;
    setState(() => _procesando = false);

    if (venta == null) {
      _mostrarMensaje(
        VentasStore.instance.error ?? 'No se pudo registrar la venta.',
      );
      return;
    }

    setState(() => _cantidades.clear());
    _mostrarMensaje('Venta completada. El inventario se actualizó.');
  }

  /// Construye la pantalla de nueva venta con búsqueda, productos y total.
  @override
  Widget build(BuildContext context) {
    final productos = _productosFiltrados;
    final haySeleccion = _cantidades.isNotEmpty;
    // NUEVO: colores del modo oscuro para los textos de la lista.
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'NUEVA VENTA'),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              // NUEVO: barra de búsqueda conectada directamente al inventario.
              child: TextField(
                controller: _busqueda,
                textInputAction: TextInputAction.search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Buscar producto en inventario...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _busqueda.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Limpiar búsqueda',
                          onPressed: () {
                            _busqueda.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.close),
                        ),
                ),
              ),
            ),
            Expanded(
              child: productos.isEmpty
                  ? Center(
                      child: Text(
                        'No hay productos que coincidan con la búsqueda.',
                        style: TextStyle(
                          color: isDark
                              ? AppColors.paleBlue
                              : AppColors.textMuted,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                      itemCount: productos.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final producto = productos[index];
                        final cantidad = _cantidadDe(producto);
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            producto.nombre,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: isDark ? Colors.white : AppColors.navy,
                            ),
                          ),
                          subtitle: Text(
                            '${producto.marca} · '
                            '${formatearMoneda(producto.precio)} · '
                            '${producto.cantidad} pz disponibles',
                            style: TextStyle(
                              color: isDark
                                  ? AppColors.paleBlue
                                  : AppColors.textMuted,
                              fontSize: 12,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Quitar una pieza',
                                onPressed: cantidad == 0
                                    ? null
                                    : () => _quitar(producto),
                                icon: Icon(
                                  Icons.remove_circle_outline,
                                  color: isDark
                                      ? AppColors.paleBlue
                                      : AppColors.blue,
                                ),
                              ),
                              SizedBox(
                                width: 28,
                                child: Text(
                                  '$cantidad',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: isDark
                                        ? Colors.white
                                        : AppColors.navy,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Agregar una pieza',
                                onPressed: cantidad >= producto.cantidad
                                    ? null
                                    : () => _agregar(producto),
                                icon: Icon(
                                  Icons.add_circle_outline,
                                  color: isDark
                                      ? AppColors.paleBlue
                                      : AppColors.blue,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
            _buildTotal(haySeleccion),
          ],
        ),
      ),
    );
  }

  // NUEVO: barra inferior con el total a pagar y el botón de pago.
  Widget _buildTotal(bool haySeleccion) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Divider(height: 1),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TOTAL A PAGAR',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                        color: isDark
                            ? AppColors.paleBlue
                            : AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatearMoneda(_total),
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: isDark ? Colors.white : AppColors.navy,
                      ),
                    ),
                    // MEJORA U4: aclara por qué PAGAR está deshabilitado
                    // cuando todavía no se agregó ningún producto.
                    if (!haySeleccion)
                      Text(
                        'Agregue al menos un producto para continuar.',
                        style: TextStyle(
                          color: isDark
                              ? AppColors.paleBlue
                              : AppColors.textMuted,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),
              // NUEVO: botón de pago en azul leve #48CAE4 con brillo.
              ElevatedButton(
                onPressed: haySeleccion && !_procesando ? _pagar : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF48CAE4),
                  // CAMBIO: en modo oscuro el texto del botón azul es negro.
                  foregroundColor: isDark ? Colors.black : AppColors.navy,
                  disabledBackgroundColor: AppColors.border,
                  elevation: 8,
                  shadowColor: const Color(0xFF48CAE4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 34,
                    vertical: 16,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _procesando
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      )
                    : const Text('PAGAR'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
