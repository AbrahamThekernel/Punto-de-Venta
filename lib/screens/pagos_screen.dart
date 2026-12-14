import 'package:flutter/material.dart';

import '../data/caja_store.dart';
import '../data/data.dart';
import '../services/ticket_printer.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class PagosScreen extends StatefulWidget {
  /// Total a cobrar; la pantalla de nueva venta lo envía con los productos
  /// seleccionados.
  const PagosScreen({
    super.key,
    this.total = 485.50,
    this.registrarEnCaja = true,
    this.lineas = const <TicketLine>[],
  });

  final double total;

  /// Cuando es false, el pago solo se devuelve a la pantalla de nueva venta;
  /// la venta completa se guarda después en la API.
  final bool registrarEnCaja;

  /// Productos vendidos, para incluirlos en el ticket imprimible.
  final List<TicketLine> lineas;

  /// Crea el estado del menú de pagos.
  @override
  State<PagosScreen> createState() => _PagosScreenState();
}

class _PagosScreenState extends State<PagosScreen> {
  final _recibido = TextEditingController();
  final _referencia = TextEditingController();

  MedioPago? _medio;
  bool _esCredito = false;
  bool _pagado = false;
  bool _procesando = false;
  // NUEVO: guarda el pago confirmado para devolverlo al menú de venta.
  PagoRegistrado? _pago;

  /// Libera los controladores de texto de la pantalla.
  @override
  void dispose() {
    _recibido.dispose();
    _referencia.dispose();
    super.dispose();
  }

  /// Lee el monto recibido del campo de texto; 0 si no es un número válido.
  double get _montoRecibido => double.tryParse(_recibido.text) ?? 0;

  /// Calcula el cambio a devolver según el monto recibido.
  double get _cambio {
    final diferencia = _montoRecibido - widget.total;
    return diferencia > 0 ? diferencia : 0;
  }

  /// Indica si el botón de cobrar está habilitado según el medio y los datos.
  bool get _puedeCobrar {
    if (_procesando) return false;
    switch (_medio) {
      case null:
        return false;
      case MedioPago.efectivo:
        return _montoRecibido >= widget.total;
      case MedioPago.transferencia:
        return _referencia.text.trim().length >= 4;
      case MedioPago.tarjeta:
      case MedioPago.cartera:
        return true;
    }
  }

  /// Selecciona un medio de pago y limpia los datos del formulario.
  void _seleccionar(MedioPago medio) {
    setState(() {
      _medio = medio;
      _recibido.clear();
      _referencia.clear();
      _esCredito = false;
    });
  }

  /// Coloca un monto rápido en el campo de efectivo recibido.
  void _fijarRecibido(double valor) {
    setState(() => _recibido.text = valor.toStringAsFixed(2));
  }

  /// Simula el cobro, registra el pago en la caja y muestra la confirmación.
  Future<void> _cobrar() async {
    setState(() => _procesando = true);
    // Aquí iría la llamada real a la terminal / servicio de pagos
    // y el guardado de la venta.
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;

    final referencia = _referencia.text.trim();
    final recibido = _medio == MedioPago.efectivo ? _montoRecibido : null;
    final esCredito = _medio == MedioPago.tarjeta && _esCredito;

    // CAMBIO: desde el menú principal el pago se guarda en la base de datos;
    // desde una venta solo se devuelve para registrarla completa después.
    PagoRegistrado? pago;
    if (widget.registrarEnCaja) {
      pago = await CajaStore.instance.registrarPago(
        medio: _medio!,
        total: widget.total,
        recibido: recibido,
        referencia: referencia.isEmpty ? null : referencia,
        esCredito: esCredito,
      );
      if (!mounted) return;
      if (pago == null) {
        setState(() => _procesando = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              CajaStore.instance.error ?? 'No se pudo registrar el pago.',
            ),
          ),
        );
        return;
      }
      // El pago suelto queda registrado en el corte de caja abierto.
    } else {
      pago = PagoRegistrado(
        folio: 0,
        fecha: DateTime.now(),
        medio: _medio!,
        total: widget.total,
        recibido: recibido,
        referencia: referencia.isEmpty ? null : referencia,
        esCredito: esCredito,
      );
    }

    setState(() {
      _procesando = false;
      _pagado = true;
      _pago = pago;
    });
  }

  /// Genera un ticket PDF y lo envía a la impresora del sistema.
  Future<void> _imprimirTicket() async {
    final messenger = ScaffoldMessenger.of(context);
    final pago = _pago;
    final medio = _medio ?? pago?.medio ?? MedioPago.efectivo;
    final esEfectivo = medio == MedioPago.efectivo;
    final referencia = pago?.referencia ??
        (_referencia.text.trim().isEmpty ? null : _referencia.text.trim());

    try {
      await TicketPrinter.printTicket(
        TicketData(
          titulo: 'COMPROBANTE DE PAGO',
          fecha: pago?.fecha ?? DateTime.now(),
          folio: pago?.folio,
          medio: medio.label,
          total: widget.total,
          recibido: esEfectivo ? (pago?.recibido ?? _montoRecibido) : null,
          cambio: esEfectivo ? (pago?.cambio ?? _cambio) : 0,
          referencia: referencia,
          esCredito: pago?.esCredito ?? _esCredito,
          lineas: widget.lineas,
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No se pudo imprimir el ticket.')),
      );
    }
  }

  /// Construye la pantalla de pagos (formulario o confirmación).
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_pagado,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _pagado) {
          Navigator.of(context).pop(_pago);
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              ScreenHeader(
                title: 'PAGOS',
                subtitle: 'Selecciona el medio y registra el cobro',
                onBack: () => Navigator.of(context).pop(_pago),
              ),
              Expanded(child: _pagado ? _buildExito() : _buildCobro()),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Cobro
  // ---------------------------------------------------------------------------

  /// Construye la vista para elegir el medio de pago y capturar los datos.
  Widget _buildCobro() {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            children: [
              _TotalCard(total: widget.total),
              const SizedBox(height: 22),
              Text(
                'ESCOJA EL MEDIO DE PAGO',
                style: const TextStyle(
                  fontFamily: 'Roboto',
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                  color: AppColors.gray,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Seleccione un medio y complete los datos para habilitar COBRAR.',
                style: const TextStyle(
                  fontFamily: 'Roboto',
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              GridView.count(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.7,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final medio in MedioPago.values)
                    _MedioPagoCard(
                      medio: medio,
                      seleccionado: _medio == medio,
                      onTap: () => _seleccionar(medio),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              if (_medio != null) _buildDetalle(_medio!),
            ],
          ),
        ),
        _buildBarraCobrar(),
      ],
    );
  }

  /// Muestra el formulario correspondiente al medio de pago seleccionado.
  Widget _buildDetalle(MedioPago medio) {
    switch (medio) {
      case MedioPago.efectivo:
        return _buildEfectivo();
      case MedioPago.tarjeta:
        return _buildTarjeta();
      case MedioPago.cartera:
        return _buildReferencia(
          titulo: 'PAGO CON CARTERA DIGITAL',
          ayuda: 'Pida al cliente que escanee el QR o muestre su comprobante. '
              'La referencia es opcional.',
          etiqueta: 'Referencia (opcional)',
        );
      case MedioPago.transferencia:
        return _buildReferencia(
          titulo: 'PAGO POR TRANSFERENCIA',
          ayuda: 'Capture la clave de rastreo o referencia del comprobante.',
          etiqueta: 'Clave de rastreo / referencia',
        );
    }
  }

  /// Construye la captura de efectivo con montos rápidos y cálculo de cambio.
  Widget _buildEfectivo() {
    final recibido = _montoRecibido;
    final falta = widget.total - recibido;

    return SectionCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'PAGO CON EFECTIVO',
            style: TextStyle(
              fontFamily: 'Roboto',
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
              color: AppColors.gray,
            ),
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: _recibido,
            label: 'Monto recibido',
            hint: '0.00',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            prefixIcon: const Icon(Icons.attach_money),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ChipMonto(
                label: 'EXACTO',
                onTap: () => _fijarRecibido(widget.total),
              ),
              for (final billete in const [50.0, 100.0, 200.0, 500.0])
                _ChipMonto(
                  label: '\$${billete.toStringAsFixed(0)}',
                  onTap: () => _fijarRecibido(billete),
                ),
            ],
          ),
          const SizedBox(height: 18),
          if (recibido > 0 && falta > 0) ...[
            MetricCard(
              label: 'FALTAN',
              value: formatearMoneda(falta),
              icon: Icons.remove_circle_outline,
              color: AppColors.coral,
            ),
          ] else if (recibido >= widget.total) ...[
            MetricCard(
              label: 'CAMBIO',
              value: formatearMoneda(_cambio),
              icon: Icons.add_circle_outline,
              color: _cambio == 0 ? AppColors.green : AppColors.blue,
            ),
          ],
        ],
      ),
    );
  }

  /// Construye la captura de datos para el pago con tarjeta.
  Widget _buildTarjeta() {
    return SectionCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'PAGO CON TARJETA',
            style: TextStyle(
              fontFamily: 'Roboto',
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
              color: AppColors.gray,
            ),
          ),
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('DÉBITO')),
              ButtonSegment(value: true, label: Text('CRÉDITO')),
            ],
            selected: {_esCredito},
            showSelectedIcon: false,
            onSelectionChanged: (valor) =>
                setState(() => _esCredito = valor.first),
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: _referencia,
            label: 'Autorización / últimos 4 dígitos (opcional)',
            hint: '1234',
            keyboardType: TextInputType.number,
            maxLength: 6,
            prefixIcon: const Icon(Icons.confirmation_number),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          Text(
            'Cobre en la terminal y confirme aquí cuando sea aprobada. '
            'Nunca capture el número completo de la tarjeta.',
            style: const TextStyle(
              fontFamily: 'Roboto',
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  /// Construye un formulario genérico de referencia para cartera o transferencia.
  Widget _buildReferencia({
    required String titulo,
    required String ayuda,
    required String etiqueta,
  }) {
    return SectionCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: const TextStyle(
              fontFamily: 'Roboto',
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
              color: AppColors.gray,
            ),
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: _referencia,
            label: etiqueta,
            hint: 'Ej: REF123456',
            textCapitalization: TextCapitalization.characters,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          Text(
            ayuda,
            style: const TextStyle(
              fontFamily: 'Roboto',
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  /// Construye la barra inferior con los botones de cancelar y cobrar.
  Widget _buildBarraCobrar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed:
                  _procesando ? null : () => Navigator.of(context).maybePop(),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.navy,
                side: const BorderSide(color: AppColors.navy),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'CANCELAR',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            flex: 2,
            child: ElevatedButton(
              onPressed: _puedeCobrar ? _cobrar : null,
              child: _procesando
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : Text('COBRAR ${formatearMoneda(widget.total)}'),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Éxito
  // ---------------------------------------------------------------------------

  /// Construye la pantalla de confirmación después de registrar el pago.
  Widget _buildExito() {
    // NUEVO: los textos sobre el fondo oscuro se muestran en blanco y azul
    // pálido.
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final medio = _medio!;
    final esEfectivo = medio == MedioPago.efectivo;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
      child: Column(
        children: [
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: AppColors.blue.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              size: 56,
              color: AppColors.blue,
            ),
          ),
          const SizedBox(height: 22),
          Text(
            'PAGO REGISTRADO',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.4,
              color: isDark ? Colors.white : AppColors.navy,
            ),
          ),
          const SizedBox(height: 22),
          SectionCard(
            child: Column(
              children: [
                _FilaResumen(etiqueta: 'Medio', valor: medio.label),
                _FilaResumen(
                  etiqueta: 'Total',
                  valor: formatearMoneda(widget.total),
                ),
                if (esEfectivo) ...[
                  _FilaResumen(
                    etiqueta: 'Recibido',
                    valor: formatearMoneda(_montoRecibido),
                  ),
                  _FilaResumen(
                    etiqueta: 'Cambio',
                    valor: formatearMoneda(_cambio),
                    destacado: true,
                  ),
                ],
              ],
            ),
          ),
          const Spacer(),
          OutlinedButton.icon(
            onPressed: _imprimirTicket,
            style: OutlinedButton.styleFrom(
              foregroundColor:
                  isDark ? AppColors.paleBlue : AppColors.blue,
              side: BorderSide(
                color: isDark ? AppColors.paleBlue : AppColors.blue,
              ),
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.print_outlined),
            label: const Text(
              'IMPRIMIR TICKET',
              style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1.2),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              // CAMBIO: al terminar, devuelve el pago para guardar la venta.
              onPressed: () => Navigator.of(context).pop(_pago),
              child: const Text('NUEVA VENTA'),
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Widgets de apoyo
// -----------------------------------------------------------------------------

class _TotalCard extends StatelessWidget {
  const _TotalCard({required this.total});

  final double total;

  /// Construye la tarjeta que muestra el total a cobrar.
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.18),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          const Text(
            'TOTAL A COBRAR',
            style: TextStyle(
              color: AppColors.blueLight,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.6,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            formatearMoneda(total),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 38,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _MedioPagoCard extends StatelessWidget {
  const _MedioPagoCard({
    required this.medio,
    required this.seleccionado,
    required this.onTap,
  });

  final MedioPago medio;
  final bool seleccionado;
  final VoidCallback onTap;

  /// Construye la tarjeta seleccionable de un medio de pago.
  @override
  Widget build(BuildContext context) {
    // NUEVO: en modo oscuro la opción seleccionada se resalta con borde y
    // fondo azul pálido.
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colorSeleccionado = isDark ? AppColors.paleBlue : AppColors.blue;
    // NUEVO: en modo oscuro la tarjeta seleccionada tiene fondo oscuro, por lo
    // que su ícono y texto usan azul pálido para conservar el contraste.
    final resaltadoEnOscuro = isDark && seleccionado;
    return Material(
      color: seleccionado
          ? colorSeleccionado.withValues(alpha: isDark ? 0.15 : 0.1)
          : AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: seleccionado ? colorSeleccionado : AppColors.border,
              width: seleccionado ? 2 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                medio.icon,
                color: resaltadoEnOscuro ? AppColors.paleBlue : AppColors.blue,
                size: 26,
              ),
              const SizedBox(height: 6),
              Text(
                medio.label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: resaltadoEnOscuro
                      ? AppColors.paleBlue
                      : AppColors.navy,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChipMonto extends StatelessWidget {
  const _ChipMonto({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  /// Construye un botón rápido para colocar un monto de efectivo.
  @override
  Widget build(BuildContext context) {
    // NUEVO: en modo oscuro los montos usan azul intenso para leerse mejor
    // sobre la tarjeta clara.
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isDark ? AppColors.navy : AppColors.blue;
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: color),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
      ),
    );
  }
}

class _FilaResumen extends StatelessWidget {
  const _FilaResumen({
    required this.etiqueta,
    required this.valor,
    this.destacado = false,
  });

  final String etiqueta;
  final String valor;
  final bool destacado;

  /// Construye una fila de resumen con etiqueta y valor.
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            etiqueta,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted,
            ),
          ),
          Text(
            valor,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: destacado ? 18 : 14,
              color: destacado ? AppColors.blue : AppColors.navy,
            ),
          ),
        ],
      ),
    );
  }
}
