import 'package:flutter/material.dart';

import '../data/data.dart';
import '../data/proveedores_store.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'proveedor_form_screen.dart';

class ProveedoresScreen extends StatefulWidget {
  const ProveedoresScreen({super.key});

  /// Crea el estado que controla qué compras están desplegadas.
  @override
  State<ProveedoresScreen> createState() => _ProveedoresScreenState();
}

class _ProveedoresScreenState extends State<ProveedoresScreen> {
  // NUEVO: ids de las compras que muestran todo su detalle.
  final Set<int> _expandidas = <int>{};

  /// Acceso rápido a la instancia compartida de proveedores.
  ProveedoresStore get _store => ProveedoresStore.instance;

  @override
  void initState() {
    super.initState();
    _store.cargar();
  }

  /// Muestra u oculta el detalle de una compra.
  void _alternar(int id) {
    setState(() {
      if (!_expandidas.remove(id)) {
        _expandidas.add(id);
      }
    });
  }

  /// Abre el formulario para registrar o editar una compra.
  void _abrirFormulario([ProveedorEntrega? entrega]) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ProveedorFormScreen(entrega: entrega)),
    );
  }

  /// Construye el contador de proveedores y la lista de compras del día.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        tooltip: 'Registrar compra',
        onPressed: () => _abrirFormulario(),
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'MENÚ DE PROVEEDORES'),
            Expanded(
              child: ListenableBuilder(
                listenable: _store,
                builder: (context, _) {
                  final entregas = _store.entregas;
                  final proveedores = _store.proveedores;
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                    children: [
                      SectionCard(
                        child: Row(
                          children: [
                            // NUEVO: este icono es el único con gris pálido.
                            const Icon(
                              Icons.local_shipping_outlined,
                              color: Color(0xFFBDBDBD),
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Text(
                                'Cantidad de proveedores asistidos este día:',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.navy,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.coral,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '[${entregas.length}]',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.navy,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      // NUEVO: catálogo de proveedores conectado con las
                      // marcas y productos que ya existen en inventario.
                      SectionCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'PROVEEDORES Y PRODUCTOS DEL INVENTARIO',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.1,
                                color: AppColors.navy,
                              ),
                            ),
                            const SizedBox(height: 12),
                            if (proveedores.isEmpty)
                              const Text(
                                'Aún no hay proveedores. Agrega productos en '
                                'Inventario o registra un proveedor desde el '
                                'formulario.',
                                style: TextStyle(color: AppColors.textMuted),
                              )
                            else
                              for (var i = 0; i < proveedores.length; i++) ...[
                                _FilaProveedor(
                                  nombre: proveedores[i],
                                  productos: _store.productosDe(proveedores[i]),
                                ),
                                if (i < proveedores.length - 1)
                                  const Divider(height: 22),
                              ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      if (entregas.isEmpty)
                        const SectionCard(
                          child: Text(
                            'Aún no hay compras registradas. '
                            'Usa el botón + para registrar una.',
                            style: TextStyle(color: AppColors.textMuted),
                          ),
                        )
                      else
                        for (final entrega in entregas) ...[
                          _TarjetaEntrega(
                            entrega: entrega,
                            expandida: _expandidas.contains(entrega.id),
                            onAlternar: () => _alternar(entrega.id),
                            onEditar: () => _abrirFormulario(entrega),
                          ),
                          const SizedBox(height: 12),
                        ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilaProveedor extends StatelessWidget {
  const _FilaProveedor({required this.nombre, required this.productos});

  final String nombre;
  final List<Producto> productos;

  /// Construye el proveedor con los productos de su marca en inventario.
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.storefront_outlined,
              size: 20,
              color: AppColors.blue,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                nombre,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
                ),
              ),
            ),
            Text(
              '${productos.length} '
              'producto${productos.length == 1 ? '' : 's'}',
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (productos.isEmpty)
          const Padding(
            padding: EdgeInsets.only(left: 28),
            child: Text(
              'Sin productos en inventario.',
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
                fontStyle: FontStyle.italic,
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(left: 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final producto in productos)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(
                      '• ${producto.nombre} — ${producto.cantidad} pzas — '
                      '${formatearMoneda(producto.precio)}',
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _TarjetaEntrega extends StatelessWidget {
  const _TarjetaEntrega({
    required this.entrega,
    required this.expandida,
    required this.onAlternar,
    required this.onEditar,
  });

  final ProveedorEntrega entrega;
  final bool expandida;
  final VoidCallback onAlternar;
  final VoidCallback onEditar;

  /// Construye una compra con su resumen y el detalle desplegable.
  @override
  Widget build(BuildContext context) {
    return SectionCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: onAlternar,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 8, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              '${entrega.nombre} - ${entrega.fecha}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.navy,
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Editar compra',
                          onPressed: onEditar,
                          icon: const Icon(
                            Icons.edit_outlined,
                            color: AppColors.blue,
                          ),
                        ),
                        IconButton(
                          tooltip: expandida
                              ? 'Ocultar productos'
                              : 'Ver productos',
                          onPressed: onAlternar,
                          icon: Icon(
                            expandida ? Icons.expand_less : Icons.expand_more,
                            color: AppColors.navy,
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Productos recibidos: ${entrega.productos}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: AppColors.textMuted),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Total del surtido: '
                            '${formatearMoneda(entrega.total)}',
                            style: const TextStyle(
                              color: AppColors.blue,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (expandida)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(height: 18),
                  const Text(
                    'PRODUCTOS RECIBIDOS',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.1,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    entrega.productos,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
