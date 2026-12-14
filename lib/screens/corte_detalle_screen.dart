import 'package:flutter/material.dart';

import '../data/caja_store.dart';
import '../data/cortes_store.dart';
import '../data/data.dart';
import '../data/ventas_store.dart';
import '../services/corte_pdf.dart';
import '../services/ticket_printer.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Detalle de un corte cerrado: resumen, ventas y descarga del PDF.
class CorteDetalleScreen extends StatefulWidget {
  const CorteDetalleScreen({super.key, required this.corte});

  final CorteHistorico corte;

  @override
  State<CorteDetalleScreen> createState() => _CorteDetalleScreenState();
}

class _CorteDetalleScreenState extends State<CorteDetalleScreen> {
  final _store = CortesStore.instance;

  CorteDetalle? _detalle;
  String? _error;
  bool _cargando = true;
  bool _generandoPdf = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    final detalle = await _store.cargarDetalle(widget.corte.id, forzar: true);
    if (!mounted) return;
    setState(() {
      _detalle = detalle;
      _error = detalle == null ? _store.error : null;
      _cargando = false;
    });
  }

  Future<void> _descargarPdf() async {
    final detalle = _detalle;
    if (detalle == null || _generandoPdf) return;
    setState(() => _generandoPdf = true);
    try {
      await CortePdf.descargar(detalle);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('El reporte PDF está listo para guardar o compartir.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo generar el PDF: $error')),
      );
    } finally {
      if (mounted) setState(() => _generandoPdf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final detalle = _detalle;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              title: 'CORTE #${widget.corte.id}',
              subtitle: 'Resumen, arqueo, reporte PDF y reimpresión de tickets',
            ),
            Expanded(
              child: _cargando
                  ? const Center(child: CircularProgressIndicator())
                  : detalle == null
                  ? _errorWidget()
                  : _contenido(detalle),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorWidget() {
    return EmptyState(
      icon: Icons.cloud_off_outlined,
      title: 'No se pudo cargar el corte',
      subtitle: _error ?? 'Inténtalo de nuevo más tarde.',
      action: FilledButton.icon(
        onPressed: _cargar,
        icon: const Icon(Icons.refresh, size: 18),
        label: const Text('REINTENTAR'),
      ),
    );
  }

  Widget _contenido(CorteDetalle detalle) {
    final corte = detalle.corte;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
      children: [
        _ResumenCorte(corte: corte),
        const SizedBox(height: 16),
        SectionCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'DESCARGAR REPORTE',
                    style: const TextStyle(
                      fontFamily: 'Roboto',
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                      color: AppColors.gray,
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _generandoPdf ? null : _descargarPdf,
                    icon: _generandoPdf
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.picture_as_pdf_outlined, size: 18),
                    label: Text(
                      _generandoPdf ? 'GENERANDO PDF…' : 'DESCARGAR PDF',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'VENTAS DEL CORTE (${detalle.ventas.length})',
          style: const TextStyle(
            fontFamily: 'Roboto',
            fontWeight: FontWeight.w900,
            letterSpacing: 0.8,
            color: AppColors.navy,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Toca una venta para ver los productos, la cantidad y el precio.',
          style: const TextStyle(
            fontSize: 11.5,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 12),
        if (detalle.ventas.isEmpty)
          EmptyState(
            icon: Icons.receipt_long_outlined,
            title: 'Sin ventas en este corte',
            subtitle: 'No hay movimientos registrados para mostrar.',
          )
        else
          for (final venta in detalle.ventas) ...[
            _VentaCard(venta: venta),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

class _ResumenCorte extends StatelessWidget {
  const _ResumenCorte({required this.corte});

  final CorteHistorico corte;

  @override
  Widget build(BuildContext context) {
    final diferencia = corte.diferencia;
    final Color colorDiferencia;
    final String textoDiferencia;
    if (diferencia == null) {
      colorDiferencia = AppColors.blue;
      textoDiferencia = 'SIN ARQUEO';
    } else if (diferencia == 0) {
      colorDiferencia = AppColors.blue;
      textoDiferencia = 'CAJA CUADRADA';
    } else if (diferencia > 0) {
      colorDiferencia = AppColors.warning;
      textoDiferencia = 'SOBRANTE';
    } else {
      colorDiferencia = AppColors.coral;
      textoDiferencia = 'FALTANTE';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'RESUMEN DEL CORTE',
          style: TextStyle(
            fontFamily: 'Roboto',
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
            color: AppColors.gray,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: MetricCard(
                label: 'VENTAS COBRADAS',
                value: formatearMoneda(corte.totalVentas),
                icon: Icons.attach_money,
                color: AppColors.blue,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: MetricCard(
                label: 'SURTIDOS',
                value: formatearMoneda(corte.totalSurtidos),
                icon: Icons.inventory_2_outlined,
                color: AppColors.amber,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: MetricCard(
                label: 'SALDO',
                value: formatearMoneda(corte.saldo),
                icon: Icons.account_balance_wallet_outlined,
                color: AppColors.green,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SectionCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'VENTAS POR MEDIO DE PAGO',
                style: TextStyle(
                  fontFamily: 'Roboto',
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                  color: AppColors.gray,
                ),
              ),
              const SizedBox(height: 12),
              for (final medio in corte.totalesPorMedio.keys)
                _Dato(
                  etiqueta: '${medio.label} (${corte.conteo(medio)})',
                  valor: formatearMoneda(corte.totalesPorMedio[medio] ?? 0),
                ),
              const Divider(height: 20),
              _Dato(
                etiqueta: 'TOTAL DE VENTAS',
                valor: formatearMoneda(corte.totalVentas),
                destacado: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ARQUEO DE EFECTIVO',
                style: TextStyle(
                  fontFamily: 'Roboto',
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                  color: AppColors.gray,
                ),
              ),
              const SizedBox(height: 12),
              _Dato(
                etiqueta: 'Fondo inicial',
                valor: formatearMoneda(corte.fondoInicial),
              ),
              _Dato(
                etiqueta: 'Efectivo esperado',
                valor: formatearMoneda(corte.efectivoEsperado),
              ),
              _Dato(
                etiqueta: 'Efectivo contado',
                valor: corte.efectivoContado == null
                    ? '—'
                    : formatearMoneda(corte.efectivoContado!),
                destacado: true,
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: colorDiferencia.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colorDiferencia, width: 1.2),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      textoDiferencia,
                      style: const TextStyle(
                        fontFamily: 'Roboto',
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                        color: AppColors.navy,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      diferencia == null
                          ? '—'
                          : formatearMoneda(diferencia.abs()),
                      style: const TextStyle(
                        fontFamily: 'Roboto',
                        fontWeight: FontWeight.w900,
                        color: AppColors.navy,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _VentaCard extends StatelessWidget {
  const _VentaCard({required this.venta});

  final CorteVenta venta;

  /// Genera de nuevo el ticket de este movimiento del corte.
  Future<void> _reimprimir(BuildContext context) async {
    final esDevolucion = venta.concepto != 'VENTA';
    final messenger = ScaffoldMessenger.of(context);
    try {
      await TicketPrinter.printTicket(
        TicketData(
          titulo: esDevolucion
              ? (venta.concepto == 'CANCELACION'
                    ? 'COMPROBANTE DE CANCELACIÓN'
                    : 'COMPROBANTE DE DEVOLUCIÓN')
              : 'REIMPRESIÓN DE TICKET',
          fecha: venta.fecha,
          folio: venta.folio,
          medio: venta.medio.label,
          total: venta.total.abs(),
          lineas: venta.lineas
              .map(
                (linea) => TicketLine(
                  producto: linea.producto,
                  cantidad: linea.cantidad.abs(),
                  precioUnitario: linea.precioUnitario,
                ),
              )
              .toList(growable: false),
          nota: 'Copia del corte cerrado',
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No se pudo abrir el diálogo de impresión.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final esDevolucion = venta.concepto != 'VENTA';
    final colorEstado = esDevolucion ? AppColors.coral : AppColors.blue;

    return SectionCard(
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        iconColor: colorEstado,
        collapsedIconColor: colorEstado,
        title: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '#${venta.folio}',
                        style: const TextStyle(
                          fontFamily: 'Roboto',
                          fontWeight: FontWeight.w800,
                          color: AppColors.navy,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusChip(
                        estado: esDevolucion
                            ? venta.concepto == 'CANCELACION'
                                ? EstadoVenta.cancelada
                                : EstadoVenta.parcial
                            : EstadoVenta.completada,
                        size: 10,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_hora(venta.fecha)} · ${venta.medio.label}',
                    style: const TextStyle(
                      fontFamily: 'Roboto',
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              formatearMoneda(venta.total.abs()),
              style: TextStyle(
                fontFamily: 'Roboto',
                fontWeight: FontWeight.w900,
                color: colorEstado,
                fontSize: 14,
              ),
            ),
          ],
        ),
        subtitle: Text(
          esDevolucion
              ? 'Reembolso · ${_piezas(venta.piezas.abs())} pieza(s)'
              : '${_piezas(venta.piezas)} pieza(s)',
          style: const TextStyle(
            fontFamily: 'Roboto',
            fontSize: 11,
            color: AppColors.textMuted,
          ),
        ),
        children: [
          if (venta.lineas.isEmpty)
            const Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: EdgeInsets.only(top: 4, bottom: 4),
                child: Text(
                  'Pago registrado sin detalle de productos.',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            )
          else ...[
            const Divider(height: 16),
            const Row(
              children: [
                Expanded(
                  flex: 5,
                  child: Text(
                    'PRODUCTO',
                    style: TextStyle(
                      fontFamily: 'Roboto',
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textMuted,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'CANT. × PRECIO',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontFamily: 'Roboto',
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textMuted,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'IMPORTE',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontFamily: 'Roboto',
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textMuted,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final linea in venta.lineas)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: Text(
                        linea.producto,
                        style: const TextStyle(
                          fontFamily: 'Roboto',
                          fontSize: 12,
                          color: AppColors.navy,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        '${linea.cantidad.abs()} × ${formatearMoneda(linea.precioUnitario)}',
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontFamily: 'Roboto',
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        formatearMoneda(linea.subtotal.abs()),
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontFamily: 'Roboto',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'TOTAL',
                  style: TextStyle(
                    fontFamily: 'Roboto',
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  ),
                ),
                Text(
                  formatearMoneda(venta.total.abs()),
                  style: const TextStyle(
                    fontFamily: 'Roboto',
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: AppColors.blue,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: () => _reimprimir(context),
                style: OutlinedButton.styleFrom(
                  foregroundColor: colorEstado,
                  side: BorderSide(color: colorEstado, width: 1.2),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                ),
                icon: const Icon(Icons.print_outlined, size: 16),
                label: const Text(
                  'REIMPRIMIR TICKET',
                  style: TextStyle(
                    fontFamily: 'Roboto',
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato({
    required this.etiqueta,
    required this.valor,
    this.destacado = false,
  });

  final String etiqueta;
  final String valor;
  final bool destacado;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              etiqueta,
              style: TextStyle(
                fontFamily: 'Roboto',
                fontSize: 11.5,
                fontWeight: destacado ? FontWeight.w700 : FontWeight.w500,
                color: destacado ? AppColors.navy : AppColors.textMuted,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            valor,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontFamily: 'Roboto',
              fontSize: destacado ? 14 : 12,
              fontWeight: destacado ? FontWeight.w900 : FontWeight.w700,
              color: destacado ? AppColors.blue : AppColors.navy,
            ),
          ),
        ],
      ),
    );
  }
}

String _dos(int valor) => valor.toString().padLeft(2, '0');

String _piezas(int total) => total == 1 ? '1 pieza' : '$total piezas';

String _hora(DateTime fecha) {
  final local = fecha.toLocal();
  return '${_dos(local.hour)}:${_dos(local.minute)}';
}
