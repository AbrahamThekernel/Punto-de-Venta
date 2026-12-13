import 'package:flutter/material.dart';

import '../data/caja_store.dart';
import '../data/inventario_store.dart';
import '../data/proveedores_store.dart';
import '../data/usuarios.dart';
import '../data/ventas_store.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import 'corte_caja_screen.dart';
import 'cortes_screen.dart';
import 'inventario_screen.dart';
import 'login_screen.dart';
import 'pagos_screen.dart';
import 'proveedores_screen.dart';
import 'reportes_screen.dart';
import 'usuarios_screen.dart';
import 'ventas_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.usuario});

  final Usuario usuario;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Usuario get usuario => widget.usuario;

  /// Precarga los datos de la base de datos al entrar al menú principal.
  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  Future<void> _cargarDatos() async {
    await Future.wait([
      InventarioStore.instance.cargar(),
      VentasStore.instance.cargar(),
      CajaStore.instance.cargar(),
      ProveedoresStore.instance.cargar(),
    ]);
  }

  // Muestra una ventana modal de confirmación y, si el usuario acepta,
  // cierra la sesión y vuelve al inicio de sesión.
  Future<void> _cerrarSesion(BuildContext context) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'CERRAR SESIÓN',
          style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.1),
        ),
        content: const Text('¿Deseas cerrar sesión y volver al inicio?'),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.black),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('CANCELAR'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('SALIR'),
          ),
        ],
      ),
    );

    if (confirmar == true && context.mounted) {
      // Cierra la sesión y vuelve a la pantalla de inicio de sesión.
      Sesion.cerrar();
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  /// Construye el menú principal con las opciones permitidas para el usuario.
  @override
  Widget build(BuildContext context) {
    final items = <_MenuOption>[
      _MenuOption(
        label: 'INVENTARIO',
        icon: Icons.inventory_2_outlined,
        permiso: Permiso.inventario,
        builder: (_) => const InventarioScreen(),
      ),
      _MenuOption(
        label: 'VENTAS',
        icon: Icons.point_of_sale_outlined,
        permiso: Permiso.ventas,
        builder: (_) => const VentasScreen(),
      ),
      _MenuOption(
        label: 'CORTE DE\nCAJA',
        icon: Icons.calculate_outlined,
        permiso: Permiso.corteCaja,
        builder: (_) => const CorteCajaScreen(),
      ),
      _MenuOption(
        label: 'CORTES\nANTERIORES',
        icon: Icons.history,
        permiso: Permiso.cortes,
        builder: (_) => const CortesScreen(),
      ),
      _MenuOption(
        label: 'PROVEEDORES',
        icon: Icons.local_shipping_outlined,
        permiso: Permiso.proveedores,
        builder: (_) => const ProveedoresScreen(),
      ),
      _MenuOption(
        label: 'REPORTES',
        icon: Icons.bar_chart_outlined,
        permiso: Permiso.reportes,
        builder: (_) => const ReportesScreen(),
      ),
      _MenuOption(
        label: 'PAGOS',
        icon: Icons.payments_outlined,
        permiso: Permiso.pagos,
        builder: (_) => const PagosScreen(),
      ),
      _MenuOption(
        label: 'USUARIOS',
        icon: Icons.group_add_outlined,
        permiso: Permiso.usuarios,
        builder: (_) => const UsuariosScreen(),
      ),
    ];

    final disponibles = items
        .where((item) => usuario.puedeAcceder(item.permiso))
        .toList();

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '¡HOLA!!!',
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1,
                            color: isDark ? Colors.white : AppColors.navy,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            // CAMBIO: en modo oscuro la insignia usa azul
                            // pálido para destacar sobre el fondo oscuro.
                            color:
                                (isDark ? AppColors.paleBlue : AppColors.blue)
                                    .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            usuario.etiquetaRol,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                              color: isDark
                                  ? AppColors.paleBlue
                                  : AppColors.blue,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // CAMBIO: el botón de salir cierra la sesión y vuelve al
                  // inicio de sesión.
                  IconButton(
                    onPressed: () => _cerrarSesion(context),
                    // CAMBIO: el ícono de salir usa azul pálido en modo oscuro.
                    icon: Icon(
                      Icons.logout,
                      color: isDark ? AppColors.paleBlue : AppColors.blue,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '¿QUÉ DESEA REALIZAR HOY?',
                style: TextStyle(
                  fontSize: 14,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w600,
                  // CAMBIO: los subtítulos son azul pálido en modo oscuro.
                  color: isDark ? AppColors.paleBlue : AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 26),
              Expanded(
                // NUEVO: la insignia del menú VENTAS se actualiza sola cada
                // vez que se confirma una venta.
                child: ListenableBuilder(
                  listenable: VentasStore.instance,
                  builder: (context, _) => GridView.count(
                    crossAxisCount: 2,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: 1.05,
                    children: [
                      for (final item in disponibles)
                        _MenuCard(
                          item: item,
                          badge: item.label == 'VENTAS'
                              ? VentasStore.instance.cantidad
                              : null,
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        // CAMBIO: heroTag null desactiva la animación de desplazamiento del
        // icono de cambio de tema entre una pantalla y otra.
        heroTag: null,
        onPressed: () => PuntoDeVentaApp.of(context).toggleTheme(),
        backgroundColor: AppColors.blue,
        child: Icon(
          isDark ? Icons.wb_sunny : Icons.dark_mode,
          color: Colors.white,
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
    );
  }
}

class _MenuOption {
  const _MenuOption({
    required this.label,
    required this.icon,
    required this.permiso,
    required this.builder,
  });

  final String label;
  final IconData icon;
  final Permiso permiso;
  final WidgetBuilder builder;
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({required this.item, this.badge});

  final _MenuOption item;

  // NUEVO: cantidad de ventas confirmadas que se muestra sobre el ícono.
  final int? badge;

  /// Construye una tarjeta del menú que abre la pantalla correspondiente.
  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () =>
            Navigator.of(context)
                .push(MaterialPageRoute(builder: item.builder)),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: AppColors.navy.withValues(alpha: 0.07),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.blue.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(item.icon, size: 30, color: AppColors.blue),
                  ),
                  // NUEVO: insignia con la cantidad de ventas confirmadas.
                  if (badge != null && badge! > 0)
                    Positioned(
                      top: -4,
                      right: -4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.blue,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$badge',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                item.label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                  color: AppColors.navy,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
