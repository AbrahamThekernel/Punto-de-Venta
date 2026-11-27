import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/data.dart';
import '../data/inventario_store.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'producto_form_screen.dart';

class InventarioScreen extends StatefulWidget {
  const InventarioScreen({super.key});

  /// Crea el estado de la pantalla de inventario.
  @override
  State<InventarioScreen> createState() => _InventarioScreenState();
}

class _InventarioScreenState extends State<InventarioScreen> {
  /// Acceso rápido a la instancia compartida del inventario.
  InventarioStore get _store => InventarioStore.instance;

  /// Se suscribe a los cambios del inventario para refrescar la pantalla.
  @override
  void initState() {
    super.initState();
    _store.addListener(_actualizarInventario);
    _store.cargar();
  }

  /// Cancela la suscripción al inventario al cerrar la pantalla.
  @override
  void dispose() {
    _store.removeListener(_actualizarInventario);
    super.dispose();
  }

  /// Vuelve a dibujar la pantalla cuando cambia el inventario.
  void _actualizarInventario() {
    if (!mounted) return;
    setState(() {});
  }

  /// Muestra un mensaje temporal (SnackBar) al usuario.
  void _mostrarMensaje(String mensaje) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
  }

  /// Muestra un diálogo de confirmación y devuelve true si el usuario acepta.
  Future<bool> _confirmar({
    required String titulo,
    required String mensaje,
    required String textoConfirmar,
    Color color = AppColors.blue,
  }) async {
    final resultado = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          titulo,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
          ),
        ),
        content: Text(mensaje),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.black),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('CANCELAR'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: color,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(textoConfirmar),
          ),
        ],
      ),
    );
    return resultado == true;
  }

  /// Abre el formulario para agregar un producto y avisa si se agregó.
  Future<void> _abrirFormularioProducto() async {
    final agregado = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const ProductoFormScreen()));
    if (agregado == true && mounted) {
      _mostrarMensaje('Producto agregado al inventario.');
    }
  }

  /// Pide una cantidad y descuenta piezas de un producto.
  Future<void> _darDeBajaParcial(Producto producto) async {
    final cantidad = await showDialog<int>(
      context: context,
      builder: (_) => _BajaParcialDialog(producto: producto),
    );
    if (cantidad == null || !mounted) return;

    if (!await _store.darDeBajaParcial(producto.nombre, cantidad)) {
      if (!mounted) return;
      _mostrarMensaje('No se pudo aplicar la baja parcial.');
      return;
    }
    if (!mounted) return;

    final restantes = producto.cantidad - cantidad;
    _mostrarMensaje(
      'Se dieron de baja $cantidad pz de ${producto.nombre}. '
      'Quedan $restantes pz disponibles.',
    );
  }

  /// Confirma y deja un producto con cero piezas.
  Future<void> _darDeBajaTotal(Producto producto) async {
    final confirmado = await _confirmar(
      titulo: 'BAJA TOTAL',
      mensaje:
          '¿Deseas dar de baja las ${producto.cantidad} pz disponibles de '
          '"${producto.nombre}"?\n\nEl producto quedará con 0 pz, pero '
          'seguirá registrado en el inventario.',
      textoConfirmar: 'DAR DE BAJA',
      color: AppColors.error,
    );
    if (!confirmado || !mounted) return;

    if (!await _store.darDeBajaTotal(producto.nombre)) {
      if (!mounted) return;
      _mostrarMensaje('No se pudo aplicar la baja total.');
      return;
    }
    if (!mounted) return;

    _mostrarMensaje(
      'Se dieron de baja todas las piezas de ${producto.nombre}.',
    );
  }

  /// Pide un nuevo stock mínimo y lo actualiza en el inventario.
  Future<void> _editarStockMinimo(Producto producto) async {
    final nuevoMinimo = await showDialog<int>(
      context: context,
      builder: (_) => _EditarStockMinimoDialog(producto: producto),
    );
    if (nuevoMinimo == null || !mounted) return;

    if (!await _store.actualizarStockMinimo(producto.nombre, nuevoMinimo)) {
      if (!mounted) return;
      _mostrarMensaje('No se pudo actualizar el stock mínimo.');
      return;
    }
    if (!mounted) return;

    _mostrarMensaje(
      'Stock mínimo de ${producto.nombre} actualizado a $nuevoMinimo pz.',
    );
  }

  /// Confirma y marca un producto como baja temporal.
  Future<void> _darDeBajaTemporal(Producto producto) async {
    final confirmado = await _confirmar(
      titulo: 'DAR DE BAJA TEMPORAL',
      mensaje:
          '¿Deseas dar de baja temporalmente "${producto.nombre}"?\n\n'
          'El producto dejará de estar disponible en el inventario, pero '
          'podrás reactivarlo desde la sección de bajas temporales.',
      textoConfirmar: 'DAR DE BAJA',
    );
    if (!confirmado || !mounted) return;

    if (!await _store.darDeBajaTemporal(producto.nombre)) {
      if (!mounted) return;
      _mostrarMensaje('No se pudo dar de baja temporalmente el producto.');
      return;
    }
    if (!mounted) return;
    _mostrarMensaje('${producto.nombre} dado de baja temporalmente.');
  }

  /// Confirma y elimina un producto definitivamente del inventario.
  Future<void> _darDeBajaPermanente(Producto producto) async {
    final confirmado = await _confirmar(
      titulo: 'DAR DE BAJA PERMANENTE',
      mensaje:
          '¿Deseas dar de baja permanentemente "${producto.nombre}"?\n\n'
          'El producto se eliminará del inventario y esta acción no se '
          'puede deshacer.',
      textoConfirmar: 'ELIMINAR',
      color: AppColors.error,
    );
    if (!confirmado || !mounted) return;

    if (!await _store.darDeBajaPermanente(producto.nombre)) {
      if (!mounted) return;
      _mostrarMensaje('No se pudo eliminar el producto.');
      return;
    }
    if (!mounted) return;
    _mostrarMensaje(
      '${producto.nombre} eliminado permanentemente del inventario.',
    );
  }

  /// Reactiva un producto que estaba dado de baja temporalmente.
  Future<void> _reactivar(Producto producto) async {
    if (!await _store.reactivar(producto.nombre)) {
      if (!mounted) return;
      _mostrarMensaje('No se pudo reactivar el producto.');
      return;
    }
    if (!mounted) return;
    _mostrarMensaje('${producto.nombre} reactivado en el inventario.');
  }

  /// Construye la lista del inventario separada en productos por agotarse, en existencia y bajas temporales.
  @override
  Widget build(BuildContext context) {
    // NUEVO: colores de los textos que están directamente sobre el fondo.
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activos = _store.activos;
    final porAgotarse = activos
        .where((producto) => producto.porAgotarse)
        .toList(growable: false);
    final resto = activos
        .where((producto) => !producto.porAgotarse)
        .toList(growable: false);
    final bajasTemporales = _store.enBajaTemporal;

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        tooltip: 'Agregar producto',
        onPressed: _abrirFormularioProducto,
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'MENÚ DE INVENTARIO'),
            Expanded(
              child: _store.cargando && _store.productos.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : _store.error != null && _store.productos.isEmpty
                  ? _ErrorCarga(
                      mensaje: _store.error!,
                      onReintentar: () => _store.cargar(forzar: true),
                    )
                  : ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                children: [
                  SectionCard(
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Cantidad de productos que están por agotarse:',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.navy,
                            ),
                          ),
                        ),
                        _Badge(count: porAgotarse.length),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (activos.isEmpty)
                    const SectionCard(
                      child: Text(
                        'No hay productos activos en el inventario.',
                        style: TextStyle(color: AppColors.textMuted),
                      ),
                    )
                  else ...[
                    for (final producto in porAgotarse) ...[
                      _ProductoCard(
                        key: ValueKey(producto.nombre),
                        producto: producto,
                        destacado: true,
                        onBajaParcial: () => _darDeBajaParcial(producto),
                        onBajaTotal: () => _darDeBajaTotal(producto),
                        onEditarStockMinimo: () => _editarStockMinimo(producto),
                        onBajaTemporal: () => _darDeBajaTemporal(producto),
                        onBajaPermanente: () => _darDeBajaPermanente(producto),
                      ),
                    ],
                    if (porAgotarse.isNotEmpty) const SizedBox(height: 8),
                    Text(
                      'Productos en existencia',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : AppColors.navy,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (resto.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          'No hay productos adicionales en existencia.',
                          style: TextStyle(
                            color: isDark
                                ? AppColors.paleBlue
                                : AppColors.textMuted,
                          ),
                        ),
                      )
                    else
                      for (final producto in resto)
                        _ProductoCard(
                          key: ValueKey(producto.nombre),
                          producto: producto,
                          destacado: false,
                          onBajaParcial: () => _darDeBajaParcial(producto),
                          onBajaTotal: () => _darDeBajaTotal(producto),
                          onEditarStockMinimo: () =>
                              _editarStockMinimo(producto),
                          onBajaTemporal: () => _darDeBajaTemporal(producto),
                          onBajaPermanente: () =>
                              _darDeBajaPermanente(producto),
                        ),
                  ],
                  if (bajasTemporales.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const Text(
                      'Productos en baja temporal',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.warning,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Puedes reactivarlos o eliminarlos permanentemente.',
                      style: TextStyle(
                        color: isDark
                            ? AppColors.paleBlue
                            : AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final producto in bajasTemporales) ...[
                      _ProductoTemporal(
                        producto: producto,
                        onReactivar: () => _reactivar(producto),
                        onEliminar: () => _darDeBajaPermanente(producto),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.count});

  final int count;

  /// Construye una insignia que muestra un número entre corchetes.
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.coral,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '[$count]',
        style: const TextStyle(
          fontWeight: FontWeight.w800,
          color: AppColors.navy,
        ),
      ),
    );
  }
}

class _ProductoCard extends StatefulWidget {
  const _ProductoCard({
    super.key,
    required this.producto,
    required this.destacado,
    required this.onBajaParcial,
    required this.onBajaTotal,
    required this.onEditarStockMinimo,
    required this.onBajaTemporal,
    required this.onBajaPermanente,
  });

  final Producto producto;
  final bool destacado;
  final VoidCallback onBajaParcial;
  final VoidCallback onBajaTotal;
  final VoidCallback onEditarStockMinimo;
  final VoidCallback onBajaTemporal;
  final VoidCallback onBajaPermanente;

  /// Crea el estado de la tarjeta de producto (expandida o contraída).
  @override
  State<_ProductoCard> createState() => _ProductoCardState();
}

class _ProductoCardState extends State<_ProductoCard> {
  bool _expandido = false;

  /// Abre o cierra la información detallada de la tarjeta.
  void _alternarExpansion() {
    setState(() => _expandido = !_expandido);
  }

  /// Ejecuta la acción de baja elegida en el menú de opciones.
  void _accionSeleccionada(_AccionBaja accion) {
    switch (accion) {
      case _AccionBaja.temporal:
        widget.onBajaTemporal();
      case _AccionBaja.permanente:
        widget.onBajaPermanente();
    }
  }

  /// Construye la tarjeta con los datos del producto y sus acciones.
  @override
  Widget build(BuildContext context) {
    final producto = widget.producto;
    final sinExistencias = producto.cantidad == 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: widget.destacado
              ? AppColors.warning.withValues(alpha: 0.55)
              : AppColors.border,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            InkWell(
              onTap: _alternarExpansion,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (widget.destacado) ...[
                            const Text(
                              'POR AGOTARSE',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1,
                                color: AppColors.warning,
                              ),
                            ),
                            const SizedBox(height: 3),
                          ],
                          Text(
                            producto.nombre,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.navy,
                            ),
                          ),
                          if (producto.marca.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              producto.marca,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.8,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.blue.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${producto.cantidad} pz',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.blue,
                        ),
                      ),
                    ),
                    PopupMenuButton<_AccionBaja>(
                      tooltip: 'Más opciones',
                      icon: const Icon(
                        Icons.more_vert,
                        color: AppColors.textMuted,
                      ),
                      onSelected: _accionSeleccionada,
                      itemBuilder: (context) => const [
                        PopupMenuItem(
                          value: _AccionBaja.temporal,
                          child: Row(
                            children: [
                              Icon(Icons.pause_circle_outline, size: 20),
                              SizedBox(width: 10),
                              Flexible(child: Text('Baja temporal')),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: _AccionBaja.permanente,
                          child: Row(
                            children: [
                              Icon(
                                Icons.delete_forever_outlined,
                                size: 20,
                                color: AppColors.error,
                              ),
                              SizedBox(width: 10),
                              Flexible(
                                child: Text(
                                  'Eliminar producto',
                                  style: TextStyle(color: AppColors.error),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    AnimatedRotation(
                      turns: _expandido ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: const Icon(
                        Icons.keyboard_arrow_down,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeInOut,
              alignment: Alignment.topCenter,
              child: _expandido
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Divider(height: 1),
                          const SizedBox(height: 12),
                          if (producto.descripcion.isNotEmpty) ...[
                            Text(
                              producto.descripcion,
                              style: const TextStyle(
                                color: AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.blue.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.inventory_2_outlined,
                                  size: 18,
                                  color: AppColors.blue,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${producto.cantidad} pz disponibles',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.blue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _StockInfo(
                                  label: 'Stock mínimo',
                                  value: '${producto.stockMinimo} pz',
                                ),
                              ),
                              IconButton(
                                tooltip: 'Modificar stock mínimo',
                                onPressed: widget.onEditarStockMinimo,
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  size: 20,
                                  color: AppColors.blue,
                                ),
                              ),
                              Expanded(
                                child: _StockInfo(
                                  label: 'Stock máximo',
                                  value: '${producto.stockMaximo} pz',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: sinExistencias
                                      ? null
                                      : widget.onBajaParcial,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.blue,
                                    side: BorderSide(
                                      color: sinExistencias
                                          ? AppColors.border
                                          : AppColors.blue,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: const Text(
                                    'Baja parcial',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: sinExistencias
                                      ? null
                                      : widget.onBajaTotal,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.error,
                                    side: BorderSide(
                                      color: sinExistencias
                                          ? AppColors.border
                                          : AppColors.error,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: const Text(
                                    'Baja total',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Parcial: retira algunas piezas. '
                            'Total: deja el producto con 0 pz.',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox(width: double.infinity, height: 0),
            ),
          ],
        ),
      ),
    );
  }
}

class _StockInfo extends StatelessWidget {
  const _StockInfo({required this.label, required this.value});

  final String label;
  final String value;

  /// Construye una columna con la etiqueta y el valor de un stock.
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            color: AppColors.navy,
          ),
        ),
      ],
    );
  }
}

class _ProductoTemporal extends StatelessWidget {
  const _ProductoTemporal({
    required this.producto,
    required this.onReactivar,
    required this.onEliminar,
  });

  final Producto producto;
  final VoidCallback onReactivar;
  final VoidCallback onEliminar;

  /// Construye la tarjeta de un producto en baja temporal con sus acciones.
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  producto.nombre,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'BAJA TEMPORAL',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AppColors.warning,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${producto.cantidad} pz en resguardo',
            style: const TextStyle(color: AppColors.textMuted),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              TextButton.icon(
                onPressed: onReactivar,
                icon: const Icon(Icons.restore, size: 18),
                label: const Text('REACTIVAR'),
                style: TextButton.styleFrom(foregroundColor: AppColors.blue),
              ),
              TextButton.icon(
                onPressed: onEliminar,
                icon: const Icon(Icons.delete_forever_outlined, size: 18),
                label: const Text('ELIMINAR'),
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BajaParcialDialog extends StatefulWidget {
  const _BajaParcialDialog({required this.producto});

  final Producto producto;

  /// Crea el estado del diálogo de baja parcial.
  @override
  State<_BajaParcialDialog> createState() => _BajaParcialDialogState();
}

class _BajaParcialDialogState extends State<_BajaParcialDialog> {
  final _cantidad = TextEditingController(text: '1');
  String? _error;

  /// Libera el controlador de cantidad del diálogo.
  @override
  void dispose() {
    _cantidad.dispose();
    super.dispose();
  }

  /// Valida la cantidad y cierra el diálogo devolviéndola.
  void _aplicar() {
    final cantidad = int.tryParse(_cantidad.text.trim());
    if (cantidad == null || cantidad <= 0) {
      setState(() => _error = 'Ingresa una cantidad mayor a 0.');
      return;
    }
    if (cantidad > widget.producto.cantidad) {
      setState(
        () => _error = 'Solo hay ${widget.producto.cantidad} pz disponibles.',
      );
      return;
    }
    Navigator.of(context).pop(cantidad);
  }

  /// Construye el diálogo para capturar la cantidad de una baja parcial.
  @override
  Widget build(BuildContext context) {
    // NUEVO: el campo usa fondo claro y texto negro en ambos temas para
    // combinarse con el fondo claro del diálogo.
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AlertDialog(
      title: const Text(
        'BAJA PARCIAL',
        style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.1),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.producto.nombre,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Disponibles: ${widget.producto.cantidad} pz',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.blue,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _cantidad,
            autofocus: true,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(color: Colors.black),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _aplicar(),
            decoration: InputDecoration(
              labelText: 'Cantidad a dar de baja',
              errorText: _error,
              filled: true,
              fillColor: isDark ? const Color(0xFFF5F5F5) : null,
              labelStyle: const TextStyle(color: Colors.black54),
              hintStyle: const TextStyle(color: Colors.black38),
            ),
          ),
        ],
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
          onPressed: _aplicar,
          child: const Text('DAR DE BAJA'),
        ),
      ],
    );
  }
}

class _EditarStockMinimoDialog extends StatefulWidget {
  const _EditarStockMinimoDialog({required this.producto});

  final Producto producto;

  /// Crea el estado del diálogo para editar el stock mínimo.
  @override
  State<_EditarStockMinimoDialog> createState() =>
      _EditarStockMinimoDialogState();
}

class _EditarStockMinimoDialogState extends State<_EditarStockMinimoDialog> {
  late final TextEditingController _stock;
  String? _error;

  /// Precarga el campo con el stock mínimo actual y lo selecciona.
  @override
  void initState() {
    super.initState();
    _stock = TextEditingController(text: '${widget.producto.stockMinimo}');
    _stock.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _stock.text.length,
    );
  }

  /// Libera el controlador del stock mínimo.
  @override
  void dispose() {
    _stock.dispose();
    super.dispose();
  }

  /// Valida el nuevo stock mínimo y cierra el diálogo con el valor.
  void _guardar() {
    final valor = int.tryParse(_stock.text.trim());
    if (valor == null || valor < 0) {
      setState(() => _error = 'Ingresa un stock mínimo válido.');
      return;
    }
    if (valor > widget.producto.stockMaximo) {
      setState(
        () => _error =
            'No puede superar el stock máximo '
            '(${widget.producto.stockMaximo} pz).',
      );
      return;
    }
    Navigator.of(context).pop(valor);
  }

  /// Construye el diálogo para editar el stock mínimo.
  @override
  Widget build(BuildContext context) {
    // NUEVO: el campo usa fondo claro y texto negro en ambos temas para
    // combinarse con el fondo claro del diálogo.
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AlertDialog(
      title: const Text(
        'STOCK MÍNIMO',
        style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.1),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.producto.nombre,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Stock máximo: ${widget.producto.stockMaximo} pz',
            style: const TextStyle(color: AppColors.textMuted),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _stock,
            autofocus: true,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(color: Colors.black),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _guardar(),
            decoration: InputDecoration(
              labelText: 'Nuevo stock mínimo',
              errorText: _error,
              filled: true,
              fillColor: isDark ? const Color(0xFFF5F5F5) : null,
              labelStyle: const TextStyle(color: Colors.black54),
              hintStyle: const TextStyle(color: Colors.black38),
            ),
          ),
        ],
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
          onPressed: _guardar,
          child: const Text('GUARDAR'),
        ),
      ],
    );
  }
}

enum _AccionBaja { temporal, permanente }

/// Muestra el error de conexión con la API y permite reintentar la carga.
class _ErrorCarga extends StatelessWidget {
  const _ErrorCarga({required this.mensaje, required this.onReintentar});

  final String mensaje;
  final VoidCallback onReintentar;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, size: 42, color: AppColors.error),
            const SizedBox(height: 12),
            Text(
              mensaje,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: onReintentar,
              child: const Text('REINTENTAR'),
            ),
          ],
        ),
      ),
    );
  }
}
