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
          title: Text('REPORTE DE $periodo'),
          content: SingleChildScrollView(
            child: Text(
              'Ventas registradas: $numVentas\n'
              'Total vendido: ${formatearMoneda(totalVentas)}\n'
              'Total de surtidos: ${formatearMoneda(totalSurtidos)}\n'
              'Saldo: ${formatearMoneda(saldo)}'
              '${lineasTop.isEmpty ? '' : '\n\nPRODUCTOS MÁS VENDIDOS\n$lineasTop'}',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('CERRAR'),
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
    // NUEVO: colores de los textos que están directamente sobre el fondo.
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'REPORTES'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                children: [
                  Text(
                    'REPORTES LISTOS PARA IMPRIMIR',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                      color: isDark ? AppColors.paleBlue : AppColors.blue,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    '¿CUÁL ES EL PERIODO DE REPORTES QUE NECESITA?',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                      color: isDark ? Colors.white : AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 28),
                  SectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'SELECCIONE EL PERIODO',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                            color: AppColors.navy,
                          ),
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                          initialValue: _periodo,
                          isExpanded: true,
                          // NUEVO: el texto del campo y su ayuda se adaptan al
                          // modo oscuro para mantener el contraste.
                          style: TextStyle(
                            color: isDark ? Colors.white : AppColors.navy,
                          ),
                          hint: Text(
                            'Seleccione...',
                            style: TextStyle(
                              color: isDark
                                  ? AppColors.paleBlue
                                  : AppColors.textMuted,
                            ),
                          ),
                          items: [
                            for (final periodo in periodosReporte)
                              DropdownMenuItem(
                                value: periodo,
                                child: Text(periodo),
                              ),
                          ],
                          onChanged: (valor) =>
                              setState(() => _periodo = valor),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  ElevatedButton(
                    onPressed: _periodo == null || _generando ? null : _generar,
                    child: _generando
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
