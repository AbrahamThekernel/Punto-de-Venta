import 'package:flutter/material.dart';

import '../data/data.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class ReportesScreen extends StatefulWidget {
  const ReportesScreen({super.key});

  /// Crea el estado de la pantalla de reportes.
  @override
  State<ReportesScreen> createState() => _ReportesScreenState();
}

class _ReportesScreenState extends State<ReportesScreen> {
  String? _periodo;
  bool _generando = false;

  /// Consulta la API y muestra el resumen del periodo seleccionado.
  Future<void> _generar() async {
    final periodo = _periodo;
    if (periodo == null || _generando) return;

    setState(() => _generando = true);
    try {
      final data = await ApiService.instance.getReporte(periodo: periodo);
      if (!mounted) return;
      setState(() => _generando = false);

      final totalVentas =
          (data['totalVentas'] as num?)?.toDouble() ?? 0;
      final totalSurtidos =
          (data['totalSurtidos'] as num?)?.toDouble() ?? 0;
      final saldo = (data['saldo'] as num?)?.toDouble() ?? 0;
      final numVentas = (data['numVentas'] as num?)?.toInt() ?? 0;
      final top = data['topProductos'];
      final lineasTop = top is List
          ? top
                .whereType<Map>()
                .map(
                  (item) =>
                      '• ${item['nombre']} — ${item['piezas']} pz',
                )
                .join('\n')
          : '';

      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            'REPORTE DE $periodo',
            style: const TextStyle(
              fontFamily: 'Roboto',
              fontWeight: FontWeight.w800,
            ),
          ),
          content: SizedBox(
            width: 300,
            child: SectionCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _FilaReporte(
                    etiqueta: 'Ventas registradas',
                    valor: '$numVentas',
                  ),
                  _FilaReporte(
                    etiqueta: 'Total vendido',
                    valor: formatearMoneda(totalVentas),
                  ),
                  _FilaReporte(
                    etiqueta: 'Total de surtidos',
                    valor: formatearMoneda(totalSurtidos),
                  ),
                  _FilaReporte(
                    etiqueta: 'Saldo',
                    valor: formatearMoneda(saldo),
                    destacado: true,
                  ),
                  if (lineasTop.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'PRODUCTOS MÁS VENDIDOS',
                      style: TextStyle(
                        fontFamily: 'Roboto',
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.gray,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      lineasTop,
                      style: const TextStyle(
                        fontFamily: 'Roboto',
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'CERRAR',
                style: TextStyle(
                  fontFamily: 'Roboto',
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _generando = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    }
  }

  /// Construye el formulario para elegir el periodo del reporte.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              title: 'REPORTES',
              subtitle: 'Resumen de ventas por periodo',
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  SectionCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'REPORTES LISTOS PARA IMPRIMIR',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Roboto',
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1,
                            color: AppColors.gray,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          '¿CUÁL ES EL PERIODO DE REPORTES QUE NECESITA?',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'Roboto',
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                            color: AppColors.navy,
                          ),
                        ),
                        const SizedBox(height: 20),
                        SectionCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'SELECCIONE EL PERIODO',
                                style: TextStyle(
                                  fontFamily: 'Roboto',
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.1,
                                  color: AppColors.gray,
                                ),
                              ),
                              const SizedBox(height: 10),
                              DropdownButtonFormField<String>(
                                value: _periodo,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Periodo',
                                  hintText: 'Seleccione...',
                                ),
                                items: [
                                  for (final periodo in periodosReporte)
                                    DropdownMenuItem(
                                      value: periodo,
                                      child: Text(
                                        periodo,
                                        style: const TextStyle(
                                          fontFamily: 'Roboto',
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                ],
                                onChanged: (valor) =>
                                    setState(() => _periodo = valor),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed:
                                _periodo == null || _generando
                                ? null
                                : _generar,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.blue,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: _generando
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.4,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    'GENERAR REPORTE',
                                    style: TextStyle(
                                      fontFamily: 'Roboto',
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.2,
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
          ],
        ),
      ),
    );
  }
}

class _FilaReporte extends StatelessWidget {
  const _FilaReporte({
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
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            etiqueta,
            style: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 12,
              fontWeight: destacado ? FontWeight.w800 : FontWeight.w600,
              color: destacado ? AppColors.navy : AppColors.textSecondary,
            ),
          ),
          Text(
            valor,
            style: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: destacado ? AppColors.blue : AppColors.navy,
            ),
          ),
        ],
      ),
    );
  }
}
