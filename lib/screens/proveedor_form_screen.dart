import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/data.dart';
import '../data/proveedores_store.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class ProveedorFormScreen extends StatefulWidget {
  const ProveedorFormScreen({super.key, this.entrega});

  // NUEVO: si se recibe una compra, el formulario trabaja en modo edición.
  final ProveedorEntrega? entrega;

  /// Crea el estado del formulario de proveedores.
  @override
  State<ProveedorFormScreen> createState() => _ProveedorFormScreenState();
}

class _ProveedorFormScreenState extends State<ProveedorFormScreen> {
  late final TextEditingController _monto;
  String? _proveedorSeleccionado;

  // NUEVO: cantidades por producto elegido para la compra.
  final Map<String, int> _cantidades = <String, int>{};
  bool _guardando = false;

  /// Acceso rápido a la instancia compartida de proveedores.
  ProveedoresStore get _store => ProveedoresStore.instance;

  /// Productos que se pueden elegir: los de la marca del proveedor o, si el
  /// proveedor no tiene marca en inventario, todos los productos.
  List<Producto> get _productosDisponibles {
    final proveedor = _proveedorSeleccionado;
    if (proveedor == null) return const <Producto>[];
    final deMarca = _store.productosDe(proveedor);
    return deMarca.isEmpty ? _store.todosLosProductos : deMarca;
  }

  /// Indica si el proveedor elegido no tiene productos propios en inventario
  /// y por eso se muestran todos los productos disponibles.
  bool get _muestraTodoElInventario {
    final proveedor = _proveedorSeleccionado;
    return proveedor != null && _store.productosDe(proveedor).isEmpty;
  }

  /// Precarga los datos de la compra cuando se edita y se suscribe a la lista
  /// de proveedores para refrescar la pantalla.
  @override
  void initState() {
    super.initState();
    final entrega = widget.entrega;
    _monto = TextEditingController(
      text: entrega == null ? '' : entrega.total.toStringAsFixed(2),
    );
    _proveedorSeleccionado = entrega?.nombre;
    if (_proveedorSeleccionado != null &&
        !_store.proveedores.contains(_proveedorSeleccionado)) {
      _proveedorSeleccionado = null;
    }
    // NUEVO: al editar, marca los productos que siguen existiendo en el
    // inventario del proveedor seleccionado y recupera sus cantidades.
    if (entrega != null) {
      final disponibles = _productosDisponibles
          .map((producto) => producto.nombre)
          .toSet();
      if (entrega.lineas.isNotEmpty) {
        for (final linea in entrega.lineas) {
          if (disponibles.contains(linea.producto)) {
            _cantidades[linea.producto] = linea.cantidad;
          }
        }
      } else {
        for (final linea in entrega.productos.split('\n')) {
          final nombre = linea.trim();
          if (disponibles.contains(nombre)) {
            _cantidades[nombre] = 1;
          }
        }
      }
    }
    _monto.addListener(_refrescarBoton);
    _store.addListener(_actualizarProveedores);
    _store.cargar();
  }

  /// Cancela la suscripción y libera los controladores.
  @override
  void dispose() {
    _store.removeListener(_actualizarProveedores);
    _monto.dispose();
    super.dispose();
  }

  /// Vuelve a evaluar si el botón ACEPTAR ya puede habilitarse.
  void _refrescarBoton() {
    if (mounted) setState(() {});
  }

  /// Refresca la pantalla, limpia la selección si el proveedor ya no existe y
  /// descarta productos que hayan salido del inventario.
  void _actualizarProveedores() {
    if (!mounted) return;
    setState(() {
      final seleccionado = _proveedorSeleccionado;
      if (seleccionado != null && !_store.proveedores.contains(seleccionado)) {
        _proveedorSeleccionado = null;
        _cantidades.clear();
        return;
      }
      final disponibles = _productosDisponibles
          .map((producto) => producto.nombre)
          .toSet();
      _cantidades.removeWhere((nombre, _) => !disponibles.contains(nombre));
    });
  }

  /// ACEPTAR solo se habilita con proveedor, al menos un producto y monto
  /// válido.
  bool get _puedeAceptar {
    final monto = double.tryParse(_monto.text.trim().replaceAll(',', '.'));
    return _proveedorSeleccionado != null &&
        _cantidades.isNotEmpty &&
        monto != null &&
        monto > 0;
  }

  /// Productos elegidos en el orden en que aparecen en el inventario.
  String get _productosParaGuardar => _productosDisponibles
      .where((producto) => _cantidades.containsKey(producto.nombre))
      .map((producto) => producto.nombre)
      .join('\n');

  /// Convierte la selección en líneas de surtido. El monto total se reparte
  /// proporcionalmente entre las piezas compradas.
  List<SurtidoLinea> _lineasParaGuardar(double monto) {
    final seleccionados = _productosDisponibles
        .where((producto) => _cantidades.containsKey(producto.nombre))
        .toList(growable: false);
    final totalPiezas = seleccionados.fold<int>(
      0,
      (suma, producto) => suma + (_cantidades[producto.nombre] ?? 1),
    );
    final costo = totalPiezas > 0 ? monto / totalPiezas : 0.0;
    return seleccionados
        .map(
          (producto) => SurtidoLinea(
            productoId: producto.id,
            producto: producto.nombre,
            cantidad: _cantidades[producto.nombre] ?? 1,
            costoUnitario: costo,
          ),
        )
        .toList(growable: false);
  }

  /// Guarda la compra nueva o actualiza la compra que se está editando.
  Future<void> _aceptar() async {
    if (!_puedeAceptar || _guardando) return;
    final monto = double.parse(_monto.text.trim().replaceAll(',', '.'));
    final entrega = widget.entrega;
    final lineas = _lineasParaGuardar(monto);

    setState(() => _guardando = true);
    bool ok;
    if (entrega == null) {
      ok =
          await _store.registrarEntrega(
            nombre: _proveedorSeleccionado!,
            productos: _productosParaGuardar,
            total: monto,
            lineas: lineas,
          ) !=
          null;
    } else {
      ok = await _store.actualizarEntrega(
        id: entrega.id,
        nombre: _proveedorSeleccionado!,
        productos: _productosParaGuardar,
        total: monto,
        lineas: lineas,
      );
    }
    if (!mounted) return;
    setState(() => _guardando = false);

    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _store.error ?? 'No se pudo guardar la compra del proveedor.',
          ),
        ),
      );
      return;
    }
    Navigator.of(context).pop();
  }

  /// Cambia el proveedor y descarta los productos que no sean suyos.
  void _seleccionarProveedor(String? proveedor) {
    setState(() {
      _proveedorSeleccionado = proveedor;
      final disponibles = _productosDisponibles
          .map((producto) => producto.nombre)
          .toSet();
      _cantidades.removeWhere((nombre, _) => !disponibles.contains(nombre));
    });
  }

  /// Marca o desmarca un producto del inventario.
  void _alternarProducto(String nombre, bool seleccionado) {
    setState(() {
      if (seleccionado) {
        _cantidades[nombre] = _cantidades[nombre] ?? 1;
      } else {
        _cantidades.remove(nombre);
      }
    });
  }

  /// Aumenta o disminuye la cantidad comprada de un producto.
  void _cambiarCantidad(String nombre, int delta) {
    setState(() {
      final actual = _cantidades[nombre] ?? 1;
      final nueva = actual + delta;
      _cantidades[nombre] = nueva < 1 ? 1 : nueva;
    });
  }

  /// Abre el diálogo para agregar un proveedor y lo selecciona al crearlo.
  Future<void> _agregarProveedor() async {
    final nombre = await showDialog<String>(
      context: context,
      builder: (_) => const _AgregarProveedorDialog(),
    );
    if (nombre == null || !mounted) return;

    if (await _store.agregar(nombre)) {
      if (!mounted) return;
      _seleccionarProveedor(nombre);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_store.error ?? 'No se pudo agregar el proveedor.'),
        ),
      );
    }
  }

  /// Pide confirmación y elimina un proveedor de la lista.
  Future<void> _eliminarProveedor(String proveedor) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          'ELIMINAR PROVEEDOR',
          style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.1),
        ),
        content: Text(
          '¿Deseas eliminar a "$proveedor" de la lista de proveedores?',
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.black),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('CANCELAR'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('ELIMINAR'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;

    if (!await _store.eliminar(proveedor) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_store.error ?? 'No se pudo eliminar el proveedor.'),
        ),
      );
    }
  }

  /// Construye la selección de productos del inventario según el proveedor.
  Widget _construirProductos() {
    final proveedor = _proveedorSeleccionado;
    if (proveedor == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 10),
        child: Text(
          'Selecciona un proveedor para elegir los productos que se '
          'compraron.',
          style: TextStyle(color: AppColors.textMuted),
        ),
      );
    }

    final productos = _productosDisponibles;
    if (productos.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 10),
        child: Text(
          'No hay productos registrados en el inventario.',
          style: TextStyle(color: AppColors.textMuted),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_muestraTodoElInventario)
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Text(
              'Este proveedor no tiene una marca en inventario; se muestran '
              'todos los productos.',
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        for (final producto in productos)
          Material(
            type: MaterialType.transparency,
            child: CheckboxListTile(
              value: _cantidades.containsKey(producto.nombre),
              onChanged: (valor) =>
                  _alternarProducto(producto.nombre, valor ?? false),
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              activeColor: AppColors.blue,
              checkColor: Colors.white,
              side: const BorderSide(color: Colors.black38),
              title: Text(
                producto.nombre,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Colors.black,
                ),
              ),
              subtitle: Text(
                'Existencia: ${producto.cantidad} • '
                '${formatearMoneda(producto.precio)}',
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12,
                ),
              ),
              // NUEVO: cantidad de piezas que se compran de este producto.
              secondary: _cantidades.containsKey(producto.nombre)
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: 'Quitar una pieza',
                          onPressed: () =>
                              _cambiarCantidad(producto.nombre, -1),
                          icon: const Icon(
                            Icons.remove_circle_outline,
                            size: 20,
                            color: AppColors.blue,
                          ),
                        ),
                        Text(
                          '${_cantidades[producto.nombre] ?? 1}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.navy,
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: 'Agregar una pieza',
                          onPressed: () =>
                              _cambiarCantidad(producto.nombre, 1),
                          icon: const Icon(
                            Icons.add_circle_outline,
                            size: 20,
                            color: AppColors.blue,
                          ),
                        ),
                      ],
                    )
                  : null,
            ),
          ),
      ],
    );
  }

  /// Construye el formulario de compra y la lista de proveedores.
  @override
  Widget build(BuildContext context) {
    final proveedores = _store.proveedores;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // NUEVO: sobre el fondo oscuro las etiquetas externas usan blanco.
    final colorEtiqueta = isDark ? Colors.white : AppColors.navy;

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        tooltip: 'Agregar proveedor',
        onPressed: _agregarProveedor,
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'PROVEEDORES'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                children: [
                  Text(
                    'DATOS DEL PROVEEDOR',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.4,
                      color: colorEtiqueta,
                    ),
                  ),
                  const SizedBox(height: 18),
                  SectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Proveedor:',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.navy,
                                ),
                              ),
                            ),
                            // NUEVO: botón visible para agregar proveedores
                            // desde la tarjeta de datos.
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.blue,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                textStyle: const TextStyle(
                                  fontFamily: 'Roboto',
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                  letterSpacing: 1,
                                ),
                              ),
                              onPressed: _agregarProveedor,
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text('AGREGAR'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        if (proveedores.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 14),
                            child: Text(
                              'No hay proveedores registrados. Agrega '
                              'productos en Inventario o usa AGREGAR para '
                              'crear uno.',
                              style: TextStyle(color: AppColors.textMuted),
                            ),
                          )
                        else
                          RadioGroup<String>(
                            groupValue: _proveedorSeleccionado,
                            onChanged: _seleccionarProveedor,
                            child: Column(
                              children: [
                                for (final proveedor in proveedores)
                                  Material(
                                    type: MaterialType.transparency,
                                    child: RadioListTile<String>(
                                      value: proveedor,
                                      dense: true,
                                      controlAffinity:
                                          ListTileControlAffinity.leading,
                                      contentPadding: EdgeInsets.zero,
                                      activeColor: AppColors.blue,
                                      title: Text(
                                        proveedor,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: Colors.black,
                                        ),
                                      ),
                                      // NUEVO: las marcas del inventario se
                                      // administran desde Inventario; solo los
                                      // proveedores manuales se pueden borrar.
                                      secondary:
                                          _store.esDeInventario(proveedor)
                                          ? const Tooltip(
                                              message:
                                                  'Se administra desde '
                                                  'Inventario',
                                              child: Icon(
                                                Icons.inventory_2_outlined,
                                                color: AppColors.textMuted,
                                                size: 20,
                                              ),
                                            )
                                          : IconButton(
                                              tooltip: 'Eliminar $proveedor',
                                              onPressed: () =>
                                                  _eliminarProveedor(proveedor),
                                              icon: const Icon(
                                                Icons.delete_outline,
                                                color: AppColors.error,
                                              ),
                                            ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Productos a comprar:',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: colorEtiqueta,
                          ),
                        ),
                      ),
                      if (_proveedorSeleccionado != null)
                        Text(
                          '${_cantidades.length} '
                          'seleccionado${_cantidades.length == 1 ? '' : 's'}',
                          style: TextStyle(
                            color: colorEtiqueta,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SectionCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: _construirProductos(),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Text(
                        'Monto de la compra:',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: colorEtiqueta,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _monto,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9.,]'),
                            ),
                          ],
                          textAlign: TextAlign.end,
                          decoration: const InputDecoration(hintText: '0.00'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  ElevatedButton(
                    // NUEVO: se deshabilita hasta capturar los tres datos.
                    onPressed: _puedeAceptar && !_guardando ? _aceptar : null,
                    child: _guardando
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: Colors.white,
                            ),
                          )
                        : const Text('ACEPTAR'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AgregarProveedorDialog extends StatefulWidget {
  const _AgregarProveedorDialog();

  /// Crea el estado del diálogo para agregar un proveedor.
  @override
  State<_AgregarProveedorDialog> createState() =>
      _AgregarProveedorDialogState();
}

class _AgregarProveedorDialogState extends State<_AgregarProveedorDialog> {
  final _nombre = TextEditingController();
  String? _error;

  /// Libera el controlador del nombre del proveedor.
  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  /// Valida el nombre y cierra el diálogo devolviéndolo normalizado.
  void _agregar() {
    final nombre = ProveedoresStore.normalizar(_nombre.text);
    if (nombre.isEmpty) {
      setState(() => _error = 'Ingresa el nombre del proveedor.');
      return;
    }
    if (ProveedoresStore.instance.existe(nombre)) {
      setState(() => _error = 'El proveedor "$nombre" ya está registrado.');
      return;
    }
    Navigator.of(context).pop(nombre);
  }

  /// Construye el diálogo para capturar el nombre de un proveedor nuevo.
  @override
  Widget build(BuildContext context) {
    // NUEVO: el campo usa fondo claro y texto negro en ambos temas para
    // combinarse con el fondo claro del diálogo.
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AlertDialog(
      title: const Text(
        'NUEVO PROVEEDOR',
        style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.1),
      ),
      content: TextField(
        controller: _nombre,
        autofocus: true,
        textCapitalization: TextCapitalization.characters,
        textInputAction: TextInputAction.done,
        style: const TextStyle(color: Colors.black),
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        onSubmitted: (_) => _agregar(),
        decoration: InputDecoration(
          labelText: 'Nombre del proveedor',
          hintText: 'Ej. BIMBO',
          errorText: _error,
          errorMaxLines: 2,
          filled: true,
          fillColor: isDark ? const Color(0xFFF5F5F5) : null,
          labelStyle: const TextStyle(color: Colors.black54),
          hintStyle: const TextStyle(color: Colors.black38),
        ),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(foregroundColor: Colors.black),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('CANCELAR'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          ),
          onPressed: _agregar,
          child: const Text('AGREGAR'),
        ),
      ],
    );
  }
}
