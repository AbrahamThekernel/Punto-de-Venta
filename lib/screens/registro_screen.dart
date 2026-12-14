import 'package:flutter/material.dart';

import '../data/usuarios.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'home_screen.dart';

/// Pantalla para crear una cuenta nueva y entrar de inmediato.
class RegistroScreen extends StatefulWidget {
  const RegistroScreen({super.key});

  @override
  State<RegistroScreen> createState() => _RegistroScreenState();
}

class _RegistroScreenState extends State<RegistroScreen> {
  final _nombre = TextEditingController();
  final _usuario = TextEditingController();
  final _contrasena = TextEditingController();
  final _confirmar = TextEditingController();

  String? _error;
  bool _cargando = false;
  bool _verContrasena = false;

  @override
  void dispose() {
    _nombre.dispose();
    _usuario.dispose();
    _contrasena.dispose();
    _confirmar.dispose();
    super.dispose();
  }

  /// Valida el formulario, crea la cuenta y entra al menú principal.
  Future<void> _registrar() async {
    if (_cargando) return;

    final nombre = _nombre.text.trim();
    final usuario = _usuario.text.trim();
    final contrasena = _contrasena.text;
    final confirmar = _confirmar.text;

    String? mensaje;
    if (nombre.length < 3) {
      mensaje = 'Escribe tu nombre completo (mínimo 3 caracteres).';
    } else if (!RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]{2,29}$').hasMatch(usuario)) {
      mensaje =
          'El usuario debe tener entre 3 y 30 caracteres: letras, números, '
          'punto, guion o guion bajo.';
    } else if (contrasena.length < 6) {
      mensaje = 'La contraseña debe tener al menos 6 caracteres.';
    } else if (contrasena != confirmar) {
      mensaje = 'Las contraseñas no coinciden.';
    }

    if (mensaje != null) {
      setState(() => _error = mensaje);
      return;
    }

    setState(() {
      _cargando = true;
      _error = null;
    });

    try {
      final data = await ApiService.instance.registrarUsuario(
        usuario: usuario,
        contrasena: contrasena,
        nombreCompleto: nombre,
      );
      final creado = Usuario.fromJson(data);
      Sesion.iniciar(creado);
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => HomeScreen(usuario: creado)),
        (route) => false,
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _cargando = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudo crear la cuenta. Inténtalo de nuevo.';
        _cargando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navyDark,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  onPressed: _cargando ? null : () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.chevron_left, color: Colors.white),
                  tooltip: 'Volver',
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'CREAR CUENTA',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Roboto',
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'REGÍSTRATE PARA USAR LA APP',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Roboto',
                  color: AppColors.blueLight,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 24),
              SectionCard(
                color: AppColors.navy,
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppTextField(
                      controller: _nombre,
                      label: 'NOMBRE COMPLETO',
                      hint: 'Ej: Ana Pérez',
                      prefixIcon: const Icon(
                        Icons.badge_outlined,
                        color: AppColors.blueLight,
                      ),
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => setState(() => _error = null),
                      onSubmitted: (_) => FocusScope.of(context).nextFocus(),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: _usuario,
                      label: 'USUARIO',
                      hint: 'Ej: ana.perez',
                      prefixIcon: const Icon(
                        Icons.person_outline,
                        color: AppColors.blueLight,
                      ),
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      onChanged: (_) => setState(() => _error = null),
                      onSubmitted: (_) => FocusScope.of(context).nextFocus(),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: _contrasena,
                      label: 'CONTRASEÑA',
                      hint: '••••••••',
                      prefixIcon: const Icon(
                        Icons.lock_outline,
                        color: AppColors.blueLight,
                      ),
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setState(() => _verContrasena = !_verContrasena),
                        icon: Icon(
                          _verContrasena
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: AppColors.blueLight,
                          size: 20,
                        ),
                      ),
                      obscureText: !_verContrasena,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => setState(() => _error = null),
                      onSubmitted: (_) => FocusScope.of(context).nextFocus(),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: _confirmar,
                      label: 'CONFIRMAR CONTRASEÑA',
                      hint: '••••••••',
                      prefixIcon: const Icon(
                        Icons.lock_reset_outlined,
                        color: AppColors.blueLight,
                      ),
                      obscureText: !_verContrasena,
                      textInputAction: TextInputAction.done,
                      onChanged: (_) => setState(() => _error = null),
                      onSubmitted: (_) => _registrar(),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.error_outline,
                            color: AppColors.coral,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _error!,
                              style: const TextStyle(
                                fontFamily: 'Roboto',
                                color: AppColors.coral,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 28),
                    FilledButton(
                      onPressed: _cargando ? null : _registrar,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.blue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _cargando
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'REGISTRARME',
                              style: TextStyle(
                                fontFamily: 'Roboto',
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.2,
                              ),
                            ),
                    ),
                    const SizedBox(height: 14),
                    TextButton(
                      onPressed:
                          _cargando ? null : () => Navigator.of(context).maybePop(),
                      child: const Text(
                        'YA TENGO CUENTA',
                        style: TextStyle(
                          fontFamily: 'Roboto',
                          color: AppColors.blueLight,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'La cuenta nueva se crea con permisos de USUARIO: pagos, '
                      'corte de caja e historial de cortes.',
                      style: TextStyle(
                        fontFamily: 'Roboto',
                        color: Colors.white70,
                        fontSize: 11,
                      ),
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
