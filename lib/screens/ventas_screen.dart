import 'package:flutter/material.dart';

import '../data/caja_store.dart';
import '../data/data.dart';
import '../data/ventas_store.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'venta_form_screen.dart';

class VentasScreen extends StatefulWidget {
  const VentasScreen({super.key});

  /// Crea el estado que controla qué ventas tienen su detalle visible.
  @override
  State<VentasScreen> createState() => _VentasScreenState();
}

class _VentasScreenState extends State<VentasScreen> {
  // NUEVO: folios de las ventas que tienen el rectángulo expandido.
  final Set<int> _expandidas = <int>{};

  @override
  void initState() {
    super.initState();
    VentasStore.instance.cargar();
  }

  // NUEVO: muestra u oculta el detalle de una venta.
  void _alternarDetalle(int folio) {
    setState(() {
      if (!_expandidas.remove(folio)) {
        _expandidas.add(folio);
      }
    });
  }

  /// Construye la lista de ventas confirmadas en el día.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        tooltip: 'Nueva venta',
        // NUEVO: abre el menú para buscar productos y registrar una nueva venta.
        onPressed: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const VentaFormScreen())),
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'MENÚ DE VENTAS'),
            Expanded(
              // CAMBIO: la lista se actualiza automáticamente cada vez que se
              // confirma una venta en VentasStore.
              child: ListenableBuilder(
                listenable: VentasStore.instance,
                builder: (context, _) {
                  final ventas = VentasStore.instance.ventas;
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                    children: [
                      // CAMBIO: se restauró el rectángulo del contador y se
                      // ajustó el texto a "Cantidad de ventas del día:".
                      SectionCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Cantidad de ventas del día:',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.navy,
                                ),
                              ),
                            ),
                            Text(
                              '[${ventas.length}]',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.blue,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (ventas.isEmpty)
                        const SectionCard(
                          child: Column(
                            children: [
                              Icon(
                                Icons.receipt_long_outlined,
                                size: 40,
                                color: AppColors.blue,
                              ),
                              SizedBox(height: 10),
                              Text(
                                'Aún no hay ventas confirmadas el día de hoy.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.textMuted),
                              ),
                            ],
                          ),
                        )
                      else
                        // CAMBIO: cada venta confirmada se muestra en su
                        // propio rectángulo (SectionCard).
                        for (final venta in ventas) ...[
                          _VentaCard(
                            venta: venta,
                            expandida: _expandidas.contains(venta.folio),
                            onToggle: () => _alternarDetalle(venta.folio),
                          ),
                          const SizedBox(height: 14),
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

class _VentaCard extends StatelessWidget {
  const _VentaCard({
    required this.venta,
    required this.expandida,
    required this.onToggle,
  });

  final VentaConfirmada venta;
  final bool expandida;
  final VoidCallback onToggle;

  /// Da formato a la fecha de la venta: dd/mm/aaaa, hh:mm HRS.
  String get _fecha {
    final fecha = venta.fecha;
    final dia = fecha.day.toString().padLeft(2, '0');
    final mes = fecha.month.toString().padLeft(2, '0');
    final hora = fecha.hour.toString().padLeft(2, '0');
    final minuto = fecha.minute.toString().padLeft(2, '0');
    return '$dia/$mes/${fecha.year}, $hora:$minuto HRS';
  }

  /// Construye el rectángulo de una venta con su botón de expansión.
  @override
  Widget build(BuildContext context) {
    return SectionCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Venta ${venta.folio} - $_fecha',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.navy,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'El total de la venta fue de: '
                      '${formatearMoneda(venta.total)}',
                      style: const TextStyle(
                        color: AppColors.blue,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${venta.piezas} pieza(s) · ${venta.medioPago.label}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              // NUEVO: botón para expandir u ocultar el rectángulo.
              IconButton(
                tooltip: expandida ? 'Ocultar productos' : 'Ver productos',
                onPressed: onToggle,
                icon: Icon(
                  expandida ? Icons.expand_less : Icons.expand_more,
                  color: AppColors.blue,
                ),
              ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: expandida
                ? _buildDetalle()
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  // NUEVO: detalle completo de los productos vendidos en esta venta.
  Widget _buildDetalle() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 24),
        const Text(
          'PRODUCTOS VENDIDOS',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 8),
        for (final linea in venta.lineas)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        linea.producto,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${linea.cantidad} pz × '
                        '${formatearMoneda(linea.precioUnitario)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  formatearMoneda(linea.subtotal),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.blue,
                  ),
                ),
              ],
            ),
          ),
        const Divider(height: 24),
        Row(
          children: [
            Expanded(
              child: Text(
                '${venta.piezas} pieza(s) · ${venta.medioPago.label}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
            ),
            Text(
              'TOTAL ${formatearMoneda(venta.total)}',
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                color: AppColors.navy,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
