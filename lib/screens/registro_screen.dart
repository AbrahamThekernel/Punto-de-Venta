import 'package:flutter/material.dart';

import '../data/usuarios.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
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
      backgroundColor: AppColors.navy,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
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
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'REGÍSTRATE PARA USAR LA APP',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.blueLight,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 32),
              _CampoOscuro(
                controller: _nombre,
                label: 'NOMBRE COMPLETO',
                icon: Icons.badge_outlined,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 18),
              _CampoOscuro(
                controller: _usuario,
                label: 'USUARIO',
                icon: Icons.person_outline,
                textInputAction: TextInputAction.next,
                autocorrect: false,
              ),
              const SizedBox(height: 18),
              _CampoOscuro(
                controller: _contrasena,
                label: 'CONTRASEÑA',
                icon: Icons.lock_outline,
                obscureText: !_verContrasena,
                textInputAction: TextInputAction.next,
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
              ),
              const SizedBox(height: 18),
              _CampoOscuro(
                controller: _confirmar,
                label: 'CONFIRMAR CONTRASEÑA',
                icon: Icons.lock_reset_outlined,
                obscureText: !_verContrasena,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _registrar(),
              ),
              const SizedBox(height: 10),
              const Text(
                'La cuenta nueva se crea con permisos de USUARIO: pagos, '
                'corte de caja e historial de cortes.',
                style: TextStyle(color: Colors.white70, fontSize: 11),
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
                          color: AppColors.coral,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 28),
              ElevatedButton(
                onPressed: _cargando ? null : _registrar,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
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
                    color: AppColors.blueLight,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CampoOscuro extends StatelessWidget {
  const _CampoOscuro({
    required this.controller,
    required this.label,
    required this.icon,
    this.obscureText = false,
    this.textInputAction,
    this.autocorrect = true,
    this.suffixIcon,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool obscureText;
  final TextInputAction? textInputAction;
  final bool autocorrect;
  final Widget? suffixIcon;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: obscureText,
      autocorrect: autocorrect,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: AppColors.blueLight),
        prefixIcon: Icon(icon, color: AppColors.blueLight),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: AppColors.navyLight,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.blueLight, width: 1.6),
        ),
      ),
    );
  }
}
