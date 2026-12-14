import 'package:flutter/material.dart';

import '../data/caja_store.dart';
import '../data/data.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class CorteCajaScreen extends StatefulWidget {
  const CorteCajaScreen({super.key});

  /// Crea el estado de la pantalla de corte de caja.
  @override
  State<CorteCajaScreen> createState() => _CorteCajaScreenState();
}

class _CorteCajaScreenState extends State<CorteCajaScreen> {
  final _caja = CajaStore.instance;
  final _fondo = TextEditingController();
  final _contado = TextEditingController();

  /// Inicializa el campo del fondo con el valor actual de la caja.
  @override
  void initState() {
    super.initState();
    _fondo.text = _caja.fondoInicial.toStringAsFixed(2);
    _caja.addListener(_actualizarFondo);
    _caja.cargar();
  }

  /// Refleja en el campo el fondo que llegó de la base de datos.
  void _actualizarFondo() {
    if (!mounted) return;
    if (FocusScope.of(context).hasFocus) return;
    final texto = _caja.fondoInicial.toStringAsFixed(2);
    if (_fondo.text != texto) _fondo.text = texto;
  }

  /// Libera los controladores de texto de la pantalla.
  @override
  void dispose() {
    _caja.removeListener(_actualizarFondo);
    _fondo.dispose();
    _contado.dispose();
    super.dispose();
  }

  /// Guarda el fondo inicial en la base de datos.
  Future<void> _guardarFondo() async {
    final valor = double.tryParse(_fondo.text.trim().replaceAll(',', '.'));
    if (valor == null) return;
    if (!await _caja.definirFondo(valor)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _caja.error ?? 'No se pudo actualizar el fondo de caja.',
          ),
        ),
      );
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Fondo de caja actualizado.')));
  }

  /// Lee el efectivo contado del campo; null si el texto no es válido.
  double? get _montoContado => double.tryParse(_contado.text);

  /// Da formato de hora (HH:mm) a una fecha.
  String _hora(DateTime f) =>
      '${f.hour.toString().padLeft(2, '0')}:${f.minute.toString().padLeft(2, '0')}';

  /// Pide confirmación, cierra el corte y reinicia los pagos del turno.
  Future<void> _cerrar() async {
    final contado = _montoContado;
    if (contado == null) return;

    final diferencia = contado - _caja.efectivoEsperado;
    // NUEVO: el diálogo usa fondo claro y texto negro en ambos temas.
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          'CERRAR CORTE',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            letterSpacing: 1.2,
            color: Colors.black,
          ),
        ),
        content: Text(
          'Total de ventas: ${formatearMoneda(_caja.totalVentas)}\n'
          'Efectivo esperado: ${formatearMoneda(_caja.efectivoEsperado)}\n'
          'Efectivo contado: ${formatearMoneda(contado)}\n'
          'Diferencia: ${formatearMoneda(diferencia.abs())}'
          '${diferencia == 0
              ? ''
              : diferencia > 0
              ? ' (sobrante)'
              : ' (faltante)'}\n\n'
          'Al cerrar, los pagos del turno se reinician en cero.',
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.black),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('CANCELAR'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.black),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('CERRAR CORTE'),
          ),
        ],
      ),
    );

    if (confirmar != true || !mounted) return;

    final corte = await _caja.cerrarCorte(contado);
    if (!mounted) return;
    if (corte == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_caja.error ?? 'No se pudo cerrar el corte de caja.'),
        ),
      );
      return;
    }

    _contado.clear();
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Corte de caja cerrado.')));
  }

  /// Construye la pantalla con el resumen, desglose y arqueo de caja.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'CORTE DE CAJA'),
            Expanded(
              child: ListenableBuilder(
                listenable: _caja,
                builder: (context, _) => ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  children: [
                    _buildResumen(),
                    const SizedBox(height: 18),
                    _buildDesglose(),
                    const SizedBox(height: 18),
                    _buildArqueo(),
                    const SizedBox(height: 18),
                    _buildMovimientos(),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: _montoContado == null ? null : _cerrar,
                      child: const Text('CERRAR CORTE'),
                    ),
                    if (_caja.ultimoCorte != null) ...[
                      const SizedBox(height: 16),
                      _buildUltimoCorte(_caja.ultimoCorte!),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Construye el resumen con la hora de apertura y el número de pagos.
  Widget _buildResumen() {
    return SectionCard(
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Pagos registrados desde las ${_hora(_caja.apertura)}:',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.navy,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.coral,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '[${_caja.numPagos}]',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: AppColors.navy,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Construye el desglose de ventas por cada medio de pago.
  Widget _buildDesglose() {
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'VENTAS POR MEDIO DE PAGO',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 12),
          for (final medio in MedioPago.values)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Icon(medio.icon, color: AppColors.blue, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${medio.label} (${_caja.conteoPorMedio(medio)})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.navy,
                      ),
                    ),
                  ),
                  Text(
                    formatearMoneda(_caja.totalPorMedio(medio)),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
                  ),
                ],
              ),
            ),
          const Divider(height: 24),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'TOTAL DE VENTAS',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                    color: AppColors.navy,
                  ),
                ),
              ),
              Text(
                formatearMoneda(_caja.totalVentas),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: AppColors.blue,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Construye el arqueo de efectivo con el cálculo de sobrante o faltante.
  Widget _buildArqueo() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final esperado = _caja.efectivoEsperado;
    final contado = _montoContado;
    final diferencia = contado == null ? null : contado - esperado;

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ARQUEO DE EFECTIVO',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _fondo,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onSubmitted: (_) => _guardarFondo(),
            decoration: const InputDecoration(
              labelText: 'Fondo inicial de caja',
              prefixText: '\$ ',
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _guardarFondo,
              icon: const Icon(Icons.save_outlined, size: 18),
              label: const Text('GUARDAR FONDO'),
            ),
          ),
          const SizedBox(height: 6),
          _FilaDato(
            etiqueta: 'Efectivo cobrado',
            valor: formatearMoneda(_caja.totalPorMedio(MedioPago.efectivo)),
          ),
          _FilaDato(
            etiqueta: 'Efectivo esperado en cajón',
            valor: formatearMoneda(esperado),
            destacado: true,
          ),
          // MEJORA U4: explica de dónde sale el efectivo esperado para evitar
          // confusiones entre fondo inicial y ventas cobradas en efectivo.
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 6),
            child: Text(
              'Fondo inicial + ventas cobradas en efectivo.',
              style: TextStyle(
                color: isDark ? AppColors.paleBlue : AppColors.textMuted,
                fontSize: 11,
              ),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _contado,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : AppColors.navy,
            ),
            decoration: const InputDecoration(
              labelText: 'Efectivo contado',
              prefixText: '\$ ',
              hintText: '0.00',
            ),
          ),
          if (diferencia != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                color: diferencia == 0
                    ? AppColors.blue.withValues(alpha: 0.1)
                    : AppColors.coral,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    diferencia == 0
                        ? 'CAJA CUADRADA'
                        : diferencia > 0
                        ? 'SOBRANTE'
                        : 'FALTANTE',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                      color: diferencia == 0 ? AppColors.blue : AppColors.navy,
                    ),
                  ),
                  Text(
                    formatearMoneda(diferencia.abs()),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: diferencia == 0 ? AppColors.blue : AppColors.navy,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Construye la lista de los últimos pagos registrados en el turno.
  Widget _buildMovimientos() {
    // NUEVO: colores de los textos que están directamente sobre el fondo.
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final recientes = _caja.pagos.reversed.take(8).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Últimos movimientos',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: isDark ? Colors.white : AppColors.navy,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 12),
        if (recientes.isEmpty)
          const SectionCard(
            child: Text(
              'Aún no hay pagos registrados en este turno.',
              style: TextStyle(color: AppColors.textMuted),
            ),
          )
        else
          for (final pago in recientes)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Icon(
                    pago.medio.icon,
                    color: pago.esReembolso ? AppColors.coral : AppColors.blue,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '#${pago.folio} · ${_hora(pago.fecha)} · '
                      '${pago.medio.label}'
                      '${pago.esReembolso ? ' · ${pago.concepto}' : ''}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.navy,
                      ),
                    ),
                  ),
                  Text(
                    formatearMoneda(pago.total),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: pago.esReembolso
                          ? AppColors.coral
                          : AppColors.blue,
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }

  /// Muestra un resumen del último corte cerrado.
  Widget _buildUltimoCorte(CorteCerrado corte) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dif = corte.diferencia;
    final estado = dif == 0
        ? 'cuadrado'
        : dif > 0
        ? 'sobrante ${formatearMoneda(dif)}'
        : 'faltante ${formatearMoneda(dif.abs())}';

    return Text(
      'Último corte: ${_hora(corte.cierre)} · '
      '${formatearMoneda(corte.totalVentas)} en ventas · $estado',
      textAlign: TextAlign.center,
      style: TextStyle(
        color: isDark ? AppColors.paleBlue : AppColors.textMuted,
        fontSize: 12,
      ),
    );
  }
}

class _FilaDato extends StatelessWidget {
  const _FilaDato({
    required this.etiqueta,
    required this.valor,
    this.destacado = false,
  });

  final String etiqueta;
  final String valor;
  final bool destacado;

  /// Construye una fila de dato con etiqueta y valor, opcionalmente destacada.
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            etiqueta,
            style: TextStyle(
              fontWeight: destacado ? FontWeight.w800 : FontWeight.w600,
              color: destacado ? AppColors.navy : AppColors.textMuted,
            ),
          ),
          Text(
            valor,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: destacado ? 17 : 14,
              color: destacado ? AppColors.blue : AppColors.navy,
            ),
          ),
        ],
      ),
    );
  }
}
