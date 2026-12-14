import 'package:flutter/material.dart';

import '../data/cortes_store.dart';
import '../data/data.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'corte_detalle_screen.dart';

/// Lista los cortes de caja cerrados de días anteriores.
class CortesScreen extends StatefulWidget {
  const CortesScreen({super.key});

  @override
  State<CortesScreen> createState() => _CortesScreenState();
}

class _CortesScreenState extends State<CortesScreen> {
  final _store = CortesStore.instance;

  /// NUEVO: texto de búsqueda por corte, fecha o usuario.
  final _busqueda = TextEditingController();
  String _texto = '';

  @override
  void initState() {
    super.initState();
    _store.cargar(forzar: true);
  }

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  Future<void> _recargar() => _store.cargar(forzar: true);

  /// Aplica el texto de búsqueda sobre los cortes ya cargados.
  List<CorteHistorico> get _filtrados {
    final texto = _texto.trim().toLowerCase();
    if (texto.isEmpty) return _store.cortes;
    return _store.cortes
        .where((corte) {
          final fecha = _fecha(corte.fecha).toLowerCase();
          final usuario = corte.usuario.toLowerCase();
          return corte.id.toString().contains(texto) ||
              fecha.contains(texto) ||
              usuario.contains(texto);
        })
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'CORTES ANTERIORES'),
            Expanded(
              child: ListenableBuilder(
                listenable: _store,
                builder: (context, _) {
                  if (_store.cargando && _store.cortes.isEmpty) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (_store.error != null && _store.cortes.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.cloud_off_outlined,
                              size: 42,
                              color: AppColors.blue,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _store.error!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: isDark
                                    ? Colors.white
                                    : AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: _recargar,
                              child: const Text('REINTENTAR'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  if (_store.cortes.isEmpty) {
                    return RefreshIndicator(
                      onRefresh: _recargar,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
                        children: const [
                          SectionCard(
                            child: Text(
                              'Aún no hay cortes cerrados.\n\n'
                              'Cuando cierres un turno en CORTE DE CAJA, '
                              'aparecerá aquí con todas sus ventas.',
                              style: TextStyle(
                                color: AppColors.textMuted,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  final cortes = _filtrados;
                  return RefreshIndicator(
                    onRefresh: _recargar,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                      children: [
                        SectionCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 2,
                          ),
                          child: TextField(
                            controller: _busqueda,
                            onChanged: (valor) =>
                                setState(() => _texto = valor),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              hintText: 'Buscar corte, fecha o usuario…',
                              prefixIcon: const Icon(
                                Icons.search,
                                color: AppColors.blue,
                              ),
                              suffixIcon: _texto.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Limpiar búsqueda',
                                      icon: const Icon(
                                        Icons.close,
                                        color: AppColors.textMuted,
                                      ),
                                      onPressed: () {
                                        _busqueda.clear();
                                        setState(() => _texto = '');
                                      },
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Toca un corte para ver sus ventas, los productos '
                          'que se llevaron y descargar el reporte en PDF.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: isDark
                                ? AppColors.paleBlue
                                : AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (cortes.isEmpty)
                          const SectionCard(
                            child: Text(
                              'Ningún corte coincide con la búsqueda.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppColors.textMuted),
                            ),
                          )
                        else
                          for (final corte in cortes) ...[
                            _CorteCard(corte: corte),
                            const SizedBox(height: 12),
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
}

class _CorteCard extends StatelessWidget {
  const _CorteCard({required this.corte});

  final CorteHistorico corte;

  @override
  Widget build(BuildContext context) {
    final diferencia = corte.diferencia;
    final Color badgeColor;
    final String badgeTexto;
    if (diferencia == null) {
      badgeColor = AppColors.blue;
      badgeTexto = 'SIN ARQUEO';
    } else if (diferencia == 0) {
      badgeColor = AppColors.blue;
      badgeTexto = 'CUADRADA';
    } else if (diferencia > 0) {
      badgeColor = AppColors.warning;
      badgeTexto = 'SOBRANTE';
    } else {
      badgeColor = AppColors.coral;
      badgeTexto = 'FALTANTE';
    }

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => CorteDetalleScreen(corte: corte)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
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
                          'CORTE #${corte.id}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                            color: AppColors.navy,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${_fecha(corte.fecha)} · '
                          '${_hora(corte.apertura)} a '
                          '${corte.cierre == null ? '—' : _hora(corte.cierre!)}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: badgeColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      badgeTexto,
                      style: TextStyle(
                        color: badgeColor == AppColors.blue
                            ? Colors.white
                            : AppColors.navy,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ],
              ),
              const Divider(height: 20),
              _Fila(
                etiqueta: 'Ventas (${_pagos(corte.numPagos)})',
                valor: formatearMoneda(corte.totalVentas),
                destacada: true,
              ),
              _Fila(
                etiqueta: 'Surtidos',
                valor: formatearMoneda(corte.totalSurtidos),
              ),
              _Fila(etiqueta: 'Saldo', valor: formatearMoneda(corte.saldo)),
              if (diferencia != null && diferencia != 0)
                _Fila(
                  etiqueta: diferencia > 0 ? 'Sobrante' : 'Faltante',
                  valor: formatearMoneda(diferencia.abs()),
                ),
              const SizedBox(height: 6),
              const Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    'VER VENTAS Y PDF',
                    style: TextStyle(
                      color: AppColors.blue,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(Icons.chevron_right, size: 18, color: AppColors.blue),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila({
    required this.etiqueta,
    required this.valor,
    this.destacada = false,
  });

  final String etiqueta;
  final String valor;
  final bool destacada;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            etiqueta,
            style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
          ),
          Text(
            valor,
            style: TextStyle(
              fontSize: destacada ? 14 : 12,
              fontWeight: destacada ? FontWeight.w900 : FontWeight.w700,
              color: destacada ? AppColors.blue : AppColors.navy,
            ),
          ),
        ],
      ),
    );
  }
}

String _dos(int valor) => valor.toString().padLeft(2, '0');

String _pagos(int total) => total == 1 ? '1 pago' : '$total pagos';

String _fecha(DateTime fecha) {
  final local = fecha.toLocal();
  return '${_dos(local.day)}/${_dos(local.month)}/${local.year}';
}

String _hora(DateTime fecha) {
  final local = fecha.toLocal();
  return '${_dos(local.hour)}:${_dos(local.minute)}';
}
