import 'package:flutter/material.dart';

import '../data/usuarios.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../design/app_design.dart';

/// Pantalla solo para SUPERUSUARIO: agrega usuarios nuevos y muestra su rol.
class UsuariosScreen extends StatefulWidget {
  const UsuariosScreen({super.key});

  @override
  State<UsuariosScreen> createState() => _UsuariosScreenState();
}

class _UsuariosScreenState extends State<UsuariosScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usuario = TextEditingController();
  final _contrasena = TextEditingController();
  final _nombreCompleto = TextEditingController();

  Rol _rolSeleccionado = Rol.usuario;
  final List<Usuario> _usuarios = [];

  bool _cargando = false;
  bool _guardando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargarUsuarios();
  }

  @override
  void dispose() {
    _usuario.dispose();
    _contrasena.dispose();
    _nombreCompleto.dispose();
    super.dispose();
  }

  Future<void> _cargarUsuarios() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final data = await ApiService.instance.getUsuarios(
        solicitanteId: Sesion.usuarioId,
      );
      if (!mounted) return;
      setState(() {
        _usuarios
          ..clear()
          ..addAll(data.map(Usuario.fromJson));
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _guardar() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_guardando) return;

    setState(() {
      _guardando = true;
      _error = null;
    });

    try {
      await ApiService.instance.crearUsuario(
        solicitanteId: Sesion.usuarioId,
        usuario: _usuario.text.trim(),
        contrasena: _contrasena.text,
        nombreCompleto: _nombreCompleto.text.trim(),
        rol: rolApi(_rolSeleccionado),
      );
      if (!mounted) return;

      _usuario.clear();
      _contrasena.clear();
      _nombreCompleto.clear();
      setState(() => _rolSeleccionado = Rol.usuario);

      await _cargarUsuarios();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Usuario creado correctamente.')),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  String _rolLabel(Rol rol) => switch (rol) {
        Rol.administrador => 'ADMINISTRADOR',
        Rol.superusuario => 'SUPERUSUARIO',
        Rol.usuario => 'USUARIO',
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              title: 'USUARIOS',
              subtitle: 'Gestión de cuentas de acceso al sistema',
              onBack: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  SectionCard(
                    padding: const EdgeInsets.all(16),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'AGREGAR NUEVO USUARIO',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Roboto',
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                              color: AppColors.gray,
                            ),
                          ),
                          const SizedBox(height: 12),
                          AppTextField(
                            controller: _nombreCompleto,
                            label: 'Nombre completo',
                            hint: 'Ej. María Pérez',
                            prefixIcon: const Icon(Icons.person_outlined),
                            textInputAction: TextInputAction.next,
                            onChanged: (_) => setState(() => _error = null),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Ingresa el nombre completo.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          AppTextField(
                            controller: _usuario,
                            label: 'Usuario',
                            hint: 'Ej. maria',
                            prefixIcon: const Icon(Icons.person_outlined),
                            textInputAction: TextInputAction.next,
                            onChanged: (_) => setState(() => _error = null),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Ingresa un usuario.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          AppTextField(
                            controller: _contrasena,
                            label: 'Contraseña',
                            hint: '••••••••',
                            prefixIcon: const Icon(Icons.lock_outlined),
                            obscureText: true,
                            onChanged: (_) => setState(() => _error = null),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Ingresa una contraseña.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<Rol>(
                            key: ValueKey(_rolSeleccionado),
                            initialValue: _rolSeleccionado,
                            decoration: const InputDecoration(
                              labelText: 'Rol',
                              prefixIcon: Icon(Icons.admin_panel_settings_outlined),
                            ),
                            items: Rol.values
                                .map(
                                  (rol) => DropdownMenuItem<Rol>(
                                    value: rol,
                                    child: Text(_rolLabel(rol)),
                                  ),
                                )
                                .toList(growable: false),
                            onChanged: (rol) {
                              if (rol == null) return;
                              setState(() => _rolSeleccionado = rol);
                            },
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: _guardando ? null : _guardar,
                            child: _guardando
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.4,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text('AGREGAR USUARIO'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Roboto',
                        color: AppColors.error,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  const Text(
                    'USUARIOS REGISTRADOS',
                    style: TextStyle(
                      fontFamily: 'Roboto',
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                      color: AppColors.gray,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_cargando)
                    const Center(child: CircularProgressIndicator())
                  else if (_usuarios.isEmpty)
                    EmptyState(
                      icon: Icons.people_outline,
                      title: 'No hay usuarios registrados',
                      subtitle: 'Agrega el primer usuario desde el formulario de arriba.',
                    )
                  else
                    for (final usuario in _usuarios)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: SectionCard(
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.blueLight.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(AppDesign.radiusMd),
                                ),
                                child: const Icon(
                                  Icons.account_circle_outlined,
                                  color: AppColors.blue,
                                  size: 24,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      usuario.nombreCompleto.isEmpty
                                          ? usuario.usuario
                                          : usuario.nombreCompleto,
                                      style: const TextStyle(
                                        fontFamily: 'Roboto',
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.navy,
                                      ),
                                    ),
                                    Text(
                                      '${usuario.usuario} • ${usuario.etiquetaRol}',
                                      style: const TextStyle(
                                        fontFamily: 'Roboto',
                                        color: AppColors.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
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
