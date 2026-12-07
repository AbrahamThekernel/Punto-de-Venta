import 'package:flutter/material.dart';

import '../data/usuarios.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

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
              onBack: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  SectionCard(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'AGREGAR NUEVO USUARIO',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.3,
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _nombreCompleto,
                            maxLength: 100,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Nombre completo',
                              hintText: 'Ej. María Pérez',
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Ingresa el nombre completo.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _usuario,
                            maxLength: 30,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Usuario',
                              hintText: 'Ej. maria',
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Ingresa un usuario.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _contrasena,
                            maxLength: 100,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'Contraseña',
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Ingresa una contraseña.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<Rol>(
                            key: ValueKey(_rolSeleccionado),
                            initialValue: _rolSeleccionado,
                            decoration: const InputDecoration(
                              labelText: 'Rol',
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
                      style: const TextStyle(color: AppColors.error),
                    ),
                  ],
                  const SizedBox(height: 22),
                  const Text(
                    'USUARIOS REGISTRADOS',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_cargando)
                    const Center(child: CircularProgressIndicator())
                  else if (_usuarios.isEmpty)
                    const Text('No hay usuarios registrados.')
                  else
                    for (final usuario in _usuarios)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: SectionCard(
                          child: Row(
                            children: [
                              const Icon(Icons.account_circle_outlined),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      usuario.nombreCompleto.isEmpty
                                          ? usuario.usuario
                                          : usuario.nombreCompleto,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      '${usuario.usuario} • ${usuario.etiquetaRol}',
                                      style: const TextStyle(
                                        color: AppColors.textMuted,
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
