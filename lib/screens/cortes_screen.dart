import 'package:flutter/material.dart';

import '../data/cortes_store.dart';
import '../data/data.dart';
import '../design/app_design.dart';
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
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              title: 'CORTES ANTERIORES',
              subtitle: 'Historial de cortes cerrados, arqueo y reportes PDF',
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: _store,
                builder: (context, _) {
                  if (_store.cargando && _store.cortes.isEmpty) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (_store.error != null && _store.cortes.isEmpty) {
                    return EmptyState(
                      icon: Icons.cloud_off_outlined,
                      title: 'No se pudo cargar el historial',
                      subtitle: _store.error ?? 'Inténtalo de nuevo más tarde.',
                      action: FilledButton.icon(
                        onPressed: _recargar,
                        icon: const Icon(Icons.refresh, size: 18),
                        label: const Text('REINTENTAR'),
                      ),
                    );
                  }
                  if (_store.cortes.isEmpty) {
                    return RefreshIndicator(
                      onRefresh: _recargar,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
                        children: const [
                          EmptyState(
                            icon: Icons.history_outlined,
                            title: 'Aún no hay cortes cerrados',
                            subtitle:
                                'Cuando cierres un turno en CORTE DE CAJA, '
                                'aparecerá aquí con todas sus ventas.',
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
                          padding: const EdgeInsets.all(16),
                          child: AppTextField(
                            controller: _busqueda,
                            label: 'Buscar corte, fecha o usuario',
                            hint: 'Ej: 5, 13/12, ana…',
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
                                      color: AppColors.gray,
                                    ),
                                    onPressed: () {
                                      _busqueda.clear();
                                      setState(() => _texto = '');
                                    },
                                  ),
                            onChanged: (valor) =>
                                setState(() => _texto = valor),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Toca un corte para ver sus ventas, los productos '
                          'que se llevaron y descargar el reporte en PDF.',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (cortes.isEmpty)
                          EmptyState(
                            icon: Icons.search_off_outlined,
                            title: 'Sin coincidencias',
                            subtitle:
                                'Ningún corte coincide con la búsqueda actual.',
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

    return SectionCard(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppDesign.radiusLg),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => CorteDetalleScreen(corte: corte)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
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
                        Row(
                          children: [
                            Text(
                              'CORTE #${corte.id}',
                              style: const TextStyle(
                                fontFamily: 'Roboto',
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                                color: AppColors.navy,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: badgeColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(
                                  AppDesign.radiusCircular,
                                ),
                                border: Border.all(
                                  color: badgeColor.withValues(alpha: 0.35),
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                badgeTexto,
                                style: TextStyle(
                                  fontFamily: 'Roboto',
                                  color: badgeColor == AppColors.blue
                                      ? Colors.white
                                      : AppColors.navy,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_fecha(corte.fecha)} · '
                          '${_hora(corte.apertura)} a '
                          '${corte.cierre == null ? '—' : _hora(corte.cierre!)}',
                          style: const TextStyle(
                            fontFamily: 'Roboto',
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 24),
              Row(
                children: [
                  Expanded(
                    child: MetricCard(
                      label: 'VENTAS',
                      value: formatearMoneda(corte.totalVentas),
                      icon: Icons.attach_money,
                      color: AppColors.blue,
                      subtitle: '${_pagos(corte.numPagos)}',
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
              const SizedBox(height: 12),
              if (diferencia != null && diferencia != 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: diferencia > 0
                        ? AppColors.amberLight
                        : AppColors.coralLight,
                    borderRadius: BorderRadius.circular(AppDesign.radiusMd),
                    border: Border.all(
                      color: diferencia > 0
                          ? AppColors.amber
                          : AppColors.coral,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        diferencia > 0
                            ? Icons.trending_up
                            : Icons.trending_down,
                        size: 14,
                        color: diferencia > 0
                            ? AppColors.amber
                            : AppColors.coral,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${diferencia > 0 ? 'Sobrante' : 'Faltante'} '
                        '${formatearMoneda(diferencia.abs())}',
                        style: const TextStyle(
                          fontFamily: 'Roboto',
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.navy,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              const Align(
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'VER VENTAS Y PDF',
                      style: TextStyle(
                        fontFamily: 'Roboto',
                        color: AppColors.blue,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                    SizedBox(width: 6),
                    Icon(
                      Icons.chevron_right,
                      size: 16,
                      color: AppColors.blue,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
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
