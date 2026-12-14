import 'dart:async';

import 'package:flutter/material.dart';

import '../data/caja_store.dart';
import '../data/data.dart';
import '../data/ventas_store.dart';
import '../services/ticket_printer.dart';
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

  // NUEVO: búsqueda con retardo para no consultar la API en cada tecla.
  final _busqueda = TextEditingController();
  Timer? _debounce;

  RangoVentas _rango = RangoVentas.hoy;
  DateTime? _desde;
  DateTime? _hasta;
  MedioPago? _medio;
  EstadoVenta? _estado;

  @override
  void initState() {
    super.initState();
    VentasStore.instance.cargar();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _busqueda.dispose();
    super.dispose();
  }

  // NUEVO: muestra u oculta el detalle de una venta.
  void _alternarDetalle(int folio) {
    setState(() {
      if (!_expandidas.remove(folio)) {
        _expandidas.add(folio);
      }
    });
  }

  /// Reúne los controles de la pantalla en un filtro y consulta la API.
  Future<void> _aplicar({
    RangoVentas? rango,
    DateTime? desde,
    DateTime? hasta,
    MedioPago? medio,
    EstadoVenta? estado,
    bool limpiarMedio = false,
    bool limpiarEstado = false,
  }) async {
    setState(() {
      _rango = rango ?? _rango;
      _desde = desde ?? _desde;
      _hasta = hasta ?? _hasta;
      _medio = limpiarMedio ? null : (medio ?? _medio);
      _estado = limpiarEstado ? null : (estado ?? _estado);
    });
    await VentasStore.instance.aplicarFiltro(
      FiltroVentas(
        rango: _rango,
        desde: _desde,
        hasta: _hasta,
        texto: _busqueda.text,
        medio: _medio,
        estado: _estado,
      ),
    );
  }

  /// Espera a que la persona termine de escribir antes de buscar.
  void _buscarConRetardo(String _) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () => _aplicar());
  }

  /// Abre el selector de fechas para el rango personalizado.
  Future<void> _elegirRango() async {
    final ahora = DateTime.now();
    final rango = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020, 1, 1),
      lastDate: ahora,
      initialDateRange: DateTimeRange(
        start: _desde ?? ahora,
        end: _hasta ?? ahora,
      ),
      helpText: 'Periodo de ventas',
      saveText: 'APLICAR',
    );
    if (rango == null) return;
    await _aplicar(
      rango: RangoVentas.personalizado,
      desde: rango.start,
      hasta: rango.end,
    );
  }

  /// Limpia la búsqueda y todos los filtros.
  Future<void> _limpiar() async {
    _busqueda.clear();
    setState(() {
      _rango = RangoVentas.hoy;
      _desde = null;
      _hasta = null;
      _medio = null;
      _estado = null;
    });
    await VentasStore.instance.limpiarFiltro();
  }

  /// Genera de nuevo el ticket de una venta ya cobrada.
  Future<void> _reimprimir(VentaConfirmada venta) async {
    final messenger = ScaffoldMessenger.of(context);
    final nota = venta.estado == EstadoVenta.completada
        ? 'Reimpresión del ticket original'
        : 'Estado: ${venta.estado.label}'
              '${venta.motivo == null ? '' : ' · ${venta.motivo}'}';
    try {
      await TicketPrinter.printTicket(
        TicketData(
          titulo: 'REIMPRESIÓN DE TICKET',
          fecha: venta.fecha,
          folio: venta.folio,
          medio: venta.medioPago.label,
          total: venta.total,
          lineas: venta.lineas
              .map(
                (linea) => TicketLine(
                  producto: linea.producto,
                  cantidad: linea.cantidad,
                  precioUnitario: linea.precioUnitario,
                ),
              )
              .toList(growable: false),
          nota: nota,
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

  /// Pide las cantidades a devolver y registra el movimiento.
  Future<void> _devolver(VentaConfirmada venta) async {
    final resultado = await showDialog<_ResultadoDevolucion>(
      context: context,
      builder: (_) => _DevolucionDialog(venta: venta),
    );
    if (resultado == null) return;
    final ok = await VentasStore.instance.devolverVenta(
      ventaId: venta.folio,
      motivo: resultado.motivo,
      cantidades: resultado.cantidades,
    );
    if (!mounted) return;
    final error = VentasStore.instance.error;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Devolución registrada y stock actualizado.'
              : error ?? 'No se pudo registrar la devolución.',
        ),
      ),
    );
  }

  /// Confirma y registra la cancelación total del saldo de una venta.
  Future<void> _cancelar(VentaConfirmada venta) async {
    final motivo = await showDialog<String>(
      context: context,
      builder: (_) => _CancelacionDialog(venta: venta),
    );
    if (motivo == null) return;
    final ok = await VentasStore.instance.cancelarVenta(
      ventaId: venta.folio,
      motivo: motivo,
    );
    if (!mounted) return;
    final error = VentasStore.instance.error;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Venta cancelada; el stock regresó al inventario.'
              : error ?? 'No se pudo cancelar la venta.',
        ),
      ),
    );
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
                  final store = VentasStore.instance;
                  final ventas = store.ventas;
                  return RefreshIndicator(
                    onRefresh: () => store.cargar(forzar: true),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                      children: [
                        _buildBuscador(),
                        const SizedBox(height: 12),
                        _buildFiltros(store),
                        const SizedBox(height: 14),
                        _buildResumen(store),
                        const SizedBox(height: 14),
                        if (store.error != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              store.error!,
                              style: const TextStyle(
                                color: AppColors.coral,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        if (store.cargando && ventas.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 40),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        else if (ventas.isEmpty)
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
                                  'No hay ventas que coincidan con la '
                                  'búsqueda o los filtros.',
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
                              onReimprimir: () => _reimprimir(venta),
                              onDevolver: venta.puedeDevolver
                                  ? () => _devolver(venta)
                                  : null,
                              onCancelar: venta.puedeCancelar
                                  ? () => _cancelar(venta)
                                  : null,
                            ),
                            const SizedBox(height: 14),
                          ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Campo de búsqueda por folio, producto, usuario o medio de pago.
  Widget _buildBuscador() {
    return SectionCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: TextField(
        controller: _busqueda,
        onChanged: _buscarConRetardo,
        onSubmitted: (_) => _aplicar(),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          border: InputBorder.none,
          hintText: 'Buscar folio, producto, usuario o medio…',
          prefixIcon: const Icon(Icons.search, color: AppColors.blue),
          suffixIcon: _busqueda.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Limpiar búsqueda',
                  icon: const Icon(Icons.close, color: AppColors.textMuted),
                  onPressed: () {
                    _busqueda.clear();
                    _aplicar();
                  },
                ),
        ),
      ),
    );
  }

  /// Selectores de periodo, medio de pago y estado de la venta.
  Widget _buildFiltros(VentasStore store) {
    return SectionCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'PERIODO',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final rango in RangoVentas.values)
                if (rango != RangoVentas.personalizado)
                  ChoiceChip(
                    label: Text(rango.label),
                    selected: _rango == rango,
                    onSelected: (_) => _aplicar(rango: rango),
                  ),
              ChoiceChip(
                label: Text(
                  _rango == RangoVentas.personalizado
                      ? store.filtro.etiquetaRango
                      : RangoVentas.personalizado.label,
                ),
                selected: _rango == RangoVentas.personalizado,
                onSelected: (_) => _elegirRango(),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'MEDIO DE PAGO',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: const Text('TODOS'),
                selected: _medio == null,
                onSelected: (_) => _aplicar(limpiarMedio: true),
              ),
              for (final medio in MedioPago.values)
                ChoiceChip(
                  avatar: Icon(medio.icon, size: 16),
                  label: Text(medio.label),
                  selected: _medio == medio,
                  onSelected: (_) => _aplicar(medio: medio),
                ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'ESTADO',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: const Text('TODAS'),
                selected: _estado == null,
                onSelected: (_) => _aplicar(limpiarEstado: true),
              ),
              for (final estado in EstadoVenta.values)
                ChoiceChip(
                  label: Text(estado.label),
                  selected: _estado == estado,
                  onSelected: (_) => _aplicar(estado: estado),
                ),
            ],
          ),
          if (store.filtro.tieneFiltros || _busqueda.text.isNotEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _limpiar,
                icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
                label: const Text('LIMPIAR FILTROS'),
              ),
            ),
        ],
      ),
    );
  }

  /// Contadores y totales del filtro activo.
  Widget _buildResumen(VentasStore store) {
    return SectionCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Cantidad de ventas:',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.navy,
                  ),
                ),
              ),
              Text(
                '[${store.cantidad}]',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.blue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Total vendido:',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.navy,
                  ),
                ),
              ),
              Text(
                formatearMoneda(store.totalVendido),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.blue,
                ),
              ),
            ],
          ),
          if (store.totalDevuelto > 0) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Devuelto / cancelado:',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.navy,
                    ),
                  ),
                ),
                Text(
                  '- ${formatearMoneda(store.totalDevuelto)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.coral,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Neto cobrado:',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                ),
                Text(
                  formatearMoneda(store.totalNeto),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: AppColors.navy,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _VentaCard extends StatelessWidget {
  const _VentaCard({
    required this.venta,
    required this.expandida,
    required this.onToggle,
    required this.onReimprimir,
    this.onDevolver,
    this.onCancelar,
  });

  final VentaConfirmada venta;
  final bool expandida;
  final VoidCallback onToggle;
  final VoidCallback onReimprimir;
  final VoidCallback? onDevolver;
  final VoidCallback? onCancelar;

  /// Da formato a la fecha de la venta: dd/mm/aaaa, hh:mm HRS.
  String get _fecha {
    final fecha = venta.fecha;
    final dia = fecha.day.toString().padLeft(2, '0');
    final mes = fecha.month.toString().padLeft(2, '0');
    final hora = fecha.hour.toString().padLeft(2, '0');
    final minuto = fecha.minute.toString().padLeft(2, '0');
    return '$dia/$mes/${fecha.year}, $hora:$minuto HRS';
  }

  /// Color del distintivo según el estado de la venta.
  Color get _colorEstado => switch (venta.estado) {
    EstadoVenta.completada => AppColors.blue,
    EstadoVenta.parcial => const Color(0xFFB26A00),
    EstadoVenta.cancelada => AppColors.coral,
  };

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
                    if (venta.estado != EstadoVenta.completada)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Devuelto: ${formatearMoneda(venta.devuelto)} · '
                          'Neto: ${formatearMoneda(venta.totalNeto)}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.coral,
                          ),
                        ),
                      ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _colorEstado.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            venta.estado.label,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: _colorEstado,
                            ),
                          ),
                        ),
                        Text(
                          '${venta.piezas} pieza(s) · '
                          '${venta.medioPago.label}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                    if (venta.motivo != null && venta.motivo!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Motivo: ${venta.motivo}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                            color: AppColors.textMuted,
                          ),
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
                        '${formatearMoneda(linea.precioUnitario)}'
                        '${venta.cantidadDevuelta(linea.productoId) > 0 ? ' · devueltas ${venta.cantidadDevuelta(linea.productoId)}' : ''}',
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
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.end,
          children: [
            OutlinedButton.icon(
              onPressed: onReimprimir,
              icon: const Icon(Icons.print_outlined, size: 18),
              label: const Text('REIMPRIMIR'),
            ),
            if (onDevolver != null)
              OutlinedButton.icon(
                onPressed: onDevolver,
                icon: const Icon(Icons.assignment_return_outlined, size: 18),
                label: const Text('DEVOLVER'),
              ),
            if (onCancelar != null)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.coral,
                ),
                onPressed: onCancelar,
                icon: const Icon(Icons.cancel_outlined, size: 18),
                label: const Text('CANCELAR'),
              ),
          ],
        ),
      ],
    );
  }
}

/// Datos que devuelve el diálogo de devolución parcial.
class _ResultadoDevolucion {
  const _ResultadoDevolucion(this.cantidades, this.motivo);

  final Map<int, int> cantidades;
  final String motivo;
}

/// Diálogo para elegir cuántas piezas devolver de cada producto.
class _DevolucionDialog extends StatefulWidget {
  const _DevolucionDialog({required this.venta});

  final VentaConfirmada venta;

  @override
  State<_DevolucionDialog> createState() => _DevolucionDialogState();
}

class _DevolucionDialogState extends State<_DevolucionDialog> {
  final _motivo = TextEditingController();
  final Map<int, int> _cantidades = {};
  String? _error;

  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  int _cantidad(VentaLinea linea) => _cantidades[linea.productoId] ?? 0;

  void _cambiar(VentaLinea linea, int delta) {
    final disponible = widget.venta.cantidadDisponible(linea);
    final nuevo = (_cantidad(linea) + delta).clamp(0, disponible);
    setState(() => _cantidades[linea.productoId] = nuevo);
  }

  /// Valida que haya piezas y motivo antes de cerrar el diálogo.
  void _confirmar() {
    final total = _cantidades.values.fold(0, (suma, valor) => suma + valor);
    if (total <= 0) {
      setState(() => _error = 'Elige al menos una pieza para devolver.');
      return;
    }
    if (_motivo.text.trim().length < 3) {
      setState(() => _error = 'Escribe un motivo de al menos 3 caracteres.');
      return;
    }
    final seleccion = {
      for (final entry in _cantidades.entries)
        if (entry.value > 0) entry.key: entry.value,
    };
    Navigator.of(context)
        .pop(_ResultadoDevolucion(seleccion, _motivo.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final lineas = widget.venta.lineas
        .where((linea) => widget.venta.cantidadDisponible(linea) > 0)
        .toList(growable: false);
    final total = lineas.fold<double>(
      0,
      (suma, linea) => suma + _cantidad(linea) * linea.precioUnitario,
    );

    return AlertDialog(
      title: Text('Devolver venta ${widget.venta.folio}'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Elige las piezas que regresan a la tienda. El reembolso se '
                'registra como un movimiento negativo en el corte actual.',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
              const SizedBox(height: 12),
              for (final linea in lineas)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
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
                            Text(
                              'Disponibles: '
                              '${widget.venta.cantidadDisponible(linea)} · '
                              '${formatearMoneda(linea.precioUnitario)} c/u',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Quitar una pieza',
                        onPressed: _cantidad(linea) > 0
                            ? () => _cambiar(linea, -1)
                            : null,
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                      Text(
                        '${_cantidad(linea)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.navy,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Agregar una pieza',
                        onPressed:
                            _cantidad(linea) <
                                widget.venta.cantidadDisponible(linea)
                            ? () => _cambiar(linea, 1)
                            : null,
                        icon: const Icon(Icons.add_circle_outline),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              TextField(
                controller: _motivo,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Motivo de la devolución',
                  hintText: 'Producto defectuoso, cambio, etc.',
                ),
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: const TextStyle(
                    color: AppColors.coral,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Reembolso: ${formatearMoneda(total)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: AppColors.navy,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('CANCELAR'),
        ),
        FilledButton(
          onPressed: _confirmar,
          child: const Text('REGISTRAR DEVOLUCIÓN'),
        ),
      ],
    );
  }
}

/// Diálogo de confirmación para cancelar una venta completa.
class _CancelacionDialog extends StatefulWidget {
  const _CancelacionDialog({required this.venta});

  final VentaConfirmada venta;

  @override
  State<_CancelacionDialog> createState() => _CancelacionDialogState();
}

class _CancelacionDialogState extends State<_CancelacionDialog> {
  final _motivo = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  void _confirmar() {
    if (_motivo.text.trim().length < 3) {
      setState(() => _error = 'Escribe un motivo de al menos 3 caracteres.');
      return;
    }
    Navigator.of(context).pop(_motivo.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Cancelar venta ${widget.venta.folio}'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Se devolverán ${widget.venta.piezasDisponibles} pieza(s) al '
                'inventario y se reembolsarán '
                '${formatearMoneda(widget.venta.totalNeto)} en el corte actual. '
                'La venta original se conserva como registro.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _motivo,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Motivo de la cancelación',
                  hintText: 'Error de cobro, cliente canceló, etc.',
                ),
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: const TextStyle(
                    color: AppColors.coral,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('VOLVER'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.coral),
          onPressed: _confirmar,
          child: const Text('CANCELAR VENTA'),
        ),
      ],
    );
  }
}
