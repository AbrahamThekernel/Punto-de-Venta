import 'package:flutter/material.dart';

import '../data/proveedores_store.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class ProveedorFormScreen extends StatefulWidget {
  const ProveedorFormScreen({super.key});

  /// Crea el estado del formulario de proveedores.
  @override
  State<ProveedorFormScreen> createState() => _ProveedorFormScreenState();
}

class _ProveedorFormScreenState extends State<ProveedorFormScreen> {
  final _monto = TextEditingController(text: '1020.50');
  String? _proveedorSeleccionado;

  /// Acceso rápido a la instancia compartida de proveedores.
  ProveedoresStore get _store => ProveedoresStore.instance;

  /// Se suscribe a los cambios de proveedores para refrescar la pantalla.
  @override
  void initState() {
    super.initState();
    _store.addListener(_actualizarProveedores);
  }

  /// Cancela la suscripción y libera el controlador del monto.
  @override
  void dispose() {
    _store.removeListener(_actualizarProveedores);
    _monto.dispose();
    super.dispose();
  }

  /// Refresca la pantalla y limpia la selección si el proveedor ya no existe.
  void _actualizarProveedores() {
    if (!mounted) return;
    setState(() {
      final seleccionado = _proveedorSeleccionado;
      if (seleccionado != null && !_store.proveedores.contains(seleccionado)) {
        _proveedorSeleccionado = null;
      }
    });
  }

  /// Abre el diálogo para agregar un proveedor y lo selecciona al crearlo.
  Future<void> _agregarProveedor() async {
    final nombre = await showDialog<String>(
      context: context,
      builder: (_) => const _AgregarProveedorDialog(),
    );
    if (nombre == null || !mounted) return;

    if (_store.agregar(nombre)) {
      setState(() => _proveedorSeleccionado = nombre);
    }
  }

  /// Pide confirmación y elimina un proveedor de la lista.
  Future<void> _eliminarProveedor(String proveedor) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          'ELIMINAR PROVEEDOR',
          style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.1),
        ),
        content: Text(
          '¿Deseas eliminar a "$proveedor" de la lista de proveedores?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('CANCELAR'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('ELIMINAR'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;

    _store.eliminar(proveedor);
  }

  /// Construye el formulario de compra y la lista de proveedores.
  @override
  Widget build(BuildContext context) {
    final proveedores = _store.proveedores;

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        tooltip: 'Agregar proveedor',
        onPressed: _agregarProveedor,
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'PROVEEDORES'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                children: [
                  const Text(
                    'DATOS DEL PROVEEDOR',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.4,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 18),
                  SectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Proveedor:',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.navy,
                          ),
                        ),
                        const SizedBox(height: 6),
                        if (proveedores.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 14),
                            child: Text(
                              'No hay proveedores registrados. '
                              'Usa el botón + para agregar uno.',
                              style: TextStyle(color: AppColors.textMuted),
                            ),
                          )
                        else
                          RadioGroup<String>(
                            groupValue: _proveedorSeleccionado,
                            onChanged: (valor) =>
                                setState(() => _proveedorSeleccionado = valor),
                            child: Column(
                              children: [
                                for (final proveedor in proveedores)
                                  Material(
                                    type: MaterialType.transparency,
                                    child: RadioListTile<String>(
                                      value: proveedor,
                                      dense: true,
                                      controlAffinity:
                                          ListTileControlAffinity.leading,
                                      contentPadding: EdgeInsets.zero,
                                      activeColor: AppColors.blue,
                                      title: Text(
                                        proveedor,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      secondary: IconButton(
                                        tooltip: 'Eliminar $proveedor',
                                        onPressed: () =>
                                            _eliminarProveedor(proveedor),
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          color: AppColors.error,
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
                  const SizedBox(height: 18),
                  const Text(
                    'Productos a comprar:',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const SectionCard(
                    child: Text(
                      'Seleccione los productos del proveedor para agregarlos a la compra.',
                      style: TextStyle(color: AppColors.textMuted),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Text(
                        'Monto de la compra:',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.navy,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _monto,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textAlign: TextAlign.end,
                          decoration: const InputDecoration(hintText: '0.00'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  ElevatedButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: const Text('ACEPTAR'),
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

class _AgregarProveedorDialog extends StatefulWidget {
  const _AgregarProveedorDialog();

  /// Crea el estado del diálogo para agregar un proveedor.
  @override
  State<_AgregarProveedorDialog> createState() =>
      _AgregarProveedorDialogState();
}

class _AgregarProveedorDialogState extends State<_AgregarProveedorDialog> {
  final _nombre = TextEditingController();
  String? _error;

  /// Libera el controlador del nombre del proveedor.
  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  /// Valida el nombre y cierra el diálogo devolviéndolo normalizado.
  void _agregar() {
    final nombre = ProveedoresStore.normalizar(_nombre.text);
    if (nombre.isEmpty) {
      setState(() => _error = 'Ingresa el nombre del proveedor.');
      return;
    }
    if (ProveedoresStore.instance.existe(nombre)) {
      setState(() => _error = 'El proveedor "$nombre" ya está registrado.');
      return;
    }
    Navigator.of(context).pop(nombre);
  }

  /// Construye el diálogo para capturar el nombre de un proveedor nuevo.
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        'NUEVO PROVEEDOR',
        style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.1),
      ),
      content: TextField(
        controller: _nombre,
        autofocus: true,
        textCapitalization: TextCapitalization.characters,
        textInputAction: TextInputAction.done,
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        onSubmitted: (_) => _agregar(),
        decoration: InputDecoration(
          labelText: 'Nombre del proveedor',
          hintText: 'Ej. BIMBO',
          errorText: _error,
          errorMaxLines: 2,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('CANCELAR'),
        ),
        ElevatedButton(onPressed: _agregar, child: const Text('AGREGAR')),
      ],
    );
  }
}
